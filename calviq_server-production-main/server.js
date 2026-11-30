const express = require('express');
const cors = require('cors');
const pg = require('pg');
const bcrypt = require('bcrypt');
const cron = require("node-cron");
const jwt = require('jsonwebtoken');
const compression = require("compression");
const admin = require('firebase-admin');
const geoip = require('geoip-lite');
const path = require('path');
const milkPartitioning = require('./utils/partitioning/milk');
const dbGrowth = require('./utils/partitioning/growth');
const { queryBatch } = require('./utils/querybatch');
const milkSummary = require('./utils/milkSummary');
const searchIndexes = require('./utils/searchIndexes');
const { createGetClientDb } = require('./utils/tenantDb');
const cache = require('./utils/cache');
const metrics = require('./utils/metrics');

// ── Environment selection ────────────────────────────────────────────────────
// APP_ENV (or `--env=<name>` on the command line) picks the config:
//   production (default) → .env          — behaviour unchanged
//   test                 → .env.test     — calviq_test DB, crons/emails off
const APP_ENV = (
  process.env.APP_ENV ||
  (process.argv.find(a => a.startsWith('--env=')) || '').slice(6) ||
  'production'
).toLowerCase();
const IS_PRODUCTION = APP_ENV === 'production';

if (IS_PRODUCTION) {
  require('dotenv').config();
} else {
  const envPath = path.join(__dirname, `.env.${APP_ENV}`);
  const result = require('dotenv').config({ path: envPath, override: true });
  if (result.error) {
    console.error(`❌ APP_ENV=${APP_ENV} but ${envPath} could not be loaded: ${result.error.message}`);
    process.exit(1);
  }
}
const nodemailer = require('nodemailer');

// Outside production, emails are only logged unless ENABLE_EMAIL=true —
// the test DB may contain copies of real customer addresses.
const EMAIL_ENABLED = IS_PRODUCTION || process.env.ENABLE_EMAIL === 'true';
const mailTransporter = EMAIL_ENABLED
  ? nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port: Number(process.env.SMTP_PORT),
      secure: false,
      auth: {
        user: process.env.SMTP_USER,
        pass: process.env.SMTP_PASSWORD,
      },
    })
  : {
      sendMail: async (msg) => {
        console.log(`📭 [${APP_ENV}] email suppressed → to: ${msg.to} | subject: ${msg.subject}`);
        return { suppressed: true };
      },
    };

function sendSignupNotification({ first_name, last_name, email, phone, organization_name, clientIp, location }) {
  const html = `
    <h3>New CALVIQ Trial Signup</h3>
    <p><b>Organization:</b> ${organization_name}</p>
    <p><b>Name:</b> ${first_name} ${last_name || ''}</p>
    <p><b>Email:</b> ${email}</p>
    <p><b>Phone:</b> ${phone || 'N/A'}</p>
    <p><b>IP Address:</b> ${clientIp || 'Unknown'}</p>
    <p><b>Location:</b> ${location}</p>
  `;

  mailTransporter.sendMail({
    from: process.env.SMTP_USER,
    to: process.env.NOTIFY_EMAIL,
    subject: `New Trial Signup: ${organization_name}`,
    html,
  }).catch(err => console.error('❌ Signup email notification failed:', err.message));
}
const morgan = require("morgan");
const rateLimit = require("express-rate-limit");

// Outside production, cron jobs (calf conversion, monthly finance, trial-expiry
// emails) are disabled unless ENABLE_CRON=true.
if (!IS_PRODUCTION && process.env.ENABLE_CRON !== 'true') {
  cron.schedule = (expr) => {
    console.log(`⏸️  [${APP_ENV}] cron '${expr}' disabled (set ENABLE_CRON=true to enable)`);
    return { start() {}, stop() {} };
  };
}

// Firebase Admin initialization
// Outside production, push notifications are off unless ENABLE_PUSH=true.
let firebaseAdmin = null;
try {
  if (!IS_PRODUCTION && process.env.ENABLE_PUSH !== 'true') {
    console.warn(`[${APP_ENV}] push notifications disabled (set ENABLE_PUSH=true to enable)`);
    // Stub so routes that call admin.messaging() still succeed (and still
    // write notification_history) without reaching real devices.
    admin.messaging = () => ({
      sendEachForMulticast: async (msg) => {
        console.log(`🔕 [${APP_ENV}] push suppressed → ${msg.tokens?.length || 0} device(s) | ${msg.notification?.title}`);
        return { successCount: 0, failureCount: 0, responses: [] };
      },
      send: async () => 'suppressed',
      sendEach: async () => ({ successCount: 0, failureCount: 0, responses: [] }),
    });
  } else if (process.env.FIREBASE_SERVICE_ACCOUNT) {
    const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
    admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
    firebaseAdmin = admin;
    console.log('Firebase Admin initialized');
  } else {
    console.warn('FIREBASE_SERVICE_ACCOUNT not set — push notifications disabled');
  }
} catch (e) {
  console.error('Firebase init failed:', e.message);
}

const app = express();

// Single connection pool — Supabase transaction pooler (port 6543).
// Port 5432 (session pooler) was causing 5-second connection timeouts.
// Port 6543 is the reliable path; schema routing uses SET LOCAL inside a transaction.
// NO credential fallbacks in any environment: every DB_* var must be set
// explicitly (production: .env or the host's environment — see .env.example).
// Outside production, anything that looks like the production DB is refused.
{
  const missing = ['DB_HOST', 'DB_PORT', 'DB_NAME', 'DB_USER', 'DB_PASSWORD']
    .filter(k => !process.env[k]);
  if (missing.length) {
    console.error(`❌ [${APP_ENV}] missing ${missing.join(', ')} in ${IS_PRODUCTION ? '.env / environment' : `.env.${APP_ENV}`} — refusing to start`);
    process.exit(1);
  }
  if (!IS_PRODUCTION && (/supabase/i.test(process.env.DB_HOST) || /prod/i.test(process.env.DB_NAME))) {
    console.error(`❌ [${APP_ENV}] DB ${process.env.DB_HOST}/${process.env.DB_NAME} looks like PRODUCTION — refusing to start`);
    process.exit(1);
  }
}

const pool = new pg.Pool({
  user:     process.env.DB_USER,
  host:     process.env.DB_HOST,
  database: process.env.DB_NAME,
  password: process.env.DB_PASSWORD,
  port:     parseInt(process.env.DB_PORT, 10),
  // DB_SSL=false for servers without SSL (default: SSL on, as before)
  ssl:      process.env.DB_SSL === 'false' ? false : { rejectUnauthorized: false },
  max:      15,
  idleTimeoutMillis:    30000,
  connectionTimeoutMillis: 10000,
});
require('./utils/metrics').instrumentPool(pool); // statement timing + pool waits (utils/metrics.js)

pool.on('error', (err) => {
  console.error('Unexpected pg pool error:', err.message);
});
// pool.on('error') only covers IDLE clients. A checked-out client whose
// connection drops (network blip, DB restart) emits 'error' on the client
// itself; with no listener Node crashes the whole server. Log it instead — the
// in-flight query still rejects and the route returns its normal 500.
pool.on('connect', (client) => {
  client.on('error', (err) => console.error('pg client connection error:', err.message));
});

// Backward-compatible alias (was a separate pool on port 5432 — now unified)
const directPool = pool;

// Routes all queries to the correct tenant schema.
// Uses SET LOCAL inside an explicit transaction so it works with the
// transaction-mode pooler (port 6543). The returned client has an overridden
// release() that commits (or rolls back on aborted state) before returning the
// connection. Routes that manage their own BEGIN/COMMIT still work correctly —
// a second COMMIT is a safe no-op in PostgreSQL.
// Pass `res` to release automatically (COMMIT + back to the pool) as soon as the
// response is sent or the client disconnects — for routes without their own
// `finally { db.release() }`. Otherwise those held the connection, its open
// transaction and row locks until the 8 s safety net, so new records were not
// visible to other requests for up to 8 s.
//
// Connection lifetime, statement timeouts and the single-round-trip BEGIN live
// in utils/tenantDb.js (PERFORMANCE_AUDIT.md P0-1 / A1, A3; unit-tested).
const getClientDb = createGetClientDb(pool, {
  statementTimeoutMs: parseInt(process.env.DB_STATEMENT_TIMEOUT_MS, 10) || 30000,
  txMaxMs: parseInt(process.env.DB_TX_MAX_MS, 10) || 120000,
  // Redis cache invalidation (utils/cache.js): after a COMMIT that wrote this farm's
  // data — from any route or cron job — every cached response of the farm is retired.
  onWriteStart: (schema) => cache.bump(schema),
  onCommitWrite: (schema) => { cache.bump(schema); },
  timeQuery: metrics.timeClientQuery,
});
// ── Auto-finance helper ───────────────────────────────────────────────────────
async function autoFinance(client, adminId, type, category, amount, sourceType, sourceId, description, date) {
  if (!amount || parseFloat(amount) <= 0) return;
  try {
    await client.query(
      `INSERT INTO finance_transactions
         (admin_id, transaction_date, type, category, amount, description, source_type, source_id, is_auto)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,true)`,
      [adminId, date || new Date(), type, category, parseFloat(amount),
       description || null, sourceType || null, sourceId || null]
    );
  } catch (e) {
    console.error('autoFinance insert failed:', e.message);
  }
}

// Map inventory item category → finance expense category
function invCatToFinance(itemCategory) {
  if (!itemCategory) return 'other_expense';
  const c = itemCategory.toLowerCase();
  if (c.includes('feed') || c.includes('fodder') || c.includes('grain') || c.includes('hay') || c.includes('silage') || c.includes('supplement') || c.includes('mineral')) return 'feed';
  if (c.includes('medicine') || c.includes('drug') || c.includes('vaccine') || c.includes('medical') || c.includes('vet') || c.includes('antibiotic')) return 'vet_medicine';
  if (c.includes('fuel') || c.includes('diesel') || c.includes('petrol') || c.includes('oil')) return 'fuel';
  if (c.includes('equipment') || c.includes('tool') || c.includes('machinery') || c.includes('repair') || c.includes('maintenance')) return 'maintenance';
  if (c.includes('labour') || c.includes('labor') || c.includes('wage')) return 'labour';
  return 'other_expense';
}

// ================================================================
// AUTO-MIGRATION: MILK PRODUCTION TABLES
// ================================================================
async function runMilkMigrations() {
  const step = async (label, sql) => {
    try {
      await pool.query(sql);
    } catch (err) {
      console.error(`❌ Migration [${label}]:`, err.message);
    }
  };

  await step('milk_production_entries columns', `
    ALTER TABLE milk_production_entries
      ADD COLUMN IF NOT EXISTS midday_milk     NUMERIC(10,2) DEFAULT 0,
      ADD COLUMN IF NOT EXISTS scc             INTEGER,
      ADD COLUMN IF NOT EXISTS fat_pct         NUMERIC(5,2),
      ADD COLUMN IF NOT EXISTS protein_pct     NUMERIC(5,2),
      ADD COLUMN IF NOT EXISTS lactose_pct     NUMERIC(5,2),
      ADD COLUMN IF NOT EXISTS parlour_lane    VARCHAR(20),
      ADD COLUMN IF NOT EXISTS milking_duration_min NUMERIC(5,1)
  `);

  await step('bulk_tank_entries table', `
    CREATE TABLE IF NOT EXISTS bulk_tank_entries (
      id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id          UUID NOT NULL,
      entry_date        DATE NOT NULL DEFAULT CURRENT_DATE,
      volume_liters     NUMERIC(10,2) NOT NULL DEFAULT 0,
      fat_pct           NUMERIC(5,2),
      protein_pct       NUMERIC(5,2),
      scc               INTEGER,
      temperature_c     NUMERIC(5,2),
      notes             TEXT,
      created_at        TIMESTAMPTZ DEFAULT NOW(),
      UNIQUE(admin_id, entry_date)
    )
  `);

  await step('milk_quality_thresholds table', `
    CREATE TABLE IF NOT EXISTS milk_quality_thresholds (
      id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id              UUID NOT NULL UNIQUE,
      scc_warning           INTEGER DEFAULT 200000,
      scc_critical          INTEGER DEFAULT 400000,
      fat_min               NUMERIC(5,2) DEFAULT 3.0,
      fat_max               NUMERIC(5,2) DEFAULT 5.5,
      protein_min           NUMERIC(5,2) DEFAULT 2.8,
      protein_max           NUMERIC(5,2) DEFAULT 4.5,
      milk_price_per_liter  NUMERIC(8,2) DEFAULT 35.00,
      feed_cost_per_cow_day NUMERIC(8,2) DEFAULT 120.00,
      updated_at            TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('inventory_items cost_per_unit', `
    ALTER TABLE inventory_items
      ADD COLUMN IF NOT EXISTS cost_per_unit NUMERIC(10,2) DEFAULT 0
  `);

  await step('milk_production_entries zero_reason columns', `
    ALTER TABLE milk_production_entries
      ADD COLUMN IF NOT EXISTS morning_zero_reason VARCHAR(120),
      ADD COLUMN IF NOT EXISTS midday_zero_reason   VARCHAR(120),
      ADD COLUMN IF NOT EXISTS evening_zero_reason  VARCHAR(120)
  `);

  await step('farm_settings milking_sessions columns', `
    ALTER TABLE farm_settings
      ADD COLUMN IF NOT EXISTS milking_sessions   JSONB    DEFAULT '["morning","evening"]',
      ADD COLUMN IF NOT EXISTS milking_frequency  SMALLINT DEFAULT 2
  `);

  await step('treatments phase1 columns', `
    ALTER TABLE treatments
      ADD COLUMN IF NOT EXISTS batch_number VARCHAR(100),
      ADD COLUMN IF NOT EXISTS vet_name VARCHAR(150),
      ADD COLUMN IF NOT EXISTS cost NUMERIC(10,2) DEFAULT 0,
      ADD COLUMN IF NOT EXISTS withdrawal_days INTEGER DEFAULT 0,
      ADD COLUMN IF NOT EXISTS withdrawal_ends_at DATE
  `);

  await step('vet_visits table', `
    CREATE TABLE IF NOT EXISTS vet_visits (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id UUID NOT NULL,
      vet_name VARCHAR(200) NOT NULL,
      vet_phone VARCHAR(50),
      visit_date DATE NOT NULL,
      purpose VARCHAR(500),
      cows_seen TEXT[] DEFAULT '{}',
      total_cows INTEGER DEFAULT 0,
      notes TEXT,
      cost NUMERIC(10,2) DEFAULT 0,
      prescription_text TEXT,
      follow_up_date DATE,
      created_at TIMESTAMPTZ DEFAULT NOW(),
      is_active BOOLEAN DEFAULT TRUE
    )
  `);

  // ── PHASE 04: FEED & NUTRITION ──────────────────────────────────────────
  await step('ration_recipes table', `
    CREATE TABLE IF NOT EXISTS ration_recipes (
      id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id         UUID NOT NULL,
      name             VARCHAR(200) NOT NULL,
      target_group     VARCHAR(100) DEFAULT 'All',
      total_dm_pct     NUMERIC(5,2) DEFAULT 0,
      total_energy_mjme NUMERIC(8,3) DEFAULT 0,
      total_protein_pct NUMERIC(5,2) DEFAULT 0,
      total_ndf_pct    NUMERIC(5,2) DEFAULT 0,
      total_cost_per_cow NUMERIC(10,2) DEFAULT 0,
      notes            TEXT,
      is_active        BOOLEAN DEFAULT TRUE,
      created_at       TIMESTAMPTZ DEFAULT NOW(),
      updated_at       TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('ration_ingredients table', `
    CREATE TABLE IF NOT EXISTS ration_ingredients (
      id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      recipe_id       UUID NOT NULL REFERENCES ration_recipes(id) ON DELETE CASCADE,
      admin_id        UUID NOT NULL,
      ingredient_name VARCHAR(200) NOT NULL,
      quantity_kg     NUMERIC(10,3) NOT NULL DEFAULT 0,
      dm_pct          NUMERIC(5,2) DEFAULT 0,
      energy_mjme     NUMERIC(8,3) DEFAULT 0,
      protein_pct     NUMERIC(5,2) DEFAULT 0,
      ndf_pct         NUMERIC(5,2) DEFAULT 0,
      cost_per_kg     NUMERIC(10,2) DEFAULT 0,
      created_at      TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('pasture_covers table', `
    CREATE TABLE IF NOT EXISTS pasture_covers (
      id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id               UUID NOT NULL,
      paddock_name           VARCHAR(200) NOT NULL,
      cover_date             DATE NOT NULL DEFAULT CURRENT_DATE,
      pre_grazing_kg_dm      NUMERIC(10,2),
      post_grazing_kg_dm     NUMERIC(10,2),
      growth_rate_kg_dm_day  NUMERIC(8,2),
      area_ha                NUMERIC(8,2),
      allocated_group        VARCHAR(100),
      notes                  TEXT,
      created_at             TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('supplement_logs table', `
    CREATE TABLE IF NOT EXISTS supplement_logs (
      id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id         UUID NOT NULL,
      block_name       VARCHAR(200),
      log_date         DATE NOT NULL DEFAULT CURRENT_DATE,
      supplement_type  VARCHAR(50) DEFAULT 'supplement',
      supplement_name  VARCHAR(200) NOT NULL,
      quantity         NUMERIC(10,3) DEFAULT 0,
      unit             VARCHAR(50) DEFAULT 'kg',
      notes            TEXT,
      created_at       TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('finance_transactions auto columns', `
    ALTER TABLE finance_transactions
      ADD COLUMN IF NOT EXISTS source_type VARCHAR(50),
      ADD COLUMN IF NOT EXISTS source_id   UUID,
      ADD COLUMN IF NOT EXISTS is_auto     BOOLEAN DEFAULT false
  `);

  await step('staff_users monthly_salary', `
    ALTER TABLE public.staff_users ADD COLUMN IF NOT EXISTS monthly_salary NUMERIC(10,2) DEFAULT 0
  `);

  await step('finance_transactions table', `
    CREATE TABLE IF NOT EXISTS finance_transactions (
      id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id         UUID NOT NULL,
      transaction_date DATE NOT NULL DEFAULT CURRENT_DATE,
      type             VARCHAR(20) NOT NULL CHECK (type IN ('income','expense')),
      category         VARCHAR(100) NOT NULL,
      amount           NUMERIC(12,2) NOT NULL DEFAULT 0,
      quantity         NUMERIC(10,3),
      unit             VARCHAR(50),
      description      TEXT,
      reference_id     VARCHAR(200),
      created_at       TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('milk_income_records table', `
    CREATE TABLE IF NOT EXISTS milk_income_records (
      id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id              UUID NOT NULL,
      record_date           DATE NOT NULL DEFAULT CURRENT_DATE,
      litres                NUMERIC(10,2) DEFAULT 0,
      base_price_per_litre  NUMERIC(8,3) DEFAULT 0,
      quality_bonus         NUMERIC(8,3) DEFAULT 0,
      levies                NUMERIC(8,3) DEFAULT 0,
      net_price_per_litre   NUMERIC(8,3) DEFAULT 0,
      total_amount          NUMERIC(12,2) DEFAULT 0,
      fat_pct               NUMERIC(5,2),
      protein_pct           NUMERIC(5,2),
      notes                 TEXT,
      created_at            TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('farm_tasks table', `
    CREATE TABLE IF NOT EXISTS farm_tasks (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id UUID NOT NULL,
      title VARCHAR(200) NOT NULL,
      description TEXT,
      assigned_to_id UUID,
      assigned_to_name VARCHAR(100),
      due_date DATE,
      due_time TIME,
      priority VARCHAR(20) DEFAULT 'medium',
      status VARCHAR(20) DEFAULT 'pending',
      category VARCHAR(50) DEFAULT 'general',
      is_recurring BOOLEAN DEFAULT false,
      recurrence_type VARCHAR(20),
      completed_at TIMESTAMPTZ,
      completed_by_name VARCHAR(100),
      notes TEXT,
      created_at TIMESTAMPTZ DEFAULT NOW(),
      updated_at TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('movement_register table', `
    CREATE TABLE IF NOT EXISTS movement_register (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id UUID NOT NULL,
      animal_tag VARCHAR(50) NOT NULL,
      animal_type VARCHAR(20) DEFAULT 'cow',
      movement_type VARCHAR(30) NOT NULL,
      movement_date DATE NOT NULL DEFAULT CURRENT_DATE,
      from_location VARCHAR(200),
      to_location VARCHAR(200),
      reference_number VARCHAR(100),
      counterparty_name VARCHAR(200),
      transport_details TEXT,
      notes TEXT,
      created_at TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('bulls table', `
    CREATE TABLE IF NOT EXISTS bulls (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id UUID NOT NULL,
      tag_number VARCHAR(50) NOT NULL,
      name VARCHAR(100),
      breed VARCHAR(100),
      birth_date DATE,
      purchase_date DATE,
      is_active BOOLEAN DEFAULT true,
      notes TEXT,
      created_at TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('semen_inventory table', `
    CREATE TABLE IF NOT EXISTS semen_inventory (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id UUID NOT NULL,
      bull_id UUID REFERENCES bulls(id) ON DELETE SET NULL,
      bull_name VARCHAR(100) NOT NULL,
      breed VARCHAR(100),
      straw_count INTEGER DEFAULT 0,
      supplier VARCHAR(100),
      batch_number VARCHAR(100),
      purchase_date DATE,
      cost_per_straw NUMERIC(8,2) DEFAULT 0,
      notes TEXT,
      created_at TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('insemination_log table', `
    CREATE TABLE IF NOT EXISTS insemination_log (
      id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id             UUID NOT NULL,
      cow_tag              VARCHAR(50) NOT NULL,
      bull_id              UUID REFERENCES bulls(id) ON DELETE SET NULL,
      semen_batch_id       UUID REFERENCES semen_inventory(id) ON DELETE SET NULL,
      insemination_date    DATE NOT NULL DEFAULT CURRENT_DATE,
      method               VARCHAR(20) DEFAULT 'ai',
      technician_name      VARCHAR(100),
      outcome              VARCHAR(30) DEFAULT 'pending',
      pregnancy_check_date DATE,
      notes                TEXT,
      created_at           TIMESTAMPTZ DEFAULT NOW(),
      updated_at           TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('dry_cow_log table', `
    CREATE TABLE IF NOT EXISTS dry_cow_log (
      id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id              UUID NOT NULL,
      cow_tag               VARCHAR(50) NOT NULL,
      dry_off_date          DATE NOT NULL,
      expected_calving_date DATE NOT NULL,
      actual_calving_date   DATE,
      notes                 TEXT,
      created_at            TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('staff_attendance table', `
    CREATE TABLE IF NOT EXISTS staff_attendance (
      id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id        UUID NOT NULL,
      staff_id        UUID NOT NULL,
      staff_name      VARCHAR(200) NOT NULL,
      attendance_date DATE NOT NULL DEFAULT CURRENT_DATE,
      status          VARCHAR(20) NOT NULL DEFAULT 'present',
      check_in        TIME,
      check_out       TIME,
      notes           TEXT,
      created_at      TIMESTAMPTZ DEFAULT NOW(),
      updated_at      TIMESTAMPTZ DEFAULT NOW(),
      UNIQUE(admin_id, staff_id, attendance_date)
    )
  `);

  await step('heat_detection_log table', `
    CREATE TABLE IF NOT EXISTS heat_detection_log (
      id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id          UUID NOT NULL,
      cow_tag           VARCHAR(50) NOT NULL,
      observation_date  DATE NOT NULL DEFAULT CURRENT_DATE,
      observation_time  TIME,
      heat_signs        TEXT DEFAULT '',
      intensity         VARCHAR(20) DEFAULT 'moderate',
      observed_by       VARCHAR(100),
      action_taken      VARCHAR(30) DEFAULT 'none',
      insemination_id   UUID REFERENCES insemination_log(id) ON DELETE SET NULL,
      notes             TEXT,
      created_at        TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('calving_records table', `
    CREATE TABLE IF NOT EXISTS calving_records (
      id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id            UUID NOT NULL,
      cow_tag             VARCHAR(50) NOT NULL,
      calving_date        DATE NOT NULL DEFAULT CURRENT_DATE,
      calf_tag            VARCHAR(50),
      calf_sex            VARCHAR(10) DEFAULT 'unknown',
      birth_weight_kg     NUMERIC(6,2),
      calving_ease        VARCHAR(20) DEFAULT 'normal',
      calf_alive          BOOLEAN DEFAULT true,
      colostrum_given     BOOLEAN DEFAULT true,
      complications       TEXT,
      notes               TEXT,
      created_at          TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('bcs_records table', `
    CREATE TABLE IF NOT EXISTS bcs_records (
      id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id        UUID NOT NULL,
      cow_tag         VARCHAR(50) NOT NULL,
      assessment_date DATE NOT NULL DEFAULT CURRENT_DATE,
      bcs_score       NUMERIC(3,2) NOT NULL,
      assessed_by     VARCHAR(100),
      stage           VARCHAR(50) DEFAULT 'general',
      notes           TEXT,
      created_at      TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('mastitis_records table', `
    CREATE TABLE IF NOT EXISTS mastitis_records (
      id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id            UUID NOT NULL,
      cow_tag             VARCHAR(50) NOT NULL,
      detection_date      DATE NOT NULL DEFAULT CURRENT_DATE,
      quarters_affected   TEXT DEFAULT '',
      severity            VARCHAR(20) DEFAULT 'mild',
      detection_method    VARCHAR(50) DEFAULT 'visual',
      treatment_started   BOOLEAN DEFAULT false,
      resolved_date       DATE,
      notes               TEXT,
      created_at          TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('pregnancy_scans table', `
    CREATE TABLE IF NOT EXISTS pregnancy_scans (
      id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id        UUID NOT NULL,
      cow_tag         VARCHAR(50) NOT NULL,
      scan_date       DATE NOT NULL DEFAULT CURRENT_DATE,
      scan_method     VARCHAR(30) DEFAULT 'ultrasound',
      result          VARCHAR(30) DEFAULT 'pending',
      gestation_weeks INTEGER,
      scanned_by      VARCHAR(100),
      notes           TEXT,
      created_at      TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('cow_scc_records table', `
    CREATE TABLE IF NOT EXISTS cow_scc_records (
      id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id    UUID NOT NULL,
      cow_tag     VARCHAR(50) NOT NULL,
      test_date   DATE NOT NULL DEFAULT CURRENT_DATE,
      scc_value   INTEGER NOT NULL,
      notes       TEXT,
      created_at  TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('equipment_items table', `
    CREATE TABLE IF NOT EXISTS equipment_items (
      id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id          UUID NOT NULL,
      name              VARCHAR(200) NOT NULL,
      type              VARCHAR(50) DEFAULT 'other',
      status            VARCHAR(30) DEFAULT 'operational',
      purchase_date     DATE,
      last_service_date DATE,
      next_service_date DATE,
      notes             TEXT,
      created_at        TIMESTAMPTZ DEFAULT NOW(),
      updated_at        TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('maintenance_log table', `
    CREATE TABLE IF NOT EXISTS maintenance_log (
      id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id         UUID NOT NULL,
      equipment_id     UUID REFERENCES equipment_items(id) ON DELETE CASCADE,
      maintenance_type VARCHAR(30) DEFAULT 'routine',
      maintenance_date DATE NOT NULL DEFAULT CURRENT_DATE,
      cost             NUMERIC(10,2),
      technician       VARCHAR(100),
      description      TEXT,
      parts_replaced   TEXT,
      created_at       TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('water_readings table', `
    CREATE TABLE IF NOT EXISTS water_readings (
      id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id     UUID NOT NULL,
      source       VARCHAR(50) NOT NULL DEFAULT 'borehole',
      reading_date DATE NOT NULL DEFAULT CURRENT_DATE,
      usage_liters INTEGER,
      quality      VARCHAR(20) DEFAULT 'untested',
      ph_value     NUMERIC(4,2),
      notes        TEXT,
      created_at   TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('payroll_records table', `
    CREATE TABLE IF NOT EXISTS payroll_records (
      id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id        UUID NOT NULL,
      staff_id        UUID NOT NULL,
      staff_name      VARCHAR(200) NOT NULL,
      pay_month       VARCHAR(7) NOT NULL,
      base_salary     NUMERIC(10,2) DEFAULT 0,
      days_worked     INTEGER DEFAULT 0,
      days_absent     INTEGER DEFAULT 0,
      overtime_hours  NUMERIC(5,2) DEFAULT 0,
      overtime_pay    NUMERIC(10,2) DEFAULT 0,
      deductions      NUMERIC(10,2) DEFAULT 0,
      net_pay         NUMERIC(10,2) DEFAULT 0,
      status          VARCHAR(20) DEFAULT 'pending',
      notes           TEXT,
      created_at      TIMESTAMPTZ DEFAULT NOW(),
      updated_at      TIMESTAMPTZ DEFAULT NOW(),
      UNIQUE(admin_id, staff_id, pay_month)
    )
  `);

  await step('notification_history table', `
    CREATE TABLE IF NOT EXISTS notification_history (
      id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      user_id           UUID NOT NULL,
      title             VARCHAR(255) NOT NULL,
      body              TEXT,
      notification_type VARCHAR(50) DEFAULT 'general',
      data              JSONB DEFAULT '{}',
      status            VARCHAR(20) DEFAULT 'sent',
      is_read           BOOLEAN DEFAULT FALSE,
      sent_at           TIMESTAMPTZ DEFAULT NOW()
    )
  `);

  await step('insemination_log bull_ref column', `
    ALTER TABLE insemination_log ADD COLUMN IF NOT EXISTS bull_ref TEXT
  `);

  console.log('✅ All migrations completed including heat detection, calving, BCS, mastitis, SCC, equipment, water, payroll, notifications');
}

// ── Ensure all extra tables also exist in every farm schema ───────────────────
async function ensureTablesInAllFarmSchemas() {
  try {
    const { rows: admins } = await pool.query(
      `SELECT schema_name FROM public.admins WHERE schema_name IS NOT NULL`
    );
    if (!admins.length) return;


    // Provision each schema
    await Promise.all(admins.map(a => provisionSchemaExtras(a.schema_name)));
  } catch (e) {
    console.error('❌ ensureTablesInAllFarmSchemas:', e.message);
  }
}

// ── Per-schema provisioning: creates all extra tables in ONE schema ────────────
// Safe to call repeatedly — all statements use CREATE TABLE IF NOT EXISTS.
// Called at startup (for all schemas) AND on every admin login (catches new farms).
async function provisionSchemaExtras(schemaName) {
  if (!schemaName) return;
  const client = await pool.connect();
  try {
    await client.query(`SET search_path TO "${schemaName}", public`);
    const tables = [
      `CREATE TABLE IF NOT EXISTS bulk_tank_entries (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        entry_date DATE NOT NULL DEFAULT CURRENT_DATE, volume_liters NUMERIC(10,2) DEFAULT 0,
        fat_pct NUMERIC(5,2), protein_pct NUMERIC(5,2), scc INTEGER, temperature_c NUMERIC(5,2),
        notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE(admin_id, entry_date)
      )`,
      `CREATE TABLE IF NOT EXISTS ration_recipes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        name VARCHAR(200) NOT NULL, target_group VARCHAR(100) DEFAULT 'All',
        total_dm_pct NUMERIC(5,2) DEFAULT 0, total_energy_mjme NUMERIC(8,3) DEFAULT 0,
        total_protein_pct NUMERIC(5,2) DEFAULT 0, total_ndf_pct NUMERIC(5,2) DEFAULT 0,
        total_cost_per_cow NUMERIC(10,2) DEFAULT 0,
        notes TEXT, is_active BOOLEAN DEFAULT TRUE,
        created_at TIMESTAMPTZ DEFAULT NOW(), updated_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS ration_ingredients (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        recipe_id UUID, admin_id UUID, ingredient_name VARCHAR(150) NOT NULL,
        quantity_kg NUMERIC(10,3) DEFAULT 0, dm_pct NUMERIC(5,2) DEFAULT 0,
        energy_mjme NUMERIC(8,3) DEFAULT 0, protein_pct NUMERIC(5,2) DEFAULT 0,
        ndf_pct NUMERIC(5,2) DEFAULT 0, cost_per_kg NUMERIC(8,2) DEFAULT 0,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS pasture_covers (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        paddock_name VARCHAR(200) NOT NULL, cover_date DATE NOT NULL DEFAULT CURRENT_DATE,
        pre_grazing_kg_dm NUMERIC(10,2), post_grazing_kg_dm NUMERIC(10,2),
        growth_rate_kg_dm_day NUMERIC(8,2), area_ha NUMERIC(8,2),
        allocated_group VARCHAR(100), notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS supplement_logs (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        block_name VARCHAR(200), log_date DATE NOT NULL DEFAULT CURRENT_DATE,
        supplement_type VARCHAR(50) DEFAULT 'supplement', supplement_name VARCHAR(200),
        quantity NUMERIC(10,3) DEFAULT 0, unit VARCHAR(50) DEFAULT 'kg',
        notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS finance_transactions (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        transaction_date DATE NOT NULL DEFAULT CURRENT_DATE,
        type VARCHAR(10) NOT NULL DEFAULT 'expense', category VARCHAR(50) NOT NULL,
        amount NUMERIC(12,2) NOT NULL DEFAULT 0, quantity NUMERIC(10,3),
        unit VARCHAR(20), description TEXT, reference_id UUID,
        source_type VARCHAR(30), source_id UUID, is_auto BOOLEAN DEFAULT false,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS milk_income_records (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        record_date DATE NOT NULL DEFAULT CURRENT_DATE,
        litres NUMERIC(10,2) DEFAULT 0,
        base_price_per_litre NUMERIC(8,3) DEFAULT 0,
        quality_bonus NUMERIC(8,3) DEFAULT 0,
        levies NUMERIC(8,3) DEFAULT 0,
        net_price_per_litre NUMERIC(8,3) DEFAULT 0,
        total_amount NUMERIC(12,2) DEFAULT 0,
        fat_pct NUMERIC(5,2), protein_pct NUMERIC(5,2),
        notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS farm_tasks (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        title VARCHAR(200) NOT NULL, description TEXT, due_date DATE, due_time TIME,
        priority VARCHAR(20) DEFAULT 'medium', status VARCHAR(20) DEFAULT 'pending',
        assigned_to_name VARCHAR(100), category VARCHAR(50) DEFAULT 'general',
        notes TEXT, is_recurring BOOLEAN DEFAULT false, recurrence_type VARCHAR(20),
        completed_at TIMESTAMPTZ, completed_by_name VARCHAR(100),
        created_at TIMESTAMPTZ DEFAULT NOW(), updated_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS movement_register (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        movement_date DATE NOT NULL DEFAULT CURRENT_DATE, animal_tag VARCHAR(50) NOT NULL,
        animal_type VARCHAR(20) DEFAULT 'cow', movement_type VARCHAR(30) NOT NULL DEFAULT 'transfer',
        from_location VARCHAR(200), to_location VARCHAR(200),
        reference_number VARCHAR(100), counterparty_name VARCHAR(200),
        transport_details TEXT, notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS bulls (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        tag_number VARCHAR(50) NOT NULL, name VARCHAR(100), breed VARCHAR(100),
        birth_date DATE, purchase_date DATE, is_active BOOLEAN DEFAULT true,
        notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS semen_inventory (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        bull_id UUID, bull_name VARCHAR(100) NOT NULL, breed VARCHAR(100),
        straw_count INTEGER DEFAULT 0, supplier VARCHAR(100), batch_number VARCHAR(100),
        purchase_date DATE, cost_per_straw NUMERIC(8,2) DEFAULT 0,
        notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS insemination_log (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        cow_tag VARCHAR(50) NOT NULL, bull_id UUID, semen_batch_id UUID,
        insemination_date DATE NOT NULL DEFAULT CURRENT_DATE,
        method VARCHAR(20) DEFAULT 'ai', technician_name VARCHAR(100),
        outcome VARCHAR(30) DEFAULT 'pending', pregnancy_check_date DATE,
        notes TEXT, bull_ref TEXT, created_at TIMESTAMPTZ DEFAULT NOW(), updated_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS dry_cow_log (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        cow_tag VARCHAR(50) NOT NULL, dry_off_date DATE NOT NULL,
        expected_calving_date DATE NOT NULL, actual_calving_date DATE,
        recorded_by VARCHAR(100), notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS staff_attendance (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        staff_id UUID NOT NULL, staff_name VARCHAR(200) NOT NULL,
        attendance_date DATE NOT NULL DEFAULT CURRENT_DATE,
        status VARCHAR(20) NOT NULL DEFAULT 'present',
        check_in TIME, check_out TIME, notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(), updated_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE(admin_id, staff_id, attendance_date)
      )`,
      `CREATE TABLE IF NOT EXISTS heat_detection_log (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        cow_tag VARCHAR(50) NOT NULL, observation_date DATE NOT NULL DEFAULT CURRENT_DATE,
        observation_time TIME, heat_signs TEXT DEFAULT '', intensity VARCHAR(20) DEFAULT 'moderate',
        observed_by VARCHAR(100), action_taken VARCHAR(30) DEFAULT 'none',
        insemination_id UUID, notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS calving_records (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        cow_tag VARCHAR(50) NOT NULL, calving_date DATE NOT NULL DEFAULT CURRENT_DATE,
        calf_tag VARCHAR(50), calf_sex VARCHAR(10) DEFAULT 'unknown',
        birth_weight_kg NUMERIC(6,2), calving_ease VARCHAR(20) DEFAULT 'normal',
        calf_alive BOOLEAN DEFAULT true, colostrum_given BOOLEAN DEFAULT true,
        complications TEXT, recorded_by VARCHAR(100), notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      // Same layout as provision_admin_schema() creates (cow_id / score_date / scorer_name)
      `CREATE TABLE IF NOT EXISTS bcs_records (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        cow_id UUID NOT NULL REFERENCES cows(id) ON DELETE CASCADE,
        score_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        bcs_score NUMERIC(2,1) NOT NULL CHECK (bcs_score >= 1.0 AND bcs_score <= 5.0),
        lameness_score SMALLINT CHECK (lameness_score IS NULL OR lameness_score BETWEEN 1 AND 5),
        hygiene_score SMALLINT CHECK (hygiene_score IS NULL OR hygiene_score BETWEEN 1 AND 4),
        scorer_id UUID, scorer_name VARCHAR(150), notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        assign_to VARCHAR(100), stage VARCHAR(50) DEFAULT 'general'
      )`,
      `CREATE TABLE IF NOT EXISTS mastitis_records (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        cow_tag VARCHAR(50) NOT NULL, detection_date DATE NOT NULL DEFAULT CURRENT_DATE,
        quarters_affected TEXT DEFAULT '', detection_method VARCHAR(50) DEFAULT 'visual',
        severity VARCHAR(20) DEFAULT 'mild', treatment_started BOOLEAN DEFAULT false,
        resolved_date DATE, status VARCHAR(20) DEFAULT 'active',
        notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS pregnancy_scans (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        cow_tag VARCHAR(50) NOT NULL, scan_date DATE NOT NULL DEFAULT CURRENT_DATE,
        scan_method VARCHAR(30) DEFAULT 'ultrasound', result VARCHAR(20) DEFAULT 'pending',
        gestation_weeks INTEGER, scanned_by VARCHAR(100), notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS cow_scc_records (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        cow_tag VARCHAR(50) NOT NULL, test_date DATE NOT NULL DEFAULT CURRENT_DATE,
        scc_value INTEGER NOT NULL, recorded_by VARCHAR(100), quarter VARCHAR(20),
        test_method VARCHAR(30) DEFAULT 'lab', notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS equipment_items (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        name VARCHAR(150) NOT NULL, type VARCHAR(50) DEFAULT 'other',
        status VARCHAR(30) DEFAULT 'operational', purchase_date DATE,
        last_service_date DATE, next_service_date DATE,
        notes TEXT, created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS maintenance_log (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        equipment_id UUID REFERENCES equipment_items(id) ON DELETE CASCADE,
        maintenance_type VARCHAR(30) DEFAULT 'routine',
        maintenance_date DATE NOT NULL DEFAULT CURRENT_DATE,
        cost NUMERIC(10,2), technician VARCHAR(100),
        description TEXT, parts_replaced TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS water_readings (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        source VARCHAR(50) NOT NULL DEFAULT 'borehole',
        reading_date DATE NOT NULL DEFAULT CURRENT_DATE,
        usage_liters INTEGER, quality VARCHAR(20) DEFAULT 'untested',
        ph_value NUMERIC(4,2), notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )`,
      `CREATE TABLE IF NOT EXISTS payroll_records (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), admin_id UUID NOT NULL,
        staff_id UUID NOT NULL, staff_name VARCHAR(200) NOT NULL,
        pay_month VARCHAR(7) NOT NULL, base_salary NUMERIC(10,2) DEFAULT 0,
        days_worked INTEGER DEFAULT 0, days_absent INTEGER DEFAULT 0,
        overtime_hours NUMERIC(5,2) DEFAULT 0, overtime_pay NUMERIC(10,2) DEFAULT 0,
        deductions NUMERIC(10,2) DEFAULT 0, net_pay NUMERIC(10,2) DEFAULT 0,
        paid_date DATE, notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(), updated_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE(admin_id, staff_id, pay_month)
      )`,
      `CREATE TABLE IF NOT EXISTS notification_history (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(), user_id UUID NOT NULL,
        title VARCHAR(255) NOT NULL, body TEXT,
        notification_type VARCHAR(50) DEFAULT 'general', data JSONB DEFAULT '{}',
        status VARCHAR(20) DEFAULT 'sent', is_read BOOLEAN DEFAULT FALSE,
        sent_at TIMESTAMPTZ DEFAULT NOW()
      )`,
    ];

    for (const sql of tables) {
      try { await client.query(sql); }
      catch (e) { console.error(`⚠️  [${schemaName}] ${e.message.substring(0,80)}`); }
    }
    // Pagination indexes (PAGINATION_AUDIT.md §8): each list endpoint filters
    // by tenant/parent and orders by a date, so (filter, date DESC) lets
    // Postgres read just one page instead of scanning + sorting the table.
    // IF NOT EXISTS → safe to run on every start/login; additive only.
    // Keyset (cursor) indexes: (tenant/parent filter, sort column DESC, id DESC)
    // match the cursor ORDER BY exactly, so a page — first or 100,000 rows deep —
    // is read straight from the index (seek + LIMIT, no sort step).
    // Each replaces the earlier idx_pg_* (no id) version, dropped only after
    // the new index exists. All statements are idempotent.
    const keysetIndexes = [
      [`idx_ks_milk_admin_date ON milk_production_entries (admin_id, entry_date DESC, id DESC)`, 'idx_pg_milk_admin_date'],
      [`idx_ks_milk_cow_date ON milk_production_entries (cow_id, entry_date DESC, id DESC)`, 'idx_pg_milk_cow_date'],
      [`idx_ks_treatments_admin_date ON treatments (admin_id, treatment_date DESC, id DESC)`, 'idx_pg_treatments_admin_date'],
      [`idx_ks_vaccinations_admin_date ON vaccinations (admin_id, scheduled_date DESC, id DESC)`, 'idx_pg_vaccinations_admin_date'],
      [`idx_ks_herd_events_cow_date ON herd_events (cow_id, event_date DESC, id DESC)`, 'idx_pg_herd_events_cow_date'],
      [`idx_ks_herd_events_calf_date ON herd_events (calf_id, event_date DESC, id DESC)`, 'idx_pg_herd_events_calf_date'],
      [`idx_ks_feed_admin_date ON feed_consumption_entries (admin_id, entry_date DESC, id DESC)`, 'idx_pg_feed_admin_date'],
      [`idx_ks_issues_admin_created ON issues_reports (admin_id, created_at DESC, id DESC)`, 'idx_pg_issues_admin_created'],
      [`idx_ks_inv_tx_item_date ON inventory_transactions (inventory_item_id, transaction_date DESC, id DESC)`, 'idx_pg_inv_tx_item_date'],
      [`idx_ks_cows_admin_active_created ON cows (admin_id, is_active, created_at DESC, id DESC)`, 'idx_pg_cows_admin_active_created'],
      [`idx_ks_calves_admin_active_created ON calves (admin_id, is_active, created_at DESC, id DESC)`, 'idx_pg_calves_admin_active_created'],
      [`idx_ks_vet_visits_admin_date ON vet_visits (admin_id, visit_date DESC, id DESC)`, 'idx_pg_vet_visits_admin_date'],
      // largest remaining per-animal histories (spec priority: reproduction, animal history)
      [`idx_ks_reproduction_cow_date ON reproduction_records (cow_id, event_date DESC, id DESC)`, null],
      [`idx_ks_weight_cow_date ON weight_records (cow_id, weigh_date DESC, id DESC)`, null],
      [`idx_ks_bcs_admin_date ON bcs_records (admin_id, score_date DESC, id DESC)`, null],
    ];
    for (const [def, oldName] of keysetIndexes) {
      try {
        await client.query(`CREATE INDEX IF NOT EXISTS ${def}`);
        if (oldName) await client.query(`DROP INDEX IF EXISTS "${schemaName}".${oldName}`);
      } catch (e) { console.error(`⚠️  [${schemaName}] index: ${e.message.substring(0,80)}`); }
    }
    // Query & foreign-key indexes (DATABASE_INDEX_AUDIT.md §12, approved Tier 1 + Tier 2).
    // Each matches a real query in this file (filter → then its sort) or an
    // unindexed foreign key on a growing table. Partial (… IS NOT NULL) where the
    // link is optional keeps them small. Additive and idempotent; nothing dropped.
    const queryIndexes = [
      // Tier 1 — finance (22 queries filter admin_id + transaction_date) and auto-entry deletes
      `idx_q_finance_admin_date ON finance_transactions (admin_id, transaction_date DESC, id DESC)`,
      `idx_q_finance_source ON finance_transactions (source_type, source_id) WHERE source_id IS NOT NULL`,
      // feed items: joined from every feed listing; FK cascades on feed-entry delete
      `idx_fk_feed_items_entry ON feed_item_entries (feed_entry_id)`,
      `idx_fk_feed_items_item ON feed_item_entries (inventory_item_id)`,
      // herd reproduction KPIs: admin_id + record_type IN (…)
      `idx_q_repro_admin_type_date ON reproduction_records (admin_id, record_type, event_date DESC)`,
      // tag → animal lookups
      `idx_q_cows_admin_tag ON cows (admin_id, tag_number)`,
      `idx_q_calves_admin_tag ON calves (admin_id, tag_number)`,
      // per-animal histories (cursor lists + foreign keys)
      `idx_ks_movements_cow_date ON animal_movements (cow_id, movement_date DESC, id DESC)`,
      `idx_fk_treatments_cow_date ON treatments (cow_id, treatment_date DESC)`,
      `idx_fk_treatments_calf_date ON treatments (calf_id, treatment_date DESC) WHERE calf_id IS NOT NULL`,
      `idx_fk_vaccinations_cow ON vaccinations (cow_id)`,
      `idx_fk_vaccinations_calf_date ON vaccinations (calf_id, scheduled_date DESC) WHERE calf_id IS NOT NULL`,
      `idx_ks_weight_calf_date ON weight_records (calf_id, weigh_date DESC, id DESC) WHERE calf_id IS NOT NULL`,
      `idx_fk_calves_parent ON calves (parent_cow_id) WHERE parent_cow_id IS NOT NULL`,
      `idx_fk_issues_calf_date ON issues_reports (calf_id, created_at DESC) WHERE calf_id IS NOT NULL`,
      `idx_fk_issues_cow ON issues_reports (cow_id) WHERE cow_id IS NOT NULL`,
      `idx_fk_inv_tx_calf_date ON inventory_transactions (calf_id, transaction_date DESC) WHERE calf_id IS NOT NULL`,
      `idx_fk_inv_tx_cow ON inventory_transactions (cow_id) WHERE cow_id IS NOT NULL`,
      `idx_fk_feed_cow_date ON feed_consumption_entries (cow_id, entry_date DESC) WHERE cow_id IS NOT NULL`,
      // child rows removed by ON DELETE CASCADE
      `idx_fk_treatment_admin_details ON treatment_administration_details (treatment_id)`,
      `idx_fk_vaccination_admin_details ON vaccination_administration_details (vaccination_id)`,
      `idx_fk_ration_ingredients_recipe ON ration_ingredients (recipe_id)`,
      // Tier 2 — cursor lists of reproduction / health logs and tasks
      `idx_ks_calving_admin_date ON calving_records (admin_id, calving_date DESC, id DESC)`,
      `idx_ks_insemination_admin_date ON insemination_log (admin_id, insemination_date DESC, id DESC)`,
      `idx_ks_heat_admin_date ON heat_detection_log (admin_id, observation_date DESC, id DESC)`,
      `idx_ks_pregnancy_admin_date ON pregnancy_scans (admin_id, scan_date DESC, id DESC)`,
      `idx_ks_scc_admin_date ON cow_scc_records (admin_id, test_date DESC, id DESC)`,
      `idx_ks_mastitis_admin_date ON mastitis_records (admin_id, detection_date DESC, id DESC)`,
      `idx_q_tasks_admin_due ON farm_tasks (admin_id, due_date)`,
      // Report counts read index-only (docs/REPORT_QUERY_OPTIMIZATION.md). Partial on
      // active cows, so they stay small: 100k cows ≈ 0.1–0.7 MB each.
      `idx_q_cows_block_status_active ON cows (block_id, status) WHERE is_active`,              // /blocks/stats, animals report blocks
      `idx_q_cows_admin_status_active ON cows (admin_id, status, has_calf) WHERE is_active`,    // animals report summary
      `idx_q_cows_admin_insurance ON cows (admin_id, insurance_expiry_date) WHERE is_active AND insurance_expiry_date IS NOT NULL`, // insurance expiring
    ];
    for (const def of queryIndexes) {
      try { await client.query(`CREATE INDEX IF NOT EXISTS ${def}`); }
      catch (e) { console.error(`⚠️  [${schemaName}] index: ${e.message.substring(0,80)}`); }
    }
    // Column migrations for existing tables
    try { await client.query(`ALTER TABLE insemination_log ADD COLUMN IF NOT EXISTS bull_ref TEXT`); } catch (_) {}
    // Fix payroll_records column names if created with old schema
    try { await client.query(`ALTER TABLE payroll_records RENAME COLUMN monthly_salary TO base_salary`); } catch (_) {}
    try { await client.query(`ALTER TABLE payroll_records RENAME COLUMN days_present TO days_worked`); } catch (_) {}
    try { await client.query(`ALTER TABLE payroll_records RENAME COLUMN overtime_rate TO overtime_pay`); } catch (_) {}
    // Fix pregnancy_scans column names for existing schemas
    try { await client.query(`ALTER TABLE pregnancy_scans RENAME COLUMN method TO scan_method`); } catch (_) {}
    try { await client.query(`ALTER TABLE pregnancy_scans RENAME COLUMN days_pregnant TO gestation_weeks`); } catch (_) {}
    try { await client.query(`ALTER TABLE pregnancy_scans DROP COLUMN IF EXISTS expected_calving`); } catch (_) {}
    // Add new staff tracking columns
    try { await client.query(`ALTER TABLE calving_records ADD COLUMN IF NOT EXISTS recorded_by VARCHAR(100)`); } catch (_) {}
    try { await client.query(`ALTER TABLE dry_cow_log ADD COLUMN IF NOT EXISTS recorded_by VARCHAR(100)`); } catch (_) {}
    try { await client.query(`ALTER TABLE bcs_records ADD COLUMN IF NOT EXISTS assign_to VARCHAR(100)`); } catch (_) {}
    // The app sends a BCS "stage" (e.g. dry-off, calving); the farm table had no column for it
    try { await client.query(`ALTER TABLE bcs_records ADD COLUMN IF NOT EXISTS stage VARCHAR(50) DEFAULT 'general'`); } catch (_) {}
    try { await client.query(`ALTER TABLE cow_scc_records ADD COLUMN IF NOT EXISTS recorded_by VARCHAR(100)`); } catch (_) {}
    // Fix mastitis column name (affected_quarters → quarters_affected)
    try { await client.query(`ALTER TABLE mastitis_records RENAME COLUMN affected_quarters TO quarters_affected`); } catch (_) {}
    // Fix equipment_items column name (category → type) and add missing columns
    try { await client.query(`ALTER TABLE equipment_items RENAME COLUMN category TO type`); } catch (_) {}
    try { await client.query(`ALTER TABLE equipment_items ADD COLUMN IF NOT EXISTS type VARCHAR(50) DEFAULT 'other'`); } catch (_) {}
    try { await client.query(`ALTER TABLE equipment_items ADD COLUMN IF NOT EXISTS status VARCHAR(30) DEFAULT 'operational'`); } catch (_) {}
    try { await client.query(`ALTER TABLE equipment_items ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW()`); } catch (_) {}
    // Fix maintenance_log column names (type → maintenance_type, performed_by → technician)
    try { await client.query(`ALTER TABLE maintenance_log RENAME COLUMN type TO maintenance_type`); } catch (_) {}
    try { await client.query(`ALTER TABLE maintenance_log RENAME COLUMN performed_by TO technician`); } catch (_) {}
    try { await client.query(`ALTER TABLE maintenance_log ADD COLUMN IF NOT EXISTS parts_replaced TEXT`); } catch (_) {}
    // Fix water_readings column names (source_name → source, volume_liters → usage_liters, ph_level → ph_value, quality_status → quality)
    try { await client.query(`ALTER TABLE water_readings RENAME COLUMN source_name TO source`); } catch (_) {}
    try { await client.query(`ALTER TABLE water_readings RENAME COLUMN volume_liters TO usage_liters`); } catch (_) {}
    try { await client.query(`ALTER TABLE water_readings RENAME COLUMN ph_level TO ph_value`); } catch (_) {}
    try { await client.query(`ALTER TABLE water_readings RENAME COLUMN quality_status TO quality`); } catch (_) {}
    try { await client.query(`ALTER TABLE water_readings ADD COLUMN IF NOT EXISTS source VARCHAR(50) NOT NULL DEFAULT 'borehole'`); } catch (_) {}
    // Fix milk_income_records column names (income_date → record_date, volume_liters → litres)
    try { await client.query(`ALTER TABLE milk_income_records RENAME COLUMN income_date TO record_date`); } catch (_) {}
    try { await client.query(`ALTER TABLE milk_income_records RENAME COLUMN volume_liters TO litres`); } catch (_) {}
    try { await client.query(`ALTER TABLE milk_income_records RENAME COLUMN price_per_liter TO base_price_per_litre`); } catch (_) {}
    try { await client.query(`ALTER TABLE milk_income_records ADD COLUMN IF NOT EXISTS quality_bonus NUMERIC(8,3) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE milk_income_records ADD COLUMN IF NOT EXISTS levies NUMERIC(8,3) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE milk_income_records ADD COLUMN IF NOT EXISTS net_price_per_litre NUMERIC(8,3) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE milk_income_records ADD COLUMN IF NOT EXISTS fat_pct NUMERIC(5,2)`); } catch (_) {}
    try { await client.query(`ALTER TABLE milk_income_records ADD COLUMN IF NOT EXISTS protein_pct NUMERIC(5,2)`); } catch (_) {}
    // Fix farm_tasks column name (assigned_to → assigned_to_name) and add missing columns
    try { await client.query(`ALTER TABLE farm_tasks RENAME COLUMN assigned_to TO assigned_to_name`); } catch (_) {}
    try { await client.query(`ALTER TABLE farm_tasks ADD COLUMN IF NOT EXISTS due_time TIME`); } catch (_) {}
    try { await client.query(`ALTER TABLE farm_tasks ADD COLUMN IF NOT EXISTS notes TEXT`); } catch (_) {}
    try { await client.query(`ALTER TABLE farm_tasks ADD COLUMN IF NOT EXISTS completed_at TIMESTAMPTZ`); } catch (_) {}
    try { await client.query(`ALTER TABLE farm_tasks ADD COLUMN IF NOT EXISTS completed_by_name VARCHAR(100)`); } catch (_) {}
    // Fix movement_register column names (reason → movement_type) and add missing columns
    try { await client.query(`ALTER TABLE movement_register RENAME COLUMN reason TO movement_type`); } catch (_) {}
    try { await client.query(`ALTER TABLE movement_register ADD COLUMN IF NOT EXISTS movement_type VARCHAR(30) NOT NULL DEFAULT 'transfer'`); } catch (_) {}
    try { await client.query(`ALTER TABLE movement_register ADD COLUMN IF NOT EXISTS reference_number VARCHAR(100)`); } catch (_) {}
    try { await client.query(`ALTER TABLE movement_register ADD COLUMN IF NOT EXISTS counterparty_name VARCHAR(200)`); } catch (_) {}
    try { await client.query(`ALTER TABLE movement_register ALTER COLUMN from_location TYPE VARCHAR(200)`); } catch (_) {}
    try { await client.query(`ALTER TABLE movement_register ALTER COLUMN to_location TYPE VARCHAR(200)`); } catch (_) {}
    // Fix ration_recipes — add missing columns for totals computation
    try { await client.query(`ALTER TABLE ration_recipes ADD COLUMN IF NOT EXISTS total_dm_pct NUMERIC(5,2) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_recipes ADD COLUMN IF NOT EXISTS total_energy_mjme NUMERIC(8,3) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_recipes ADD COLUMN IF NOT EXISTS total_protein_pct NUMERIC(5,2) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_recipes ADD COLUMN IF NOT EXISTS total_ndf_pct NUMERIC(5,2) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_recipes ADD COLUMN IF NOT EXISTS total_cost_per_cow NUMERIC(10,2) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_recipes ADD COLUMN IF NOT EXISTS is_active BOOLEAN DEFAULT TRUE`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_recipes ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW()`); } catch (_) {}
    // Fix ration_ingredients — add missing columns
    try { await client.query(`ALTER TABLE ration_ingredients ADD COLUMN IF NOT EXISTS admin_id UUID`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_ingredients ADD COLUMN IF NOT EXISTS energy_mjme NUMERIC(8,3) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_ingredients ADD COLUMN IF NOT EXISTS protein_pct NUMERIC(5,2) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE ration_ingredients ADD COLUMN IF NOT EXISTS ndf_pct NUMERIC(5,2) DEFAULT 0`); } catch (_) {}
    // Fix pasture_covers — add missing columns (old kg_dm_ha kept for backwards compat)
    try { await client.query(`ALTER TABLE pasture_covers ADD COLUMN IF NOT EXISTS pre_grazing_kg_dm NUMERIC(10,2)`); } catch (_) {}
    try { await client.query(`ALTER TABLE pasture_covers ADD COLUMN IF NOT EXISTS post_grazing_kg_dm NUMERIC(10,2)`); } catch (_) {}
    try { await client.query(`ALTER TABLE pasture_covers ADD COLUMN IF NOT EXISTS growth_rate_kg_dm_day NUMERIC(8,2)`); } catch (_) {}
    try { await client.query(`ALTER TABLE pasture_covers ADD COLUMN IF NOT EXISTS allocated_group VARCHAR(100)`); } catch (_) {}
    // Fix supplement_logs — rename quantity_kg → quantity, add missing columns
    try { await client.query(`ALTER TABLE supplement_logs RENAME COLUMN quantity_kg TO quantity`); } catch (_) {}
    try { await client.query(`ALTER TABLE supplement_logs ADD COLUMN IF NOT EXISTS block_name VARCHAR(200)`); } catch (_) {}
    try { await client.query(`ALTER TABLE supplement_logs ADD COLUMN IF NOT EXISTS supplement_name VARCHAR(200)`); } catch (_) {}
    try { await client.query(`ALTER TABLE supplement_logs ADD COLUMN IF NOT EXISTS quantity NUMERIC(10,3) DEFAULT 0`); } catch (_) {}
    try { await client.query(`ALTER TABLE supplement_logs ADD COLUMN IF NOT EXISTS unit VARCHAR(50) DEFAULT 'kg'`); } catch (_) {}
    // Fix finance_transactions — add missing columns
    try { await client.query(`ALTER TABLE finance_transactions ADD COLUMN IF NOT EXISTS quantity NUMERIC(10,3)`); } catch (_) {}
    try { await client.query(`ALTER TABLE finance_transactions ADD COLUMN IF NOT EXISTS unit VARCHAR(20)`); } catch (_) {}
    try { await client.query(`ALTER TABLE finance_transactions ADD COLUMN IF NOT EXISTS reference_id UUID`); } catch (_) {}
    // Fix mastitis_records — rename treatment to treatment_started (bool) if needed
    try { await client.query(`ALTER TABLE mastitis_records RENAME COLUMN treatment TO treatment_started`); } catch (_) {}
    try { await client.query(`ALTER TABLE mastitis_records ADD COLUMN IF NOT EXISTS treatment_started BOOLEAN DEFAULT false`); } catch (_) {}
    // Fix bulk_tank_entries — add unique constraint for ON CONFLICT
    try { await client.query(`ALTER TABLE bulk_tank_entries ADD CONSTRAINT bulk_tank_unique_date UNIQUE (admin_id, entry_date)`); } catch (_) {}
    // Columns several request handlers used to add with ALTER TABLE on every call
    // (each took an exclusive table lock for the whole request). PERFORMANCE_AUDIT.md.
    try { await client.query(`ALTER TABLE treatments ADD COLUMN IF NOT EXISTS withdrawal_days INTEGER DEFAULT 0, ADD COLUMN IF NOT EXISTS withdrawal_ends_at DATE`); } catch (_) {}
    try { await client.query(`ALTER TABLE farm_settings ADD COLUMN IF NOT EXISTS milking_sessions JSONB DEFAULT '["morning","evening"]', ADD COLUMN IF NOT EXISTS milking_frequency SMALLINT DEFAULT 2`); } catch (_) {}
    // Milk partitioning (PARTITIONING_REPORT.md). OFF unless MILK_PARTITIONING=on,
    // so deploying this code changes nothing until it is switched on. When on:
    // converts this farm's milk table once (own transaction, original kept as
    // *_unpartitioned_bak) and afterwards only keeps this + next year's partition.
    if (String(process.env.MILK_PARTITIONING || '').toLowerCase() === 'on') {
      try {
        const r = await milkPartitioning.convert(client, schemaName);
        if (r.action === 'converted' || r.partitionsCreated) console.log(`🗂️  [${schemaName}] milk partitioning: ${JSON.stringify(r)}`);
      } catch (e) { console.error(`⚠️  [${schemaName}] milk partitioning skipped: ${e.message}`); }
    }
    // Trigram search indexes (PERFORMANCE_AUDIT.md D2). OFF unless SEARCH_TRGM=on
    // and pg_trgm is installed; built CONCURRENTLY (this client is not in a transaction).
    if (searchIndexes.enabled()) {
      try {
        const r = await searchIndexes.ensure(client, schemaName);
        if (r.created) console.log(`🔎 [${schemaName}] search indexes created: ${r.created}`);
      } catch (e) { console.error(`⚠️  [${schemaName}] search indexes skipped: ${e.message}`); }
    }
    // Daily milk summary (PERFORMANCE_AUDIT.md D1). OFF unless MILK_SUMMARY=on.
    if (milkSummary.enabled()) {
      try {
        const r = await milkSummary.ensure(client, schemaName);
        if (r.action === 'built') console.log(`📊 [${schemaName}] milk daily summary built (${r.days} days)`);
      } catch (e) { console.error(`⚠️  [${schemaName}] milk daily summary skipped: ${e.message}`); }
    }
    console.log(`✅ Schema provisioned: ${schemaName}`);
  } catch (e) {
    console.error(`❌ provisionSchemaExtras [${schemaName}]:`, e.message);
  } finally {
    // CRITICAL: Reset search_path before returning connection to pool.
    // Without this, the next pooled query that reuses this connection resolves
    // unqualified table names against the tenant schema instead of public.
    try { await client.query('RESET search_path'); } catch (_) {}
    client.release();
  }
}

// ── Deleted-admin cache ──────────────────────────────────────────────────────
// IDs of admins currently in the Recycle Bin. verifyToken rejects any token
// (admin or staff) belonging to these farms, so a deletion takes effect
// immediately instead of when the 7-day JWT expires. Updated instantly on
// delete/restore and re-synced from the DB every 60 s (multi-instance safe).
let deletedAdminIds = new Set();
async function refreshDeletedAdminIds() {
  try {
    const { rows } = await pool.query(
      `SELECT id FROM public.admins WHERE deleted_at IS NOT NULL`);
    deletedAdminIds = new Set(rows.map(r => String(r.id)));
  } catch (e) {
    // Column may not exist yet on first boot — keep the previous set.
    console.error('refreshDeletedAdminIds:', e.message);
  }
}
setInterval(refreshDeletedAdminIds, 60 * 1000).unref();

async function ensurePublicAdminColumns() {
  const step = async (label, sql) => {
    try { await pool.query(sql); }
    catch (e) { console.error(`❌ ensurePublicAdminColumns [${label}]:`, e.message); }
  };
  await step('username column',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS username VARCHAR(100)`);
  await step('plan_type column',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS plan_type VARCHAR(50) DEFAULT 'trial'`);
  await step('trial_expiry column',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS trial_expiry TIMESTAMP`);
  await step('created_by column',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS created_by UUID`);
  await step('schema_name column',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS schema_name VARCHAR(100)`);
  await step('backfill plan_type',
    `UPDATE public.admins SET plan_type = 'trial' WHERE plan_type IS NULL`);
  await step('backfill trial_expiry',
    `UPDATE public.admins SET trial_expiry = created_at + INTERVAL '15 days'
     WHERE trial_expiry IS NULL`);
  await step('backfill username from email',
    `UPDATE public.admins SET username = LOWER(SPLIT_PART(email, '@', 1))
     WHERE username IS NULL OR username = ''`);
  await step('updated_at column on admins',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT NOW()`);
  // Soft delete (Recycle Bin): the row, farm schema and staff are kept intact;
  // deleted_at marks it deleted, was_active_before_delete lets Restore bring
  // back the exact previous active/blocked state.
  await step('deleted_at column on admins',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP NULL`);
  await step('deleted_by column on admins',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS deleted_by UUID NULL`);
  await step('was_active_before_delete column on admins',
    `ALTER TABLE public.admins ADD COLUMN IF NOT EXISTS was_active_before_delete BOOLEAN NULL`);
  await step('deleted_at index on admins',
    `CREATE INDEX IF NOT EXISTS idx_admins_deleted_at ON public.admins (deleted_at)`);
  // Super admin audit trail (read by the super admin app's Audit Log page)
  await step('super_admin_audit_logs table',
    `CREATE TABLE IF NOT EXISTS public.super_admin_audit_logs (
       id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
       created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
       actor_id        UUID NULL,
       actor_name      VARCHAR(150),
       action          VARCHAR(60) NOT NULL,
       target_admin_id UUID NULL,
       target_name     VARCHAR(200),
       target_org      VARCHAR(200),
       details         JSONB,
       ip_address      VARCHAR(64)
     )`);
  await step('super_admin_audit_logs created_at index',
    `CREATE INDEX IF NOT EXISTS idx_ks_super_admin_audit_logs_created ON public.super_admin_audit_logs (created_at DESC, id DESC)`);
  await step('drop old audit index', `DROP INDEX IF EXISTS public.idx_super_admin_audit_logs_created`);
  // One-time backfill from past super-admin notifications (only while the log is empty).
  // Both parts run in one statement so the emptiness check applies to both.
  await step('super_admin_audit_logs backfill', `
    WITH empty AS (SELECT NOT EXISTS (SELECT 1 FROM public.super_admin_audit_logs) AS yes),
    events AS (
      SELECT n.created_at,
             CASE WHEN n.title = 'New trial signup' THEN 'Self signup' ELSE 'Super admin' END AS actor_name,
             CASE n.title
               WHEN 'New admin registered' THEN 'admin_created'
               WHEN 'New trial signup'     THEN 'admin_signup'
               WHEN 'Trial extended'       THEN 'trial_extended'
               WHEN 'Plan changed'         THEN 'plan_changed'
               WHEN 'Admin blocked'        THEN 'admin_blocked'
               WHEN 'Admin unblocked'      THEN 'admin_unblocked'
               WHEN 'Admin deleted'        THEN 'admin_deleted'
               WHEN 'Admin restored'       THEN 'admin_restored' END AS action,
             n.admin_id,
             COALESCE(NULLIF(TRIM(CONCAT(a.first_name, ' ', a.last_name)), ''), a.email) AS target_name,
             a.organization_name AS target_org,
             CASE WHEN n.title = 'Trial extended'
                  THEN jsonb_build_object('days', (substring(n.body from 'extended by ([0-9]+) days'))::int)
                  ELSE jsonb_build_object('reason', n.body) END AS details
        FROM public.super_admin_notifications n
        LEFT JOIN public.admins a ON a.id = n.admin_id
       WHERE n.type <> 'broadcast'
         AND n.title IN ('New admin registered','New trial signup','Trial extended','Plan changed',
                         'Admin blocked','Admin unblocked','Admin deleted','Admin restored')
      UNION ALL
      -- a broadcast is stored once per recipient: collapse it to one audit entry
      SELECT MIN(n.created_at), 'Super admin', 'broadcast_sent', NULL::uuid, n.title, NULL,
             jsonb_build_object('reason', n.body, 'recipients', COUNT(*))
        FROM public.super_admin_notifications n
       WHERE n.type = 'broadcast'
       GROUP BY n.title, n.body, date_trunc('minute', n.created_at)
    )
    INSERT INTO public.super_admin_audit_logs (created_at, actor_name, action, target_admin_id, target_name, target_org, details)
    SELECT e.created_at, e.actor_name, e.action, e.admin_id, e.target_name, e.target_org, e.details
      FROM events e, empty WHERE empty.yes`);
  await step('pagination index on notification_history',
    `CREATE INDEX IF NOT EXISTS idx_ks_notification_history_user_sent ON public.notification_history (user_id, sent_at DESC, id DESC)`);
  await step('drop old notification index', `DROP INDEX IF EXISTS public.idx_pg_notification_history_user_sent`);
  // Login looks up admins / staff by LOWER(username) and LOWER(email); plain
  // email/username indexes cannot serve LOWER(...) (DATABASE_INDEX_AUDIT.md §12)
  await step('login index staff username', `CREATE INDEX IF NOT EXISTS idx_q_staff_lower_username ON public.staff_users (LOWER(username))`);
  await step('login index staff email',    `CREATE INDEX IF NOT EXISTS idx_q_staff_lower_email ON public.staff_users (LOWER(email))`);
  await step('login index admin username', `CREATE INDEX IF NOT EXISTS idx_q_admins_lower_username ON public.admins (LOWER(username))`);
  await step('login index admin email',    `CREATE INDEX IF NOT EXISTS idx_q_admins_lower_email ON public.admins (LOWER(email))`);
  await step('pagination index on super_admin_notifications',
    `CREATE INDEX IF NOT EXISTS idx_ks_super_admin_notifications_created ON public.super_admin_notifications (created_at DESC, id DESC)`);
  await step('drop old super admin notification index', `DROP INDEX IF EXISTS public.idx_pg_super_admin_notifications_created`);
  await refreshDeletedAdminIds();
  await step('super_admin_notifications table',
    `CREATE TABLE IF NOT EXISTS public.super_admin_notifications (
       id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
       type        VARCHAR(50)  NOT NULL DEFAULT 'info',
       title       TEXT         NOT NULL,
       body        TEXT         NOT NULL,
       is_read     BOOLEAN      NOT NULL DEFAULT FALSE,
       admin_id    UUID,
       created_at  TIMESTAMP    NOT NULL DEFAULT NOW()
     )`);
  console.log('✅ public.admins columns ensured');
}

runMilkMigrations();
ensureTablesInAllFarmSchemas();
ensurePublicAdminColumns();

// One-time repair: copy staff_users that landed in client schemas back to public.staff_users
async function repairMisplacedStaffUsers() {
  try {
    const admins = await pool.query(
      `SELECT id, schema_name FROM public.admins WHERE schema_name IS NOT NULL`
    );
    let moved = 0;
    for (const admin of admins.rows) {
      let farmClient;
      try {
        farmClient = await pool.connect();

        // Check if this schema has its own staff_users table
        const tableCheck = await farmClient.query(
          `SELECT 1 FROM information_schema.tables
           WHERE table_schema = $1 AND table_name = 'staff_users'`,
          [admin.schema_name]
        );
        if (tableCheck.rows.length === 0) { farmClient.release(); farmClient = null; continue; }

        // Copy any records that aren't already in public.staff_users
        // Uses explicit schema qualifiers — no SET search_path needed
        const result = await farmClient.query(`
          INSERT INTO public.staff_users
            (email, username, password_hash, role, admin_id, is_active, created_at)
          SELECT email, username, password_hash, role, admin_id, is_active, created_at
          FROM "${admin.schema_name}".staff_users
          ON CONFLICT (email, admin_id) DO NOTHING
        `);
        if (result.rowCount > 0) {
          console.log(`🔧 Migrated ${result.rowCount} staff user(s) from schema "${admin.schema_name}" to public`);
          moved += result.rowCount;
        }
      } catch (e) {
        console.error(`repairMisplacedStaffUsers: schema "${admin.schema_name}":`, e.message);
      } finally {
        if (farmClient) farmClient.release();
      }
    }
    if (moved > 0) console.log(`✅ Staff user repair complete — ${moved} user(s) moved to public.staff_users`);
  } catch (e) {
    console.error('repairMisplacedStaffUsers failed:', e.message);
  }
}
repairMisplacedStaffUsers();

// ===============================
// JWT CONFIGURATION - ADDED HERE
// ===============================
const JWT_SECRET = process.env.JWT_SECRET_KEY;
const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '7d';

console.log('🔐 JWT Configuration loaded');
console.log('📦 JWT Secret:', JWT_SECRET ? '✅ Present' : '❌ Missing');
console.log('⏰ JWT Expires:', JWT_EXPIRES_IN);
// ===============================

// ===============================
// JWT TOKEN VERIFICATION MIDDLEWARE (for admins & staff)
// ===============================
const verifyToken = (req, res, next) => {
  try {
    const authHeader = req.headers['authorization'];
    const token = authHeader && authHeader.split(' ')[1];
    if (!token) {
      return res.status(401).json({
        success: false,
        message: "No token provided. Please login first."
      });
    }
    jwt.verify(token, JWT_SECRET, (err, decoded) => {
      if (err) {
        console.error("❌ Token verification error:", err.message);
        if (err.name === 'TokenExpiredError') {
          return res.status(403).json({
            success: false,
            message: "Token expired. Please login again."
          });
        }
        return res.status(403).json({
          success: false,
          message: "Invalid token. Please login again."
        });
      }
      // Farm account is in the Recycle Bin → block admin and staff sessions.
      if (decoded.admin_id && deletedAdminIds.has(String(decoded.admin_id))) {
        return res.status(403).json({
          success: false,
          message: "This farm account has been deleted. Please contact support."
        });
      }
      // ✅ Existing fields (keep)
 req.userId      = decoded.userId;
req.userEmail   = decoded.email;
req.userRole    = decoded.role;
req.admin_id    = decoded.admin_id;
req.schema_name = decoded.schema_name;
req.user        = decoded;

      console.log(`✅ Token verified for user: ${decoded.userId} (${decoded.role})`);
      console.log("👉 ADMIN ID:", decoded.admin_id);

      next();
    });
  } catch (error) {
    console.error("❌ Middleware error:", error);
    return res.status(500).json({
      success: false,
      message: "Server error in authentication"
    });
  }
};

const verifySuperAdminToken = (req, res, next) => {
  const authHeader = req.headers['authorization'];
  const token = authHeader && authHeader.split(' ')[1];
  if (!token) {
    return res.status(401).json({
      success: false,
      message: "No token provided. Please login first."
    });
  }

  jwt.verify(token, JWT_SECRET, (err, decoded) => {
    if (err) {
      console.error("❌ Super admin token verification error:", err.message);
      if (err.name === 'TokenExpiredError') {
        return res.status(403).json({
          success: false,
          message: "Token expired. Please login again."
        });
      }
      return res.status(403).json({
        success: false,
        message: "Invalid token. Please login again."
      });
    }

    // Ensure the user has super_admin role
    if (decoded.role !== 'super_admin') {
      console.error(`❌ Access denied: user ${decoded.super_admin_id} (${decoded.role}) attempted super admin endpoint`);
      return res.status(403).json({
        success: false,
        message: "Access denied. Super admin privileges required."
      });
    }

    // Add super admin info to request
    req.superAdminId = decoded.super_admin_id;
    req.superAdminRole = decoded.role;

    console.log(`✅ Super admin token verified: ${req.superAdminId}`);
    next();
  });
};

// ── New tenant provisioning ──────────────────────────────────────────────────
// The DB trigger (provision_admin_schema) creates a new farm's base tables when
// the admin row is inserted, but not the server-managed extras (extra tables,
// columns such as bcs_records.stage, pagination indexes). Run them right after
// the farm is created instead of waiting for the first login / server restart.
// Started immediately but not awaited, so signup responses stay fast; errors
// are logged and never fail the signup (login/startup provisioning retries).
function provisionNewTenant(adminId) {
  const started = Date.now();
  pool.query(`SELECT schema_name FROM public.admins WHERE id = $1`, [adminId])
    .then(r => {
      const schema = r.rows[0]?.schema_name;
      if (!schema) return console.warn(`provisionNewTenant: admin ${adminId} has no schema_name`);
      return provisionSchemaExtras(schema).then(() =>
        console.log(`✅ New tenant provisioned: ${schema} (${Date.now() - started} ms)`));
    })
    .catch(e => console.error('provisionNewTenant:', e.message));
}

// ── Super admin audit trail ──────────────────────────────────────────────────
// Records one row in public.super_admin_audit_logs. Fire-and-forget: it never
// delays or fails the action being audited (errors are only logged).
//   action  : snake_case verb, e.g. 'admin_created', 'trial_extended'
//   adminId : the farm admin the action was about (name/org looked up)
//   details : small JSON object shown on the Audit Log page ({days}, {new_plan}…)
//   actor   : override actor (e.g. for login/self-signup); default = req.superAdminId
function auditLog(req, action, { adminId = null, details = null, actorId, actorName, targetName, targetOrg } = {}) {
  const actor = actorId !== undefined ? actorId : (req && req.superAdminId) || null;
  const ip = req ? String(req.headers['x-forwarded-for'] || req.socket?.remoteAddress || '').split(',')[0].trim().slice(0, 64) : null;
  pool.query(
    `INSERT INTO public.super_admin_audit_logs
       (actor_id, actor_name, action, target_admin_id, target_name, target_org, details, ip_address)
     SELECT $1::uuid,
            COALESCE($2, (SELECT COALESCE(NULLIF(name, ''), email) FROM public.super_admins WHERE id = $1::uuid)),
            $3, $4::uuid,
            COALESCE($5, (SELECT COALESCE(NULLIF(TRIM(CONCAT(first_name, ' ', last_name)), ''), email) FROM public.admins WHERE id = $4::uuid)),
            COALESCE($6, (SELECT organization_name FROM public.admins WHERE id = $4::uuid)),
            $7::jsonb, $8`,
    [actor, actorName || null, action, adminId, targetName || null, targetOrg || null,
     details ? JSON.stringify(details) : null, ip || null]
  ).catch(e => console.error(`auditLog(${action}):`, e.message));
}

// ── Manual schema provisioning endpoint ──────────────────────────────────────
// POST /api/admin/provision-schema  { schema_name: 'farm_srinath' }
// Safe to call repeatedly — uses CREATE TABLE IF NOT EXISTS everywhere.
app.post('/api/admin/provision-schema', verifyToken, async (req, res) => {
  try {
    const target = req.body.schema_name || req.schema_name;
    if (!target) return res.status(400).json({ error: 'schema_name required' });
    await provisionSchemaExtras(target);
    res.json({ success: true, message: `Schema ${target} provisioned with all extra tables.` });
  } catch (e) {
    res.status(500).json({ success: false, error: e.message });
  }
});

// ===============================
// UUID VALIDATOR (REQUIRED)
// ===============================
const isValidUUID = (uuid) => {
  const uuidRegex =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
  return uuidRegex.test(uuid);
};
// module.exports = function (app, pool, verifyToken) {
//   const { isValidUUID } = require('./helpers') || {};

//   // Inline UUID validator if helpers not available
//   const validateUUID = (uuid) => {
//     if (typeof isValidUUID === 'function') return isValidUUID(uuid);
//     return /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(uuid);
//   };
// const app=express();
// ============================================================================
// 📄 PAGINATION — shared utility for every list endpoint: utils/pagination.js
// (limit/cursor validation, signed keyset cursors, limit+1 has_more, filter
// validation, standard { success, data, pagination } envelope).
// ============================================================================
const crypto = require('crypto');
const {
  PaginationError, isPaginationError, sendPaginationError,
  wantsPagination, parsePagination, parseSort, addDateRange, addSearch,
  validateQuery, runPaginatedQuery, sendPage, pageIfRequested,
  requestContextMiddleware,
} = require('./utils/pagination');

// Per-request context so the cursor codec can bind cursors to the caller's
// tenant / endpoint / filters without threading `req` through every helper.
app.use(metrics.requestMiddleware); // performance monitoring (utils/metrics.js) — first, so it times everything
app.use(require('./utils/legacyLists').legacyListsMiddleware); // LEGACY_LISTS=paged retires unpaged full-table lists (off by default)
app.use(requestContextMiddleware);

// Manual CORS — handles preflight for every route including PATCH
app.use((req, res, next) => {
  res.header('Access-Control-Allow-Origin', '*');
  res.header('Access-Control-Allow-Methods', 'GET,HEAD,POST,PUT,PATCH,DELETE,OPTIONS');
  res.header('Access-Control-Allow-Headers', 'Content-Type,Authorization,X-Requested-With,Idempotency-Key');
  res.header('Access-Control-Expose-Headers', 'X-Cache,Idempotent-Replayed');
  res.header('Access-Control-Max-Age', '86400');
  if (req.method === 'OPTIONS') {
    return res.status(204).end();
  }
  next();
});
app.use(compression());
app.use(express.json());
app.use(express.urlencoded({extended:true}));
// Idempotent writes: a request repeated with the same Idempotency-Key (offline queue
// replay after a timeout) returns the first response instead of running twice.
app.use(require('./utils/idempotency').createIdempotencyMiddleware({ pool, secret: process.env.JWT_SECRET_KEY }));
// Redis cache: platform-level writes (farms, plans, signups, settings) retire the
// global (super admin) cache entries once the response has been sent successfully.
app.use(['/api/admins', '/api/super-admin', '/api/public', '/api/settings/platform'], (req, res, next) => {
  if (req.method !== 'GET') res.on('finish', () => { if (res.statusCode < 400) cache.bump('global'); });
  next();
});

app.use(morgan('dev'));
app.use(rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10000,
  keyGenerator: (req) => {
    const auth = req.headers['authorization'];
    if (auth) {
      try {
        const token = auth.split(' ')[1];
        const decoded = jwt.decode(token);
        if (decoded && decoded.admin_id) return decoded.admin_id;
      } catch (_) {}
    }
    // Normalize IPv6-mapped IPv4 addresses (e.g. ::ffff:1.2.3.4 → 1.2.3.4)
    const ip = req.ip || req.socket.remoteAddress || 'unknown';
    return ip.replace(/^::ffff:/, '');
  },
  validate: { keyGeneratorIpFallback: false },
}));
app.set('trust proxy', true);
// Test route
app.get("/api/test", (req, res) => {
  res.status(200).json({
    success: true,
      message: "API is working 🚀",
  });
});
async function convertCalves() {
  const today = new Date();
  const twoYearsAgo = new Date();
  twoYearsAgo.setFullYear(today.getFullYear() - 2);

  const result = await pool.query(
    `UPDATE cows
     SET status = 'Open', updated_at = CURRENT_TIMESTAMP
     WHERE status = 'Calf'
       AND birth_date IS NOT NULL
       AND birth_date <= $1
     RETURNING id, tag_number`,
    [twoYearsAgo]
  );

  console.log(`🐮 Converted ${result.rowCount} calves to cows`);
  return result.rowCount;
}

// Schedule: every Sunday at 2:00 AM
cron.schedule('0 2 * * 0', async () => {
  console.log('🕒 Running weekly calf conversion...');
  try {
    const count = await convertCalves();
    console.log(`✅ Weekly conversion completed. ${count} calves updated.`);
  } catch (err) {
    console.error('❌ Cron job failed:', err);
  }
});

// Schedule: 1st of every month at 6:00 AM — auto-insert monthly labour expense per farm
cron.schedule('0 6 1 * *', async () => {
  console.log('🕒 Running monthly labour expense auto-finance...');
  let adminClient;
  try {
    adminClient = await directPool.connect();
    const admins = await adminClient.query(
      `SELECT id, schema_name FROM public.admins WHERE schema_name IS NOT NULL AND is_active = true`
    );
    adminClient.release();
    adminClient = null;

    const today = new Date();
    const monthLabel = today.toLocaleString('default', { month: 'long', year: 'numeric' });

    for (const admin of admins.rows) {
      let farmClient;
      try {
        farmClient = await getClientDb(admin.schema_name);

        const colCheck = await farmClient.query(
          `SELECT column_name FROM information_schema.columns
           WHERE table_schema = 'public' AND table_name = 'staff_users' AND column_name = 'monthly_salary'`
        );
        if (colCheck.rows.length === 0) continue;

        const salaryRes = await farmClient.query(
          `SELECT COALESCE(SUM(monthly_salary), 0) AS total
           FROM public.staff_users WHERE admin_id = $1 AND is_active = true AND COALESCE(monthly_salary, 0) > 0`,
          [admin.id]
        );
        const totalSalary = parseFloat(salaryRes.rows[0].total) || 0;
        if (totalSalary <= 0) continue;

        const dupCheck = await farmClient.query(
          `SELECT id FROM finance_transactions
           WHERE admin_id = $1 AND source_type = 'labour_cron'
             AND DATE_TRUNC('month', transaction_date) = DATE_TRUNC('month', CURRENT_DATE)
             AND is_auto = true`,
          [admin.id]
        );
        if (dupCheck.rows.length > 0) continue;

        await farmClient.query(
          `INSERT INTO finance_transactions
             (admin_id, transaction_date, type, category, amount, description, source_type, is_auto)
           VALUES ($1, CURRENT_DATE, 'expense', 'labour', $2, $3, 'labour_cron', true)`,
          [admin.id, totalSalary, `Monthly staff salaries — ${monthLabel}`]
        );
        console.log(`✅ Labour expense inserted for schema: ${admin.schema_name}`);
      } catch (e) {
        console.error(`❌ Labour cron failed for schema ${admin.schema_name}:`, e.message);
      } finally {
        if (farmClient) farmClient.release();
      }
    }
    console.log('✅ Monthly labour cron completed.');
  } catch (err) {
    console.error('❌ Monthly labour cron failed:', err);
    if (adminClient) adminClient.release();
  }
});

// `db` must be the tenant connection from getClientDb(req.schema_name):
// calves live in each farm's own schema. Querying through the bare pool
// searched public.calves (empty), so every farm calf came back "Calf not found".
// ── BCS records ──────────────────────────────────────────────────────────────
// Each farm's bcs_records table (created by provision_admin_schema) stores
// cow_id / score_date / scorer_name, while the API and app use cow_tag /
// assessment_date / assessed_by. Every BCS read goes through this query so the
// response keeps the field names the app expects.
const BCS_RECORD_SELECT = `
  SELECT b.id, b.admin_id, b.cow_id, c.tag_number AS cow_tag,
         to_char(b.score_date, 'YYYY-MM-DD') AS assessment_date, b.bcs_score,
         b.lameness_score, b.hygiene_score,
         b.scorer_name AS assessed_by, b.assign_to,
         COALESCE(b.stage, 'general') AS stage, b.notes, b.created_at
    FROM bcs_records b
    LEFT JOIN cows c ON c.id = b.cow_id`;

async function resolveCalfByTag(tagNumber, adminId, db = pool) {
  const r = await db.query(
    `SELECT id, block_id FROM calves
     WHERE tag_number = $1 AND admin_id = $2 AND is_active = true
     LIMIT 1`,
    [tagNumber, adminId]
  );
  return r.rows[0] || null;
}

async function query(sql, params) {

  const start = Date.now();

  const result = await pool.query(sql, params);

  const duration = Date.now() - start;

  if (duration > 200) {
    console.log("⚠️ Slow Query Detected");
    console.log("Query:", sql);
    console.log("Execution Time:", duration, "ms");
  }

  return result;

}
// ===============================
// STAFF LOGIN
// ===============================
// ===============================
// GET all staff for this admin
app.get('/api/staff', verifyToken, async (req, res) => {
  let farmClient;
  try {
    farmClient = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, farmClient, { sql: `SELECT id, username, email, role, is_active, created_at, updated_at FROM staff_users WHERE admin_id = $1`, params: [req.admin_id], sort: ['username', 'created_at', 'role'], sortDir: 'ASC', search: ['username', 'email', 'role'], filters: { role: 'role', is_active: { col: 'is_active', type: 'bool' } } })) return; // opt-in pagination
    const result = await farmClient.query(
      `SELECT id, username, email, role, is_active, created_at, updated_at
       FROM staff_users
       WHERE admin_id = $1
       ORDER BY username ASC`,
      [req.admin_id]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error('❌ Error fetching staff:', err);
    res.status(500).json({ success: false, message: 'Failed to fetch staff' });
  } finally {
    if (farmClient) farmClient.release();
  }
});
// ============================================================
// POST /api/cows — Create a cow (with optional calf in same transaction)
// ============================================================
app.post("/api/cows", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const data = req.body;
    const adminId = req.admin_id; // ← fixed: req.admin_id not req.admin_id

    if (!data.tag_number) {
      return res.status(400).json({ success: false, message: "tag_number is required." });
    }

    await client.query("BEGIN");

    const cowResult = await client.query(
      `INSERT INTO cows (
          serial_number, tag_number, breed, age, lactation_count, status,
          block_id, purchase_date, purchase_area, seller_name, seller_contact,
          pregnancy_month, delivery_date, expected_delivery_date,
          insurance_purchase_date, insurance_expiry_date,
          claim_value, premium_value,
          notes, has_calf, is_active, admin_id
        ) VALUES (
          $1,$2,$3,$4,$5,$6,
          $7,$8,$9,$10,$11,
          $12,$13,$14,
          $15,$16,
          $17,$18,
          $19,$20,$21,$22
        ) RETURNING id`,
      [
        data.serial_number           ?? null,
        data.tag_number,
        data.breed                   ?? null,
        data.age                     ?? null,
        data.lactation_count         ?? null,
        data.status                  ?? null,
        data.block_id                ?? null,
        data.purchase_date           ?? null,
        data.purchase_area           ?? null,
        data.seller_name             ?? null,
        data.seller_contact          ?? null,
        data.pregnancy_month         ?? null,
        data.delivery_date           ?? null,
        data.expected_delivery_date  ?? null,
        data.insurance_purchase_date ?? null,
        data.insurance_expiry_date   ?? null,
        data.claim_value             ?? null,
        data.premium_value           ?? null,
        data.notes                   ?? null,
        false,
        data.is_active !== undefined ? data.is_active : true,
        adminId,
      ]
    );

    const cowId = cowResult.rows[0].id;
    let calfId = null;

    if (data.calf) {
      const c = data.calf;
      if (!c.tag_number || !c.birth_date) {
        await client.query("ROLLBACK");
        return res.status(400).json({ success: false, message: "Calf requires tag_number and birth_date." });
      }
      const calfResult = await client.query(
        `INSERT INTO calves (
            tag_number, serial_number, breed, birth_date, gender,
            parent_cow_id, block_id, is_active, notes, admin_id
          ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING id`,
        [
          c.tag_number,
          c.serial_number ?? null,
          c.breed ?? data.breed ?? null,
          c.birth_date,
          c.gender ?? null,
          cowId,
          c.block_id ?? data.block_id ?? null,
          c.is_active !== undefined ? c.is_active : true,
          c.notes ?? null,
          adminId,
        ]
      );
      calfId = calfResult.rows[0].id;
    }

    await client.query("COMMIT");
    return res.status(201).json({
      success: true,
      data: { cow_id: cowId, ...(calfId ? { calf_id: calfId } : {}) },
    });
  } catch (error) {
    await client.query("ROLLBACK");
    console.error("Add cow error:", error);
    if (error.code === "23505") {
      return res.status(409).json({ success: false, message: "Tag number already exists." });
    }
    return res.status(500).json({ success: false, message: error.message });
  } finally {
    if (client) client.release();
  }
});


// ============================================================
// POST /api/calves — Add a calf to an already-existing cow
// ============================================================
app.post("/api/calves", verifyToken, async (req, res) => {


  let client;
  try {
    client = await getClientDb(req.schema_name);

    const data = req.body;

    const adminId = req.admin_id;

    if (!data.tag_number || !data.birth_date) {

      return res.status(400).json({ success: false, message: "tag_number and birth_date are required." });

    }

    let motherBlockId = null;

    // Verify parent cow only if ID is provided

    if (data.parent_cow_id) {

      const motherCheck = await client.query(

        "SELECT id, admin_id, block_id FROM cows WHERE id = $1 AND is_active = true",

        [data.parent_cow_id]

      );

      if (motherCheck.rows.length === 0) {

        return res.status(404).json({ success: false, message: "Mother cow not found or is inactive." });

      }

      motherBlockId = motherCheck.rows[0].block_id;

    }

    await client.query("BEGIN");

    const calfResult = await client.query(

      `INSERT INTO calves (

          tag_number, serial_number, breed, birth_date, gender,

          parent_cow_id, block_id, is_active, notes, admin_id

        ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)

        RETURNING id, tag_number, created_at`,

      [

        data.tag_number,

        data.serial_number ?? null,

        data.breed ?? null,

        data.birth_date,

        data.gender ?? null,

        data.parent_cow_id ?? null, // Now handles NULL for independent calves

        data.block_id ?? motherBlockId ?? null,

        data.is_active !== undefined ? data.is_active : true,

        data.notes ?? null,

        adminId,

      ]

    );

    await client.query("COMMIT");

    return res.status(201).json({ success: true, data: calfResult.rows[0] });

  } catch (error) {

    await client.query("ROLLBACK");

    if (error.code === "23505") {

      return res.status(409).json({ success: false, message: "Calf tag number already exists." });

    }

    return res.status(500).json({ success: false, message: error.message });

  } finally {

    if (client) client.release();

  }

});


// GET /api/calves - List all calves for the admin
app.get("/api/calves", verifyToken, cache.cacheRoute({ group: 'lists', ttl: 120, when: req => req.query.limit !== undefined }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const pg = parsePagination(req.query);
    if (pg.enabled) {
      validateQuery(req.query, { block_id: 'uuid', gender: 'text', tag: 'text' });
      const conds = ['is_active = true', 'admin_id = $1'];
      const params = [adminId];
      if (req.query.block_id) { params.push(req.query.block_id); conds.push(`block_id = $${params.length}::uuid`); }
      if (req.query.gender) { params.push(req.query.gender); conds.push(`gender = $${params.length}`); }
      // ?tag= exact tag/EID (QR scanner lookups), same as /api/cows
      if (req.query.tag) { params.push(String(req.query.tag).trim()); conds.push(`(tag_number = $${params.length} OR eid_tag = $${params.length})`); }
      addSearch(conds, params, ['tag_number', 'serial_number', 'breed'], req.query.search);
      addDateRange(conds, params, 'birth_date', req.query);
      const sort = parseSort(req.query, ['created_at', 'birth_date', 'tag_number'], 'created_at');
      return sendPage(res, await runPaginatedQuery(client, {
        baseSql: `SELECT id, tag_number, serial_number, breed, birth_date, gender,
                    parent_cow_id, block_id, notes, is_active, created_at
                  FROM calves WHERE ${conds.join(' AND ')}`,
        params, sort, pg }));
    }
    // ?tag= exact tag/EID match, as /api/cows already does (the QR scanner relies
    // on it; without it every calf was returned and the scanner took the first).
    const tag = typeof req.query.tag === 'string' ? req.query.tag.trim() : '';
    const result = await client.query(
      `SELECT
         id, tag_number, serial_number, breed, birth_date, gender,
         parent_cow_id, block_id, notes, is_active, created_at
       FROM calves
       WHERE is_active = true AND admin_id = $1
         ${tag ? 'AND (tag_number = $2 OR eid_tag = $2)' : ''}
       ORDER BY created_at DESC`,
      tag ? [adminId, tag] : [adminId]
    );
    res.json(result.rows);
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error("Error fetching calves:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
// GET /api/calves/:id - Single calf details

// GET /api/calves/:id - Single calf details
app.get("/api/calves/:id", verifyToken, cache.cacheRoute({ group: 'records', ttl: 120, notFoundTtl: 30 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const result = await client.query(
      `SELECT
         id, tag_number, serial_number, breed, birth_date, gender,
         parent_cow_id, block_id, notes, is_active, created_at
       FROM calves
       WHERE id = $1 AND admin_id = $2`,
      [id, adminId]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ message: "Calf not found" });
    }
    res.json(result.rows[0]);
  } catch (err) {
    console.error("Error fetching calf:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
// GET /api/cows - List all cows (including calves) with pagination
// GET /api/animals/search?tag=<tag or EID> — one exact lookup across cows and
// calves (active only, cows first) for the QR scanners. Additive: the app
// already called this route; it used to 404 and fall back to list downloads.
app.get("/api/animals/search", verifyToken, async (req, res) => {
  const tag = typeof req.query.tag === 'string' ? req.query.tag.trim() : '';
  if (!tag || tag.length > 100) return res.status(400).json({ success: false, message: 'tag required (max 100 characters)' });
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const r = await client.query(
      `SELECT * FROM (
         SELECT 'cow' AS type, 0 AS ord, c.id, c.tag_number, c.serial_number, c.breed, c.age::text AS age, c.status,
                c.block_id, b.block_name
           FROM cows c LEFT JOIN blocks b ON b.id = c.block_id
          WHERE c.admin_id = $1 AND c.is_active = true AND (c.tag_number = $2 OR c.eid_tag = $2)
         UNION ALL
         SELECT 'calf', 1, k.id, k.tag_number, k.serial_number, k.breed, NULL, 'Calf',
                k.block_id, b.block_name
           FROM calves k LEFT JOIN blocks b ON b.id = k.block_id
          WHERE k.admin_id = $1 AND k.is_active = true AND (k.tag_number = $2 OR k.eid_tag = $2)
       ) a ORDER BY ord LIMIT 1`,
      [req.admin_id, tag]
    );
    if (!r.rows.length) return res.status(404).json({ success: false, message: 'Animal not found' });
    const { ord, ...animal } = r.rows[0];
    res.json({ success: true, data: animal });
  } catch (err) {
    console.error('animals/search error:', err.message);
    res.status(500).json({ success: false, message: 'Animal search failed' });
  } finally {
    if (client) client.release();
  }
});

app.get("/api/cows", verifyToken, cache.cacheRoute({ group: 'lists', ttl: 120, when: req => req.query.limit !== undefined }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const admin_id = req.admin_id;
    const pg = parsePagination(req.query);
    if (pg.enabled) validateQuery(req.query, { block_id: 'uuid', breed: 'text', tag: 'text', status: 'text' });

    // Filters (tenant is always taken from the token, never from the client)
    // status=active|inactive → is_active; any other value → cows.status
    const conds = ['admin_id = $1'];
    const params = [admin_id];
    const status = req.query.status ? String(req.query.status) : '';
    if (status.toLowerCase() === 'inactive') conds.push('is_active = false');
    else if (status && status.toLowerCase() !== 'all') {
      conds.push('is_active = true');
      if (status.toLowerCase() !== 'active') { params.push(status); conds.push(`status = $${params.length}`); }
    } else if (!status) conds.push('is_active = true');
    if (req.query.tag) { params.push(String(req.query.tag).trim()); conds.push(`(tag_number = $${params.length} OR eid_tag = $${params.length})`); }
    if (req.query.block_id) { params.push(req.query.block_id); conds.push(`block_id = $${params.length}::uuid`); }
    if (req.query.breed) { params.push(req.query.breed); conds.push(`breed = $${params.length}`); }
    addSearch(conds, params, ['tag_number', 'serial_number', 'breed'], req.query.search);

    const baseSql = `SELECT
        id, tag_number, serial_number, breed, age, lactation_count, status,
        block_id, purchase_date, purchase_area, seller_name, seller_contact,
        pregnancy_month, delivery_date, expected_delivery_date,
        insurance_purchase_date, insurance_expiry_date,
        claim_value, premium_value, notes, has_calf, is_active, created_at
       FROM cows
       WHERE ${conds.join(' AND ')}`;

    if (pg.enabled) {
      const sort = parseSort(req.query, ['created_at', 'tag_number', 'serial_number', 'breed', 'status'], 'created_at');
      return sendPage(res, await runPaginatedQuery(client, { baseSql, params, sort, pg }));
    }

    // No pagination params (released app builds, pickers): return every
    // matching cow. Previously this silently stopped at 50 cows.
    const result = await client.query(`${baseSql} ORDER BY created_at DESC`, params);
    res.json({ success: true, data: result.rows });
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error("Error fetching cows:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/cows/adults", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const admin_id = req.admin_id;
    if (await pageIfRequested(req, res, client, { sql: `SELECT id, tag_number, serial_number, breed, status FROM cows WHERE is_active = true AND admin_id = $1 AND status != 'Calf'`, params: [req.admin_id], sort: ['tag_number'], sortDir: 'ASC', search: ['tag_number', 'serial_number', 'breed'], filters: { status: 'status' } })) return; // opt-in pagination
    const result = await client.query(
      `SELECT id, tag_number, serial_number, breed, status
       FROM cows
       WHERE is_active = true AND admin_id = $1 AND status != 'Calf'
       ORDER BY tag_number ASC`,
      [admin_id]
    );
    res.json(result.rows);
  } catch (err) {
    console.error("Error fetching adult cows:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
// ============================================================
// 1. STATIC / FIXED ROUTES (must come before parameterised ones)
// ============================================================

app.get("/api/cows/count", verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const admin_id = req.admin_id;

    // Total cows and calves — one round trip (same two statements)
    const [cowsResult, calvesResult] = await queryBatch(client, [
      [`SELECT COUNT(*) AS total
       FROM cows
       WHERE is_active = true
       AND admin_id = $1`, [admin_id]],
      [`SELECT COUNT(*) AS total
       FROM calves
       WHERE is_active = true
       AND admin_id = $1`, [admin_id]],
    ]);

    const totalCows = parseInt(cowsResult.rows[0].total);
    const totalCalves = parseInt(calvesResult.rows[0].total);

    res.json({
      totalCows,
      totalCalves,
      totalAnimals: totalCows + totalCalves,
    });

  } catch (error) {
    console.error("Animals count error:", error.message);

    res.status(500).json({
      message: "Failed to fetch animals count",
    });
  }
  finally {
    if (client) client.release();
  }
});
app.get("/api/milk/today", verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const admin_id = req.admin_id;
    const result = await client.query(milkSummary.ready(req.schema_name)
      // daily summary (D1): one row instead of every cow's entry for today
      ? `SELECT COALESCE((SELECT morning_sum + midday_sum + evening_sum FROM milk_daily_summary
                           WHERE admin_id = $1 AND entry_date = CURRENT_DATE AND rows_n > 0), 0) AS total_milk,
                COALESCE((SELECT cow_count FROM milk_daily_summary
                           WHERE admin_id = $1 AND entry_date = CURRENT_DATE AND rows_n > 0), 0)::int AS cow_count`
      : `SELECT
        COALESCE(SUM(COALESCE(morning_milk,0) + COALESCE(midday_milk,0) + COALESCE(evening_milk,0)), 0) AS total_milk,
        COUNT(DISTINCT cow_id)::int AS cow_count
       FROM milk_production_entries
       WHERE admin_id = $1 AND entry_date = CURRENT_DATE`,
      [admin_id]
    );
    res.status(200).json({
      totalMilk: parseFloat(result.rows[0].total_milk),
      cowCount:  result.rows[0].cow_count,
    });
  } catch (error) {
    console.error("Today's milk error:", error);
    res.status(500).json({ message: "Failed to fetch today's milk" });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/dashboard/summary", verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const admin_id = req.admin_id;
    // One round trip (same two statements)
    const [cowsResult, milkResult] = await queryBatch(client, [
      [`SELECT COUNT(*)::int AS total_cows FROM cows WHERE is_active = true AND admin_id = $1`, [admin_id]],
      [milkSummary.ready(req.schema_name)
        ? `SELECT COALESCE((SELECT morning_sum + midday_sum + evening_sum FROM milk_daily_summary
                             WHERE admin_id = $1 AND entry_date = CURRENT_DATE AND rows_n > 0), 0) AS total_milk`
        : `SELECT COALESCE(SUM(morning_milk), 0) + COALESCE(SUM(midday_milk), 0) + COALESCE(SUM(evening_milk), 0) AS total_milk
       FROM milk_production_entries
       WHERE admin_id = $1 AND entry_date = CURRENT_DATE`, [admin_id]],
    ]);
    res.json({
      total_cows: cowsResult.rows[0].total_cows,
      total_milk: Number(milkResult.rows[0].total_milk) || 0,
      date: new Date().toISOString().slice(0, 10),
    });
  } catch (err) {
    console.error("Dashboard Summary Error:", err);
    res.status(500).json({ error: "Dashboard summary failed" });
  }
  finally {
    if (client) client.release();
  }
});
app.post("/api/milk", verifyToken, async (req, res) => {
  const {
    cowId, date,
    morningMilk = 0, middayMilk = 0, eveningMilk = 0,
    morningZeroReason, middayZeroReason, eveningZeroReason,
    scc, fatPct, proteinPct, lactosePct, parlourLane, milkingDurationMin
  } = req.body;
  const admin_id = req.admin_id;

  if (!cowId || !date) {
    return res.status(400).json({ error: "Missing required fields: cowId, date" });
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const cowCheck = await client.query(
      "SELECT id FROM cows WHERE id = $1 AND admin_id = $2",
      [cowId, admin_id]
    );
    if (cowCheck.rows.length === 0) {
      return res.status(404).json({ error: "Cow not found or unauthorized" });
    }

    const morn  = morningMilk || 0;
    const midd  = middayMilk  || 0;
    const eve   = eveningMilk || 0;
    const mornR = morn == 0 ? (morningZeroReason || null) : null;
    const middR = midd == 0 ? (middayZeroReason  || null) : null;
    const eveR  = eve  == 0 ? (eveningZeroReason  || null) : null;

    // Manual upsert — avoids partial-index ON CONFLICT which fails in per-client schemas
    const upd = await client.query(`
      UPDATE milk_production_entries SET
        morning_milk = $1, midday_milk = $2, evening_milk = $3,
        morning_zero_reason = $4, midday_zero_reason = $5, evening_zero_reason = $6,
        scc = $7, fat_pct = $8, protein_pct = $9, lactose_pct = $10,
        parlour_lane = $11, milking_duration_min = $12
      WHERE admin_id = $13 AND cow_id = $14 AND entry_date = $15
      RETURNING id
    `, [morn, midd, eve, mornR, middR, eveR,
        scc||null, fatPct||null, proteinPct||null, lactosePct||null,
        parlourLane||null, milkingDurationMin||null,
        admin_id, cowId, date]);

    let resultId;
    if (upd.rows.length > 0) {
      resultId = upd.rows[0].id;
    } else {
      const ins = await client.query(`
        INSERT INTO milk_production_entries
          (cow_id, entry_date, morning_milk, midday_milk, evening_milk,
           morning_zero_reason, midday_zero_reason, evening_zero_reason,
           scc, fat_pct, protein_pct, lactose_pct, parlour_lane, milking_duration_min, admin_id)
        VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)
        RETURNING id
      `, [cowId, date, morn, midd, eve, mornR, middR, eveR,
          scc||null, fatPct||null, proteinPct||null, lactosePct||null,
          parlourLane||null, milkingDurationMin||null, admin_id]);
      resultId = ins.rows[0].id;
    }

    const total = (parseFloat(morningMilk)||0) + (parseFloat(middayMilk)||0) + (parseFloat(eveningMilk)||0);
    res.status(200).json({ id: resultId, totalMilk: total, message: "Milk entry saved successfully" });
  } catch (err) {
    console.error("Error saving milk entry:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
// GET /api/cows/:id - Single cow details (without deleted columns)
app.get("/api/cows/:id", verifyToken, cache.cacheRoute({ group: 'records', ttl: 120, notFoundTtl: 30 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const admin_id = req.admin_id; // ← must be req.admin_id

    const result = await client.query(
      `SELECT
        id, tag_number, serial_number, breed, age, lactation_count, status,
        block_id, purchase_date, purchase_area, seller_name, seller_contact,
        pregnancy_month, delivery_date, expected_delivery_date,
        insurance_purchase_date, insurance_expiry_date,
        claim_value, premium_value, notes, has_calf, is_active, created_at
       FROM cows
       WHERE id = $1 AND admin_id = $2 AND is_active = true`,
      [id, admin_id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Cow not found" });
    }

    res.json({ success: true, data: result.rows[0] });
  } catch (err) {
    console.error("Error fetching cow by id:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/milk/:id", verifyToken, async (req, res, next) => {
  const { id } = req.params;
  // Only handle UUID-format IDs; let named routes (herd-summary, etc.) pass through
  const uuidRe = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  if (!uuidRe.test(id)) return next();

  const admin_id = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `SELECT id, cow_id, entry_date, morning_milk, midday_milk, evening_milk, created_at
       FROM milk_production_entries
       WHERE id = $1 AND admin_id = $2`,
      [id, admin_id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: "Milk entry not found" });
    }

    res.json(result.rows[0]);
  } catch (error) {
    console.error("Error fetching milk entry:", error);
    res.status(500).json({ error: "Failed to fetch milk entry" });
  }
  finally {
    if (client) client.release();
  }
});


app.delete("/api/cows/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const admin_id = req.admin_id;
    await client.query(
      `UPDATE cows
       SET is_active = false, updated_at = NOW()
       WHERE id = $1 AND admin_id = $2`,
      [req.params.id, admin_id]
    );
    res.json({ message: "Animal removed successfully" });
  } catch (err) {
    console.error("Error deleting cow:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
// ============================================================================
// reports HEALTH ISSUE APIs
// ============================================================================
app.post("/api/healthissue", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const {
      cowTag,
      animalId,
      issueType,
      issueName,
      notes,
      treatmentGiven,
      priority,
      immediateAction,
      description,
    } = req.body;
    const adminId = req.admin_id;

    if (!cowTag || !animalId || !issueName || !description) {
      return res.status(400).json({
        success: false,
        message: "cowTag, animalId, issueName, and description are required"
      });
    }

    const result = await client.query(
      `INSERT INTO issues_reports
         (cow_tag, cow_id, issue_type, issue_name, notes, treatment_given,
          priority, immediate_action_required, description,
          admin_id, is_active, created_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, true, NOW())
       RETURNING *`,
      [
        cowTag,
        animalId,
        issueType  || 'General Illness',
        issueName,
        notes          || null,
        treatmentGiven || null,
        priority   || 'Medium',
        immediateAction === true || immediateAction === 'true' || false,
        description,
        adminId,
      ]
    );

    res.status(201).json({
      success: true,
      message: "Issue reported successfully",
      data: result.rows[0]
    });
  } catch (err) {
    console.error("Error creating issue:", err);
    res.status(500).json({
      success: false,
      message: err.message
    });
  }
  finally {
    if (client) client.release();
  }
});
// PATCH /api/healthissue/:id/resolve
app.patch("/api/healthissue/:id/resolve", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;

    const issueCheck = await client.query(
      `SELECT id FROM issues_reports WHERE id = $1 AND admin_id = $2`,
      [id, adminId]
    );
    if (issueCheck.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Issue not found" });
    }

    const result = await client.query(
      `UPDATE issues_reports
       SET is_active = false
       WHERE id = $1 AND admin_id = $2
       RETURNING *`,
      [id, adminId]
    );

    res.status(200).json({
      success: true,
      message: "Issue resolved successfully",
      data: result.rows[0]
    });
  } catch (err) {
    console.error("Error resolving issue:", err);
    res.status(500).json({ success: false, message: "Failed to resolve issue" });
  }
  finally {
    if (client) client.release();
  }
});
app.patch("/api/healthissue/:id", verifyToken, async (req, res) => {
  const { id } = req.params;
  const {
    treatment_given,
    notes,
    status,
    resolved,
    resolution,
    resolvedById,
    resolvedByRole
  } = req.body;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(`
      UPDATE issues_reports
      SET
        treatment_given = COALESCE($1, treatment_given),
        notes = COALESCE($2, notes),
        status = COALESCE($3, status),
        resolved = COALESCE($4, resolved),
        resolution = COALESCE($5, resolution),
        resolved_by_id = COALESCE($6, resolved_by_id),
        resolved_by_role = COALESCE($7, resolved_by_role),
        resolved_date = CASE WHEN $4 = true THEN NOW() ELSE resolved_date END
      WHERE id = $8 AND admin_id = $9
      RETURNING *
    `, [treatment_given, notes, status, resolved, resolution, resolvedById, resolvedByRole, id, req.admin_id]);

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Issue not found" });
    }

    res.json({ success: true, message: "Issue updated successfully", data: result.rows[0] });
  } catch (err) {
    console.error("PATCH /api/healthissue/:id error:", err);
    res.status(500).json({ success: false, message: "Failed to update issue" });
  }
  finally {
    if (client) client.release();
  }
});
app.post("/api/vaccinations", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const {
      vaccineName,
      disease,
      vaccineType,
      animalCategory,
      manufacturer,
      batchNumber,
      dosage,
      route,
      administrator,
      scheduledDate,
      administeredDate,
      nextDueDate,
      status,
      blocks,
      cows,        // array of { cow_id, cow_tag }
      calves,      // array of { calf_id, calf_tag }
      boosterRequired,
      hasSideEffects,
      remarks
    } = req.body;

    const adminId = req.admin_id;

    // Validation (required fields)
    if (!vaccineName || !disease || !vaccineType || !animalCategory || !scheduledDate) {
      return res.status(400).json({
        success: false,
        message: "Missing required fields"
      });
    }

    // Resolve block_id from first block name (if any)
    let blockId = null;
    if (blocks && blocks.length > 0) {
      const firstBlock = String(blocks[0]).trim();
      const blockResult = await client.query(
        `SELECT id FROM blocks WHERE block_name = $1 AND admin_id = $2`,
        [firstBlock, adminId]
      );
      if (blockResult.rows.length > 0) {
        blockId = blockResult.rows[0].id;
      }
    }

    // Base values shared by all inserted rows
    const baseValues = [
      vaccineName,
      disease,
      vaccineType,
      animalCategory,
      manufacturer || null,
      batchNumber || null,
      dosage || null,
      route || null,
      administrator || null,
      scheduledDate,
      administeredDate || null,
      nextDueDate || null,
      status || "Scheduled",
      blocks || [],
      boosterRequired || false,
      hasSideEffects || false,
      remarks || null,
      adminId,
      blockId
    ];

    const insertedRows = [];
    await client.query("BEGIN");

    // One statement per animal type (was one INSERT per animal — PERFORMANCE_AUDIT.md P0-2).
    // Same rows, same order (WITH ORDINALITY), RETURNING * as before; the FKs still
    // reject an id that is not an animal of this farm (whole request rolls back).
    const insertFor = async (col, ids) => {
      if (!ids.length) return;
      const result = await client.query(
        `INSERT INTO vaccinations (
          vaccine_name, disease, vaccine_type, animal_category,
          manufacturer, batch_number, dosage, route, administrator,
          scheduled_date, administered_date, next_due_date, status,
          blocks, booster_required, has_side_effects, remarks,
          admin_id, block_id, ${col}
        )
        SELECT $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19, a.id
          FROM unnest($20::uuid[]) WITH ORDINALITY AS a(id, n)
         ORDER BY a.n
        RETURNING *;`,
        [...baseValues, ids]
      );
      insertedRows.push(...result.rows);
    };
    await insertFor('cow_id', (Array.isArray(cows) ? cows : []).map(c => c && c.cow_id).filter(Boolean));
    await insertFor('calf_id', (Array.isArray(calves) ? calves : []).map(c => c && c.calf_id).filter(Boolean));

    if (insertedRows.length === 0) {
      await client.query("ROLLBACK");
      return res.status(400).json({
        success: false,
        message: "No valid cows or calves selected"
      });
    }

    await client.query("COMMIT");
    res.status(201).json({
      success: true,
      message: `Vaccination added for ${insertedRows.length} animal(s)`,
      data: insertedRows
    });

  } catch (error) {
    if (client) { try { await client.query("ROLLBACK"); } catch (_) {} }
    console.error("Vaccination insert error:", error);
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
  finally {
    if (client) client.release();
  }
});
app.get("/api/vaccinations", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { status } = req.query;

    const pg = parsePagination(req.query);
    if (pg.enabled) {
      validateQuery(req.query, { cow_id: 'uuid', status: 'text' });
      const conds = ['admin_id = $1', 'is_active = true'];
      const params = [adminId];
      if (status) { params.push(status); conds.push(`status = $${params.length}`); }
      if (req.query.cow_id) { params.push(req.query.cow_id); conds.push(`cow_id = $${params.length}::uuid`); }
      addDateRange(conds, params, 'scheduled_date', req.query);
      addSearch(conds, params, ['vaccine_name', 'disease', 'vaccine_type', 'batch_number', 'administrator'], req.query.search);
      const sort = parseSort(req.query, ['scheduled_date', 'administered_date', 'next_due_date', 'created_at'], 'scheduled_date');
      const result = await runPaginatedQuery(client, {
        baseSql: `SELECT * FROM vaccinations WHERE ${conds.join(' AND ')}`, params, sort, pg });
      // `count` kept for compatibility with the legacy response (= rows in this page)
      return sendPage(res, result, { count: result.rows.length });
    }

    let query = `
      SELECT *
      FROM vaccinations
      WHERE admin_id = $1
      AND is_active = true
    `;

    const values = [adminId];

    if (status) {
      query += ` AND status = $2`;
      values.push(status);
    }

    query += ` ORDER BY scheduled_date DESC`;

    const result = await client.query(query, values);

    res.json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (error) {
    if (isPaginationError(error)) return sendPaginationError(res, error);
    console.error(error);

    res.status(500).json({
      success: false,
      message: error.message
    });
  }
  finally {
    if (client) client.release();
  }
});
app.get("/api/vaccinations/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;

    const result = await client.query(
      `
      SELECT *
      FROM vaccinations
      WHERE id = $1
      AND admin_id = $2
      LIMIT 1
      `,
      [id, adminId]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Vaccination not found"
      });
    }

    res.json({
      success: true,
      data: result.rows[0]
    });

  } catch (error) {
    console.error(error);

    res.status(500).json({
      success: false,
      message: error.message
    });
  }
  finally {
    if (client) client.release();
  }
});
app.put("/api/vaccinations/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;

    const {
      vaccineName,
      disease,
      vaccineType,
      animalCategory,
      manufacturer,
      batchNumber,
      dosage,
      route,
      administrator,
      scheduledDate,
      administeredDate,
      nextDueDate,
      status,
      blocks,
      cows,
      calves,
      boosterRequired,
      hasSideEffects,
      remarks
    } = req.body;

    const result = await client.query(
      `
      UPDATE vaccinations
      SET
        vaccine_name = $1,
        disease = $2,
        vaccine_type = $3,
        animal_category = $4,
        manufacturer = $5,
        batch_number = $6,
        dosage = $7,
        route = $8,
        administrator = $9,
        scheduled_date = $10,
        administered_date = $11,
        next_due_date = $12,
        status = $13,
        blocks = $14,
        cows = $15,
        calves = $16,
        booster_required = $17,
        has_side_effects = $18,
        remarks = $19,
        updated_at = CURRENT_TIMESTAMP
      WHERE id = $20
      AND admin_id = $21
      RETURNING *;
      `,
      [
        vaccineName,
        disease,
        vaccineType,
        animalCategory,
        manufacturer,
        batchNumber,
        dosage,
        route,
        administrator,
        scheduledDate,
        administeredDate,
        nextDueDate,
        status,
        blocks || [],
        JSON.stringify(cows || []),
        JSON.stringify(calves || []),
        boosterRequired,
        hasSideEffects,
        remarks,
        id,
        adminId
      ]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Vaccination not found"
      });
    }

    res.json({
      success: true,
      message: "Vaccination updated",
      data: result.rows[0]
    });

  } catch (error) {
    console.error(error);

    res.status(500).json({
      success: false,
      message: error.message
    });
  }
  finally {
    if (client) client.release();
  }
});
app.patch("/api/vaccinations/:id/status", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const { status, administeredDate } = req.body;

    const adminId = req.admin_id;

    const result = await client.query(
      `
      UPDATE vaccinations
      SET
        status = $1,
        administered_date = $2,
        updated_at = CURRENT_TIMESTAMP
      WHERE id = $3
      AND admin_id = $4
      RETURNING *;
      `,
      [
        status,
        administeredDate || null,
        id,
        adminId
      ]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Vaccination not found"
      });
    }

    res.json({
      success: true,
      message: "Vaccination status updated",
      data: result.rows[0]
    });

  } catch (error) {
    console.error(error);

    res.status(500).json({
      success: false,
      message: error.message
    });
  }
  finally {
    if (client) client.release();
  }
});
app.delete("/api/vaccinations/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;

    const result = await client.query(
      `
      UPDATE vaccinations
      SET
        is_active = false,
        updated_at = CURRENT_TIMESTAMP
      WHERE id = $1
      AND admin_id = $2
      RETURNING *;
      `,
      [id, adminId]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Vaccination not found"
      });
    }

    res.json({
      success: true,
      message: "Vaccination deleted successfully"
    });

  } catch (error) {
    console.error(error);

    res.status(500).json({
      success: false,
      message: error.message
    });
  }
  finally {
    if (client) client.release();
  }
});
// ============================================================================
// BLOCK APIs (protected)
// ============================================================================

app.get("/api/blocks", verifyToken, cache.cacheRoute({ group: 'reference', ttl: 600 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { sql: `SELECT id, block_name, description, block_type, capacity, is_active, created_at FROM blocks WHERE is_active = true AND admin_id = $1`, params: [req.admin_id], sort: ['block_name', 'created_at'], sortDir: 'ASC', search: ['block_name', 'block_type', 'description'], filters: { block_type: 'block_type' } })) return; // opt-in pagination
    const result = await client.query(
      `
      SELECT
        id,
        block_name,
        description,
        block_type,
        capacity,
        is_active,
        created_at
      FROM blocks
      WHERE is_active = true AND admin_id = $1
      ORDER BY block_name
      `,
      [req.admin_id]
    );
    res.json(result.rows);
  } catch (err) {
    console.error("Error fetching blocks:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
app.get("/api/blocks/:id/details", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;

    // Block details
    const blockResult = await client.query(
      `
      SELECT
        id,
        block_name,
        description,
        block_type,
        capacity,
        created_at
      FROM blocks
      WHERE id = $1
      AND admin_id = $2
      AND is_active = true
      `,
      [id, req.admin_id]
    );

    if (blockResult.rows.length === 0) {
      return res.status(404).json({
        message: "Block not found",
      });
    }

    // Cows in block
    const cowsResult = await client.query(
      `
      SELECT
        id,
        tag_number,
        breed,
        age,
        status
      FROM cows
      WHERE block_id = $1
      AND is_active = true
      `,
      [id]
    );

    // Calves in block
    const calvesResult = await client.query(
      `
      SELECT
        id,
        tag_number,
        breed,
        gender
      FROM calves
      WHERE block_id = $1
      AND is_active = true
      `,
      [id]
    );

    res.json({
      block: blockResult.rows[0],
      cows: cowsResult.rows,
      calves: calvesResult.rows,
      totalCows: cowsResult.rows.length,
      totalCalves: calvesResult.rows.length,
      totalAnimals:
        cowsResult.rows.length + calvesResult.rows.length,
    });

  } catch (err) {
    console.error("Block details error:", err.message);

    res.status(500).json({
      message: "Failed to fetch block details",
    });
  }
  finally {
    if (client) client.release();
  }
});

app.post("/api/blocks", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { block_name, description, block_type, capacity, initial_status } = req.body;

    if (!block_name || !block_name.trim()) {
      return res.status(400).json({ message: "Block name is required" });
    }

    if (capacity && (isNaN(capacity) || capacity <= 0)) {
      return res.status(400).json({ message: "Capacity must be a positive number" });
    }

    // Check duplicate block name within this admin's blocks
    const duplicate = await client.query(
      `SELECT 1 FROM blocks WHERE LOWER(block_name) = LOWER($1) AND admin_id = $2 AND is_active = true`,
      [block_name.trim(), req.admin_id]
    );

    if (duplicate.rows.length > 0) {
      return res.status(400).json({ message: "Block name already exists" });
    }

    const result = await client.query(
      `INSERT INTO blocks (
        block_name, description, block_type, capacity, initial_status, admin_id
      )
      VALUES ($1,$2,$3,$4,$5,$6)
      RETURNING
        id::text, block_name, description, block_type,
        capacity, initial_status, is_active, created_at`,
      [
        block_name.trim(),
        description?.trim() || null,
        block_type || "General",
        capacity || 50,
        initial_status || "available",
        req.admin_id,
      ]
    );

    res.status(201).json(result.rows[0]);

  } catch (err) {
    console.error("Error creating block:", err);
    res.status(500).json({ error: err.message });
  } finally {
    if (client) client.release();
  }
});
app.get("/api/blocks/stats", verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    // Counts per block from the partial index idx_q_cows_block_status_active
    // (index-only: the cow rows themselves are never read). Same result as the
    // former LEFT JOIN + GROUP BY over every cow (100k cows: 55 ms → 9 ms).
    const result = await client.query(`
      SELECT
        b.id::text,
        b.block_name,
        b.block_type,
        b.capacity,
        b.initial_status,
        a.animal_count,
        a.lactating_count,
        b.created_at
      FROM blocks b
      CROSS JOIN LATERAL (
        SELECT COUNT(*) AS animal_count,
               COUNT(*) FILTER (WHERE c.status = 'Lactating') AS lactating_count
        FROM cows c
        WHERE c.block_id = b.id AND c.is_active = true
      ) a
      WHERE b.is_active = true AND b.admin_id = $1
      ORDER BY b.block_name, b.id
    `, [req.admin_id]);

    res.json(result.rows);
  } catch (err) {
    console.error("BLOCK STATS ERROR:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
app.get("/api/blocks/types", verifyToken, cache.cacheRoute({ group: 'reference', ttl: 600 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(`
      SELECT
        block_type,
        COUNT(*) AS block_count,
        SUM(capacity) AS total_capacity,
        SUM(COALESCE(animal_count,0)) AS total_animals
      FROM blocks b
      LEFT JOIN (
        SELECT block_id, COUNT(*) AS animal_count
        FROM cows
        WHERE is_active = true
        GROUP BY block_id
      ) c ON b.id = c.block_id
      WHERE b.is_active = true AND b.admin_id = $1
      GROUP BY block_type
      ORDER BY block_type
    `, [req.admin_id]);

    res.json(result.rows);
  } catch (err) {
    console.error("Error fetching block types:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/blocks/:id/animals", verifyToken, async (req, res) => {
  const { id } = req.params;

  if (!isValidUUID(id)) {
    return res.status(400).json({ error: "Invalid block ID format" });
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    // Ensure the block belongs to this admin
    const blockCheck = await client.query(
      `SELECT id FROM blocks WHERE id = $1 AND admin_id = $2 AND is_active = true`,
      [id, req.admin_id]
    );
    if (blockCheck.rows.length === 0) {
      return res.status(404).json({ error: "Block not found" });
    }

    if (await pageIfRequested(req, res, client, { pathIds: [req.params.id], sql: `SELECT c.id::text AS id, c.tag_number, c.breed, c.age, c.status FROM cows c WHERE c.block_id = $1 AND c.is_active = true`, params: [req.params.id], sort: ['tag_number'], sortDir: 'ASC', search: ['tag_number', 'breed'], filters: { status: 'status' } })) return; // opt-in pagination
    const result = await client.query(`
      SELECT
        c.id::text,
        c.tag_number,
        c.breed,
        c.age,
        c.status
      FROM cows c
      WHERE c.block_id = $1 AND c.is_active = true
      ORDER BY c.tag_number
    `, [id]);

    res.json(result.rows);
  } catch (err) {
    console.error("Error fetching block animals:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/blocks/summary", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const blocksResult = await client.query(
      `SELECT COUNT(*) AS total_blocks FROM blocks WHERE is_active = true AND admin_id = $1`,
      [req.admin_id]
    );
    const cowsResult = await client.query(
      `SELECT COUNT(*) AS total_cows FROM cows WHERE is_active = true AND admin_id = $1`,
      [req.admin_id]
    );
    const calvesResult = await client.query(
      `SELECT COUNT(*) AS total_calves FROM calves WHERE is_active = true AND admin_id = $1`,
      [req.admin_id]
    );
    const totalBlocks = parseInt(blocksResult.rows[0].total_blocks);
    const totalCows = parseInt(cowsResult.rows[0].total_cows);
    const totalCalves = parseInt(calvesResult.rows[0].total_calves);
    res.json({ totalBlocks, totalCows, totalCalves, totalAnimals: totalCows + totalCalves });
  } catch (err) {
    console.error("Block summary error:", err.message);
    res.status(500).json({ message: "Failed to fetch summary" });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/blocks/:id", verifyToken, async (req, res) => {
  const { id } = req.params;

  if (!isValidUUID(id)) {
    return res.status(400).json({ error: "Invalid block ID format" });
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(`
      SELECT
        id::text, block_name, description,
        block_type, capacity, initial_status,
        is_active, created_at
      FROM blocks
      WHERE id = $1 AND admin_id = $2 AND is_active = true
    `, [id, req.admin_id]);

    if (result.rows.length === 0) {
      return res.status(404).json({ message: "Block not found" });
    }

    res.json(result.rows[0]);
  } catch (err) {
    console.error("Error fetching block:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

app.put("/api/blocks/:id", verifyToken, async (req, res) => {
  const { id } = req.params;

  if (!isValidUUID(id)) {
    return res.status(400).json({ error: "Invalid block ID format" });
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { block_name, description, block_type, capacity, initial_status, is_active } = req.body;

    // Ensure the block belongs to this admin
    const blockCheck = await client.query(
      `SELECT id FROM blocks WHERE id = $1 AND admin_id = $2`,
      [id, req.admin_id]
    );
    if (blockCheck.rows.length === 0) {
      return res.status(404).json({ message: "Block not found or not owned by you" });
    }

    const result = await client.query(
      `UPDATE blocks
       SET
         block_name = COALESCE($1, block_name),
         description = COALESCE($2, description),
         block_type = COALESCE($3, block_type),
         capacity = COALESCE($4, capacity),
         initial_status = COALESCE($5, initial_status),
         is_active = COALESCE($6, is_active)
       WHERE id = $7
       RETURNING id::text, block_name, description, block_type,
                 capacity, initial_status, is_active, created_at`,
      [
        block_name?.trim() || null,
        description?.trim() || null,
        block_type || null,
        capacity || null,
        initial_status || null,
        is_active,
        id,
      ]
    );

    res.json(result.rows[0]);
  } catch (err) {
    console.error("Error updating block:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

app.delete("/api/blocks/:id", verifyToken, async (req, res) => {
  const { id } = req.params;

  if (!isValidUUID(id)) {
    return res.status(400).json({ error: "Invalid block ID format" });
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    // Ensure the block belongs to this admin
    const blockCheck = await client.query(
      `SELECT id FROM blocks WHERE id = $1 AND admin_id = $2`,
      [id, req.admin_id]
    );
    if (blockCheck.rows.length === 0) {
      return res.status(404).json({ message: "Block not found or not owned by you" });
    }

    const result = await client.query(
      `UPDATE blocks SET is_active = false WHERE id = $1 AND admin_id = $2 RETURNING id`,
      [id, req.admin_id]
    );

    res.json({ message: "Block deleted successfully" });
  } catch (err) {
    console.error("Error deleting block:", err);
    res.status(500).json({ error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ============================================================================
// TREATMENT APIs
// ============================================================================
// ============================================================================
// POST /api/treatments – Create treatment record + administration details
// ============================================================================
app.post("/api/treatments", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const {
      cowTag,
      treatmentType,
      medicationName,
      diagnosis,
      dosage,
      route,               // administration_route
      frequency,
      duration,
      treatmentDate,       // administration_date
      treatmentTime,       // administration_time
      requiresFollowup,
      nextTreatmentDate,
      followupInstructions,
      notes,
      batchNumber,
      vetName,
      cost,
      withdrawalDays,
    } = req.body;

    // Auto-calculate withdrawal end date
    let withdrawalEndsAt = null;
    if (withdrawalDays && parseInt(withdrawalDays) > 0 && treatmentDate) {
      const tDate = new Date(treatmentDate);
      tDate.setDate(tDate.getDate() + parseInt(withdrawalDays));
      withdrawalEndsAt = tDate.toISOString().split('T')[0];
    }

    const adminId = req.admin_id;

    // ===============================
    // VALIDATION (unchanged)
    // ===============================
    if (!cowTag || !medicationName || !diagnosis || !treatmentDate) {
      return res.status(400).json({
        success: false,
        message: "Required fields missing",
      });
    }

    // ===============================
    // GET cow_id (unchanged)
    // ===============================
    const cowResult = await client.query(
      `SELECT id FROM cows WHERE tag_number = $1 AND admin_id = $2`,
      [cowTag, adminId]
    );

    if (cowResult.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Cow not found",
      });
    }
    const cowId = cowResult.rows[0].id;

    await client.query("BEGIN");
    // ===============================
    // INSERT into treatments (unchanged)
    // ===============================
    const treatmentResult = await client.query(
      `
      INSERT INTO treatments (
        cow_tag,
        cow_id,
        treatment_type,
        medication_name,
        diagnosis,
        dosage,
        administration_route,
        frequency,
        duration,
        treatment_date,
        treatment_time,
        requires_followup,
        next_treatment_date,
        followup_instructions,
        notes,
        admin_id,
        batch_number,
        vet_name,
        cost,
        withdrawal_days,
        withdrawal_ends_at
      )
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21)
      RETURNING *
      `,
      [
        cowTag,
        cowId,
        treatmentType,
        medicationName,
        diagnosis,
        dosage,
        route,
        frequency,
        duration,
        treatmentDate,
        treatmentTime,
        requiresFollowup || false,
        nextTreatmentDate || null,
        followupInstructions || null,
        notes || null,
        adminId,
        batchNumber || null,
        vetName || null,
        cost || 0,
        withdrawalDays || 0,
        withdrawalEndsAt
      ]
    );

    const newTreatment = treatmentResult.rows[0];

    // ===============================
    // ✅ NEW: Insert into treatment_administration_details
    // ===============================
    await client.query(
      `
      INSERT INTO treatment_administration_details (
        treatment_id,
        administration_date,
        administration_time,
        administration_route,
        frequency,
        duration,
        notes,
        admin_id
      )
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
      `,
      [
        newTreatment.id,
        treatmentDate,
        treatmentTime || null,
        route,
        frequency,
        duration,
        notes || null,
        adminId
      ]
    );

    // ── Auto-finance: vet/medicine expense ──
    if (cost && parseFloat(cost) > 0) {
      await autoFinance(client, adminId, 'expense', 'vet_medicine', cost,
        'treatment', newTreatment.id,
        `${medicationName} for cow ${cowTag}${diagnosis ? ` (${diagnosis})` : ''}`,
        treatmentDate || new Date());
    }

    await client.query("COMMIT");

    // ===============================
    // RESPONSE (unchanged format)
    // ===============================
    res.status(201).json({
      success: true,
      message: "Treatment record created",
      data: newTreatment,
    });

  } catch (err) {
    if (client) { try { await client.query("ROLLBACK"); } catch (_) {} }
    console.error("❌ Treatment creation error:", err);
    res.status(500).json({
      success: false,
      message: "Failed to create treatment",
    });
  }
  finally {
    if (client) client.release();
  }
});
app.get("/api/treatments", verifyToken, async (req, res) => {

  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);

    const pg = parsePagination(req.query);
    if (pg.enabled) {
      validateQuery(req.query, { cow_id: 'uuid', treatment_type: 'text', requires_followup: 'bool', withdrawal_active: 'bool' });
      const conds = ['admin_id = $1'];
      const params = [adminId];
      if (req.query.cow_id) { params.push(req.query.cow_id); conds.push(`cow_id = $${params.length}::uuid`); }
      if (req.query.treatment_type) { params.push(req.query.treatment_type); conds.push(`treatment_type = $${params.length}`); }
      if (req.query.requires_followup !== undefined && req.query.requires_followup !== '') {
        // same rule as the app: NULL counts as "no follow-up"
        conds.push(String(req.query.requires_followup) === 'true'
          ? 'requires_followup = true' : 'requires_followup IS NOT TRUE');
      }
      if (String(req.query.withdrawal_active) === 'true') conds.push('withdrawal_ends_at > NOW()');
      addDateRange(conds, params, 'treatment_date', req.query);
      addSearch(conds, params, ['cow_tag', 'calf_tag', 'medication_name', 'diagnosis', 'treatment_type', 'vet_name'], req.query.search);
      const sort = parseSort(req.query, ['treatment_date', 'next_treatment_date', 'cow_tag', 'created_at'], 'treatment_date');
      return sendPage(res, await runPaginatedQuery(client, {
        baseSql: `SELECT id, cow_tag, treatment_type, medication_name, diagnosis, treatment_date,
                         next_treatment_date, requires_followup, batch_number, vet_name, cost,
                         withdrawal_days, withdrawal_ends_at, created_at
                  FROM treatments WHERE ${conds.join(' AND ')}`,
        params, sort, pg }));
    }

    const result = await client.query(
      `
      SELECT
        id,
        cow_tag,
        treatment_type,
        medication_name,
        diagnosis,
        treatment_date,
        next_treatment_date,
        requires_followup,
        batch_number,
        vet_name,
        cost,
        withdrawal_days,
        withdrawal_ends_at
      FROM treatments
      WHERE admin_id = $1
      ORDER BY treatment_date DESC
      `,
      [adminId]
    );

    res.json(result.rows);

  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);

    console.error("Error fetching treatments:", err);

    res.status(500).json({
      error: err.message
    });

  }
  finally {
    if (client) client.release();
  }
});

// GET /api/treatments/cow/:cowTag
// app.get("/api/treatments/cow/:cowTag", verifyToken, async (req, res) => {
//   const { cowTag } = req.params;
//   const adminId = req.admin_id;
//   try {
//   const result = await pool.query(
//   `SELECT t.id, t.treatment_type, t.treatment_date, t.medication_name,
//           t.diagnosis, t.dosage, t.administration_route, t.notes
//    FROM treatments t
//    JOIN cows c ON t.cow_tag = c.tag_number
//    WHERE t.cow_tag = $1 AND t.admin_id = $2 AND c.is_active = true
//    ORDER BY t.treatment_date DESC`,
//   [cowTag, adminId]
// );
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Treatments fetch error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
app.get("/api/treatments/cow/:cowTag", verifyToken, async (req, res) => {
  const { cowTag } = req.params;
  const adminId = req.admin_id;

  console.log(`[DEBUG] Fetching treatments for cowTag: ${cowTag}, adminId: ${adminId}`);

  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { sql: `SELECT t.id, t.treatment_type, t.treatment_date, t.medication_name, t.diagnosis, t.dosage, t.administration_route, t.notes FROM treatments t JOIN cows c ON t.cow_id = c.id WHERE t.cow_tag = $1 AND t.admin_id = $2 AND c.is_active = true`, params: [req.params.cowTag, req.admin_id], sort: ['treatment_date'], search: ['treatment_type', 'medication_name', 'diagnosis'], date: 'treatment_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT t.id, t.treatment_type, t.treatment_date, t.medication_name,
              t.diagnosis, t.dosage, t.administration_route, t.notes
       FROM treatments t
       JOIN cows c ON t.cow_id = c.id
       WHERE t.cow_tag = $1 AND t.admin_id = $2 AND c.is_active = true
       ORDER BY t.treatment_date DESC`,
      [cowTag, adminId]
    );
    console.log(`[DEBUG] Found ${result.rows.length} treatment records for cow ${cowTag}`);
    if (result.rows.length === 0) {
      console.log(`[DEBUG] No records. Check: cow exists? cow_tag='${cowTag}'? admin_id='${adminId}'? cow.is_active=true?`);
    }
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("[DEBUG] Treatments fetch error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
// GET /api/treatments/withdrawal-active — cows currently in milk withdrawal
app.get("/api/treatments/withdrawal-active", verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60, when: req => req.query.limit === '1' }), async (req, res) => {
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    // (columns ensured per farm by provisionSchemaExtras — no DDL/exclusive lock per request)
    if (await pageIfRequested(req, res, client, { sql: `SELECT id, cow_tag, cow_id, medication_name, treatment_type, treatment_date, withdrawal_days, withdrawal_ends_at, batch_number, vet_name, diagnosis FROM treatments WHERE admin_id = $1 AND withdrawal_days > 0 AND withdrawal_ends_at >= CURRENT_DATE`, params: [req.admin_id], sort: ['withdrawal_ends_at', 'treatment_date'], sortDir: 'ASC', search: ['cow_tag', 'medication_name'], summarySelect: `COUNT(*) FILTER (WHERE withdrawal_ends_at - CURRENT_DATE <= 2)::int AS urgent, COUNT(*) FILTER (WHERE withdrawal_ends_at - CURRENT_DATE BETWEEN 3 AND 5)::int AS warning, COUNT(*) FILTER (WHERE withdrawal_ends_at - CURRENT_DATE > 5)::int AS safe` })) return; // opt-in pagination
    const result = await client.query(
      `SELECT id, cow_tag, cow_id, medication_name, treatment_type, treatment_date,
              withdrawal_days, withdrawal_ends_at, batch_number, vet_name, diagnosis
       FROM treatments
       WHERE admin_id = $1
         AND withdrawal_days > 0
         AND withdrawal_ends_at >= CURRENT_DATE
       ORDER BY withdrawal_ends_at ASC`,
      [adminId]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("Withdrawal-active error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
app.get("/api/treatments/followups", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { sql: `SELECT * FROM treatments WHERE requires_followup = true AND next_treatment_date IS NOT NULL AND admin_id = $1`, params: [req.admin_id], sort: ['next_treatment_date', 'treatment_date'], sortDir: 'ASC', search: ['cow_tag', 'calf_tag', 'medication_name'], date: 'next_treatment_date' })) return; // opt-in pagination
    const result = await client.query(
      `
      SELECT *
      FROM treatments
      WHERE requires_followup = true
      AND next_treatment_date IS NOT NULL
      AND admin_id = $1
      ORDER BY next_treatment_date ASC
      `,
      [adminId]
    );
    res.json({
      success: true,
      data: result.rows,
    });
  } catch (err) {
    res.status(500).json({ success: false });
  }
  finally {
    if (client) client.release();
  }
});
app.delete("/api/treatments/:id", verifyToken, async (req, res) => {

  const { id } = req.params;
  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);

    const result = await client.query(
      `DELETE FROM treatments WHERE id = $1 AND admin_id = $2`,
      [id, adminId]
    );

    if (result.rowCount === 0) {
      return res.status(404).json({
        success: false,
        message: "Treatment not found"
      });
    }
    // ── Cascade delete auto-finance entry ──
    await client.query(`DELETE FROM finance_transactions WHERE source_type='treatment' AND source_id=$1 AND admin_id=$2`, [id, adminId]);

    res.json({
      success: true,
      message: "Treatment deleted",
    });

  } catch (err) {

    res.status(500).json({ success: false });

  }
  finally {
    if (client) client.release();
  }

});
// ============================================================================
// VET VISITS — CRUD
// ============================================================================

// POST /api/vet-visits
app.post("/api/vet-visits", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { vetName, vetPhone, visitDate, purpose, cowsSeen, notes, cost, prescriptionText, followUpDate } = req.body;
  if (!vetName || !visitDate) {
    return res.status(400).json({ success: false, message: "vetName and visitDate are required" });
  }
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const cowsArray = Array.isArray(cowsSeen) ? cowsSeen : [];
    const result = await client.query(
      `INSERT INTO vet_visits (admin_id, vet_name, vet_phone, visit_date, purpose, cows_seen, total_cows, notes, cost, prescription_text, follow_up_date)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) RETURNING *`,
      [adminId, vetName, vetPhone||null, visitDate, purpose||null, cowsArray, cowsArray.length, notes||null, cost||0, prescriptionText||null, followUpDate||null]
    );
    // ── Auto-finance: vet visit expense ──
    if (cost && parseFloat(cost) > 0) {
      await autoFinance(client, adminId, 'expense', 'vet_medicine', cost,
        'vet_visit', result.rows[0].id,
        `Vet visit: ${vetName}${purpose ? ` — ${purpose}` : ''}`,
        visitDate || new Date());
    }
    res.status(201).json({ success: true, data: result.rows[0] });
  } catch (err) {
    console.error("Vet visit create error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/vet-visits
app.get("/api/vet-visits", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (wantsPagination(req.query)) {
      const pg = parsePagination(req.query);
      const conds = ['admin_id = $1', 'is_active = true'];
      const params = [adminId];
      addDateRange(conds, params, 'visit_date::date', req.query);
      addSearch(conds, params, ['vet_name', 'purpose', 'notes', 'prescription_text'], req.query.search);
      const sort = parseSort(req.query, ['visit_date', 'created_at'], 'visit_date');
      const page = await runPaginatedQuery(client, {
        baseSql: `SELECT * FROM vet_visits WHERE ${conds.join(' AND ')}`, params, sort, pg });
      // Summary tiles (current calendar month, all of this farm's active visits) — first page only
      if (pg.cursor) return sendPage(res, page);
      const sm = (await client.query(
        `SELECT COUNT(*)::int AS visits_this_month, COALESCE(SUM(cost), 0)::float AS cost_this_month
           FROM vet_visits
          WHERE admin_id = $1 AND is_active = true
            AND date_trunc('month', visit_date) = date_trunc('month', CURRENT_DATE)`, [adminId])).rows[0];
      return sendPage(res, page, { summary: sm });
    }
    // Legacy: always returned the latest 50 visits
    const result = await client.query(
      `SELECT * FROM vet_visits WHERE admin_id = $1 AND is_active = true ORDER BY visit_date DESC LIMIT $2`,
      [adminId, 50]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/vet-visits/:id
app.get("/api/vet-visits/:id", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { id } = req.params;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `SELECT * FROM vet_visits WHERE id = $1 AND admin_id = $2 AND is_active = true`,
      [id, adminId]
    );
    if (result.rows.length === 0) return res.status(404).json({ success: false, message: "Not found" });
    res.json({ success: true, data: result.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// PUT /api/vet-visits/:id
app.put("/api/vet-visits/:id", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { id } = req.params;
  const { vetName, vetPhone, visitDate, purpose, cowsSeen, notes, cost, prescriptionText, followUpDate } = req.body;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const cowsArray = Array.isArray(cowsSeen) ? cowsSeen : [];
    const result = await client.query(
      `UPDATE vet_visits SET vet_name=COALESCE($1,vet_name), vet_phone=COALESCE($2,vet_phone),
        visit_date=COALESCE($3,visit_date), purpose=COALESCE($4,purpose),
        cows_seen=COALESCE($5,cows_seen), total_cows=COALESCE($6,total_cows),
        notes=COALESCE($7,notes), cost=COALESCE($8,cost),
        prescription_text=COALESCE($9,prescription_text), follow_up_date=COALESCE($10,follow_up_date)
       WHERE id=$11 AND admin_id=$12 RETURNING *`,
      [vetName||null, vetPhone||null, visitDate||null, purpose||null,
       cowsArray.length>0?cowsArray:null, cowsArray.length>0?cowsArray.length:null,
       notes||null, cost!=null?cost:null, prescriptionText||null, followUpDate||null, id, adminId]
    );
    if (result.rows.length === 0) return res.status(404).json({ success: false, message: "Not found" });
    res.json({ success: true, data: result.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// DELETE /api/vet-visits/:id
app.delete("/api/vet-visits/:id", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { id } = req.params;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query("BEGIN");
    await client.query(`UPDATE vet_visits SET is_active = false WHERE id = $1 AND admin_id = $2`, [id, adminId]);
    await client.query(`DELETE FROM finance_transactions WHERE source_type='vet_visit' AND source_id=$1 AND admin_id=$2`, [id, adminId]);
    await client.query("COMMIT");
    res.json({ success: true, message: "Vet visit deleted" });
  } catch (err) {
    if (client) await client.query("ROLLBACK");
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});
app.post("/api/treatments/:id/administer", verifyToken, async (req, res) => {

  const { id } = req.params;
  const adminId = req.admin_id;

  const {
    administration_date,
    administration_time,
    administration_route,
    frequency,
    duration,
    notes
  } = req.body;

  let client;
  try {
    client = await getClientDb(req.schema_name);

    const check = await client.query(
      `SELECT id FROM treatments WHERE id = $1 AND admin_id = $2`,
      [id, adminId]
    );
    if (check.rowCount === 0) {
      return res.status(403).json({ error: 'Treatment not found or access denied' });
    }

    const result = await client.query(
      `
      INSERT INTO treatment_administration_details (
        treatment_id,
        administration_date,
        administration_time,
        administration_route,
        frequency,
        duration,
        notes,
        admin_id
      )
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
      RETURNING *
      `,
      [
        id,
        administration_date,
        administration_time,
        administration_route,
        frequency,
        duration,
        notes,
        adminId
      ]
    );

    res.json({
      success: true,
      data: result.rows[0]
    });

  } catch (err) {

    console.error(err);
    res.status(500).json({ success: false });

  }
  finally {
    if (client) client.release();
  }

});
app.patch("/api/treatments/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id; // ✅ IMPORTANT

    const {
      requiresFollowup,
      nextTreatmentDate,
      followupInstructions,
      notes
    } = req.body;

    // ===============================
    // BUILD DYNAMIC QUERY
    // ===============================
    let updateFields = [];
    let values = [];
    let paramIndex = 1;

    if (requiresFollowup !== undefined) {
      updateFields.push(`requires_followup = $${paramIndex}`);
      values.push(requiresFollowup);
      paramIndex++;
    }

    if (nextTreatmentDate !== undefined) {
      updateFields.push(`next_treatment_date = $${paramIndex}`);
      values.push(nextTreatmentDate);
      paramIndex++;
    }

    if (followupInstructions !== undefined) {
      updateFields.push(`followup_instructions = $${paramIndex}`);
      values.push(followupInstructions);
      paramIndex++;
    }

    if (notes !== undefined) {
      updateFields.push(`notes = $${paramIndex}`);
      values.push(notes);
      paramIndex++;
    }

    if (updateFields.length === 0) {
      return res.status(400).json({
        success: false,
        message: "No fields to update"
      });
    }

    // ✅ Add id + admin filter
    values.push(id);
    values.push(adminId);

    const query = `
      UPDATE treatments
      SET ${updateFields.join(', ')},
          updated_at = NOW()
      WHERE id = $${paramIndex} AND admin_id = $${paramIndex + 1}
      RETURNING *;
    `;

    const result = await client.query(query, values);

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Treatment not found or access denied"
      });
    }

    res.json({
      success: true,
      message: "Treatment updated successfully",
      data: result.rows[0]
    });

  } catch (err) {
    console.error("Error updating treatment:", err);

    res.status(500).json({
      success: false,
      message: "Failed to update treatment",
      error: err.message
    });
  }
  finally {
    if (client) client.release();
  }
});
// ============================================================================
// INVENTORY APIs (JWT BASED - SaaS READY)
// ============================================================================
// ===============================
// GET ALL INVENTORY ITEMS
// ===============================
app.get("/api/inventory", verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60, when: req => req.query.low_stock === 'true' }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    if (await pageIfRequested(req, res, client, { sql: `SELECT i.id, i.name, i.category, i.opening_balance, i.current_stock, i.min_threshold, i.unit, i.last_updated, i.cost_per_unit, COALESCE(SUM(CASE WHEN t.transaction_type = 'In' THEN t.quantity ELSE 0 END), 0) AS total_in, COALESCE(SUM(CASE WHEN t.transaction_type = 'Out' THEN t.quantity ELSE 0 END), 0) AS total_out FROM inventory_items i LEFT JOIN inventory_transactions t ON t.inventory_item_id = i.id AND t.admin_id = i.admin_id WHERE i.admin_id = $1 GROUP BY i.id`, params: [req.admin_id], sort: ['name', 'current_stock', 'last_updated'], sortDir: 'ASC', search: ['name', 'category'], filters: { category: 'category' } })) return; // opt-in pagination
    const result = await client.query(
      `SELECT
         i.id,
         i.name,
         i.category,
         i.opening_balance,
         i.current_stock,
         i.min_threshold,
         i.unit,
         i.last_updated,
         i.cost_per_unit,
         COALESCE(SUM(CASE WHEN t.transaction_type = 'In'  THEN t.quantity ELSE 0 END), 0) AS total_in,
         COALESCE(SUM(CASE WHEN t.transaction_type = 'Out' THEN t.quantity ELSE 0 END), 0) AS total_out
       FROM inventory_items i
       LEFT JOIN inventory_transactions t
         ON t.inventory_item_id = i.id AND t.admin_id = i.admin_id
       WHERE i.admin_id = $1
         ${req.query.low_stock === 'true' ? 'AND COALESCE(i.current_stock,0) < COALESCE(i.min_threshold,0)' : ''}
       GROUP BY i.id
       ORDER BY i.name`,
      [adminId]
    );
    // ?low_stock=true (additive): only items below their minimum — the dashboard's
    // low-stock alert rule, applied on the server instead of the device.
    res.json(result.rows);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Failed to fetch inventory" });
  }
  finally {
    if (client) client.release();
  }
});


// ===============================
// ADD INVENTORY ITEM
// ===============================
app.post("/api/inventory", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const {
      name,
      category,
      opening_balance,
      current_stock,
      min_threshold,
      unit,
      cost_per_unit,
    } = req.body;

    // Validate required fields
    if (
      !name ||
      !category ||
      opening_balance == null ||
      current_stock == null ||
      min_threshold == null ||
      !unit
    ) {
      return res.status(400).json({ error: "Missing required fields" });
    }

    const openingBalanceNum = parseFloat(opening_balance);
    const currentStockNum   = parseFloat(current_stock);
    const minThresholdNum   = parseFloat(min_threshold);
    const costPerUnitNum    = parseFloat(cost_per_unit) || 0;

    if (
      isNaN(openingBalanceNum) ||
      isNaN(currentStockNum)   ||
      isNaN(minThresholdNum)
    ) {
      return res.status(400).json({ error: "Invalid numeric values" });
    }

    const result = await client.query(
      `INSERT INTO inventory_items
         (name, category, opening_balance, current_stock, min_threshold, unit, cost_per_unit, admin_id)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING *`,
      [
        name,
        category,
        openingBalanceNum,
        currentStockNum,
        minThresholdNum,
        unit,
        costPerUnitNum,
        adminId,
      ]
    );

    res.status(201).json(result.rows[0]);
  } catch (err) {
    console.error("Inventory add error:", err);
    res.status(500).json({ error: "Failed to add item" });
  }
  finally {
    if (client) client.release();
  }
});

// ===============================
// UPDATE INVENTORY ITEM
// ===============================
app.put("/api/inventory/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { id } = req.params;
    const { name, category, current_stock, min_threshold, unit, cost_per_unit } = req.body;
    const costPerUnitNum = parseFloat(cost_per_unit) || 0;

    const result = await client.query(
      `UPDATE inventory_items
       SET name = $1, category = $2, current_stock = $3, min_threshold = $4,
           unit = $5, cost_per_unit = $6, last_updated = CURRENT_TIMESTAMP
       WHERE id = $7 AND admin_id = $8
       RETURNING *`,
      [name, category, current_stock, min_threshold, unit, costPerUnitNum, id, adminId]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: "Item not found" });
    }

    res.json(result.rows[0]);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Update failed" });
  }
  finally {
    if (client) client.release();
  }
});

// ===============================
// DELETE INVENTORY ITEM
// ===============================
app.delete("/api/inventory/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { id } = req.params;

    await client.query(
      `DELETE FROM inventory_items WHERE id = $1 AND admin_id = $2`,
      [id, adminId]
    );
    await client.query(
      `DELETE FROM finance_transactions WHERE source_type='inventory' AND source_id=$1 AND admin_id=$2`,
      [id, adminId]
    );

    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Delete failed" });
  }
  finally {
    if (client) client.release();
  }
});

// ===============================
// GET TRANSACTIONS FOR AN ITEM
// ===============================
app.get("/api/inventory/:id/transactions", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { id } = req.params;

    const pg = parsePagination(req.query);
    if (pg.enabled) {
      validateQuery(req.params, { id: 'uuid' }); validateQuery(req.query, { transaction_type: 'text' });
      const conds = ['inventory_item_id = $1::uuid', 'admin_id = $2'];
      const params = [id, adminId];
      if (req.query.transaction_type) { params.push(req.query.transaction_type); conds.push(`transaction_type = $${params.length}`); }
      addDateRange(conds, params, 'transaction_date::date', req.query);
      const sort = parseSort(req.query, ['transaction_date', 'created_at'], 'transaction_date');
      return sendPage(res, await runPaginatedQuery(client, {
        baseSql: `SELECT * FROM inventory_transactions WHERE ${conds.join(' AND ')}`, params, sort, pg }));
    }

    const result = await client.query(
      `
      SELECT *
      FROM inventory_transactions
      WHERE inventory_item_id = $1 AND admin_id = $2
      ORDER BY transaction_date DESC
      `,
      [id, adminId]
    );

    res.json(result.rows);
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error(err);
    res.status(500).json({ error: "Failed to fetch transactions" });
  }
  finally {
    if (client) client.release();
  }
});

// ===============================
// ADD TRANSACTION (IN/OUT)
// ===============================
app.post("/api/inventory/:id/transaction", verifyToken, async (req, res) => {

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { id } = req.params;
    const { transaction_type, reason, cow_id } = req.body;
    const quantity = parseFloat(req.body.quantity);

    // Validate required fields
    if (!transaction_type || isNaN(quantity) || quantity <= 0 || !reason) {
      return res.status(400).json({ error: "Missing or invalid required fields: transaction_type, quantity (>0), reason" });
    }

    await client.query("BEGIN");

    // Get current stock + item details for auto-finance
    const itemRes = await client.query(
      `SELECT current_stock, cost_per_unit, category, name, unit FROM inventory_items WHERE id = $1 AND admin_id = $2`,
      [id, adminId]
    );

    if (itemRes.rows.length === 0) {
      throw new Error("Item not found");
    }

    let currentStock = parseFloat(itemRes.rows[0].current_stock);
    const isReorder = transaction_type === 'Reorder';
    let newStock = currentStock;
    if (!isReorder) {
      newStock = transaction_type === "In"
        ? currentStock + quantity
        : currentStock - quantity;
      if (newStock < 0) throw new Error("Insufficient stock");
    }

    // Insert transaction
    await client.query(
      `
      INSERT INTO inventory_transactions
      (inventory_item_id, transaction_type, quantity, reason, admin_id, cow_id)
      VALUES ($1, $2, $3, $4, $5, $6)
      `,
      [id, transaction_type, quantity, reason, adminId, cow_id || null]
    );

    // Update stock only for In/Out — Reorder is a pending order, no stock change
    if (!isReorder) {
      await client.query(
        `
        UPDATE inventory_items
        SET current_stock = $1, last_updated = CURRENT_TIMESTAMP
        WHERE id = $2 AND admin_id = $3
        `,
        [newStock, id, adminId]
      );
    }

    // ── Auto-finance: inventory purchase expense ──
    if (transaction_type === 'In') {
      const item = itemRes.rows[0];
      const costPerUnit = parseFloat(item.cost_per_unit) || 0;
      if (costPerUnit > 0) {
        const finCat = invCatToFinance(item.category);
        const totalCost = costPerUnit * parseFloat(quantity);
        await autoFinance(client, adminId, 'expense', finCat, totalCost,
          'inventory', id,
          `Purchase: ${item.name} (${quantity} ${item.unit || 'units'})`,
          new Date());
      }
    }

    await client.query("COMMIT");

    res.json({ success: true, newStock });
  } catch (err) {
    await client.query("ROLLBACK");
    console.error(err);
    res.status(400).json({ error: err.message });
  } finally {
    if (client) client.release();
  }
});

app.get("/api/cows/:cowId/milk", verifyToken, async (req, res) => {
  const { cowId } = req.params;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const admin_id = req.admin_id; // ✅ IMPORTANT

    const pg = parsePagination(req.query, { defaultLimit: 100 });
    if (pg.enabled) {
      validateQuery(req.params, { cowId: 'uuid' });
      const conds = ['cow_id = $1::uuid', 'admin_id = $2'];
      const params = [cowId, admin_id];
      addDateRange(conds, params, 'entry_date', req.query);
      const sort = parseSort(req.query, ['entry_date', 'total_milk'], 'entry_date');
      return sendPage(res, await runPaginatedQuery(client, {
        baseSql: `SELECT id, entry_date, morning_milk,
                         COALESCE(evening_milk, 0) AS evening_milk,
                         COALESCE(total_milk, morning_milk + COALESCE(evening_milk, 0)) AS total_milk
                  FROM milk_production_entries WHERE ${conds.join(' AND ')}`,
        params, sort, pg }));
    }

    const result = await client.query(
      `
      SELECT
        id,
        entry_date,
        morning_milk,
        COALESCE(evening_milk, 0) as evening_milk,
        COALESCE(total_milk, morning_milk + COALESCE(evening_milk, 0)) as total_milk
      FROM milk_production_entries
      WHERE cow_id = $1
      AND admin_id = $2   -- ✅ ADDED
      ORDER BY entry_date DESC
      `,
      [cowId, admin_id]
    );

    res.status(200).json(result.rows);

  } catch (error) {
    if (isPaginationError(error)) return sendPaginationError(res, error);
    console.error("Milk fetch error:", error);
    res.status(500).json({
      message: "Failed to fetch milk records",
    });
  }
  finally {
    if (client) client.release();
  }
});

// ===============================
// HEALTH REPORTS API
// ===============================

// Get detailed health issues with pagination
app.get("/api/reports/health/details", verifyToken, async (req, res) => {
  const {
    page = 1,
    limit = 20,
    priority,
    issueType,
    status,
    startDate,
    endDate
  } = req.query;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const offset = (page - 1) * limit;
    let conditions = ['admin_id = $1'];
    let params = [adminId];
    let paramIndex = 2;

    if (priority && priority !== 'All') {
      conditions.push(`priority = $${paramIndex}`);
      params.push(priority);
      paramIndex++;
    }

    if (issueType && issueType !== 'All') {
      conditions.push(`issue_type = $${paramIndex}`);
      params.push(issueType);
      paramIndex++;
    }

    if (startDate && endDate) {
      conditions.push(`DATE(created_at) BETWEEN $${paramIndex} AND $${paramIndex + 1}`);
      params.push(startDate, endDate);
      paramIndex += 2;
    }

    const whereClause = conditions.length > 0
      ? `WHERE ${conditions.join(' AND ')}`
      : '';

    // Get total count
    const countQuery = `
      SELECT COUNT(*) as total
      FROM issues_reports
      ${whereClause}
    `;
    const countResult = await client.query(countQuery, params);
    const total = parseInt(countResult.rows[0].total);

    // Get paginated data
    const dataQuery = `
      SELECT
        id,
        cow_tag,
        issue_type,
        issue_name,
        notes,
        treatment_given,
        priority,
        immediate_action_required as immediate_action,
        description,
        created_at,
        EXTRACT(DAY FROM (NOW() - created_at))::integer as days_ago
      FROM issues_reports
      ${whereClause}
      ORDER BY
        CASE priority
          WHEN 'High' THEN 1
          WHEN 'Medium' THEN 2
          WHEN 'Low' THEN 3
        END,
        created_at DESC
      LIMIT $${paramIndex} OFFSET $${paramIndex + 1}
    `;

    params.push(limit, offset);
    const dataResult = await client.query(dataQuery, params);

    res.json({
      success: true,
      data: dataResult.rows,
      pagination: {
        page: parseInt(page),
        limit: parseInt(limit),
        total,
        pages: Math.ceil(total / limit)
      }
    });

  } catch (error) {
    console.error("Health Details Error:", error);
    res.status(500).json({
      success: false,
      error: "Failed to fetch health details"
    });
  }
  finally {
    if (client) client.release();
  }
});

// Get health statistics overview
app.get("/api/reports/health/statistics", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const result = await client.query(`
      WITH current_month AS (
        SELECT
          COUNT(*) as monthly_total,
          COUNT(CASE WHEN priority = 'High' THEN 1 END) as monthly_high,
          COUNT(CASE WHEN immediate_action_required = true THEN 1 END) as monthly_urgent
        FROM issues_reports
        WHERE admin_id = $1 AND created_at >= DATE_TRUNC('month', CURRENT_DATE)
      ),
      previous_month AS (
        SELECT COUNT(*) as prev_month_total
        FROM issues_reports
        WHERE admin_id = $1
          AND created_at >= DATE_TRUNC('month', CURRENT_DATE - INTERVAL '1 month')
          AND created_at < DATE_TRUNC('month', CURRENT_DATE)
      ),
      issue_stats AS (
        SELECT
          COUNT(DISTINCT issue_type) as unique_issue_types,
          COUNT(DISTINCT issue_name) as unique_issue_names,
          COUNT(DISTINCT cow_tag) as unique_cows_affected,
          AVG(EXTRACT(EPOCH FROM (NOW() - created_at))/3600)::numeric(10,1) as avg_age_hours,
          MAX(created_at) as latest_issue,
          MIN(created_at) as earliest_issue
        FROM issues_reports
        WHERE admin_id = $1
      ),
      priority_stats AS (
        SELECT
          priority,
          COUNT(*) as count,
          ROUND(AVG(EXTRACT(EPOCH FROM (NOW() - created_at))/3600)::numeric, 1) as avg_resolution_hours
        FROM issues_reports
        WHERE admin_id = $1 AND created_at >= CURRENT_DATE - INTERVAL '30 days'
        GROUP BY priority
      )
      SELECT
        cm.*,
        pm.prev_month_total,
        iss.*,
        COALESCE(
          (SELECT json_agg(json_build_object(
            'priority', priority,
            'count', count,
            'avg_age', avg_resolution_hours
          )) FROM priority_stats),
          '[]'::json
        ) as priority_breakdown
      FROM current_month cm, previous_month pm, issue_stats iss
    `, [adminId]);

    const stats = result.rows[0];
    const monthlyChange = stats.prev_month_total > 0
      ? ((stats.monthly_total - stats.prev_month_total) / stats.prev_month_total * 100).toFixed(1)
      : 100;

    res.json({
      success: true,
      data: {
        ...stats,
        monthly_change: monthlyChange,
        monthly_change_direction: monthlyChange > 0 ? 'up' : 'down'
      }
    });

  } catch (error) {
    console.error("Health Statistics Error:", error);
    res.status(500).json({
      success: false,
      error: "Failed to fetch health statistics"
    });
  }
  finally {
    if (client) client.release();
  }
});

// Get issues by cow
app.get("/api/reports/health/cow/:cowTag", verifyToken, async (req, res) => {
  const { cowTag } = req.params;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(`
      SELECT
        id,
        issue_type,
        issue_name,
        notes,
        treatment_given,
        priority,
        immediate_action_required,
        description,
        created_at,
        EXTRACT(DAY FROM (NOW() - created_at))::integer as days_ago,
        CASE
          WHEN created_at >= CURRENT_DATE - INTERVAL '7 days' THEN 'Recent'
          WHEN created_at >= CURRENT_DATE - INTERVAL '30 days' THEN 'This Month'
          ELSE 'Older'
        END as period
      FROM issues_reports
      WHERE cow_tag = $1 AND admin_id = $2
      ORDER BY created_at DESC
    `, [cowTag, req.admin_id]);

    // Group by period
    const grouped = {
      recent: result.rows.filter(r => r.period === 'Recent'),
      thisMonth: result.rows.filter(r => r.period === 'This Month'),
      older: result.rows.filter(r => r.period === 'Older')
    };

    res.json({
      success: true,
      cow_tag: cowTag,
      total_issues: result.rows.length,
      grouped,
      data: result.rows
    });

  } catch (error) {
    console.error("Cow Health Issues Error:", error);
    res.status(500).json({
      success: false,
      error: "Failed to fetch cow health issues"
    });
  }
  finally {
    if (client) client.release();
  }
});

// Get health issues summary for dashboard
app.get("/api/reports/health/summary", verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const result = await client.query(`
      WITH recent_issues AS (
        SELECT
          COUNT(*) as total_recent,
          COUNT(CASE WHEN priority = 'High' THEN 1 END) as recent_high,
          COUNT(CASE WHEN immediate_action_required = true THEN 1 END) as recent_urgent
        FROM issues_reports
        WHERE admin_id = $1 AND created_at >= CURRENT_DATE - INTERVAL '7 days'
      ),
      priority_counts AS (
        SELECT
          priority,
          COUNT(*) as count
        FROM issues_reports
        WHERE admin_id = $1 AND created_at >= CURRENT_DATE - INTERVAL '30 days'
        GROUP BY priority
      ),
      top_issues AS (
        SELECT
          issue_name,
          COUNT(*) as occurrence
        FROM issues_reports
        WHERE admin_id = $1 AND created_at >= CURRENT_DATE - INTERVAL '30 days'
        GROUP BY issue_name
        ORDER BY occurrence DESC
        LIMIT 5
      ),
      daily_trend AS (
        SELECT
          DATE(created_at) as date,
          COUNT(*) as count
        FROM issues_reports
        WHERE admin_id = $1 AND created_at >= CURRENT_DATE - INTERVAL '7 days'
        GROUP BY DATE(created_at)
        ORDER BY date DESC
      )
      SELECT
        (SELECT row_to_json(recent_issues) FROM recent_issues) as recent,
        (SELECT json_agg(priority_counts) FROM priority_counts) as priority_breakdown,
        (SELECT json_agg(top_issues) FROM top_issues) as top_issues,
        (SELECT json_agg(daily_trend) FROM daily_trend) as daily_trend
    `, [adminId]);

    res.json({
      success: true,
      data: result.rows[0]
    });

  } catch (error) {
    console.error("Health Summary Error:", error);
    res.status(500).json({
      success: false,
      error: "Failed to fetch health summary"
    });
  }
  finally {
    if (client) client.release();
  }
});

// ============================================================================
// GET all health issues (for listing / dashboard)
// ============================================================================
app.get("/api/healthissue", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { priority, cowTag } = req.query;
    // This endpoint has always paginated by default (limit 50 / offset 0);
    // `force` keeps that, while adding validation, the real total and cursors.
    const pg = parsePagination(req.query, { force: true });
    if (wantsPagination(req.query)) validateQuery(req.query, { priority: 'text', cowTag: 'text', status: ['active', 'resolved', 'all'] });

    let query = `
      SELECT
        ir.id,
        ir.cow_tag,
        ir.cow_id,
        ir.calf_id,
        ir.calf_tag,
        ir.issue_type,
        ir.issue_name,
        ir.notes,
        ir.treatment_given,
        ir.priority,
        ir.immediate_action_required,
        ir.description,
        ir.created_at,
        ir.is_active,
        ir.admin_id
      FROM issues_reports ir
      WHERE ir.admin_id = $1
    `;

    const params = [adminId];
    let paramIndex = 2;

    if (priority) {
      // case-insensitive: data stores "High"/"Critical", clients send any case
      query += ` AND LOWER(ir.priority) = LOWER($${paramIndex})`;
      params.push(priority);
      paramIndex++;
    }
    if (cowTag) {
      query += ` AND ir.cow_tag = $${paramIndex}`;
      params.push(cowTag);
      paramIndex++;
    }
    const conds = [];
    // status=active|resolved — same rule as the app (NULL is_active = active)
    const st = String(req.query.status || '').toLowerCase();
    if (st === 'active') conds.push('COALESCE(ir.is_active, true) = true');
    else if (st === 'resolved') conds.push('ir.is_active = false');
    addSearch(conds, params, ['ir.cow_tag', 'ir.calf_tag', 'ir.issue_type', 'ir.issue_name', 'ir.description'], req.query.search);
    addDateRange(conds, params, 'ir.created_at::date', req.query);
    if (conds.length) query += ' AND ' + conds.join(' AND ');

    const sort = parseSort(req.query, ['created_at', 'priority', 'cow_tag'], 'created_at');
    const result = await runPaginatedQuery(client, { baseSql: query, params, sort, pg });
    // Herd-wide tiles (independent of the list filters) — not repeated on cursor pages
    const summary = pg.cursor ? undefined : (await client.query(
      `SELECT COUNT(*)::int AS total_count,
              COUNT(*) FILTER (WHERE COALESCE(is_active, true))::int AS active_count,
              COUNT(*) FILTER (WHERE LOWER(priority) = 'critical')::int AS critical_count
         FROM issues_reports WHERE admin_id = $1`, [adminId])).rows[0];

    res.json({
      success: true,
      summary,
      data: result.rows,
      pagination: {
        ...result.pagination,
        // legacy keys kept; `total` was previously the page size — now the real total
        limit: result.pagination.current_limit,
        offset: result.pagination.current_offset,
        total: result.pagination.total_records,
      }
    });
  } catch (error) {
    if (isPaginationError(error)) return sendPaginationError(res, error);
    console.error("GET /api/healthissue error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch health issues" });
  }
  finally {
    if (client) client.release();
  }
});

// ============================================================================
// GET single health issue by ID (for clicking on a specific report)
// ============================================================================
// Get single health issue by ID
app.get("/api/healthissue/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;

    const uuidRegex = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
    if (!uuidRegex.test(id)) {
      return res.status(400).json({ success: false, message: "Invalid issue ID format" });
    }

    const result = await client.query(`
      SELECT
        id, cow_tag, cow_id, calf_id, calf_tag,
        issue_type, issue_name, notes, treatment_given,
        priority, immediate_action_required, description,
        created_at, is_active, admin_id
      FROM issues_reports
      WHERE id = $1 AND admin_id = $2
    `, [id, adminId]);

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Health issue not found" });
    }

    res.json({ success: true, data: result.rows[0] });
  } catch (err) {
    console.error("GET /api/healthissue/:id error:", err);
    res.status(500).json({ success: false, message: "Failed to fetch issue" });
  }
  finally {
    if (client) client.release();
  }
});
// Update treatment record
app.put("/api/treatments/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const {
      treatmentType,
      medicationName,
      diagnosis,
      dosage,
      route,
      frequency,
      duration,
      treatmentDate,
      treatmentTime,
      requiresFollowup,
      nextTreatmentDate,
      followupInstructions,
      notes,
    } = req.body;

    const result = await client.query(
      `
      UPDATE treatments
      SET
        treatment_type = COALESCE($1, treatment_type),
        medication_name = COALESCE($2, medication_name),
        diagnosis = COALESCE($3, diagnosis),
        dosage = COALESCE($4, dosage),
        administration_route = COALESCE($5, administration_route),
        frequency = COALESCE($6, frequency),
        duration = COALESCE($7, duration),
        treatment_date = COALESCE($8, treatment_date),
        treatment_time = COALESCE($9, treatment_time),
        requires_followup = COALESCE($10, requires_followup),
        next_treatment_date = COALESCE($11, next_treatment_date),
        followup_instructions = COALESCE($12, followup_instructions),
        notes = COALESCE($13, notes),
        updated_at = CURRENT_TIMESTAMP
      WHERE id = $14 AND admin_id = $15
      RETURNING *
      `,
      [
        treatmentType,
        medicationName,
        diagnosis,
        dosage,
        route,
        frequency,
        duration,
        treatmentDate,
        treatmentTime,
        requiresFollowup,
        nextTreatmentDate,
        followupInstructions,
        notes,
        id,
        req.admin_id
      ]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Treatment not found"
      });
    }

    res.json({
      success: true,
      message: "Treatment updated successfully",
      data: result.rows[0]
    });

  } catch (err) {
    console.error("Update treatment error:", err);
    res.status(500).json({
      success: false,
      message: "Failed to update treatment"
    });
  }
  finally {
    if (client) client.release();
  }
});

// DELETE staff member by ID
app.delete("/api/staff/:id", verifyToken, async (req, res) => {
  let farmClient;
  try {
    const { id } = req.params;
    // Primary: delete from farm schema
    farmClient = await getClientDb(req.schema_name);
    const result = await farmClient.query(
      "DELETE FROM staff_users WHERE id = $1 AND admin_id = $2 RETURNING id",
      [id, req.admin_id]
    );
    if (result.rowCount === 0) {
      return res.status(404).json({ message: "Staff member not found" });
    }
    // Sync: delete from public auth index
    await pool.query(
      "DELETE FROM public.staff_users WHERE id = $1 AND admin_id = $2",
      [id, req.admin_id]
    );
    res.status(200).json({ success: true, message: "Staff deleted successfully" });
  } catch (error) {
    console.error("Delete staff error:", error);
    res.status(500).json({ message: "Server error" });
  } finally {
    if (farmClient) farmClient.release();
  }
});

/* =======================
   FEED CONSUMPTION API
======================= */
app.post("/api/feed", verifyToken, async (req, res) => {
  const {
    blockId,
    cowId,
    calfId,
    sameFeedForAll,
    date,
    dynamicFeeds = [],

    // ── static feed fields ───────────────────────────────────────────────
    morning_dry_grass = 0,
    evening_dry_grass = 0,

    morning_green_grass = 0,
    evening_green_grass = 0,

    morning_rm = 0,
    evening_rm = 0,

    morning_maize = 0,
    evening_maize = 0,

    morning_protein = 0,
    evening_protein = 0,

    morning_oil_cakes = 0,
    evening_oil_cakes = 0,

    morning_mineral = 0,
    evening_mineral = 0,

    morning_salts = 0,
    evening_salts = 0,

    // ── supplements ──────────────────────────────────────────────────────
    calcium = 0,
    magnesium = 0,
    jaggery = 0,
    mustard_oil = 0,
  } = req.body;

  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query("BEGIN");

    // ─────────────────────────────────────────────────────────────────────
    // Resolve affected animals
    // ─────────────────────────────────────────────────────────────────────

    let cows = [];
    let calves = [];

    if (sameFeedForAll) {
      if (!blockId) {
        throw new Error("blockId required");
      }

      // cows
      const cowResult = await client.query(
        `SELECT id
         FROM cows
         WHERE block_id = $1
         AND admin_id = $2`,
        [blockId, adminId]
      );

      cows = cowResult.rows.map((c) => c.id);

      // calves
      const calfResult = await client.query(
        `SELECT id
         FROM calves
         WHERE block_id = $1
         AND admin_id = $2`,
        [blockId, adminId]
      );

      calves = calfResult.rows.map((c) => c.id);

      if (cows.length === 0 && calves.length === 0) {
        throw new Error("No animals found in block");
      }

    } else {

      // Individual cow
      if (cowId) {
        const cowResult = await client.query(
          `SELECT id
           FROM cows
           WHERE id = $1
           AND admin_id = $2`,
          [cowId, adminId]
        );

        if (cowResult.rowCount === 0) {
          throw new Error("Cow not found");
        }

        cows = [cowId];
      }

      // Individual calf
      if (calfId) {
        const calfResult = await client.query(
          `SELECT id
           FROM calves
           WHERE id = $1
           AND admin_id = $2`,
          [calfId, adminId]
        );

        if (calfResult.rowCount === 0) {
          throw new Error("Calf not found");
        }

        calves = [calfId];
      }

      if (!cowId && !calfId) {
        throw new Error("cowId or calfId required");
      }
    }

    const totalAnimals = cows.length + calves.length;

    // ─────────────────────────────────────────────────────────────────────
    // Insert main feed entry
    // ─────────────────────────────────────────────────────────────────────

    const feedEntryResult = await client.query(
      `
      INSERT INTO feed_consumption_entries (
        block_id,
        cow_id,
        calf_id,
        same_feed_for_all,
        entry_date,

        morning_dry_grass,
        evening_dry_grass,

        morning_green_grass,
        evening_green_grass,

        morning_rm,
        evening_rm,

        morning_maize,
        evening_maize,

        morning_protein,
        evening_protein,

        morning_oil_cakes,
        evening_oil_cakes,

        morning_mineral,
        evening_mineral,

        morning_salts,
        evening_salts,

        calcium,
        magnesium,
        jaggery,
        mustard_oil,

        admin_id
      )
      VALUES (
        $1,  $2,  $3,  $4,  $5,
        $6,  $7,  $8,  $9,  $10,
        $11, $12, $13, $14, $15,
        $16, $17, $18, $19, $20,
        $21, $22, $23, $24, $25,
        $26
      )
      RETURNING id
      `,
      [
        blockId,

        sameFeedForAll ? null : (cowId || null),
        sameFeedForAll ? null : (calfId || null),

        sameFeedForAll,
        date,

        Number(morning_dry_grass) || 0,
        Number(evening_dry_grass) || 0,

        Number(morning_green_grass) || 0,
        Number(evening_green_grass) || 0,

        Number(morning_rm) || 0,
        Number(evening_rm) || 0,

        Number(morning_maize) || 0,
        Number(evening_maize) || 0,

        Number(morning_protein) || 0,
        Number(evening_protein) || 0,

        Number(morning_oil_cakes) || 0,
        Number(evening_oil_cakes) || 0,

        Number(morning_mineral) || 0,
        Number(evening_mineral) || 0,

        Number(morning_salts) || 0,
        Number(evening_salts) || 0,

        Number(calcium) || 0,
        Number(magnesium) || 0,
        Number(jaggery) || 0,
        Number(mustard_oil) || 0,

        adminId,
      ]
    );

    const feedEntryId = feedEntryResult.rows[0].id;

    // ─────────────────────────────────────────────────────────────────────
    // Dynamic inventory feed handling
    // ─────────────────────────────────────────────────────────────────────

    if (dynamicFeeds && dynamicFeeds.length > 0) {

      for (const item of dynamicFeeds) {

        const morning = Number(item.morning || 0);
        const evening = Number(item.evening || 0);

        if (morning <= 0 && evening <= 0) {
          continue;
        }

        const totalPerAnimal = morning + evening;
        const totalDeduction = totalPerAnimal * totalAnimals;

        // Deduct inventory stock
        await client.query(
          `
          UPDATE inventory_items
          SET current_stock = current_stock - $1,
              last_updated = NOW()
          WHERE id = $2
          AND admin_id = $3
          `,
          [totalDeduction, item.inventoryItemId, adminId]
        );

        // Inventory transaction
        await client.query(
          `
          INSERT INTO inventory_transactions (
            inventory_item_id,
            transaction_type,
            quantity,
            reason,
            admin_id
          )
          VALUES (
            $1,
            'Out',
            $2,
            'Feed Consumption',
            $3
          )
          `,
          [
            item.inventoryItemId,
            totalDeduction,
            adminId,
          ]
        );

        // Feed item rows for every cow and calf: one statement each (was one
        // INSERT per animal — PERFORMANCE_AUDIT.md P0-2). Same rows and values;
        // the FKs still reject an animal that is not in this farm.
        for (const [col, ids] of [['cow_id', cows], ['calf_id', calves]]) {
          if (!ids.length) continue;
          await client.query(
            `INSERT INTO feed_item_entries (
               feed_entry_id, inventory_item_id, morning_quantity, evening_quantity, admin_id, ${col}
             )
             SELECT $1, $2, $3, $4, $5, a.id
               FROM unnest($6::uuid[]) WITH ORDINALITY AS a(id, n)
              ORDER BY a.n`,
            [feedEntryId, item.inventoryItemId, morning, evening, adminId, ids]
          );
        }
      }
    }

    await client.query("COMMIT");

    res.status(201).json({
      success: true,
      animalsAffected: totalAnimals,
      cowsAffected: cows.length,
      calvesAffected: calves.length,
    });

  } catch (err) {

    await client.query("ROLLBACK");

    console.error("Feed Error:", err);

    res.status(500).json({
      success: false,
      error: err.message,
    });

  } finally {
    if (client) client.release();
  }
});
app.get("/api/feed", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const pg = parsePagination(req.query);
    if (pg.enabled) {
      validateQuery(req.query, { block_id: 'uuid', cow_id: 'uuid' });
      const conds = ['admin_id = $1'];
      const params = [adminId];
      if (req.query.block_id) { params.push(req.query.block_id); conds.push(`block_id = $${params.length}::uuid`); }
      if (req.query.cow_id) { params.push(req.query.cow_id); conds.push(`cow_id = $${params.length}::uuid`); }
      addDateRange(conds, params, 'entry_date', req.query);
      const sort = parseSort(req.query, ['entry_date', 'created_at'], 'entry_date');
      return sendPage(res, await runPaginatedQuery(client, {
        baseSql: `SELECT * FROM feed_consumption_entries WHERE ${conds.join(' AND ')}`, params, sort, pg }));
    }
    const result = await client.query(
      `SELECT *
       FROM feed_consumption_entries
       WHERE admin_id = $1
       ORDER BY entry_date DESC`,
      [adminId]
    );
    res.json(result.rows);
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error("Feed Fetch Error:", err);
    res.status(500).json({ error: "Failed to fetch feed entries" });
  }
  finally {
    if (client) client.release();
  }
});
// GET /api/cows/:cowId/feed
app.get("/api/cows/:cowId/feed", verifyToken, async (req, res) => {
  const { cowId } = req.params;
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { pathIds: [req.params.cowId], sql: `SELECT fce.id, fce.entry_date, COALESCE(json_agg(json_build_object('id', fie.id, 'feed_name', ii.name, 'morning_quantity', COALESCE(fie.morning_quantity, 0), 'evening_quantity', COALESCE(fie.evening_quantity, 0), 'unit', COALESCE(ii.unit, 'kg'))) FILTER (WHERE fie.id IS NOT NULL), '[]'::json) as items FROM feed_consumption_entries fce LEFT JOIN feed_item_entries fie ON fie.feed_entry_id = fce.id LEFT JOIN inventory_items ii ON ii.id = fie.inventory_item_id WHERE (fce.cow_id = $1 OR (fce.same_feed_for_all = true AND fce.block_id IN (SELECT block_id FROM cows WHERE id = $1 AND admin_id = $2))) AND fce.admin_id = $2 GROUP BY fce.id, fce.entry_date`, params: [req.params.cowId, req.admin_id], sort: ['entry_date'], date: 'entry_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT
         fce.id, fce.entry_date,
         COALESCE(
           json_agg(
             json_build_object(
               'id', fie.id,
               'feed_name', ii.name,
               'morning_quantity', COALESCE(fie.morning_quantity, 0),
               'evening_quantity', COALESCE(fie.evening_quantity, 0),
               'unit', COALESCE(ii.unit, 'kg')
             )
           ) FILTER (WHERE fie.id IS NOT NULL),
           '[]'::json
         ) as items
       FROM feed_consumption_entries fce
       LEFT JOIN feed_item_entries fie ON fie.feed_entry_id = fce.id
       LEFT JOIN inventory_items ii ON ii.id = fie.inventory_item_id
       WHERE (fce.cow_id = $1 OR (fce.same_feed_for_all = true AND fce.block_id IN (SELECT block_id FROM cows WHERE id = $1 AND admin_id = $2)))
         AND fce.admin_id = $2
       GROUP BY fce.id, fce.entry_date
       ORDER BY fce.entry_date DESC`,
      [cowId, adminId]
    );
    res.json(result.rows);
  } catch (err) {
    console.error("Cow Feed Error:", err);
    res.status(500).json({ error: "Failed to fetch cow feed data" });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/blocks/:blockId/feed", verifyToken, async (req, res) => {
  const { blockId } = req.params;
  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { pathIds: [req.params.blockId], sql: `SELECT * FROM feed_consumption_entries WHERE block_id = $1 AND admin_id = $2`, params: [req.params.blockId, req.admin_id], sort: ['entry_date', 'created_at'], date: 'entry_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT *
       FROM feed_consumption_entries
       WHERE block_id = $1 AND admin_id = $2
       ORDER BY entry_date DESC`,
      [blockId, adminId]
    );

    res.json(result.rows);
  } catch (err) {
    console.error("Block Feed Error:", err);
    res.status(500).json({ error: "Failed to fetch block feed data" });
  }
  finally {
    if (client) client.release();
  }
});
app.put("/api/feed/:id", verifyToken, async (req, res) => {
  const { id } = req.params;
  const { date } = req.body;
  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `UPDATE feed_consumption_entries
       SET entry_date = $1,
           updated_at = NOW()
       WHERE id = $2 AND admin_id = $3
       RETURNING *`,
      [date, id, adminId]
    );

    if (result.rowCount === 0) {
      return res.status(404).json({ error: "Feed entry not found" });
    }

    res.json(result.rows[0]);
  } catch (err) {
    console.error("Feed Update Error:", err);
    res.status(500).json({ error: "Failed to update feed entry" });
  }
  finally {
    if (client) client.release();
  }
});
app.delete("/api/feed/:id", verifyToken, async (req, res) => {
  const { id } = req.params;
  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `DELETE FROM feed_consumption_entries
       WHERE id = $1 AND admin_id = $2`,
      [id, adminId]
    );

    if (result.rowCount === 0) {
      return res.status(404).json({ error: "Feed entry not found" });
    }

    res.json({ success: true });
  } catch (err) {
    console.error("Feed Delete Error:", err);
    res.status(500).json({ error: "Failed to delete feed entry" });
  }
  finally {
    if (client) client.release();
  }
});
app.get("/api/feed-items", verifyToken, async (req, res) => {
  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `SELECT id, name, category, unit
       FROM inventory_items
       WHERE admin_id = $1
       AND category IN ('Feed', 'Supplement')
       ORDER BY name ASC`,
      [adminId]
    );

    res.json({
      success: true,
      items: result.rows
    });

  } catch (err) {
    console.error("Feed Items Fetch Error:", err);
    res.status(500).json({
      success: false,
      error: "Failed to fetch feed items"
    });
  }
  finally {
    if (client) client.release();
  }
});

// ============================================================================
// ADDITIONAL STAFF APIs
// ============================================================================
app.post("/api/staff", verifyToken, async (req, res) => {
  let farmClient;
  try {
    let { email, username, password, role } = req.body;

    if (!email || !username || !password) {
      return res.status(400).json({ message: "All fields are required" });
    }
    if (req.userRole === "staff") {
      return res.status(403).json({ message: "Access denied. Staff cannot create users" });
    }
    if (!role || !["admin", "staff"].includes(role)) {
      return res.status(400).json({ message: "Role must be 'admin' or 'staff'" });
    }

    email = email.trim().toLowerCase();
    username = username.trim().toLowerCase();

    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(email)) {
      return res.status(400).json({ message: "Invalid email format" });
    }

    // Connect to farm schema (primary storage for this farm's staff)
    farmClient = await getClientDb(req.schema_name);

    // Duplicate check in farm schema
    const existing = await farmClient.query(
      `SELECT id FROM staff_users
       WHERE (LOWER(email) = $1 OR LOWER(username) = $2) AND admin_id = $3`,
      [email, username, req.admin_id]
    );
    if (existing.rows.length > 0) {
      return res.status(409).json({ message: "Staff with this email or username already exists" });
    }

    const passwordHash = await bcrypt.hash(password, 10);

    // INSERT into farm schema (primary — displayed in management UI)
    const result = await farmClient.query(
      `INSERT INTO staff_users (email, username, password_hash, role, admin_id)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id, email, username, role, is_active, created_at, updated_at`,
      [email, username, passwordHash, role, req.admin_id]
    );
    const newUser = result.rows[0];

    // Sync to public.staff_users (auth index — login uses this for fast lookup)
    await pool.query(
      `INSERT INTO public.staff_users (id, email, username, password_hash, role, admin_id, is_active, created_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       ON CONFLICT (email, admin_id) DO UPDATE SET
         id           = EXCLUDED.id,
         username     = EXCLUDED.username,
         password_hash= EXCLUDED.password_hash,
         role         = EXCLUDED.role,
         updated_at   = CURRENT_TIMESTAMP`,
      [newUser.id, email, username, passwordHash, role, req.admin_id,
       newUser.is_active ?? true, newUser.created_at ?? new Date()]
    );

    res.status(201).json({ success: true, data: newUser });

  } catch (error) {
    console.error("Add staff error:", error);
    if (error.code === "23505") {
      return res.status(409).json({ message: "Staff with this email or username already exists" });
    }
    res.status(500).json({ message: "Server error" });
  } finally {
    if (farmClient) farmClient.release();
  }
});

// ============================================================================
// LICENSE ACCEPTANCE API
// ============================================================================
app.post('/api/license/accept', verifyToken, async (req, res) => {
  const { userId, acceptedAt } = req.body;

  try {
    await pool.query(
      `INSERT INTO license_acceptance (user_id, accepted_at)
       VALUES ($1, $2)
       ON CONFLICT DO NOTHING`,
      [userId, acceptedAt || new Date()]
    );

    res.status(200).json({ success: true, message: "License accepted successfully" });
  } catch (err) {
    console.error("License accept error:", err.message);
    res.status(500).json({ success: false, message: "Failed to record license acceptance" });
  }
});

/* ================================
   GET ALL ISSUES REPORTS
   GET /api/issues
================================ */
app.get("/api/issues", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const pg = parsePagination(req.query);
    if (pg.enabled) {
      validateQuery(req.query, { priority: 'text' });
      const conds = ['i.admin_id = $1'];
      const params = [req.admin_id];
      if (req.query.priority) { params.push(req.query.priority); conds.push(`i.priority = $${params.length}`); }
      addSearch(conds, params, ['i.cow_tag', 'i.calf_tag', 'i.issue_type', 'i.issue_name', 'i.description'], req.query.search);
      addDateRange(conds, params, 'i.created_at::date', req.query);
      const sort = parseSort(req.query, ['created_at', 'priority', 'cow_tag'], 'created_at');
      const result = await runPaginatedQuery(client, {
        baseSql: `SELECT i.* FROM issues_reports i WHERE ${conds.join(' AND ')}`, params, sort, pg });
      return sendPage(res, result, { count: result.rows.length });
    }
    const result = await client.query(
      `SELECT i.*
       FROM issues_reports i
       WHERE i.admin_id = $1
       ORDER BY i.created_at DESC`,
      [req.admin_id]
    );
    res.json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error("Error fetching issues:", err);
    res.status(500).json({
      success: false,
      message: "Failed to fetch issues"
    });
  }
  finally {
    if (client) client.release();
  }
});
/* ================================
   GET ISSUE BY ID
   GET /api/issues/:id
================================ */
app.get("/api/issues/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const result = await client.query(
      `SELECT i.*
       FROM issues_reports i
       WHERE i.id = $1 AND i.admin_id = $2`,
      [id, req.admin_id]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Issue not found"
      });
    }
    res.json({
      success: true,
      data: result.rows[0]
    });
  } catch (err) {
    console.error("Error fetching issue:", err);
    res.status(500).json({
      success: false,
      message: "Failed to fetch issue"
    });
  }
  finally {
    if (client) client.release();
  }
});
/* ================================
   RESOLVE ISSUE (PATCH)
   PATCH /api/issues/:id/resolve
================================ */
app.patch("/api/issues/:id/resolve", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const { resolution, resolvedBy } = req.body;

    // You might want to add a 'resolved' column to your issues_reports table
    // For now, we'll just return success
    // To add the column, run:
    // ALTER TABLE issues_reports ADD COLUMN resolved boolean DEFAULT false;
    // ALTER TABLE issues_reports ADD COLUMN resolved_date timestamp;
    // ALTER TABLE issues_reports ADD COLUMN resolution text;
    // ALTER TABLE issues_reports ADD COLUMN resolved_by varchar(100);

    const result = await client.query(
      `UPDATE issues_reports
       SET resolved = true,
           resolved_date = CURRENT_TIMESTAMP,
           resolution = COALESCE($1, resolution),
           resolved_by = COALESCE($2, resolved_by)
       WHERE id = $3 AND admin_id = $4
       RETURNING *`,
      [resolution || null, resolvedBy || null, id, req.admin_id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Issue not found"
      });
    }

    res.json({
      success: true,
      message: "Issue resolved successfully",
      data: result.rows[0]
    });

  } catch (err) {
    console.error("Error resolving issue:", err);
    res.status(500).json({
      success: false,
      message: "Failed to resolve issue",
      error: err.message
    });
  }
  finally {
    if (client) client.release();
  }
});

/* ================================
   DELETE ISSUE
   DELETE /api/issues/:id
================================ */
app.delete("/api/issues/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;

    const adminId = req.admin_id;
    const result = await client.query(
      "DELETE FROM issues_reports WHERE id = $1 AND admin_id = $2 RETURNING id",
      [id, adminId]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Issue not found or access denied"
      });
    }

    res.json({
      success: true,
      message: "Issue deleted successfully"
    });

  } catch (err) {
    console.error("Error deleting issue:", err);
    res.status(500).json({
      success: false,
      message: "Failed to delete issue"
    });
  }
  finally {
    if (client) client.release();
  }
});


const MILK_REPORT_DETAIL_CAP = 1000;
// Detail-row cap for the other period reports (vaccinations, calf vaccinations,
// inventory). Totals/summaries are computed in SQL over the whole period, so they
// stay exact; the complete rows are available through /api/exports.
const REPORT_DETAIL_CAP = Math.max(100, parseInt(process.env.REPORT_DETAIL_CAP, 10) || 1000);
app.get("/api/reports/milk", verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  const { filter = "month", startDate, endDate } = req.query;
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);

    // Build date condition
    let dateCondition = "";
    let params = [adminId];
    if (filter === "day") {
      dateCondition = "m.entry_date = CURRENT_DATE";
    } else if (filter === "week") {
      dateCondition = "m.entry_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "custom" && startDate && endDate) {
      dateCondition = "m.entry_date BETWEEN $2 AND $3";
      params = [adminId, startDate, endDate];
    } else {
      dateCondition = "m.entry_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    const useSummary = milkSummary.ready(req.schema_name);
    const DETAIL_COLS = `
        ROUND(SUM(COALESCE(m.morning_milk,0)),2) AS morning,
        ROUND(SUM(COALESCE(m.midday_milk,0)),2) AS midday,
        ROUND(SUM(COALESCE(m.evening_milk,0)),2) AS evening,
        ROUND(SUM(COALESCE(m.morning_milk,0)+COALESCE(m.midday_milk,0)+COALESCE(m.evening_milk,0)),2) AS total_milk,
        ROUND(AVG(m.fat_pct),2) AS avg_fat,
        ROUND(AVG(m.protein_pct),2) AS avg_protein,
        ROUND(AVG(m.scc),0) AS avg_scc`;

    // 1. Per-cow daily data
    // P4: per-cow detail is capped to the most recent rows (a year on a large
    // farm is millions of rows); the full detail is available as a Milk export.
    // Totals below come from SQL over the whole period, so they stay exact.
    let detailRaw, sumRow;
    if (useSummary) {
      // Fast path (same rows, same order as the query in the else-branch):
      // newest days first from milk_daily_summary, then per day only the first
      // N cows by tag (cows index (admin_id, tag_number) → milk index (cow_id,
      // entry_date)), instead of joining and sorting every entry of the period.
      // A day's group count is ≤ its cow_count, so the loop fetches more days
      // only while rows are still missing. 100k cows, month: 699 ms → 18 ms.
      const sDate = dateCondition.replace(/m\./g, '');
      const { rows: days } = await client.query(
        `SELECT entry_date::text AS d, cow_count FROM milk_daily_summary
          WHERE ${sDate} AND admin_id = $1 AND rows_n > 0 ORDER BY entry_date DESC`, params);
      const want = MILK_REPORT_DETAIL_CAP + 1;
      detailRaw = [];
      for (let i = 0; detailRaw.length < want && i < days.length; ) {
        const need = want - detailRaw.length;
        const batch = [];
        let cowsInBatch = 0;
        while (i < days.length && (batch.length === 0 || cowsInBatch < need)) { batch.push(days[i].d); cowsInBatch += days[i].cow_count; i++; }
        const r = await client.query(`
          SELECT x.* FROM unnest($2::date[]) AS d(entry_date)
          CROSS JOIN LATERAL (
            SELECT d.entry_date::text AS date, c.tag_number AS cow_name, b.block_name, ${DETAIL_COLS}
            FROM cows c
            JOIN milk_production_entries m ON m.cow_id = c.id AND m.entry_date = d.entry_date AND m.admin_id = $1
            LEFT JOIN blocks b ON b.id = c.block_id
            WHERE c.admin_id = $1
            GROUP BY c.tag_number, b.block_name
            ORDER BY c.tag_number
            LIMIT $3
          ) x
          ORDER BY x.date DESC, x.cow_name
          LIMIT $3`, [adminId, batch, need]);
        detailRaw.push(...r.rows);
      }
      // Totals: exact sums from the daily summary minus entries without a cow (the
      // original JOIN cows excludes those; normally none). 100k cows: 617 ms → <1 ms.
      const { rows: [t] } = await client.query(`
        WITH s AS (
          SELECT COALESCE(SUM(morning_sum + midday_sum + evening_sum),0) AS t,
                 COALESCE(SUM(morning_sum),0) AS mo, COALESCE(SUM(evening_sum),0) AS ev
          FROM milk_daily_summary WHERE ${sDate} AND admin_id = $1),
        nc AS (
          SELECT COALESCE(SUM(COALESCE(m.morning_milk,0)+COALESCE(m.midday_milk,0)+COALESCE(m.evening_milk,0)),0) AS t,
                 COALESCE(SUM(COALESCE(m.morning_milk,0)),0) AS mo, COALESCE(SUM(COALESCE(m.evening_milk,0)),0) AS ev
          FROM milk_production_entries m WHERE m.cow_id IS NULL AND ${dateCondition} AND m.admin_id = $1)
        SELECT s.t - nc.t AS total_milk, s.mo - nc.mo AS morning, s.ev - nc.ev AS evening FROM s, nc`, params);
      // Distinct cows over the period, exact:
      //  • one day of entries → that day's cow_count (milk_daily_summary);
      //  • one whole month of entries → that month's cow_count (milk_month_summary);
      //  • otherwise a semi-join of cows against the period's entries. Measured under
      //    50 concurrent requests (100k cows, 7 days), this EXISTS form gave the most
      //    throughput: 6.9 q/s vs 4.2 (LATERAL … LIMIT 1) and 4.0 (COUNT(DISTINCT)).
      let activeCows = null;
      if (days.length <= 1) activeCows = days.length ? days[0].cow_count : 0;
      else {
        // All entry days of the period in ONE month, and the period holds every entry
        // day of that month → the month's exact distinct count (milk_month_summary).
        // Covers the default "this month" report and weeks inside one month.
        const month = days[0].d.slice(0, 7);
        if (days.every(x => x.d.slice(0, 7) === month)) {
          const { rows: [m] } = await client.query(`
            SELECT ms.cow_count,
                   (SELECT COUNT(*)::int FROM milk_daily_summary
                     WHERE admin_id = $1 AND rows_n > 0
                       AND entry_date >= $2::date AND entry_date < ($2::date + interval '1 month')::date) AS month_days
            FROM milk_month_summary ms WHERE ms.admin_id = $1 AND ms.month = $2::date`, [adminId, `${month}-01`]);
          if (m && m.month_days === days.length) activeCows = m.cow_count;
        }
      }
      if (activeCows === null) {
        const a = await client.query(`
          SELECT COUNT(*)::int AS n FROM cows c
          WHERE EXISTS (SELECT 1 FROM milk_production_entries m
                        WHERE m.cow_id = c.id AND ${dateCondition} AND m.admin_id = $1)`, params);
        activeCows = a.rows[0].n;
      }
      sumRow = { ...t, active_cows: activeCows };
    } else {
      const dataRes = await client.query(`
        SELECT
          m.entry_date::text AS date,
          c.tag_number AS cow_name,
          b.block_name, ${DETAIL_COLS}
        FROM milk_production_entries m
        JOIN cows c ON c.id = m.cow_id
        LEFT JOIN blocks b ON b.id = c.block_id
        WHERE ${dateCondition} AND m.admin_id = $1
        GROUP BY m.entry_date, c.tag_number, b.block_name
        ORDER BY m.entry_date DESC, c.tag_number
        LIMIT ${MILK_REPORT_DETAIL_CAP + 1}
      `, params);
      detailRaw = dataRes.rows;
      const sumRes = await client.query(`
        SELECT COALESCE(SUM(COALESCE(m.morning_milk,0)+COALESCE(m.midday_milk,0)+COALESCE(m.evening_milk,0)),0) AS total_milk,
               COALESCE(SUM(COALESCE(m.morning_milk,0)),0) AS morning, COALESCE(SUM(COALESCE(m.evening_milk,0)),0) AS evening,
               COUNT(DISTINCT m.cow_id) AS active_cows
        FROM milk_production_entries m JOIN cows c ON c.id = m.cow_id
        WHERE ${dateCondition} AND m.admin_id = $1`, params);
      sumRow = sumRes.rows[0];
    }
    const detailTruncated = detailRaw.length > MILK_REPORT_DETAIL_CAP;
    const detailRows = detailRaw.slice(0, MILK_REPORT_DETAIL_CAP).reverse();

    // 2. Daily totals for chart
    const dailyQ = useSummary
      // daily summary (D1); cow_count cast to bigint to keep the original (string) JSON type
      ? `SELECT entry_date::text AS date,
                ROUND(morning_sum + midday_sum + evening_sum, 2) AS total,
                cow_count::bigint AS cow_count
         FROM milk_daily_summary
         WHERE ${dateCondition.replace(/m\./g, '')} AND admin_id = $1 AND rows_n > 0
         ORDER BY entry_date ASC`
      : `
      SELECT
        entry_date::text AS date,
        ROUND(SUM(COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0)),2) AS total,
        COUNT(DISTINCT cow_id) AS cow_count
      FROM milk_production_entries
      WHERE ${dateCondition.replace(/m\./g, '')} AND admin_id = $1
      GROUP BY entry_date ORDER BY entry_date ASC
    `;
    const dailyRes = await client.query(dailyQ, params);

    // 3. Rolling 30-day average for forecast baseline
    const forecastBaseQ = `
      SELECT
        ROUND(AVG(daily_total),2) AS avg_daily,
        ROUND(STDDEV(daily_total),2) AS stddev_daily
      FROM (${useSummary
        ? `SELECT entry_date, morning_sum + midday_sum + evening_sum AS daily_total
           FROM milk_daily_summary
           WHERE admin_id=$1 AND rows_n > 0 AND entry_date >= CURRENT_DATE - INTERVAL '30 days'`
        : `
        SELECT entry_date, SUM(COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0)) AS daily_total
        FROM milk_production_entries
        WHERE admin_id=$1 AND entry_date >= CURRENT_DATE - INTERVAL '30 days'
        GROUP BY entry_date`}
      ) t
    `;
    const fbRes = await client.query(forecastBaseQ, [adminId]);
    const avgDaily = parseFloat(fbRes.rows[0]?.avg_daily) || 0;
    const stdDev   = parseFloat(fbRes.rows[0]?.stddev_daily) || 0;

    // Build 14-day forecast (±5% trend)
    const forecast = [];
    for (let d = 1; d <= 14; d++) {
      const dt = new Date();
      dt.setDate(dt.getDate() + d);
      const trend = 1 + (d * 0.002); // +0.2% per day — conservative growth assumption
      forecast.push({
        date: dt.toISOString().split('T')[0],
        predicted: Math.round(avgDaily * trend * 100) / 100,
        lower: Math.round(Math.max(0, avgDaily * trend - stdDev) * 100) / 100,
        upper: Math.round((avgDaily * trend + stdDev) * 100) / 100,
        is_forecast: true
      });
    }

    // Summary
    const totalMilk    = Number(sumRow.total_milk);
    const totalMorning = Number(sumRow.morning);
    const totalEvening = Number(sumRow.evening);
    const activeCowCount = Number(sumRow.active_cows);
    const days = Math.max(dailyRes.rows.length, 1);

    res.json({
      success: true,
      filter,
      summary: {
        total_milk:     Math.round(totalMilk * 100) / 100,
        total_morning:  Math.round(totalMorning * 100) / 100,
        total_evening:  Math.round(totalEvening * 100) / 100,
        avg_daily_milk: Math.round((totalMilk / days) * 100) / 100,
        active_cows:    activeCowCount,
        forecast_avg_daily: avgDaily,
      },
      daily_data: dailyRes.rows,
      forecast,
      data: detailRows,
      detail_truncated: detailTruncated,
      detail_limit: MILK_REPORT_DETAIL_CAP,
    });
  } catch (err) {
    console.error("Milk Report Error:", err);
    res.status(500).json({ error: "Milk report failed", details: err.message });
  } finally {
    if (client) client.release();
  }
});
// POST /api/cows/convert-calve
app.post('/api/cows/convert-calves', verifySuperAdminToken, async (req, res) => {
  try {
    const today = new Date();
    const twoYearsAgo = new Date();
    twoYearsAgo.setFullYear(today.getFullYear() - 2);

    const result = await pool.query(
      `UPDATE cows
       SET status = 'Open', updated_at = CURRENT_TIMESTAMP
       WHERE status = 'Calf'
         AND birth_date IS NOT NULL
         AND birth_date <= $1
       RETURNING id, tag_number`,
      [twoYearsAgo]
    );

    res.json({
      message: `${result.rowCount} calves converted to cows`,
      updated: result.rows
    });
  } catch (err) {
    console.error('Error converting calves:', err);
    res.status(500).json({ error: 'Conversion failed' });
  }
});

app.get("/api/milk/all", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const admin_id = req.admin_id;
    const pg = parsePagination(req.query, { defaultLimit: 100 });
    if (pg.enabled) {
      validateQuery(req.query, { cow_id: 'uuid' });
      const conds = ['c.is_active = true', 'mpe.admin_id = $1'];
      const params = [admin_id];
      if (req.query.cow_id) { params.push(req.query.cow_id); conds.push(`mpe.cow_id = $${params.length}::uuid`); }
      addDateRange(conds, params, 'mpe.entry_date', req.query);
      addSearch(conds, params, ['c.tag_number', 'c.serial_number'], req.query.search);
      const sort = parseSort(req.query, ['entry_date', 'total_milk', 'tag_number'], 'entry_date');
      return sendPage(res, await runPaginatedQuery(client, {
        baseSql: `SELECT mpe.id, mpe.entry_date, mpe.morning_milk, mpe.evening_milk, mpe.total_milk,
                         c.id AS cow_id, c.tag_number, c.serial_number
                  FROM milk_production_entries mpe
                  JOIN cows c ON mpe.cow_id = c.id
                  WHERE ${conds.join(' AND ')}`,
        params, sort, pg }));
    }
    const result = await client.query(`
      SELECT
        mpe.id,
        mpe.entry_date,
        mpe.morning_milk,
        mpe.evening_milk,
        mpe.total_milk,
        c.id as cow_id,
        c.tag_number,
        c.serial_number
      FROM milk_production_entries mpe
      JOIN cows c ON mpe.cow_id = c.id
      WHERE c.is_active = true AND mpe.admin_id = $1
      ORDER BY mpe.entry_date DESC
    `, [admin_id]);

    res.status(200).json(result.rows);
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error(err);
    res.status(500).json({ error: "Failed to fetch all milk data" });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/reports/inventory", verifyToken, async (req, res) => {
  const { filter = "month", startDate, endDate } = req.query;
  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    // admin_id is always $1 — date params are $2/$3 only for custom
    let extraCondition = "";
    const params = [adminId];

    if (filter === "day") {
      extraCondition = "AND DATE(t.transaction_date) = CURRENT_DATE";
    } else if (filter === "week") {
      extraCondition = "AND t.transaction_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "year") {
      extraCondition = "AND t.transaction_date >= DATE_TRUNC('year', CURRENT_DATE)";
    } else if (filter === "custom" && startDate && endDate) {
      extraCondition = "AND DATE(t.transaction_date) BETWEEN $2::date AND $3::date";
      params.push(startDate, endDate);
    } else {
      // default: current month (covers "month" and any unexpected value)
      extraCondition = "AND t.transaction_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    const query = `
      SELECT
        DATE(t.transaction_date) AS date,
        i.name AS item_name,
        i.category,
        i.unit,
        SUM(CASE WHEN t.transaction_type = 'In' THEN t.quantity ELSE 0 END) AS total_in,
        SUM(CASE WHEN t.transaction_type = 'Out' THEN t.quantity ELSE 0 END) AS total_out,
        i.current_stock
      FROM inventory_transactions t
      JOIN inventory_items i ON t.inventory_item_id = i.id
      WHERE t.admin_id = $1
      ${extraCondition}
      GROUP BY DATE(t.transaction_date), i.name, i.category, i.unit, i.current_stock
      ORDER BY DATE(t.transaction_date) ASC, i.name ASC
      LIMIT ${REPORT_DETAIL_CAP + 1}
    `;

    const result = await client.query(query, params);
    const detailTruncated = result.rows.length > REPORT_DETAIL_CAP;
    if (detailTruncated) result.rows.length = REPORT_DETAIL_CAP;

    // ===== TOTALS ===== (SQL, whole period — exact even when the rows are capped)
    const tot = (await client.query(`
      SELECT COALESCE(SUM(CASE WHEN t.transaction_type = 'In' THEN t.quantity ELSE 0 END), 0) AS total_in,
             COALESCE(SUM(CASE WHEN t.transaction_type = 'Out' THEN t.quantity ELSE 0 END), 0) AS total_out,
             COUNT(DISTINCT (DATE(t.transaction_date), i.name, i.category, i.unit, i.current_stock))::int AS groups
      FROM inventory_transactions t
      JOIN inventory_items i ON t.inventory_item_id = i.id
      WHERE t.admin_id = $1
      ${extraCondition}`, params)).rows[0];
    const totalIn = Number(tot.total_in);
    const totalOut = Number(tot.total_out);

    res.json({
      summary: {
        total_in: totalIn,
        total_out: totalOut,
        net_movement: totalIn - totalOut,
      },
      data: result.rows,
      detail_truncated: detailTruncated,
      detail_limit: REPORT_DETAIL_CAP,
      detail_total: tot.groups,
    });

  } catch (err) {
    console.error("Inventory Report Error:", err);
    res.status(500).json({ error: "Inventory report failed" });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/reports/cows/block-summary", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;

    const result = await client.query(`
      SELECT
        b.id as block_id,
        b.block_name,
        b.block_type,
        b.capacity,
        COUNT(c.id) as total_cows,
        COUNT(CASE WHEN c.status = 'Healthy' THEN 1 END) as healthy_cows,
        COUNT(CASE WHEN c.status = 'Sick' THEN 1 END) as sick_cows
      FROM blocks b
      LEFT JOIN cows c
        ON b.id = c.block_id
        AND c.is_active = true
      WHERE b.admin_id = $1
      GROUP BY b.id, b.block_name, b.block_type, b.capacity
      ORDER BY b.block_name ASC
    `, [adminId]);

    res.json({
      summary: {
        total_blocks: result.rows.length,
        total_cows: result.rows.reduce((s, r) => s + Number(r.total_cows), 0),
      },
      data: result.rows
    });

  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Block report failed" });
  }
  finally {
    if (client) client.release();
  }
});
/* ======================================
   GET COWS BY BLOCK (Lightweight)
====================================== */
app.get("/api/reports/cows/block/:blockId", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { blockId } = req.params;

    const result = await client.query(`
      SELECT
        id,
        tag_number,
        breed,
        age,
        lactation_count,
        status,
        pregnancy_month,
        expected_delivery_date
      FROM cows
      WHERE block_id = $1
      AND is_active = true
      ORDER BY tag_number ASC
    `, [blockId]);

    res.json({
      success: true,
      count: result.rows.length,
      data: result.rows
    });

  } catch (err) {
    console.error("Cow detail report error:", err);
    res.status(500).json({ error: "Cow detail report failed" });
  }
  finally {
    if (client) client.release();
  }
});

/* ===================================
   VACCINATION REPORT (Day/Week/Month)
=================================== */
app.get("/api/reports/vaccinations", verifyToken, async (req, res) => {
  const { filter = "month" } = req.query;
  const adminId = req.admin_id;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    let dateCondition = "";
    if (filter === "day") {
      dateCondition = "DATE(v.scheduled_date) = CURRENT_DATE";
    } else if (filter === "week") {
      dateCondition = "v.scheduled_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "month") {
      dateCondition = "v.scheduled_date >= DATE_TRUNC('month', CURRENT_DATE)";
    } else {
      dateCondition = "v.scheduled_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    // 1. Detailed data (for the list)
    const listQuery = `
      SELECT
        DATE(v.scheduled_date) AS date,
        v.vaccine_name,
        v.disease,
        v.status,
        c.tag_number AS cow_tag,
        b.block_name,
        v.dosage,
        v.administrator
      FROM vaccinations v
      LEFT JOIN cows c ON v.cow_id = c.id
      LEFT JOIN blocks b ON v.block_id = b.id
      WHERE ${dateCondition} AND v.admin_id = $1
      ORDER BY DATE(v.scheduled_date) ASC, v.id ASC
      LIMIT ${REPORT_DETAIL_CAP + 1}
    `;
    const listResult = await client.query(listQuery, [adminId]);
    const detailTruncated = listResult.rows.length > REPORT_DETAIL_CAP;
    const data = listResult.rows.slice(0, REPORT_DETAIL_CAP);

    // 2. Daily aggregates for chart
    const dailyQuery = `
      SELECT
        DATE(v.scheduled_date) AS date,
        COUNT(*) AS count
      FROM vaccinations v
      WHERE ${dateCondition} AND v.admin_id = $1
      GROUP BY DATE(v.scheduled_date)
      ORDER BY date ASC
    `;
    const dailyResult = await client.query(dailyQuery, [adminId]);
    const daily_data = dailyResult.rows;

    // 3. Summary with status mapping — in SQL over the whole period (exact even
    //    when the detail list is capped). Same mapping as before.
    const sm = (await client.query(`
      SELECT COUNT(*)::int AS total,
             COUNT(*) FILTER (WHERE v.status IN ('Completed','Administered'))::int AS completed,
             COUNT(*) FILTER (WHERE v.status = 'Scheduled')::int AS scheduled,
             COUNT(*) FILTER (WHERE v.status = 'Missed')::int AS missed,
             COUNT(*) FILTER (WHERE v.status = 'Overdue')::int AS overdue
      FROM vaccinations v
      WHERE ${dateCondition} AND v.admin_id = $1`, [adminId])).rows[0];
    const total = sm.total, completed = sm.completed, scheduled = sm.scheduled, missed = sm.missed, overdue = sm.overdue;

    res.json({
      success: true,
      filter,
      summary: { total_vaccinations: total, completed, scheduled, missed, overdue },
      data,
      daily_data,
      detail_truncated: detailTruncated,
      detail_limit: REPORT_DETAIL_CAP,
      detail_total: total,
    });
  } catch (err) {
    console.error("Vaccination Report Error:", err);
    res.status(500).json({ error: "Vaccination report failed", details: err.message });
  }
  finally {
    if (client) client.release();
  }
});

/* ===================================
   STAFF REPORT (Admin-wise)
=================================== */
app.get("/api/reports/staff", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  let farmClient;
  try {
    farmClient = await getClientDb(req.schema_name);
    const result = await farmClient.query(
      `SELECT id, username, email, role, is_active, created_at
       FROM staff_users
       WHERE admin_id = $1
       ORDER BY created_at DESC`,
      [adminId]
    );

    // ===== SUMMARY =====
    let total = result.rows.length;
    let active = 0;
    let inactive = 0;
    let admins = 0;
    let staff = 0;

    result.rows.forEach(u => {
      if (u.is_active) active++;
      else inactive++;

      if (u.role === 'admin') admins++;
      else staff++;
    });

    res.json({
      summary: {
        total_staff: total,
        active_staff: active,
        inactive_staff: inactive,
        admin_count: admins,
        staff_count: staff
      },
      data: result.rows
    });

  } catch (err) {
    console.error("Staff Report Error:", err);
    res.status(500).json({ error: "Staff report failed" });
  } finally {
    if (farmClient) farmClient.release();
  }
});

// ===================================
// TREATMENT REPORT API
// ===================================

app.get("/api/reports/treatments", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { filter = "month" } = req.query;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    let dateCondition = "";
    if (filter === "day") {
      dateCondition = "t.treatment_date = CURRENT_DATE";
    } else if (filter === "week") {
      dateCondition = "t.treatment_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "month") {
      dateCondition = "t.treatment_date >= DATE_TRUNC('month', CURRENT_DATE)";
    } else {
      dateCondition = "t.treatment_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    const whereClause = `t.admin_id = $1 AND (${dateCondition})`;
    const queryParams = [adminId];

    // 1. Summary – fixed without EXTRACT
    const summaryQuery = `
      SELECT
        COUNT(*) AS total_treatments,
        COUNT(DISTINCT t.cow_id) AS treated_cows,
        COUNT(DISTINCT t.medication_name) AS unique_medications,
        COUNT(CASE WHEN t.requires_followup = true THEN 1 END) AS followup_required,
        COUNT(CASE WHEN t.next_treatment_date IS NOT NULL THEN 1 END) AS scheduled_followups,
        COALESCE(AVG(t.next_treatment_date - t.treatment_date), 0) AS avg_treatment_span
      FROM treatments t
      WHERE ${whereClause}
    `;
    const summaryResult = await client.query(summaryQuery, queryParams);
    const summary = summaryResult.rows[0];

    // 2. Daily data for chart
    const dailyQuery = `
      SELECT
        t.treatment_date::date AS date,
        COUNT(*) AS count
      FROM treatments t
      WHERE ${whereClause}
      GROUP BY t.treatment_date::date
      ORDER BY t.treatment_date::date ASC
    `;
    const dailyResult = await client.query(dailyQuery, queryParams);
    const daily_data = dailyResult.rows;

    // 3. List of treatments
    const treatmentsQuery = `
      SELECT
        t.id,
        t.cow_tag,
        t.treatment_type,
        t.medication_name,
        t.diagnosis,
        t.dosage,
        t.treatment_date,
        t.requires_followup,
        t.next_treatment_date,
        t.notes
      FROM treatments t
      WHERE ${whereClause}
      ORDER BY t.treatment_date DESC
      LIMIT 100
    `;
    const treatmentsResult = await client.query(treatmentsQuery, queryParams);
    const data = treatmentsResult.rows;

    res.json({
      success: true,
      filter,
      summary,
      daily_data,
      data,
      // optional extras (can be removed if not used)
      medication_breakdown: [],
      treatment_type_breakdown: [],
      upcoming_followups: []
    });
  } catch (err) {
    console.error("Treatment Report Error:", err);
    res.status(500).json({ error: "Treatment report failed", details: err.message });
  }
  finally {
    if (client) client.release();
  }
});

app.get("/api/reports/health", verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  const adminId = req.admin_id;
  const { filter = "month", startDate, endDate, priority, issueType } = req.query;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    // Build date condition
    let dateCondition = "";
    let dateParams = [];
    if (filter === "day") {
      dateCondition = "i.created_at::date = CURRENT_DATE";
    } else if (filter === "week") {
      dateCondition = "i.created_at >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "month") {
      dateCondition = "i.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
    } else if (filter === "year") {
      dateCondition = "i.created_at >= DATE_TRUNC('year', CURRENT_DATE)";
    } else if (filter === "custom" && startDate && endDate) {
      dateCondition = "i.created_at::date BETWEEN $1 AND $2";
      dateParams = [startDate, endDate];
    } else {
      dateCondition = "i.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    let whereClause = `i.admin_id = $${dateParams.length + 1}`;
    let queryParams = [...dateParams, adminId];
    let paramIndex = dateParams.length + 2;

    if (priority && priority !== 'All') {
      whereClause += ` AND i.priority = $${paramIndex++}`;
      queryParams.push(priority);
    }
    if (issueType && issueType !== 'All') {
      whereClause += ` AND i.issue_type = $${paramIndex++}`;
      queryParams.push(issueType);
    }

    const fullWhere = dateCondition ? `(${dateCondition}) AND ${whereClause}` : whereClause;

    // 1. Summary
    const summaryQuery = `
      SELECT
        COUNT(*) AS total_issues,
        COUNT(CASE WHEN i.priority = 'High' THEN 1 END) AS high_priority,
        COUNT(CASE WHEN i.priority = 'Medium' THEN 1 END) AS medium_priority,
        COUNT(CASE WHEN i.priority = 'Low' THEN 1 END) AS low_priority,
        COUNT(DISTINCT i.cow_id) AS affected_cows,
        COUNT(CASE WHEN i.is_active = false THEN 1 END) AS treated_count
      FROM issues_reports i
      WHERE ${fullWhere}
    `;
    const summaryResult = await client.query(summaryQuery, queryParams);
    const summary = summaryResult.rows[0];

    // 2. Daily data for chart
    const dailyQuery = `
      SELECT
        i.created_at::date AS date,
        COUNT(*) AS count
      FROM issues_reports i
      WHERE ${fullWhere}
      GROUP BY i.created_at::date
      ORDER BY i.created_at::date ASC
    `;
    const dailyResult = await client.query(dailyQuery, queryParams);
    const daily_data = dailyResult.rows;

    // 3. List of issues (recent)
    const issuesQuery = `
      SELECT
        i.id,
        i.cow_tag,
        i.issue_type,
        i.issue_name,
        i.priority,
        i.created_at,
        i.is_active
      FROM issues_reports i
      WHERE ${fullWhere}
      ORDER BY i.created_at DESC
      LIMIT 100
    `;
    const issuesResult = await client.query(issuesQuery, queryParams);
    const data = issuesResult.rows;

    // 4. Priority breakdown
    const priorityQuery = `
      SELECT
        i.priority,
        COUNT(*) AS count,
        COALESCE(AVG(EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP - i.created_at))/3600), 0) AS avg_hours_ago
      FROM issues_reports i
      WHERE ${fullWhere}
      GROUP BY i.priority
      ORDER BY
        CASE i.priority
          WHEN 'High' THEN 1
          WHEN 'Medium' THEN 2
          WHEN 'Low' THEN 3
          ELSE 4
        END
    `;
    const priorityResult = await client.query(priorityQuery, queryParams);
    const priority_breakdown = priorityResult.rows;

    // 5. Issue type breakdown
    const typeQuery = `
      SELECT
        i.issue_type,
        COUNT(*) AS count,
        COUNT(CASE WHEN i.priority = 'High' THEN 1 END) AS high_priority
      FROM issues_reports i
      WHERE ${fullWhere}
      GROUP BY i.issue_type
      ORDER BY count DESC
    `;
    const typeResult = await client.query(typeQuery, queryParams);
    const issue_type_breakdown = typeResult.rows;

    // 6. Top issues
    const topQuery = `
      SELECT
        i.issue_name,
        COUNT(*) AS occurrence_count,
        COUNT(CASE WHEN i.priority = 'High' THEN 1 END) AS high_priority_count
      FROM issues_reports i
      WHERE ${fullWhere}
      GROUP BY i.issue_name
      ORDER BY occurrence_count DESC
      LIMIT 10
    `;
    const topResult = await client.query(topQuery, queryParams);
    const top_issues = topResult.rows;

    res.json({
      success: true,
      filter,
      summary,
      daily_data,
      data,
      priority_breakdown,
      issue_type_breakdown,
      top_issues
    });
  } catch (err) {
    console.error("Health Issues Report Error:", err);
    res.status(500).json({ error: "Health issues report failed", details: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ADD VACCINATION ADMINISTRATION
app.post("/api/vaccination-administration", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const {
      vaccinationId,
      administeredBy,
      administeredDate,
      status,
      dosage,
      route,
      hasSideEffects,
      remarks
    } = req.body;

    const query = `
      INSERT INTO vaccination_administrations
      (
        vaccination_id,
        administered_by,
        administered_date,
        status,
        dosage,
        route,
        has_side_effects,
        remarks
      )
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
      RETURNING *
    `;

    const values = [
      vaccinationId,
      administeredBy,
      administeredDate,
      status,
      dosage,
      route,
      hasSideEffects,
      remarks
    ];

    const result = await client.query(query, values);

    res.status(201).json({
      success: true,
      message: "Administration details saved",
      data: result.rows[0]
    });

  } catch (error) {
    console.error("Administration API Error:", error);
    res.status(500).json({
      success: false,
      message: "Failed to save administration details"
    });
  }
  finally {
    if (client) client.release();
  }
});

// ============================================================================
// FCM TOKEN AND NOTIFICATION APIs (FULLY WORKING)
// ============================================================================

// ----------------------------------------------
// 1. Register / Update FCM Token (with admin_id)
// ----------------------------------------------
app.post('/save-token', async (req, res) => {
  try {
    const { userId, token, adminId, deviceType } = req.body;
    // userId = staff user ID (from staff_users)
    // adminId = admin ID who owns this staff user

    if (!userId || !token || !adminId) {
      return res.status(400).json({ error: 'userId, token, and adminId are required' });
    }

    await pool.query(
      `INSERT INTO user_fcm_tokens (user_id, fcm_token, admin_id, device_type)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (user_id, fcm_token) DO NOTHING`,
      [userId, token, adminId, deviceType || null]
    );

    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to save token' });
  }
});

// ----------------------------------------------
// 2. Alternative Register Token (upsert by user_id)
// ----------------------------------------------
app.post("/api/fcm/register-token", verifyToken, async (req, res) => {
  try {
    const { user_id, fcm_token, admin_id, device_type } = req.body;

    if (!user_id || !fcm_token || !admin_id) {
      return res.status(400).json({
        error: "user_id, fcm_token, and admin_id are required",
      });
    }

    // Upsert: if same user_id + fcm_token exists, update admin_id & device_type
    await pool.query(
      `
      INSERT INTO user_fcm_tokens (user_id, fcm_token, admin_id, device_type)
      VALUES ($1, $2, $3, $4)
      ON CONFLICT (user_id, fcm_token)
      DO UPDATE SET
        admin_id = EXCLUDED.admin_id,
        device_type = EXCLUDED.device_type,
        created_at = NOW()
      `,
      [user_id, fcm_token, admin_id, device_type || null]
    );

    res.json({
      success: true,
      message: "FCM token saved or updated",
    });
  } catch (err) {
    console.error("FCM TOKEN ERROR:", err);
    res.status(500).json({
      error: "Failed to register token",
    });
  }
});

// ----------------------------------------------
// 3. Send Notification to a Specific User (by user_id)
// ----------------------------------------------
app.post('/send', async (req, res) => {
  try {
    const { userId, title, body, route, blockId } = req.body;

    if (!userId || !title || !body) {
      return res.status(400).json({ error: 'Missing required fields' });
    }

    const result = await pool.query(
      'SELECT fcm_token FROM user_fcm_tokens WHERE user_id = $1',
      [userId]
    );

    const tokens = result.rows.map(r => r.fcm_token);

    if (tokens.length === 0) {
      return res.json({ message: 'No tokens found for this user' });
    }

    const message = {
      notification: { title, body },
      data: { route: route || '', blockId: blockId || '' },
      tokens: tokens,
    };

    await admin.messaging().sendEachForMulticast(message);
    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to send notification' });
  }
});

// ----------------------------------------------
// 4. Get Notification History for a User
// ----------------------------------------------
app.get("/api/notifications/:userId", verifyToken, async (req, res) => {
  try {
    const { userId } = req.params;

    // Tenant isolation: the user id comes from the URL, so verify it belongs
    // to the caller's farm (self, the farm admin, or a staff of that farm).
    const sameFarm = String(userId) === String(req.userId) || String(userId) === String(req.admin_id) ||
      (await pool.query(`SELECT 1 FROM public.staff_users WHERE id::text = $1 AND admin_id = $2`,
        [String(userId), req.admin_id])).rowCount > 0;
    if (!sameFarm) return res.status(403).json({ error: "Not allowed to view these notifications" });

    const pg = parsePagination(req.query, { defaultLimit: 20 });
    if (pg.enabled) {
      validateQuery(req.query, { is_read: 'bool', notification_type: 'text' });
      const conds = ['user_id::text = $1'];
      const params = [String(userId)];
      if (req.query.is_read !== undefined && req.query.is_read !== '') {
        params.push(String(req.query.is_read) === 'true'); conds.push(`is_read = $${params.length}`);
      }
      if (req.query.notification_type) { params.push(req.query.notification_type); conds.push(`notification_type = $${params.length}`); }
      const sort = parseSort(req.query, ['sent_at'], 'sent_at');
      return sendPage(res, await runPaginatedQuery(pool, {
        baseSql: `SELECT * FROM notification_history WHERE ${conds.join(' AND ')}`, params, sort, pg }));
    }

    const result = await pool.query(
      `
      SELECT *
      FROM notification_history
      WHERE user_id = $1
      ORDER BY sent_at DESC
      LIMIT 50
      `,
      [userId]
    );

    res.json(result.rows);
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error(err);
    res.status(500).json({ error: "Failed to fetch notifications" });
  }
});

// ----------------------------------------------
// 5. Mark a Single Notification as Read
// ----------------------------------------------
app.put("/api/notifications/read/:id", verifyToken, async (req, res) => {
  try {
    const { id } = req.params;

    await pool.query(
      `
      UPDATE notification_history
      SET status = 'read'
      WHERE id = $1
      `,
      [id]
    );

    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Failed to update notification" });
  }
});

// ----------------------------------------------
// 6. Clear All Notifications for a User
// ----------------------------------------------
app.delete("/api/notifications/clear/:userId", verifyToken, async (req, res) => {
  try {
    const { userId } = req.params;

    await pool.query(
      `
      DELETE FROM notification_history
      WHERE user_id = $1
      `,
      [userId]
    );

    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Failed to clear notifications" });
  }
});

// ----------------------------------------------
// 7. Send Notification + Save to History (by user_id)
// ----------------------------------------------
app.post("/api/notifications/send", verifyToken, async (req, res) => {
  try {
    const { user_id, title, body, notification_type, data } = req.body;

    if (!user_id || !title || !body) {
      return res.status(400).json({ error: "Missing required fields: user_id, title, body" });
    }

    // Get user's FCM tokens
    const tokensResult = await pool.query(
      "SELECT fcm_token FROM user_fcm_tokens WHERE user_id = $1",
      [user_id]
    );

    const tokens = tokensResult.rows.map(r => r.fcm_token);

    // Send FCM if tokens exist
    if (tokens.length > 0) {
      await admin.messaging().sendEachForMulticast({
        tokens: tokens,
        notification: { title, body },
        data: { type: notification_type || "general", ...(data || {}) }
      });
    }

    // Save to notification_history
    await pool.query(
      `INSERT INTO notification_history
       (user_id, title, body, notification_type, data, status)
       VALUES ($1, $2, $3, $4, $5, 'sent')`,
      [user_id, title, body, notification_type || 'general', data || {}]
    );

    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Notification failed" });
  }
});

// ----------------------------------------------
// 8. (Optional) Send Notification to All Users under an Admin
//    Useful for broadcast messages within a farm
// ----------------------------------------------
app.post("/api/notifications/send-to-admin-users", verifyToken, async (req, res) => {
  try {
    const { admin_id, title, body, notification_type, data } = req.body;

    if (!admin_id || !title || !body) {
      return res.status(400).json({ error: "Missing admin_id, title, or body" });
    }

    // Get all FCM tokens for this admin (both admin's own token and staff tokens)
    const tokensResult = await pool.query(
      "SELECT DISTINCT fcm_token FROM user_fcm_tokens WHERE admin_id = $1",
      [admin_id]
    );
    const tokens = tokensResult.rows.map(r => r.fcm_token);

    if (tokens.length === 0) {
      return res.json({ message: "No tokens found for this admin" });
    }

    // Send FCM
    await admin.messaging().sendEachForMulticast({
      tokens: tokens,
      notification: { title, body },
      data: { type: notification_type || "admin_broadcast", ...(data || {}) }
    });

    // Optionally save to history for each user? (could be heavy; skip or implement later)
    res.json({ success: true, message: `Sent to ${tokens.length} devices` });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: "Broadcast failed" });
  }
});

app.use(compression());
// ===============================
// SUPER ADMIN LOGIN
// ===============================
app.post("/api/super-admin/login", async (req, res) => {
  try {
    let { email, password } = req.body;

    // Normalize email
    email = email.trim().toLowerCase();

    // Get super admin
    const result = await pool.query(
      `SELECT * FROM super_admins WHERE LOWER(email) = $1`,
      [email]
    );

    if (result.rows.length === 0) {
      return res.status(401).json({ message: "Invalid credentials" });
    }

    const admin = result.rows[0];

    // ✅ Plain password comparison (NO BCRYPT)
    if (password !== admin.password) {
      return res.status(401).json({ message: "Invalid credentials" });
    }

    // Generate JWT
    const token = jwt.sign(
      {
        super_admin_id: admin.id,
        email: admin.email,
        role: "super_admin"
      },
      JWT_SECRET,
      { expiresIn: "7d" }
    );

    auditLog(req, 'super_admin_login', { actorId: admin.id });
    // Response
    res.json({
      message: "Login successful",
      token,
      user: {
        id: admin.id,
        name: admin.name,
        email: admin.email
      }
    });

  } catch (err) {
    console.error("❌ Super admin login error:", err);
    res.status(500).json({ message: "Server error" });
  }
});
// ===============================
// CREATE SUPER ADMIN (BY SUPER ADMIN)
// ===============================
app.post("/api/super-admin/create", verifySuperAdminToken, async (req, res) => {
  try {
    const { name, email, password } = req.body;

    // Validation
    if (!name || !email || !password) {
      return res.status(400).json({ message: "All fields are required" });
    }

    // Check if already exists
    const existing = await pool.query(
      `SELECT id FROM super_admins WHERE LOWER(email) = $1`,
      [email.toLowerCase()]
    );

    if (existing.rows.length > 0) {
      return res.status(409).json({ message: "Super admin already exists" });
    }

    // 🔥 Same logic as your login (plain password)
    const result = await pool.query(`
      INSERT INTO super_admins (name, email, password)
      VALUES ($1, $2, $3)
      RETURNING id, name, email
    `, [
      name,
      email.toLowerCase(),
      password
    ]);

    auditLog(req, 'super_admin_created', { targetName: `${result.rows[0].name || ''} (${result.rows[0].email})`.trim() });
    res.status(201).json({
      message: "Super admin created successfully",
      data: result.rows[0]
    });

  } catch (err) {
    console.error("❌ Create super admin error:", err);
    res.status(500).json({ message: "Server error" });
  }
});
// ===============================
// GET ALL SUPER ADMINS
// ===============================
app.get("/api/super-admin/users", verifySuperAdminToken, async (req, res) => {
  try {
    if (await pageIfRequested(req, res, pool, { sql: `SELECT id, name, email, created_at FROM super_admins`, params: [], sort: ['created_at', 'name', 'email'], search: ['name', 'email'] })) return; // opt-in pagination
    const result = await pool.query(`
      SELECT id, name, email, created_at
      FROM super_admins
      ORDER BY created_at DESC
    `);

    res.json(result.rows);

  } catch (err) {
    console.error("❌ Fetch users error:", err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// CREATE ADMIN (SUPER ADMIN)
// ===============================
// ===============================
// CREATE ADMIN (SUPER ADMIN)
// ===============================
app.post("/api/admins", verifySuperAdminToken, async (req, res) => {

  console.log("==================================");
  console.log("🚀 CREATE ADMIN API CALLED");
  console.log("==================================");

  try {

    console.log("📥 Request Body:", req.body);

    const {
      first_name,
      last_name,
      username,
      email,
      phone,
      organization_name,
      password
    } = req.body;

    console.log("✅ Extracted Fields:");
    console.log({
      first_name,
      last_name,
      username,
      email,
      phone,
      organization_name
    });

    // VALIDATION
    if (!first_name || !email || !password || !username) {

      console.log("❌ Validation failed");

      return res.status(400).json({
        message: "Required fields missing"
      });
    }

    console.log("✅ Validation passed");

    // CHECK EMAIL
    console.log("🔍 Checking email existence...");

    const emailCheck = await pool.query(
      `SELECT id, deleted_at FROM public.admins WHERE LOWER(email) = $1`,
      [email.toLowerCase()]
    );

    console.log("📧 Email Check Result:", emailCheck.rows);

    if (emailCheck.rows.length > 0) {

      console.log("❌ Email already exists");

      return res.status(409).json({
        message: emailCheck.rows[0].deleted_at
          ? "This email belongs to a deleted admin. Restore it from the Recycle Bin instead."
          : "Email already exists"
      });
    }

    console.log("✅ Email available");

    // CHECK USERNAME
    console.log("🔍 Checking username existence...");

    const usernameCheck = await pool.query(
      `SELECT id, deleted_at FROM public.admins WHERE LOWER(username) = $1`,
      [username.toLowerCase()]
    );

    console.log("👤 Username Check Result:", usernameCheck.rows);

    if (usernameCheck.rows.length > 0) {

      console.log("❌ Username already exists");

      return res.status(409).json({
        message: usernameCheck.rows[0].deleted_at
          ? "This username belongs to a deleted admin. Restore it from the Recycle Bin instead."
          : "Username already exists"
      });
    }

    console.log("✅ Username available");

    // HASH PASSWORD
    console.log("🔐 Hashing password...");

    const passwordHash = await bcrypt.hash(password, 10);

    console.log("✅ Password hashed");

    // TRIAL EXPIRY
    const trialExpiry = new Date();
    trialExpiry.setDate(trialExpiry.getDate() + 15);

    console.log("📅 Trial Expiry:", trialExpiry);

    // INSERT ADMIN
    console.log("📝 Inserting admin into database...");

    const result = await pool.query(`
      INSERT INTO public.admins
      (
        first_name,
        last_name,
        username,
        email,
        phone,
        organization_name,
        password_hash,
        created_by,
        plan_type,
        trial_expiry
      )
      VALUES ($1,$2,$3,$4,$5,$6,$7,NULL,$8,$9)
      RETURNING
        id,
        username,
        email,
        first_name,
        last_name,
        organization_name,
        plan_type,
        trial_expiry
    `, [
      first_name,
      last_name,
      username.toLowerCase(),
      email.toLowerCase(),
      phone,
      organization_name,
      passwordHash,
      'trial',
      trialExpiry
    ]);

    console.log("✅ Admin inserted successfully");

    const newAdmin = result.rows[0];
    provisionNewTenant(newAdmin.id); // extra tables, columns, indexes for the new farm
    auditLog(req, 'admin_created', { adminId: newAdmin.id, details: { plan: newAdmin.plan_type } });
    createNotification(
      'signup',
      'New admin registered',
      `${first_name} ${last_name || ''} (${organization_name}) signed up with a trial account.`,
      newAdmin.id
    );

    res.status(201).json({
      message: "Admin created successfully",
      data: newAdmin
    });

  } catch (err) {

    console.log("==================================");
    console.log("❌ CREATE ADMIN ERROR");
    console.log("==================================");

    console.error(err);

    console.log("❌ Error Message:", err.message);

    if (err.code) {
      console.log("❌ PostgreSQL Error Code:", err.code);
    }

    if (err.detail) {
      console.log("❌ PostgreSQL Detail:", err.detail);
    }

    if (err.constraint) {
      console.log("❌ PostgreSQL Constraint:", err.constraint);
    }

    res.status(500).json({
      message: "Server error",
      error: err.message
    });
  }
});
// ===============================
// GET ALL ADMINS
// ===============================
app.get("/api/admins", verifySuperAdminToken, async (req, res) => {
  try {
    // Deleted admins live in the Recycle Bin (GET /api/admins/deleted)
    const pg = parsePagination(req.query);
    let result;
    let pagination = null;
    if (pg.enabled) {
      validateQuery(req.query, { status: ['active', 'blocked', 'all'], plan_type: 'text' });
      const conds = ['deleted_at IS NULL'];
      const params = [];
      const st = String(req.query.status || '').toLowerCase();
      if (st === 'blocked') conds.push('is_active = false');
      else if (st === 'active') conds.push('is_active = true');
      if (req.query.plan_type) { params.push(req.query.plan_type); conds.push(`plan_type = $${params.length}`); }
      addSearch(conds, params, ['first_name', 'last_name', 'email', 'username', 'organization_name', 'phone'], req.query.search);
      const sort = parseSort(req.query, ['created_at', 'first_name', 'email', 'organization_name', 'trial_expiry'], 'created_at');
      const page = await runPaginatedQuery(pool, {
        baseSql: `SELECT id, first_name, last_name, username, email, phone, organization_name,
                         is_active, plan_type, trial_expiry, created_at
                  FROM public.admins WHERE ${conds.join(' AND ')}`,
        params, sort, pg });
      result = { rows: page.rows };
      pagination = page.pagination;
    } else {
      result = await pool.query(
        `SELECT * FROM public.admins WHERE deleted_at IS NULL ORDER BY created_at DESC`
      );
    }

    // Normalize rows so missing optional columns return safe defaults
    const rows = result.rows.map(r => ({
      id:                r.id,
      first_name:        r.first_name        ?? '',
      last_name:         r.last_name         ?? '',
      username:          r.username          ?? '',
      email:             r.email             ?? '',
      phone:             r.phone             ?? '',
      organization_name: r.organization_name ?? '',
      is_active:         r.is_active         ?? true,
      plan_type:         r.plan_type         ?? 'trial',
      trial_expiry:      r.trial_expiry      ?? null,
      created_at:        r.created_at        ?? null,
    }));

    if (pagination) return res.json({ success: true, data: rows, pagination });
    res.json(rows);
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});
// ===============================
// ✏️ UPDATE ADMIN
// ===============================
app.put("/api/admins/:id", verifySuperAdminToken, async (req, res) => {
  try {
    const { id } = req.params;

    const {
      first_name,
      last_name,
      username, // 🔥 NEW
      email,
      phone,
      organization_name
    } = req.body;

    const result = await pool.query(
      `UPDATE public.admins
       SET first_name=$1,
           last_name=$2,
           username=$3,
           email=$4,
           phone=$5,
           organization_name=$6
       WHERE id=$7
       RETURNING *`,
      [
        first_name,
        last_name,
        username.toLowerCase(), // 🔥 normalize
        email,
        phone,
        organization_name,
        id
      ]
    );

    if (result.rows[0]) auditLog(req, 'admin_updated', { adminId: id });
    res.json({
      message: "Admin updated successfully",
      data: result.rows[0]
    });

  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});
// ===============================
// 🔥 COMMON LOGIN (USERNAME + PASSWORD) WITH TRIAL CHECK
// ===============================
app.post("/api/login", async (req, res) => {
  try {
    let { username, password } = req.body;

    if (!username || !password) {
      return res.status(400).json({ message: "Username and password required" });
    }

    username = username.trim().toLowerCase();

    console.log("🔍 Login attempt:", username);

    // 1️⃣ CHECK ADMIN (by username or email)
    let adminResult = await pool.query(
      `SELECT * FROM public.admins WHERE LOWER(username) = $1 AND is_active = true`,
      [username]
    );
    if (adminResult.rows.length === 0) {
      adminResult = await pool.query(
        `SELECT * FROM public.admins WHERE LOWER(email) = $1 AND is_active = true`,
        [username]
      );
    }

    if (adminResult.rows.length > 0) {
      const admin = adminResult.rows[0];
      const isMatch = await bcrypt.compare(password, admin.password_hash);
      if (!isMatch) return res.status(401).json({ message: "Invalid credentials" });

      let isTrialExpired = false;
      if (admin.plan_type === "trial" && admin.trial_expiry) {
        if (new Date() > new Date(admin.trial_expiry)) isTrialExpired = true;
      }

    const token = jwt.sign(
  { userId: admin.id, role: "admin", admin_id: admin.id, schema_name: admin.schema_name },
  JWT_SECRET,
  { expiresIn: JWT_EXPIRES_IN }
);

      // Non-blocking: ensure all extra tables exist for this schema.
      // Catches new farms created after the last server restart.
      provisionSchemaExtras(admin.schema_name).catch(e =>
        console.error('provisionSchemaExtras on login:', e.message));

      return res.json({
        message: "Admin login successful",
        token,
        user: {
          id: admin.id,
          username: admin.username || admin.email,
          role: "admin",
          admin_id: admin.id,
          plan_type: admin.plan_type,
          trial_expiry: admin.trial_expiry,
          is_trial_expired: isTrialExpired
        }
      });
    }

    // 2️⃣ CHECK STAFF (by username or email)
    let staffResult = await pool.query(
      `SELECT * FROM public.staff_users WHERE LOWER(username) = $1 AND is_active = true`,
      [username]
    );
    if (staffResult.rows.length === 0) {
      staffResult = await pool.query(
        `SELECT * FROM public.staff_users WHERE LOWER(email) = $1 AND is_active = true`,
        [username]
      );
    }

    if (staffResult.rows.length > 0) {
      const user = staffResult.rows[0];
      const isMatch = await bcrypt.compare(password, user.password_hash);
      if (!isMatch) return res.status(401).json({ message: "Invalid credentials" });

     const adminData = await pool.query(
  `SELECT plan_type, trial_expiry, schema_name, deleted_at FROM public.admins WHERE id = $1`,
  [user.admin_id]
);
const admin = adminData.rows[0];

      // Staff of a farm whose admin is in the Recycle Bin cannot log in.
      // Their accounts are untouched and work again once the admin is restored.
      if (!admin || admin.deleted_at) {
        return res.status(403).json({ message: "This farm account has been deleted. Please contact support." });
      }

      let isTrialExpired = false;
      if (admin.plan_type === "trial" && admin.trial_expiry) {
        if (new Date() > new Date(admin.trial_expiry)) isTrialExpired = true;
      }

      const token = jwt.sign(
  { userId: user.id, role: user.role, admin_id: user.admin_id, schema_name: admin.schema_name },
  JWT_SECRET,
  { expiresIn: JWT_EXPIRES_IN }
);

      // Ensure schema tables exist (non-blocking)
      provisionSchemaExtras(admin.schema_name).catch(e =>
        console.error('provisionSchemaExtras on staff login:', e.message));

      return res.json({
        message: "Login successful",
        token,
        user: {
          id: user.id,
          username: user.username || user.email,
          role: user.role,
          admin_id: user.admin_id,
          plan_type: admin.plan_type,
          trial_expiry: admin.trial_expiry,
          is_trial_expired: isTrialExpired
        }
      });
    }

    return res.status(401).json({ message: "Invalid credentials" });

  } catch (error) {
    console.error("❌ Login error:", error);
    res.status(500).json({ message: "Server error" });
  }
});
//====================
// 🗑 DELETE ADMIN
// ===============================
// Soft delete → moves the admin to the Recycle Bin. Nothing is erased: the
// admin row, farm schema, staff accounts and all farm data stay untouched.
// The admin and their staff can no longer log in or use existing sessions.
app.delete("/api/admins/:id", verifySuperAdminToken, async (req, res) => {
  try {
    const { id } = req.params;

    const result = await pool.query(
      `UPDATE public.admins
          SET was_active_before_delete = is_active,
              is_active  = false,
              deleted_at = NOW(),
              deleted_by = $2
        WHERE id = $1 AND deleted_at IS NULL
        RETURNING id, first_name, last_name, email`,
      [id, req.superAdminId || null]
    );

    if (result.rows.length === 0) {
      const exists = await pool.query(
        `SELECT deleted_at FROM public.admins WHERE id = $1`, [id]);
      if (exists.rows.length > 0) {
        return res.status(409).json({ message: "Admin is already in the Recycle Bin" });
      }
      return res.status(404).json({ message: "Admin not found" });
    }

    deletedAdminIds.add(String(id));
    const a = result.rows[0];
    const name = `${a.first_name || ''} ${a.last_name || ''}`.trim() || a.email;
    createNotification('warning', 'Admin deleted',
      `${name} was moved to the Recycle Bin.`, id);

    auditLog(req, 'admin_deleted', { adminId: id, details: { reason: 'Moved to Recycle Bin' } });
    res.json({ message: "Admin moved to Recycle Bin", data: { id: a.id } });

  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// ♻️ RECYCLE BIN — LIST DELETED ADMINS
// ===============================
app.get("/api/admins/deleted", verifySuperAdminToken, async (req, res) => {
  try {
    if (await pageIfRequested(req, res, pool, { sql: `SELECT a.id, a.first_name, a.last_name, a.username, a.email, a.phone, a.organization_name, a.plan_type, a.trial_expiry, a.created_at, a.deleted_at, sa.email AS deleted_by_email, COALESCE(a.was_active_before_delete, true) AS was_active FROM public.admins a LEFT JOIN public.super_admins sa ON sa.id = a.deleted_by WHERE a.deleted_at IS NOT NULL`, params: [], sort: ['deleted_at', 'first_name', 'email'], search: ['first_name', 'last_name', 'email', 'username', 'organization_name'] })) return; // opt-in pagination
    const result = await pool.query(
      `SELECT a.*, sa.email AS deleted_by_email
         FROM public.admins a
         LEFT JOIN public.super_admins sa ON sa.id = a.deleted_by
        WHERE a.deleted_at IS NOT NULL
        ORDER BY a.deleted_at DESC`
    );
    const rows = result.rows.map(r => ({
      id:                r.id,
      first_name:        r.first_name        ?? '',
      last_name:         r.last_name         ?? '',
      username:          r.username          ?? '',
      email:             r.email             ?? '',
      phone:             r.phone             ?? '',
      organization_name: r.organization_name ?? '',
      plan_type:         r.plan_type         ?? 'trial',
      trial_expiry:      r.trial_expiry      ?? null,
      created_at:        r.created_at        ?? null,
      deleted_at:        r.deleted_at,
      deleted_by_email:  r.deleted_by_email  ?? null,
      // State the admin will return to when restored
      was_active:        r.was_active_before_delete ?? true,
    }));
    res.json(rows);
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// ♻️ RECYCLE BIN — RESTORE ADMIN
// ===============================
// Returns the admin to the active list with their previous active/blocked
// state. Plan, trial, password, farm data and staff were never modified.
app.post("/api/admins/:id/restore", verifySuperAdminToken, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await pool.query(
      `UPDATE public.admins
          SET is_active  = COALESCE(was_active_before_delete, true),
              deleted_at = NULL,
              deleted_by = NULL,
              was_active_before_delete = NULL
        WHERE id = $1 AND deleted_at IS NOT NULL
        RETURNING id, first_name, last_name, email, is_active, schema_name`,
      [id]
    );

    if (result.rows.length === 0) {
      const exists = await pool.query(
        `SELECT id FROM public.admins WHERE id = $1`, [id]);
      if (exists.rows.length > 0) {
        return res.status(409).json({ message: "Admin is not in the Recycle Bin" });
      }
      return res.status(404).json({ message: "Admin not found" });
    }

    deletedAdminIds.delete(String(id));
    const a = result.rows[0];
    // Bring the farm schema up to date in case migrations ran while deleted.
    provisionSchemaExtras(a.schema_name).catch(e =>
      console.error('provisionSchemaExtras on restore:', e.message));

    const name = `${a.first_name || ''} ${a.last_name || ''}`.trim() || a.email;
    createNotification('info', 'Admin restored',
      `${name} was restored from the Recycle Bin${a.is_active ? '' : ' (still blocked, as before deletion)'}.`, id);

    auditLog(req, 'admin_restored', { adminId: id, details: a.is_active ? null : { reason: 'Restored as blocked (as before deletion)' } });
    res.json({ message: "Admin restored successfully", data: { id: a.id, is_active: a.is_active } });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// TOGGLE ADMIN STATUS (BLOCK/UNBLOCK)
// ===============================
app.patch("/api/admins/:id/toggle-status", verifySuperAdminToken, async (req, res) => {
  try {
    const { id } = req.params;
    const result = await pool.query(
      `UPDATE public.admins SET is_active = NOT is_active
        WHERE id = $1 AND deleted_at IS NULL RETURNING id, is_active`,
      [id]
    );
    if (result.rows.length === 0) {
      // Deleted admins must be restored, not re-activated via toggle
      return res.status(404).json({ message: "Admin not found (it may be in the Recycle Bin)" });
    }
    const toggled = result.rows[0];
    const adminInfo = await pool.query(
      `SELECT first_name, last_name FROM public.admins WHERE id = $1`, [id]
    );
    const name = adminInfo.rows.length > 0
      ? `${adminInfo.rows[0].first_name} ${adminInfo.rows[0].last_name || ''}`.trim()
      : id;
    createNotification(
      toggled.is_active ? 'info' : 'warning',
      toggled.is_active ? 'Admin unblocked' : 'Admin blocked',
      `${name} has been ${toggled.is_active ? 'unblocked' : 'blocked'}.`,
      id
    );
    auditLog(req, toggled.is_active ? 'admin_unblocked' : 'admin_blocked', { adminId: id });
    res.json({ message: "Status updated", data: toggled });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// EXTEND ADMIN TRIAL
// ===============================
app.post("/api/admins/:id/extend-trial", verifySuperAdminToken, async (req, res) => {
  try {
    const { id } = req.params;
    const { days } = req.body;

    if (!days || typeof days !== 'number' || days < 1 || days > 365) {
      return res.status(400).json({ message: "Invalid days value. Must be 1–365." });
    }

    // Get current trial_expiry
    const current = await pool.query(
      `SELECT trial_expiry, plan_type FROM public.admins WHERE id = $1`,
      [id]
    );

    if (current.rows.length === 0) {
      return res.status(404).json({ message: "Admin not found" });
    }

    // Extend from current expiry if still in future, otherwise from today
    const currentExpiry = current.rows[0].trial_expiry;
    const baseDate = currentExpiry && new Date(currentExpiry) > new Date()
      ? new Date(currentExpiry)
      : new Date();

    baseDate.setDate(baseDate.getDate() + days);

    const result = await pool.query(
      `UPDATE public.admins
       SET trial_expiry = $1,
           plan_type    = 'trial',
           is_active    = true
       WHERE id = $2
       RETURNING id, first_name, last_name, email, plan_type, trial_expiry`,
      [baseDate, id]
    );

    console.log(`✅ Trial extended: admin ${id} → ${baseDate.toISOString()} (+${days} days)`);
    const extAdmin = result.rows[0];
    createNotification(
      'info',
      'Trial extended',
      `Trial for ${extAdmin.first_name} ${extAdmin.last_name || ''} extended by ${days} days (new expiry: ${baseDate.toDateString()}).`,
      id
    );

    auditLog(req, 'trial_extended', { adminId: id, details: { days, reason: `New expiry ${baseDate.toDateString()}` } });
    res.json({
      message: `Trial extended by ${days} days`,
      data: extAdmin
    });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// GET SUPER ADMIN PROFILE
// ===============================
app.get("/api/super-admin/profile", verifySuperAdminToken, async (req, res) => {
  try {
    console.log("Looking for super admin with ID:", req.superAdminId);
    let result = await pool.query(
      `SELECT id, name, email, created_at FROM super_admins WHERE id = $1::uuid`,
      [req.superAdminId]
    );
    if (result.rows.length === 0) {
      // Fallback: decode email from token
      const authHeader = req.headers['authorization'];
      const token = authHeader.split(' ')[1];
      const decoded = jwt.verify(token, JWT_SECRET);
      if (decoded.email) {
        console.log("Fallback: searching by email", decoded.email);
        result = await pool.query(
          `SELECT id, name, email, created_at FROM super_admins WHERE email = $1`,
          [decoded.email]
        );
      }
    }
    if (result.rows.length === 0) {
      return res.status(404).json({ message: "Super admin not found" });
    }
    res.json(result.rows[0]);
  } catch (err) {
    console.error("❌ Profile error:", err);
    res.status(500).json({ message: "Server error" });
  }
});
// ===============================
// CHANGE SUPER ADMIN PASSWORD
// ===============================
app.post("/api/super-admin/change-password", verifySuperAdminToken, async (req, res) => {
  try {
    const { currentPassword, newPassword } = req.body;
    if (!currentPassword || !newPassword) {
      return res.status(400).json({ message: "Current password and new password required" });
    }
    if (newPassword.length < 6) {
      return res.status(400).json({ message: "New password must be at least 6 characters" });
    }

    // Get current super admin
    const result = await pool.query(
      `SELECT password FROM super_admins WHERE id = $1`,
      [req.superAdminId]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ message: "User not found" });
    }

    const isValid = await bcrypt.compare(currentPassword, result.rows[0].password);
    if (!isValid) {
      return res.status(401).json({ message: "Current password is incorrect" });
    }

    const newHash = await bcrypt.hash(newPassword, 10);
    await pool.query(
      `UPDATE super_admins SET password = $1 WHERE id = $2`,
      [newHash, req.superAdminId]
    );

    auditLog(req, 'super_admin_password_changed', {});
    res.json({ message: "Password changed successfully" });
  } catch (err) {
    console.error("❌ Change password error:", err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// SUPER-ADMIN NOTIFICATIONS
// ===============================
async function createNotification(type, title, body, adminId = null) {
  try {
    await pool.query(
      `INSERT INTO public.super_admin_notifications (type, title, body, admin_id)
       VALUES ($1, $2, $3, $4)`,
      [type, title, body, adminId]
    );
  } catch (e) {
    console.error('❌ createNotification:', e.message);
  }
}

app.get("/api/super-admin/notifications", verifySuperAdminToken, async (req, res) => {
  try {
    const pg = parsePagination(req.query, { defaultLimit: 20 });
    if (pg.enabled) {
      validateQuery(req.query, { is_read: 'bool', type: 'text' });
      const conds = ['TRUE'];
      const params = [];
      if (req.query.is_read !== undefined && req.query.is_read !== '') {
        params.push(String(req.query.is_read) === 'true'); conds.push(`is_read = $${params.length}`);
      }
      if (req.query.type) { params.push(req.query.type); conds.push(`type = $${params.length}`); }
      const sort = parseSort(req.query, ['created_at'], 'created_at');
      return sendPage(res, await runPaginatedQuery(pool, {
        baseSql: `SELECT * FROM public.super_admin_notifications WHERE ${conds.join(' AND ')}`, params, sort, pg }));
    }
    const result = await pool.query(
      `SELECT * FROM public.super_admin_notifications
       ORDER BY created_at DESC LIMIT 50`
    );
    res.json(result.rows);
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// SUPER ADMIN AUDIT LOG
// ===============================
// GET /api/super-admin/audit-logs?limit=100[&cursor=<next_cursor>][&action=…][&search=…]
//     → standard { success, data, pagination: { limit, has_more, next_cursor, … } }
// GET /api/super-admin/audit-logs?page=1&limit=100   (released super admin builds)
//     → plain JSON array; paging info in headers X-Total-Count, X-Page, X-Limit,
//       X-Has-More, X-Next-Cursor.
app.get("/api/super-admin/audit-logs", verifySuperAdminToken, async (req, res) => {
  try {
    const pg = parsePagination(req.query, { force: true, defaultLimit: 100 });
    validateQuery(req.query, { action: 'text' });
    const conds = ['TRUE'];
    const params = [];
    if (req.query.action) { params.push(String(req.query.action)); conds.push(`action = $${params.length}`); }
    addSearch(conds, params, ['action', 'actor_name', 'target_name', 'target_org'], req.query.search);
    addDateRange(conds, params, 'created_at::date', req.query);
    const result = await runPaginatedQuery(pool, {
      baseSql: `SELECT id, created_at, actor_id, actor_name, action, target_admin_id,
                       target_name, target_org, details, ip_address
                  FROM public.super_admin_audit_logs WHERE ${conds.join(' AND ')}`,
      params, sort: { column: 'created_at', dir: 'DESC' }, pg });
    // Standard envelope for limit / cursor requests (the current super admin app).
    // page/offset requests and bare calls keep the old array + headers contract
    // that released super admin builds use (?page=&limit=).
    const legacyShape = ['page', 'offset'].some(k => req.query[k] !== undefined && req.query[k] !== '') || !wantsPagination(req.query);
    if (!legacyShape) return sendPage(res, result);
    const pgn = result.pagination;
    const headers = { 'X-Limit': String(pgn.limit), 'X-Has-More': String(pgn.has_more),
      'Access-Control-Expose-Headers': 'X-Total-Count, X-Page, X-Limit, X-Has-More, X-Next-Cursor' };
    if (pgn.total_records !== null) headers['X-Total-Count'] = String(pgn.total_records);
    if (pgn.current_page !== null) headers['X-Page'] = String(pgn.current_page);
    if (pgn.next_cursor) headers['X-Next-Cursor'] = pgn.next_cursor;
    res.set(headers);
    res.json(result.rows);
  } catch (err) {
    if (isPaginationError(err)) return sendPaginationError(res, err);
    console.error('audit-logs:', err.message);
    res.status(500).json({ message: "Server error" });
  }
});

app.patch("/api/super-admin/notifications/read-all", verifySuperAdminToken, async (req, res) => {
  try {
    await pool.query(
      `UPDATE public.super_admin_notifications SET is_read = TRUE WHERE is_read = FALSE`
    );
    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

app.patch("/api/super-admin/notifications/:id/read", verifySuperAdminToken, async (req, res) => {
  try {
    await pool.query(
      `UPDATE public.super_admin_notifications SET is_read = TRUE WHERE id = $1`,
      [req.params.id]
    );
    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

app.delete("/api/super-admin/notifications/:id", verifySuperAdminToken, async (req, res) => {
  try {
    await pool.query(
      `DELETE FROM public.super_admin_notifications WHERE id = $1`, [req.params.id]
    );
    res.json({ success: true });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// BROADCAST NOTIFICATION
// ===============================
app.post("/api/super-admin/broadcast", verifySuperAdminToken, async (req, res) => {
  try {
    const { title, body, target } = req.body;
    if (!title || !body || !target) {
      return res.status(400).json({ message: "title, body, and target are required" });
    }

    let whereClause = "";
    const now = new Date();
    const sevenDaysFromNow = new Date(now.getTime() + 7 * 24 * 60 * 60 * 1000);

    if (target === "all") {
      whereClause = `WHERE is_active = TRUE`;
    } else if (target === "trial") {
      whereClause = `WHERE plan_type = 'trial' AND is_active = TRUE AND (trial_expiry IS NULL OR trial_expiry > NOW())`;
    } else if (target === "expiring") {
      whereClause = `WHERE plan_type = 'trial' AND is_active = TRUE AND trial_expiry IS NOT NULL AND trial_expiry > NOW() AND trial_expiry <= $1`;
    } else if (target === "active") {
      whereClause = `WHERE plan_type IN ('monthly', 'yearly') AND is_active = TRUE`;
    } else {
      return res.status(400).json({ message: "Invalid target segment" });
    }

    let adminResult;
    if (target === "expiring") {
      adminResult = await pool.query(
        `SELECT id, email, first_name, last_name FROM public.admins ${whereClause}`,
        [sevenDaysFromNow]
      );
    } else {
      adminResult = await pool.query(
        `SELECT id, email, first_name, last_name FROM public.admins ${whereClause}`
      );
    }

    const targetAdmins = adminResult.rows;
    if (targetAdmins.length === 0) {
      return res.json({ success: true, count: 0, message: "No admins matched the target segment" });
    }

    // Insert a notification record for each target admin in super_admin_notifications
    const insertPromises = targetAdmins.map(admin =>
      pool.query(
        `INSERT INTO public.super_admin_notifications (type, title, body, admin_id) VALUES ($1, $2, $3, $4)`,
        ["broadcast", title, body, admin.id]
      )
    );
    await Promise.all(insertPromises);
    auditLog(req, 'broadcast_sent', { targetName: title, details: { reason: `${target}: ${body}`, recipients: targetAdmins.length } });

    res.json({
      success: true,
      count: targetAdmins.length,
      message: `Broadcast sent to ${targetAdmins.length} admin(s)`,
    });
  } catch (err) {
    console.error("Broadcast error:", err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// PLATFORM ANALYTICS
// ===============================
// Database growth monitor (PARTITIONING_REPORT.md, R2). Read-only: catalog
// sizes + counts per farm schema, flags tables reaching the partitioning
// revisit threshold. ?top=1..30 tables per farm, ?refresh=1 bypasses the 10-min cache.
app.get("/api/super-admin/db-growth", verifySuperAdminToken, async (req, res) => {
  try {
    const top = Math.min(30, Math.max(1, parseInt(req.query.top, 10) || 10));
    const data = await dbGrowth.report(pool, { top, refresh: req.query.refresh === '1' || req.query.refresh === 'true' });
    res.json({ success: true, data });
  } catch (e) {
    console.error('db-growth:', e.message);
    res.status(500).json({ success: false, message: 'Failed to build database growth report' });
  }
});

// Health check for deployments and uptime monitors (no auth, no details):
// 200 when the database answers; redis: true / false / "disabled".
app.get("/api/health", async (req, res) => {
  const out = { ok: true, uptime_s: Math.round(process.uptime()), db: false, redis: cache.enabled() ? false : 'disabled' };
  try { await pool.query('SELECT 1'); out.db = true; } catch (_) { out.ok = false; }
  if (cache.enabled()) {
    try { const s = await cache.stats(); out.redis = !!(s.connected && !s.breaker_open); } catch (_) { out.redis = false; }
  }
  res.status(out.ok ? 200 : 503).json(out);
});

// Performance monitoring (super admin only): API latency per route, PostgreSQL
// statements and slow-query log, pool usage, process health, export jobs, cache.
app.get("/api/super-admin/metrics", verifySuperAdminToken, async (req, res) => {
  try {
    const data = metrics.snapshot({ top: Math.min(100, parseInt(req.query.top, 10) || 25) });
    const [jobs, dbinfo] = await Promise.all([
      pool.query(`SELECT status, COUNT(*)::int AS n,
                         ROUND(AVG(EXTRACT(EPOCH FROM (completed_at - started_at)))::numeric, 1)::float AS avg_s,
                         ROUND(MAX(EXTRACT(EPOCH FROM (completed_at - started_at)))::numeric, 1)::float AS max_s,
                         SUM(row_count)::bigint AS rows
                    FROM public.export_jobs WHERE created_at > now() - interval '24 hours' GROUP BY status`).then(r => r.rows).catch(() => []),
      pool.query(`SELECT current_database() AS name, pg_database_size(current_database())::bigint AS bytes,
                         (SELECT COUNT(*)::int FROM pg_stat_activity WHERE datname = current_database()) AS connections,
                         (SELECT COUNT(*)::int FROM pg_stat_activity WHERE datname = current_database() AND state = 'active') AS active,
                         (SELECT COUNT(*)::int FROM pg_stat_activity WHERE datname = current_database() AND state = 'active' AND now() - query_start > interval '5 seconds') AS long_running,
                         (SELECT setting::int FROM pg_settings WHERE name = 'max_connections') AS max_connections,
                         (SELECT COUNT(*)::int FROM pg_stat_activity) AS server_connections,
                         d.blks_hit, d.blks_read, d.temp_files, d.temp_bytes, d.deadlocks, d.xact_commit, d.xact_rollback,
                         pg_postmaster_start_time() AS db_started_at
                    FROM pg_stat_database d WHERE d.datname = current_database()`)
        .then(r => r.rows[0]).catch(() => null),
    ]);
    data.exports_24h = jobs.map(j => ({ ...j, rows: Number(j.rows || 0) }));
    data.database = dbinfo ? { ...dbinfo, bytes: Number(dbinfo.bytes), temp_bytes: Number(dbinfo.temp_bytes),
      buffer_cache_hit_ratio: (Number(dbinfo.blks_hit) + Number(dbinfo.blks_read)) ? +(Number(dbinfo.blks_hit) / (Number(dbinfo.blks_hit) + Number(dbinfo.blks_read))).toFixed(4) : null,
      temp_files: Number(dbinfo.temp_files), deadlocks: Number(dbinfo.deadlocks), blks_hit: Number(dbinfo.blks_hit), blks_read: Number(dbinfo.blks_read), xact_commit: Number(dbinfo.xact_commit), xact_rollback: Number(dbinfo.xact_rollback) } : null;
    data.cache = await cache.stats().catch(() => null);
    res.json({ success: true, data });
  } catch (e) {
    console.error('metrics:', e.message);
    res.status(500).json({ success: false, message: 'metrics unavailable' });
  }
});

// Cache monitoring (super admin only): hit/miss per group, Redis memory, keys,
// evictions, expirations, failures, circuit breaker state.
app.get("/api/super-admin/cache-stats", verifySuperAdminToken, async (req, res) => {
  try { res.json({ success: true, data: await cache.stats() }); }
  catch (e) { res.status(500).json({ success: false, message: 'cache stats unavailable' }); }
});

app.get("/api/super-admin/analytics", verifySuperAdminToken, cache.cacheRoute({ group: 'super-admin', ttl: 300, scope: 'global' }), async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT * FROM public.admins WHERE deleted_at IS NULL ORDER BY created_at`);
    const admins = result.rows;
    const now = new Date();
    const monthNames = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];

    let activePaid = 0, trialActive = 0, trialExpired = 0, mrr = 0;
    admins.forEach(a => {
      if (a.plan_type === 'monthly' && a.is_active) { activePaid++; mrr += 99; }
      else if (a.plan_type === 'yearly' && a.is_active) { activePaid++; mrr += 999 / 12; }
      else {
        const expiry = a.trial_expiry ? new Date(a.trial_expiry) : null;
        if (expiry && expiry < now) trialExpired++;
        else trialActive++;
      }
    });

    const total = admins.length;
    const conversionRate = total > 0 ? parseFloat(((activePaid / total) * 100).toFixed(1)) : 0;
    const churnRate = total > 0 ? parseFloat(((trialExpired / total) * 100).toFixed(1)) : 0;

    const monthly_growth = [];
    for (let i = 5; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      const start = new Date(d.getFullYear(), d.getMonth(), 1);
      const end = new Date(d.getFullYear(), d.getMonth() + 1, 0, 23, 59, 59, 999);
      const monthAdmins = admins.filter(a => {
        const c = new Date(a.created_at);
        return c >= start && c <= end;
      });
      const paid = monthAdmins.filter(a => a.plan_type === 'monthly' || a.plan_type === 'yearly').length;
      monthly_growth.push({
        month: monthNames[d.getMonth()],
        signups: monthAdmins.length,
        paid,
        trial: monthAdmins.length - paid
      });
    }

    const plan_breakdown = {
      trial:   admins.filter(a => (a.plan_type === 'trial' || !a.plan_type) && (!a.trial_expiry || new Date(a.trial_expiry) >= now)).length,
      monthly: admins.filter(a => a.plan_type === 'monthly').length,
      yearly:  admins.filter(a => a.plan_type === 'yearly').length,
      expired: admins.filter(a => (a.plan_type === 'trial' || !a.plan_type) && a.trial_expiry && new Date(a.trial_expiry) < now).length
    };

    res.json({
      summary: {
        total_admins:    total,
        active_paid:     activePaid,
        trial_active:    trialActive,
        trial_expired:   trialExpired,
        mrr:             parseFloat(mrr.toFixed(2)),
        arr:             parseFloat((mrr * 12).toFixed(2)),
        conversion_rate: conversionRate,
        churn_rate:      churnRate
      },
      monthly_growth,
      plan_breakdown
    });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// PLAN UPGRADE / DOWNGRADE
// ===============================
app.put("/api/admins/:id/plan", verifySuperAdminToken, async (req, res) => {
  const { id } = req.params;
  const { plan_type } = req.body;
  const validPlans = ['trial', 'monthly', 'yearly'];
  if (!validPlans.includes(plan_type)) {
    return res.status(400).json({ message: "plan_type must be trial, monthly, or yearly" });
  }
  try {
    const result = await pool.query(
      `UPDATE public.admins
       SET plan_type = $1::text,
           -- explicit ::text: $1 is used twice and Postgres could not infer one type (error 42P08)
           trial_expiry = CASE WHEN $1::text = 'trial' THEN NOW() + INTERVAL '15 days' ELSE trial_expiry END,
           updated_at = NOW()
       WHERE id = $2
       RETURNING id, first_name, last_name, email, plan_type, trial_expiry, is_active`,
      [plan_type, id]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ message: "Admin not found" });
    }
    const planAdmin = result.rows[0];
    createNotification(
      'success',
      'Plan changed',
      `${planAdmin.first_name} ${planAdmin.last_name || ''} plan updated to ${plan_type}.`,
      id
    );
    auditLog(req, 'plan_changed', { adminId: id, details: { new_plan: plan_type } });
    res.json({ message: "Plan updated", data: planAdmin });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ===============================
// RESET ADMIN PASSWORD (super-admin action)
// ===============================
app.post("/api/admins/:id/reset-password", verifySuperAdminToken, async (req, res) => {
  const { id } = req.params;
  const { new_password } = req.body;
  if (!new_password || new_password.length < 6) {
    return res.status(400).json({ message: "new_password must be at least 6 characters" });
  }
  try {
    const hashed = await bcrypt.hash(new_password, 10);
    const result = await pool.query(
      `UPDATE public.admins SET password_hash = $1 WHERE id = $2 RETURNING id, email`,
      [hashed, id]
    );
    if (result.rows.length === 0) return res.status(404).json({ message: "Admin not found" });
    auditLog(req, 'password_reset', { adminId: id });
    res.json({ message: "Password reset successfully" });
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: "Server error" });
  }
});

// ============================================================================
// GET USER PROFILE (self or admin)
// ============================================================================
app.get("/api/users/:id", verifyToken, async (req, res) => {
  const { id } = req.params;
  const loggedInUserId = req.user.userId;
  const loggedInRole = req.user.role;

  if (loggedInUserId !== id && loggedInRole !== 'admin') {
    return res.status(403).json({
      success: false,
      message: "Access denied – you can only view your own profile"
    });
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    // Check admins table
    let admin = await client.query(
      `SELECT id, first_name, last_name, email FROM public.admins WHERE id = $1`,
      [id]
    );
    if (admin.rows.length > 0) {
      const user = admin.rows[0];
      return res.json({
        success: true,
        data: {
          id: user.id,
          name: `${user.first_name} ${user.last_name || ''}`.trim(),
          email: user.email,
          role: 'admin'
        }
      });
    }

    // Check staff_users table
    let staff = await client.query(
      `SELECT id, username, email, role FROM public.staff_users WHERE id = $1`,
      [id]
    );
    if (staff.rows.length === 0) {
      return res.status(404).json({ success: false, message: "User not found" });
    }
    const user = staff.rows[0];
    res.json({
      success: true,
      data: {
        id: user.id,
        name: user.username,
        email: user.email,
        role: user.role
      }
    });
  } catch (err) {
    console.error("GET user error:", err);
    res.status(500).json({ success: false, message: "Server error" });
  }
  finally {
    if (client) client.release();
  }
});

// ============================================================================
// UPDATE USER PROFILE (admin only)
// ============================================================================
app.put("/api/users/:id", verifyToken, async (req, res) => {
  const { id } = req.params;
  const { username, email } = req.body;
  const loggedInRole = req.user.role;

  if (loggedInRole !== 'admin') {
    return res.status(403).json({
      success: false,
      message: "Only admin users can update profiles"
    });
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    // Check if user is admin
    let isAdmin = await client.query(`SELECT id FROM public.admins WHERE id = $1`, [id]);
    if (isAdmin.rows.length > 0) {
      // Update admin (first_name = username, keep last_name)
      const result = await client.query(
        `UPDATE public.admins SET first_name = $1, email = $2 WHERE id = $3 RETURNING id, first_name, last_name, email`,
        [username, email, id]
      );
      const updated = result.rows[0];
      return res.json({
        success: true,
        data: {
          id: updated.id,
          name: `${updated.first_name} ${updated.last_name || ''}`.trim(),
          email: updated.email,
          role: 'admin'
        }
      });
    }

    // Update staff user
    const staffResult = await client.query(
      `UPDATE public.staff_users SET username = $1, email = $2, updated_at = CURRENT_TIMESTAMP
       WHERE id = $3 RETURNING id, username, email, role`,
      [username, email, id]
    );
    if (staffResult.rows.length === 0) {
      return res.status(404).json({ success: false, message: "User not found" });
    }
    const updated = staffResult.rows[0];
    res.json({
      success: true,
      data: {
        id: updated.id,
        name: updated.username,
        email: updated.email,
        role: updated.role
      }
    });
  } catch (err) {
    console.error("PUT user error:", err);
    if (err.code === '23505') {
      return res.status(400).json({ success: false, message: "Email or username already exists" });
    }
    res.status(500).json({ success: false, message: "Server error" });
  }
  finally {
    if (client) client.release();
  }
});
// ============================================================================
// CHANGE PASSWORD (unified for admins and staff)
// ============================================================================
app.put("/api/users/:id/change-password", verifyToken, async (req, res) => {
  const { id } = req.params;
  const { currentPassword, newPassword } = req.body;
  const loggedInUserId = req.user.userId; // from verifyToken

  // Security: user can only change their own password
  if (loggedInUserId !== id) {
    return res.status(403).json({
      success: false,
      message: "You can only change your own password"
    });
  }

  // Validate new password length (same as login requirement)
  if (!newPassword || newPassword.length < 6) {
    return res.status(400).json({
      success: false,
      message: "New password must be at least 6 characters"
    });
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    let storedHash = null;
    let tableName = '';
    let userId = null;

    // 1️⃣ Check admins table
    const adminRes = await client.query(
      `SELECT id, password_hash FROM public.admins WHERE id = $1`,
      [id]
    );
    if (adminRes.rows.length > 0) {
      storedHash = adminRes.rows[0].password_hash;
      tableName = 'admins';
      userId = adminRes.rows[0].id;
    } else {
      // 2️⃣ Check staff_users table (farm schema — primary)
      const staffRes = await client.query(
        `SELECT id, password_hash FROM staff_users WHERE id = $1`,
        [id]
      );
      if (staffRes.rows.length > 0) {
        storedHash = staffRes.rows[0].password_hash;
        tableName = 'staff_users';
        userId = staffRes.rows[0].id;
      }
    }

    if (!storedHash) {
      return res.status(404).json({
        success: false,
        message: "User not found"
      });
    }

    // 3️⃣ Verify current password (same bcrypt.compare as login)
    const isValid = await bcrypt.compare(currentPassword, storedHash);
    if (!isValid) {
      return res.status(400).json({
        success: false,
        message: "Current password is incorrect"
      });
    }

    // 4️⃣ Hash new password with same salt rounds (10, same as login)
    const saltRounds = 10;
    const newHashed = await bcrypt.hash(newPassword, saltRounds);

    // 5️⃣ Update password in correct table(s)
    if (tableName === 'admins') {
      await client.query(
        `UPDATE public.admins SET password_hash = $1 WHERE id = $2`,
        [newHashed, userId]
      );
    } else {
      // Update in farm schema (primary) and public auth index
      await client.query(
        `UPDATE staff_users SET password_hash = $1, updated_at = CURRENT_TIMESTAMP WHERE id = $2`,
        [newHashed, userId]
      );
      await pool.query(
        `UPDATE public.staff_users SET password_hash = $1, updated_at = CURRENT_TIMESTAMP WHERE id = $2`,
        [newHashed, userId]
      );
    }

    res.json({
      success: true,
      message: "Password changed successfully"
    });
  } catch (err) {
    console.error("❌ Change password error:", err);
    res.status(500).json({
      success: false,
      message: "Server error. Please try again."
    });
  }
  finally {
    if (client) client.release();
  }
});
// ============================================================================
// FARM SETTINGS (per admin, admin only for updates)
// ============================================================================

// GET /api/farm-settings
app.get("/api/farm-settings", verifyToken, cache.cacheRoute({ group: 'reference', ttl: 600 }), async (req, res) => {
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    let result = await client.query(`SELECT * FROM farm_settings WHERE admin_id = $1`, [adminId]);
    if (result.rows.length === 0) {
      result = await client.query(
        `INSERT INTO farm_settings (farm_name, location, contact, website, email, admin_id)
         VALUES ('CFMS', 'VIP Road, Siripuram, Vishakapatnam', '+919866323418',
                 'https://www.impacgo.com', 'impacgodeveloper@gmail.com', $1)
         RETURNING *`,
        [adminId]
      );
    }
    const row = result.rows[0];
    // Ensure milking_sessions is always a valid array
    if (!row.milking_sessions || !Array.isArray(row.milking_sessions)) {
      row.milking_sessions = ['morning', 'evening'];
    }
    res.json(row);
  } catch (error) {
    res.status(500).json({ success: false, message: "Server error" });
  }
  finally {
    if (client) client.release();
  }
});

// PUT /api/farm-settings
app.put("/api/farm-settings", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { farm_name, location, contact, website, email, milking_sessions, milking_frequency } = req.body;

  // Validate milking_sessions if provided
  const validSessions = ['morning', 'midday', 'evening'];
  let sessions = null;
  if (milking_sessions !== undefined) {
    if (!Array.isArray(milking_sessions) || milking_sessions.length === 0 ||
        !milking_sessions.every(s => validSessions.includes(s))) {
      return res.status(400).json({ success: false, message: 'milking_sessions must be a non-empty array of morning/midday/evening' });
    }
    sessions = JSON.stringify(milking_sessions);
  }

  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `UPDATE farm_settings
       SET farm_name          = COALESCE($1, farm_name),
           location           = COALESCE($2, location),
           contact            = COALESCE($3, contact),
           website            = COALESCE($4, website),
           email              = COALESCE($5, email),
           milking_sessions   = COALESCE($6::jsonb, milking_sessions),
           milking_frequency  = COALESCE($7, milking_frequency),
           updated_at         = CURRENT_TIMESTAMP
       WHERE admin_id = $8
       RETURNING *`,
      [farm_name||null, location||null, contact||null, website||null, email||null,
       sessions, milking_frequency||null, adminId]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Settings not found" });
    }
    res.json(result.rows[0]);
  } catch (error) {
    console.error('farm-settings PUT error:', error);
    res.status(500).json({ success: false, message: "Server error" });
  }
  finally {
    if (client) client.release();
  }
});
// ===== Milking Schedule — dedicated endpoint, self-healing columns =====
// GET /api/milk/milking-sessions
app.get('/api/milk/milking-sessions', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    // (columns ensured per farm by provisionSchemaExtras — no DDL/exclusive lock per request)
    const r = await client.query(
      `SELECT milking_sessions, milking_frequency FROM farm_settings WHERE admin_id = $1`,
      [req.admin_id]
    );
    if (r.rows.length === 0) {
      return res.json({ milking_sessions: ['morning', 'evening'], milking_frequency: 2 });
    }
    const row = r.rows[0];
    const sessions = Array.isArray(row.milking_sessions) && row.milking_sessions.length > 0
      ? row.milking_sessions
      : ['morning', 'evening'];
    res.json({ milking_sessions: sessions, milking_frequency: sessions.length });
  } catch (err) {
    console.error('GET milking-sessions error:', err.message);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// PUT /api/milk/milking-sessions
app.put('/api/milk/milking-sessions', verifyToken, async (req, res) => {
  const { milking_sessions } = req.body;
  const valid = ['morning', 'midday', 'evening'];

  if (!Array.isArray(milking_sessions) || milking_sessions.length === 0 ||
      !milking_sessions.every(s => valid.includes(s))) {
    return res.status(400).json({ success: false, message: 'milking_sessions must be a non-empty array of morning/midday/evening' });
  }

  // Keep order: morning → midday → evening
  const ordered = valid.filter(s => milking_sessions.includes(s));

  let client;
  try {
    client = await getClientDb(req.schema_name);
    // (columns ensured per farm by provisionSchemaExtras — no DDL/exclusive lock per request)

    // Try UPDATE first; if no row exists yet, INSERT a minimal row
    const upd = await client.query(`
      UPDATE farm_settings
         SET milking_sessions  = $1::jsonb,
             milking_frequency = $2
       WHERE admin_id = $3
    `, [JSON.stringify(ordered), ordered.length, req.admin_id]);

    if (upd.rowCount === 0) {
      // Farm settings row doesn't exist yet — create it
      await client.query(`
        INSERT INTO farm_settings (admin_id, farm_name, milking_sessions, milking_frequency)
        VALUES ($1, 'My Farm', $2::jsonb, $3)
      `, [req.admin_id, JSON.stringify(ordered), ordered.length]);
    }

    res.json({ success: true, milking_sessions: ordered, milking_frequency: ordered.length });
  } catch (err) {
    console.error('PUT milking-sessions error:', err.message);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ===== Missing sessions checker =====
// GET /api/milk/missing-sessions?cowId=X&date=YYYY-MM-DD
// Returns sessions that should have been recorded for `date` but weren't.
app.get('/api/milk/missing-sessions', verifyToken, async (req, res) => {
  const { cowId, date } = req.query;
  if (!cowId || !date) return res.status(400).json({ success: false, message: 'cowId and date required' });

  let client;
  try {
    client = await getClientDb(req.schema_name);
    // (columns ensured per farm by provisionSchemaExtras — no DDL/exclusive lock per request)
    const fsRes = await client.query(
      `SELECT milking_sessions FROM farm_settings WHERE admin_id = $1`,
      [req.admin_id]
    );
    const farmSessions = (fsRes.rows[0]?.milking_sessions) || ['morning', 'evening'];

    // Get that cow's milk entry for the given date
    const entryRes = await client.query(
      `SELECT morning_milk, morning_zero_reason,
              midday_milk,  midday_zero_reason,
              evening_milk, evening_zero_reason
       FROM milk_production_entries
       WHERE cow_id = $1 AND entry_date = $2 AND admin_id = $3`,
      [cowId, date, req.admin_id]
    );

    const missingSessions = [];

    if (entryRes.rows.length === 0) {
      // No entry at all for that date — all configured sessions are missing
      missingSessions.push(...farmSessions);
    } else {
      const e = entryRes.rows[0];
      const map = {
        morning: { milk: parseFloat(e.morning_milk) || 0, reason: e.morning_zero_reason },
        midday:  { milk: parseFloat(e.midday_milk)  || 0, reason: e.midday_zero_reason  },
        evening: { milk: parseFloat(e.evening_milk) || 0, reason: e.evening_zero_reason },
      };
      for (const session of farmSessions) {
        const s = map[session];
        // Missing = milk is 0 AND no reason was recorded
        if (s.milk === 0 && !s.reason) missingSessions.push(session);
      }
    }

    res.json({ success: true, date, cow_id: cowId, missing_sessions: missingSessions });
  } catch (err) {
    console.error('missing-sessions error:', err.message);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ===== Platform Settings (Super Admin only) =====

// Ensure extra columns exist on first request
async function ensurePlatformSettingsColumns() {
  const step = async (sql) => {
    try { await pool.query(sql); } catch (e) {}
  };
  await step(`ALTER TABLE platform_settings ADD COLUMN IF NOT EXISTS monthly_price NUMERIC(10,2) DEFAULT 99`);
  await step(`ALTER TABLE platform_settings ADD COLUMN IF NOT EXISTS yearly_price  NUMERIC(10,2) DEFAULT 999`);
  await step(`ALTER TABLE platform_settings ADD COLUMN IF NOT EXISTS discount_pct  NUMERIC(5,2)  DEFAULT 15`);
  await step(`ALTER TABLE platform_settings ADD COLUMN IF NOT EXISTS stripe_public_key TEXT DEFAULT ''`);
  await step(`ALTER TABLE platform_settings ADD COLUMN IF NOT EXISTS stripe_secret_key TEXT DEFAULT ''`);
  await step(`ALTER TABLE platform_settings ADD COLUMN IF NOT EXISTS auto_renew     BOOLEAN DEFAULT TRUE`);
  await step(`ALTER TABLE platform_settings ADD COLUMN IF NOT EXISTS email_alerts   BOOLEAN DEFAULT TRUE`);
  await step(`ALTER TABLE platform_settings ADD COLUMN IF NOT EXISTS payment_alerts BOOLEAN DEFAULT TRUE`);
}
ensurePlatformSettingsColumns();

app.get("/api/settings/platform", verifySuperAdminToken, async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT trial_days, currency, timezone,
              monthly_price, yearly_price, discount_pct,
              stripe_public_key, stripe_secret_key,
              auto_renew, email_alerts, payment_alerts
       FROM platform_settings LIMIT 1`
    );
    if (result.rows.length === 0) {
      return res.json({
        trial_days: 15, currency: "INR", timezone: "IST",
        monthly_price: 99, yearly_price: 999, discount_pct: 15,
        stripe_public_key: '', stripe_secret_key: '',
        auto_renew: true, email_alerts: true, payment_alerts: true
      });
    }
    res.json(result.rows[0]);
  } catch (err) {
    console.error("Error fetching platform settings:", err);
    res.status(500).json({ error: "Failed to fetch platform settings" });
  }
});

app.put("/api/settings/platform", verifySuperAdminToken, async (req, res) => {
  const {
    trial_days, currency, timezone,
    monthly_price, yearly_price, discount_pct,
    stripe_public_key, stripe_secret_key,
    auto_renew, email_alerts, payment_alerts
  } = req.body;

  if (!trial_days || typeof trial_days !== "number" || trial_days < 1) {
    return res.status(400).json({ error: "trial_days must be a positive number" });
  }
  if (!currency || currency.length !== 3) {
    return res.status(400).json({ error: "currency must be a 3-letter code" });
  }

  try {
    await pool.query(
      `UPDATE platform_settings
       SET trial_days        = $1,
           currency          = $2,
           timezone          = $3,
           monthly_price     = $4,
           yearly_price      = $5,
           discount_pct      = $6,
           stripe_public_key = $7,
           stripe_secret_key = $8,
           auto_renew        = $9,
           email_alerts      = $10,
           payment_alerts    = $11,
           updated_at        = CURRENT_TIMESTAMP
       WHERE id = (SELECT id FROM platform_settings LIMIT 1)`,
      [
        trial_days, currency, timezone ?? 'IST',
        monthly_price ?? 99, yearly_price ?? 999, discount_pct ?? 15,
        stripe_public_key ?? '', stripe_secret_key ?? '',
        auto_renew ?? true, email_alerts ?? true, payment_alerts ?? true
      ]
    );
    auditLog(req, 'settings_updated', { targetName: 'Platform settings', details: { reason: Object.keys(req.body || {}).join(', ') } });
    res.json({ success: true, message: "Settings saved" });
  } catch (err) {
    console.error("Error updating platform settings:", err);
    res.status(500).json({ error: "Failed to update settings" });
  }
});
app.post("/api/issues", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const {
      cowTag,
      issueType,
      description,
      priority,
      reportedBy,
    } = req.body;
    const adminId = req.admin_id; // from verifyToken

    // Validate required fields
    if (!cowTag || !description) {
      return res.status(400).json({
        success: false,
        message: "Cow tag and description are required"
      });
    }

    // Verify cow exists under this admin
    const cowCheck = await client.query(
      `SELECT id FROM cows WHERE tag_number = $1 AND admin_id = $2`,
      [cowTag, adminId]
    );
    if (cowCheck.rows.length === 0) {
      return res.status(404).json({
        success: false,
        message: "Cow not found"
      });
    }

    const cowId = cowCheck.rows[0].id;

    const result = await client.query(
      `INSERT INTO issues_reports
       (cow_id, cow_tag, issue_type, description, priority, reported_by, admin_id, created_at, resolved)
       VALUES ($1, $2, $3, $4, $5, $6, $7, NOW(), false)
       RETURNING *`,
      [
        cowId,
        cowTag,
        issueType || "general",
        description,
        priority || "medium",
        reportedBy || null,
        adminId
      ]
    );

    res.status(201).json({
      success: true,
      message: "Issue reported successfully",
      data: result.rows[0]
    });
  } catch (err) {
    console.error("Error creating issue:", err);
    res.status(500).json({
      success: false,
      message: "Failed to report issue"
    });
  }
  finally {
    if (client) client.release();
  }
});
app.put("/api/cows/:cowId", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { cowId } = req.params;
    const data = req.body;
    const adminId = req.admin_id;

    await client.query("BEGIN");

    // 1. Verify ownership
    const cowCheck = await client.query(
      "SELECT id FROM cows WHERE id = $1 AND admin_id = $2 AND is_active = true",
      [cowId, adminId]
    );
    if (cowCheck.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Cow not found or access denied." });
    }

    // 2. Build dynamic UPDATE query (only provided fields)
    const allowedFields = [
      "serial_number", "tag_number", "breed", "age", "lactation_count", "status",
      "block_id", "purchase_date", "purchase_area", "seller_name", "seller_contact",
      "pregnancy_month", "delivery_date", "expected_delivery_date",
      "insurance_purchase_date", "insurance_expiry_date", "claim_value", "premium_value",
      "notes", "birth_date", "parent_cow_id", "has_calf", "is_active"
    ];
    const fields = [];
    const values = [];
    let idx = 1;

    for (const field of allowedFields) {
      if (data[field] !== undefined) {
        fields.push(`${field} = $${idx++}`);
        values.push(data[field]);
      }
    }
    if (fields.length === 0) {
      return res.status(400).json({ success: false, message: "No fields to update." });
    }
    fields.push('updated_at = NOW()');
    values.push(cowId);   // WHERE id = $idx
    values.push(adminId); // AND admin_id = $idx+1
    const sql = `
      UPDATE cows
      SET ${fields.join(', ')}
      WHERE id = $${idx} AND admin_id = $${idx + 1}
      RETURNING *
    `;

    const result = await client.query(sql, values);
    await client.query("COMMIT");

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Cow not found or access denied." });
    }
    res.json({ success: true, data: result.rows[0] });
  } catch (error) {
    await client.query("ROLLBACK");
    console.error("Update cow error:", error);
    if (error.code === "23505") {
      return res.status(409).json({ success: false, message: "Tag number already exists." });
    }
    res.status(500).json({ success: false, message: error.message });
  } finally {
    if (client) client.release();
  }
});
/* =====================================
   ANIMAL REPORT (Cows + Calves Summary)
===================================== */
app.get("/api/reports/animals", verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  const adminId = req.admin_id;
  const { filter = "month" } = req.query;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    let dateCondition = "";
    if (filter === "day") {
      dateCondition = "c.created_at::date = CURRENT_DATE";
    } else if (filter === "week") {
      dateCondition = "c.created_at >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "month") {
      dateCondition = "c.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
    } else {
      dateCondition = "c.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    // 1. Cow summary by status — active cows grouped by (status, has_calf), read
    // index-only from idx_q_cows_admin_status_active (a handful of rows), then
    // totalled here. Same values and types (bigint → string) as the former seven
    // COUNT(*) FILTER columns over every cow (100k cows: 56 ms → 13 ms).
    const summaryResult = await client.query(`
      SELECT c.status, c.has_calf, COUNT(*)::int AS n
      FROM cows c
      WHERE c.admin_id = $1 AND c.is_active = true
      GROUP BY c.status, c.has_calf
    `, [adminId]);
    const countWhere = (pred) => String(summaryResult.rows.reduce((s, r) => s + (pred(r) ? r.n : 0), 0));
    const summary = {
      total_cows:  countWhere(() => true),
      lactating:   countWhere(r => r.status === 'Lactating'),
      pregnant:    countWhere(r => r.status === 'Pregnant'),
      dry:         countWhere(r => r.status === 'Dry'),
      sick:        countWhere(r => r.status === 'Sick'),
      open_status: countWhere(r => r.status === 'Open'),
      with_calf:   countWhere(r => r.has_calf === true),
    };

    // 2. Calf summary
    const calfQuery = `
      SELECT
        COUNT(*) FILTER (WHERE ca.is_active = true) AS total_calves,
        COUNT(*) FILTER (WHERE ca.gender = 'Male' AND ca.is_active = true) AS male_calves,
        COUNT(*) FILTER (WHERE ca.gender = 'Female' AND ca.is_active = true) AS female_calves
      FROM calves ca
      WHERE ca.admin_id = $1
    `;
    const calfResult = await client.query(calfQuery, [adminId]);
    const calfSummary = calfResult.rows[0];

    // 3. Block-wise distribution — per-block counts index-only from
    // idx_q_cows_block_status_active (every count is of active cows only, which is
    // exactly that partial index). 100k cows: 60 ms → 11 ms.
    const blockQuery = `
      SELECT
        b.block_name,
        b.block_type,
        a.cow_count,
        a.lactating,
        a.sick
      FROM blocks b
      CROSS JOIN LATERAL (
        SELECT COUNT(*) AS cow_count,
               COUNT(*) FILTER (WHERE c.status = 'Lactating') AS lactating,
               COUNT(*) FILTER (WHERE c.status = 'Sick') AS sick
        FROM cows c
        WHERE c.block_id = b.id AND c.is_active = true
      ) a
      WHERE b.admin_id = $1
      ORDER BY a.cow_count DESC, b.block_name
    `;
    const blockResult = await client.query(blockQuery, [adminId]);

    // 4. Recently added animals (filtered by date)
    const recentQuery = `
      SELECT
        c.tag_number,
        c.breed,
        c.status,
        c.age,
        b.block_name,
        c.created_at
      FROM cows c
      LEFT JOIN blocks b ON c.block_id = b.id
      WHERE c.admin_id = $1
        AND ${dateCondition.replace('c.created_at', 'c.created_at')}
        AND c.is_active = true
      ORDER BY c.created_at DESC
      LIMIT 50
    `;
    const recentResult = await client.query(recentQuery, [adminId]);

    // 5. Daily trend for chart
    const trendQuery = `
      SELECT
        c.created_at::date AS date,
        COUNT(*) AS count
      FROM cows c
      WHERE c.admin_id = $1
        AND ${dateCondition}
        AND c.is_active = true
      GROUP BY c.created_at::date
      ORDER BY date ASC
    `;
    const trendResult = await client.query(trendQuery, [adminId]);

    // 6. Insurance expiring soon (next 30 days)
    const insuranceQuery = `
      SELECT
        c.tag_number,
        c.breed,
        c.insurance_expiry_date,
        b.block_name
      FROM cows c
      LEFT JOIN blocks b ON c.block_id = b.id
      WHERE c.admin_id = $1
        AND c.insurance_expiry_date IS NOT NULL
        AND c.insurance_expiry_date BETWEEN CURRENT_DATE AND CURRENT_DATE + INTERVAL '30 days'
        AND c.is_active = true
      ORDER BY c.insurance_expiry_date ASC, c.tag_number
    `;
    const insuranceResult = await client.query(insuranceQuery, [adminId]);

    res.json({
      success: true,
      filter,
      summary: {
        ...summary,
        ...calfSummary,
        total_animals: Number(summary.total_cows) + Number(calfSummary.total_calves),
      },
      block_data: blockResult.rows,
      recent_additions: recentResult.rows,
      daily_data: trendResult.rows,
      insurance_expiring: insuranceResult.rows,
    });
  } catch (err) {
    console.error("Animal Report Error:", err);
    res.status(500).json({ error: "Animal report failed", details: err.message });
  }
  finally {
    if (client) client.release();
  }
});
/* =====================================
   FEED REPORT (Consumption Summary)
===================================== */
app.get("/api/reports/feed", verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  const adminId = req.admin_id || req.user?.admin_id;
  const { filter = "month", startDate, endDate } = req.query;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    let dc = "";     // direct condition (feed_consumption_entries)
    let fdc = "";    // join condition (fce alias)
    const params = [adminId];

    if (filter === "day") {
      dc = "entry_date = CURRENT_DATE"; fdc = "fce.entry_date = CURRENT_DATE";
    } else if (filter === "week") {
      dc = "entry_date >= CURRENT_DATE - INTERVAL '7 days'"; fdc = "fce.entry_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "custom" && startDate && endDate) {
      dc = "entry_date BETWEEN $2::date AND $3::date"; fdc = "fce.entry_date BETWEEN $2::date AND $3::date";
      params.push(startDate, endDate);
    } else {
      dc = "entry_date >= DATE_TRUNC('month', CURRENT_DATE)"; fdc = "fce.entry_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    const ALL_STATIC = `
      morning_dry_grass + evening_dry_grass +
      morning_green_grass + evening_green_grass +
      morning_maize + evening_maize +
      morning_mineral + evening_mineral +
      morning_protein + evening_protein +
      morning_rm + evening_rm +
      morning_oil_cakes + evening_oil_cakes +
      morning_salts + evening_salts +
      COALESCE(calcium,0) + COALESCE(magnesium,0) + COALESCE(jaggery,0) + COALESCE(mustard_oil,0)
    `;

    const [summaryRes, dynamicTotalRes, trendRes, dynamicTrendRes, itemBreakdownRes] = await Promise.all([
      client.query(`
        SELECT
          COUNT(DISTINCT entry_date)                                      AS total_entries,
          COUNT(DISTINCT cow_id)                                          AS total_cows_fed,
          COALESCE(SUM(morning_dry_grass   + evening_dry_grass),   0)    AS dry_grass,
          COALESCE(SUM(morning_green_grass + evening_green_grass), 0)    AS green_grass,
          COALESCE(SUM(morning_maize       + evening_maize),       0)    AS maize,
          COALESCE(SUM(morning_protein     + evening_protein),     0)    AS protein,
          COALESCE(SUM(morning_mineral     + evening_mineral),     0)    AS mineral,
          COALESCE(SUM(morning_rm          + evening_rm),          0)    AS rm,
          COALESCE(SUM(morning_oil_cakes   + evening_oil_cakes),   0)    AS oil_cakes,
          COALESCE(SUM(morning_salts       + evening_salts),       0)    AS salts,
          COALESCE(SUM(COALESCE(calcium,0)+COALESCE(magnesium,0)+COALESCE(jaggery,0)+COALESCE(mustard_oil,0)),0) AS supplements,
          COALESCE(SUM(${ALL_STATIC}), 0)                                AS total_static_feed
        FROM feed_consumption_entries
        WHERE admin_id = $1 AND ${dc}
      `, params),
      client.query(`
        SELECT COALESCE(SUM(fie.morning_quantity + fie.evening_quantity), 0) AS total_dynamic_feed
        FROM feed_item_entries fie
        JOIN feed_consumption_entries fce ON fce.id = fie.feed_entry_id
        WHERE fce.admin_id = $1 AND ${fdc}
      `, params),
      client.query(`
        SELECT entry_date AS date, COALESCE(SUM(${ALL_STATIC}), 0) AS static_qty
        FROM feed_consumption_entries
        WHERE admin_id = $1 AND ${dc}
        GROUP BY entry_date ORDER BY entry_date ASC
      `, params),
      client.query(`
        SELECT fce.entry_date AS date,
          COALESCE(SUM(fie.morning_quantity + fie.evening_quantity), 0) AS dynamic_qty
        FROM feed_item_entries fie
        JOIN feed_consumption_entries fce ON fce.id = fie.feed_entry_id
        WHERE fce.admin_id = $1 AND ${fdc}
        GROUP BY fce.entry_date ORDER BY fce.entry_date ASC
      `, params),
      client.query(`
        SELECT ii.name AS item_name,
          COALESCE(SUM(fie.morning_quantity + fie.evening_quantity), 0) AS quantity,
          ii.unit
        FROM feed_item_entries fie
        JOIN feed_consumption_entries fce ON fce.id = fie.feed_entry_id
        JOIN inventory_items ii ON ii.id = fie.inventory_item_id
        WHERE fce.admin_id = $1 AND ${fdc}
        GROUP BY ii.id, ii.name, ii.unit
        ORDER BY quantity DESC
      `, params),
    ]);

    const s     = summaryRes.rows[0];
    const dynTotal = parseFloat(dynamicTotalRes.rows[0].total_dynamic_feed) || 0;
    const staticTotal = parseFloat(s.total_static_feed) || 0;
    const totalFeed   = staticTotal + dynTotal;
    const totalEntries = parseInt(s.total_entries) || 0;
    const avgDaily = totalEntries > 0 ? totalFeed / totalEntries : 0;

    // Merge dynamic qty into daily trend
    const dynByDate = {};
    dynamicTrendRes.rows.forEach(r => { dynByDate[r.date] = parseFloat(r.dynamic_qty) || 0; });
    const dailyData = trendRes.rows.map(r => ({
      date:       r.date,
      static_qty: parseFloat(r.static_qty) || 0,
      dynamic_qty: dynByDate[r.date] || 0,
      total_qty:  (parseFloat(r.static_qty) || 0) + (dynByDate[r.date] || 0),
    }));

    // Build type breakdown from summary (filter out zeros)
    const typeBreakdown = [
      { type: 'Dry Grass',   qty: parseFloat(s.dry_grass)   || 0 },
      { type: 'Green Grass', qty: parseFloat(s.green_grass) || 0 },
      { type: 'Maize',       qty: parseFloat(s.maize)       || 0 },
      { type: 'Protein',     qty: parseFloat(s.protein)     || 0 },
      { type: 'Mineral',     qty: parseFloat(s.mineral)     || 0 },
      { type: 'Rice Meal',   qty: parseFloat(s.rm)          || 0 },
      { type: 'Oil Cakes',   qty: parseFloat(s.oil_cakes)   || 0 },
      { type: 'Salts',       qty: parseFloat(s.salts)       || 0 },
      { type: 'Supplements', qty: parseFloat(s.supplements) || 0 },
    ].filter(t => t.qty > 0).sort((a, b) => b.qty - a.qty);

    res.json({
      summary: {
        total_feed:        totalFeed,
        total_static_feed: staticTotal,
        total_dynamic_feed: dynTotal,
        total_entries:     totalEntries,
        total_cows_fed:    parseInt(s.total_cows_fed) || 0,
        avg_daily_kg:      parseFloat(avgDaily.toFixed(2)),
      },
      daily_data:     dailyData,
      type_breakdown: typeBreakdown,
      item_breakdown: itemBreakdownRes.rows,
    });

  } catch (err) {
    console.error("Feed Report API Error:", err);
    res.status(500).json({ error: "Failed to generate feed report" });
  } finally {
    if (client) client.release();
  }
});
// ----------------------------------------------------------------------------
// POST /api/calf-treatments — Create a treatment record for a calf
// ----------------------------------------------------------------------------
app.post("/api/calf-treatments", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const {
      calfTag,
      treatmentType,
      medicationName,
      diagnosis,
      dosage,
      route,
      frequency,
      duration,
      treatmentDate,
      treatmentTime,
      requiresFollowup,
      nextTreatmentDate,
      followupInstructions,
      notes,
    } = req.body;
    const adminId = req.admin_id;

    if (!calfTag || !medicationName || !diagnosis || !treatmentDate) {
      return res.status(400).json({
        success: false,
        message: "calfTag, medicationName, diagnosis and treatmentDate are required",
      });
    }

    const calf = await resolveCalfByTag(calfTag, adminId, client);
    if (!calf) {
      return res.status(404).json({ success: false, message: "Calf not found" });
    }

    await client.query("BEGIN");

    const treatmentResult = await client.query(
      `INSERT INTO treatments (
         calf_tag, calf_id, treatment_type, medication_name, diagnosis, dosage,
         administration_route, frequency, duration, treatment_date, treatment_time,
         requires_followup, next_treatment_date, followup_instructions, notes, admin_id
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)
       RETURNING *`,
      [
        calfTag, calf.id, treatmentType, medicationName, diagnosis, dosage,
        route, frequency, duration, treatmentDate, treatmentTime || null,
        requiresFollowup || false, nextTreatmentDate || null,
        followupInstructions || null, notes || null, adminId,
      ]
    );
    const newTreatment = treatmentResult.rows[0];

    // Auto-create administration detail record (mirrors cow flow)
    await client.query(
      `INSERT INTO treatment_administration_details (
         treatment_id, administration_date, administration_time,
         administration_route, frequency, duration, notes, admin_id
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
      [
        newTreatment.id, treatmentDate, treatmentTime || null,
        route, frequency, duration, notes || null, adminId,
      ]
    );

    await client.query("COMMIT");

    res.status(201).json({
      success: true,
      message: "Calf treatment record created",
      data: newTreatment,
    });
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("❌ Calf treatment creation error:", err);
    res.status(500).json({ success: false, message: "Failed to create calf treatment" });
  } finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/calf-treatments — All calf treatments for this admin
// ----------------------------------------------------------------------------
app.get("/api/calf-treatments", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    if (await pageIfRequested(req, res, client, { sql: `SELECT t.id, t.calf_tag, t.treatment_type, t.medication_name, t.diagnosis, t.treatment_date, t.next_treatment_date, t.requires_followup, t.dosage, t.administration_route, t.notes, c.tag_number as calf_tag_ref, c.breed FROM treatments t JOIN calves c ON t.calf_id = c.id WHERE t.admin_id = $1 AND t.calf_id IS NOT NULL AND c.is_active = true AND COALESCE(t.is_active, true) = true`, params: [req.admin_id], sort: ['treatment_date', 'next_treatment_date'], search: ['calf_tag', 'medication_name', 'diagnosis', 'treatment_type'], date: 'treatment_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT t.id, t.calf_tag, t.treatment_type, t.medication_name, t.diagnosis,
              t.treatment_date, t.next_treatment_date, t.requires_followup,
              t.dosage, t.administration_route, t.notes,
              c.tag_number as calf_tag_ref, c.breed
       FROM treatments t
       JOIN calves c ON t.calf_id = c.id
       WHERE t.admin_id = $1 AND t.calf_id IS NOT NULL
         AND c.is_active = true
         AND COALESCE(t.is_active, true) = true
       ORDER BY t.treatment_date DESC`,
      [adminId]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("Error fetching calf treatments:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/calf-treatments/calf/:calfTag — Treatment history for one calf
// ----------------------------------------------------------------------------
app.get("/api/calf-treatments/calf/:calfTag", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { calfTag } = req.params;
    const adminId = req.admin_id;

    if (await pageIfRequested(req, res, client, { sql: `SELECT t.id, t.treatment_type, t.treatment_date, t.medication_name, t.diagnosis, t.dosage, t.administration_route, t.notes, t.requires_followup, t.next_treatment_date, t.followup_instructions FROM treatments t JOIN calves c ON t.calf_id = c.id WHERE t.calf_tag = $1 AND t.admin_id = $2 AND c.is_active = true AND COALESCE(t.is_active, true) = true`, params: [req.params.calfTag, req.admin_id], sort: ['treatment_date'], date: 'treatment_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT t.id, t.treatment_type, t.treatment_date, t.medication_name,
              t.diagnosis, t.dosage, t.administration_route, t.notes,
              t.requires_followup, t.next_treatment_date, t.followup_instructions
       FROM treatments t
       JOIN calves c ON t.calf_id = c.id
       WHERE t.calf_tag = $1 AND t.admin_id = $2 AND c.is_active = true
         AND COALESCE(t.is_active, true) = true
       ORDER BY t.treatment_date DESC`,
      [calfTag, adminId]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("Calf treatments fetch error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// PATCH /api/calf-treatments/:id — Partial update (followup, notes)
// ----------------------------------------------------------------------------
app.patch("/api/calf-treatments/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const { requiresFollowup, nextTreatmentDate, followupInstructions, notes } = req.body;

    const updates = [];
    const values = [];
    let idx = 1;

    if (requiresFollowup !== undefined) {
      updates.push(`requires_followup = $${idx++}`); values.push(requiresFollowup);
    }
    if (nextTreatmentDate !== undefined) {
      updates.push(`next_treatment_date = $${idx++}`); values.push(nextTreatmentDate);
    }
    if (followupInstructions !== undefined) {
      updates.push(`followup_instructions = $${idx++}`); values.push(followupInstructions);
    }
    if (notes !== undefined) {
      updates.push(`notes = $${idx++}`); values.push(notes);
    }

    if (updates.length === 0) {
      return res.status(400).json({ success: false, message: "No fields to update" });
    }

    values.push(id, adminId);
    const result = await client.query(
      `UPDATE treatments
       SET ${updates.join(", ")}, updated_at = NOW()
       WHERE id = $${idx} AND admin_id = $${idx + 1} AND calf_id IS NOT NULL
       RETURNING *`,
      values
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Calf treatment not found" });
    }
    res.json({ success: true, message: "Updated", data: result.rows[0] });
  } catch (err) {
    console.error("Error updating calf treatment:", err);
    res.status(500).json({ success: false, message: "Failed to update", error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// DELETE /api/calf-treatments/:id — soft delete (is_active=false)
// ----------------------------------------------------------------------------
app.delete("/api/calf-treatments/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;

    const result = await client.query(
      `UPDATE treatments
       SET is_active = false, updated_at = NOW()
       WHERE id = $1 AND admin_id = $2 AND calf_id IS NOT NULL
       RETURNING id`,
      [id, adminId]
    );
    if (result.rowCount === 0) {
      return res.status(404).json({ success: false, message: "Calf treatment not found" });
    }
    res.json({ success: true, message: "Calf treatment deleted" });
  } catch (err) {
    console.error("Error deleting calf treatment:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/calf-treatments/followups — Pending followups for calves
// ----------------------------------------------------------------------------
app.get("/api/calf-treatments/followups", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const followupSql = `SELECT t.*, c.tag_number, c.breed
       FROM treatments t
       JOIN calves c ON t.calf_id = c.id
       WHERE t.admin_id = $1
         AND t.calf_id IS NOT NULL
         AND t.requires_followup = true
         AND t.next_treatment_date IS NOT NULL
         AND c.is_active = true
         AND COALESCE(t.is_active, true) = true`;
    // Opt-in paging (?limit / cursor), same as /api/treatments/followups; legacy response unchanged
    if (await pageIfRequested(req, res, client, { sql: followupSql, params: [adminId], sort: ['next_treatment_date'], sortDir: 'ASC',
      search: ['tag_number', 'medication_name', 'diagnosis'], date: 'next_treatment_date' })) return;
    const result = await client.query(`${followupSql}
       ORDER BY t.next_treatment_date ASC`, [adminId]);
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("Calf followups error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});


// ============================================================================
// ============================================================================
//                         CALF VACCINATIONS
// ============================================================================
// ============================================================================

// ----------------------------------------------------------------------------
// POST /api/calf-vaccinations — Create a vaccination for a calf
// ----------------------------------------------------------------------------
app.post("/api/calf-vaccinations", verifyToken, async (req, res) => {

  let client;
  try {
    client = await getClientDb(req.schema_name);

    const {

      vaccineName, disease, vaccineType, manufacturer, batchNumber,

      dosage, route, administrator,

      scheduledDate, administeredDate, nextDueDate, status,

      calfTag, calves, blocks, calf_id, // Added calf_id from body

      boosterRequired, hasSideEffects, remarks,

    } = req.body;

    // FIX: Match your middleware's adminId location

    const adminId = req.admin_id;

    if (!vaccineName || !disease || !vaccineType || !scheduledDate) {

      return res.status(400).json({

        success: false,

        message: "vaccineName, disease, vaccineType and scheduledDate are required",

      });

    }

    let finalCalfId = calf_id || null; // Start with ID from frontend if provided

    let blockId = null;

    // 1. Resolve Calf ID if not already provided

    if (!finalCalfId) {

        if (calfTag) {

          const calfResult = await client.query(

            "SELECT id FROM calves WHERE tag_number = $1 AND admin_id = $2 LIMIT 1",

            [calfTag, adminId]

          );

          if (calfResult.rows.length > 0) finalCalfId = calfResult.rows[0].id;

        }

        if (!finalCalfId && Array.isArray(calves) && calves.length > 0) {

          finalCalfId = calves[0].calf_id || calves[0].id;

        }

    }

    // 2. Resolve Block ID

    if (Array.isArray(blocks) && blocks.length > 0) {

      const r = await client.query(

        `SELECT id FROM blocks WHERE block_name = $1 AND admin_id = $2 LIMIT 1`,

        [String(blocks[0]).trim(), adminId]

      );

      if (r.rows.length > 0) blockId = r.rows[0].id;

    }

    // 3. Perform INSERT (Removed 'cows' and 'calves' columns)

    const result = await client.query(

      `INSERT INTO vaccinations (

         vaccine_name, disease, vaccine_type, animal_category, manufacturer,

         batch_number, dosage, route, administrator,

         scheduled_date, administered_date, next_due_date, status,

         blocks, calf_id, block_id,

         booster_required, has_side_effects, remarks, admin_id

       ) VALUES (

         $1, $2, $3, $4, $5, $6, $7, $8, $9, $10,

         $11, $12, $13, $14, $15, $16,

         $17, $18, $19, $20

       ) RETURNING *`,

      [

        vaccineName, disease, vaccineType, "Calf",

        manufacturer || null, batchNumber || null, dosage || null, route || null,

        administrator || null,

        scheduledDate, administeredDate || null, nextDueDate || null,

        status || "Scheduled",

        blocks || [], finalCalfId, blockId,

        boosterRequired || false, hasSideEffects || false,

        remarks || null, adminId,

      ]

    );

    res.status(201).json({

      success: true,

      message: "Calf vaccination created successfully",

      data: result.rows[0],

    });

  } catch (err) {

    console.error("Calf vaccination insert error:", err);

    res.status(500).json({ success: false, message: err.message });

  }
  finally {
    if (client) client.release();
  }

});




// ----------------------------------------------------------------------------
// GET /api/calf-vaccinations — All calf vaccinations
// ----------------------------------------------------------------------------
app.get("/api/calf-vaccinations", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { status } = req.query;

    let query = `
      SELECT v.*, c.tag_number as calf_tag_ref, c.breed
      FROM vaccinations v
      LEFT JOIN calves c ON v.calf_id = c.id
      WHERE v.admin_id = $1
        AND v.is_active = true
        AND (v.calf_id IS NOT NULL OR v.animal_category = 'Calf')
    `;
    const values = [adminId];
    if (status) { query += ` AND v.status = $2`; values.push(status); }
    if (await pageIfRequested(req, res, client, { sql: query, params: values, sort: ['scheduled_date', 'administered_date'], search: ['vaccine_name', 'disease', 'calf_tag_ref'], date: 'scheduled_date', extra: rows => ({ count: rows.length }) })) return; // opt-in pagination
    query += ` ORDER BY v.scheduled_date DESC`;

    const result = await client.query(query, values);
    res.json({ success: true, count: result.rows.length, data: result.rows });
  } catch (err) {
    console.error("Calf vaccinations fetch error:", err);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/calf-vaccinations/calf/:calfTag — One calf's vaccination history
// ----------------------------------------------------------------------------
app.get("/api/calf-vaccinations/calf/:calfTag", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { calfTag } = req.params;
    const adminId = req.admin_id;

    const calf = await resolveCalfByTag(calfTag, adminId, client);
    if (!calf) return res.status(404).json({ success: false, message: "Calf not found" });

    if (await pageIfRequested(req, res, client, { sql: `SELECT v.* FROM vaccinations v WHERE v.admin_id = $1 AND v.calf_id = $2 AND v.is_active = true`, params: [req.admin_id, calf.id], sort: ['scheduled_date'], date: 'scheduled_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT v.*
       FROM vaccinations v
       WHERE v.admin_id = $1 AND v.calf_id = $2 AND v.is_active = true
       ORDER BY v.scheduled_date DESC`,
      [adminId, calf.id]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("Calf vaccination history error:", err);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// PUT /api/calf-vaccinations/:id — Update
// ----------------------------------------------------------------------------
app.put("/api/calf-vaccinations/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const {
      vaccineName, disease, vaccineType, manufacturer, batchNumber,
      dosage, route, administrator,
      scheduledDate, administeredDate, nextDueDate, status,
      blocks, calves, boosterRequired, hasSideEffects, remarks,
    } = req.body;

    const result = await client.query(
      `UPDATE vaccinations SET
         vaccine_name=$1, disease=$2, vaccine_type=$3, manufacturer=$4,
         batch_number=$5, dosage=$6, route=$7, administrator=$8,
         scheduled_date=$9, administered_date=$10, next_due_date=$11, status=$12,
         blocks=$13, calves=$14, booster_required=$15, has_side_effects=$16,
         remarks=$17, updated_at = CURRENT_TIMESTAMP
       WHERE id=$18 AND admin_id=$19 AND calf_id IS NOT NULL
       RETURNING *`,
      [
        vaccineName, disease, vaccineType, manufacturer,
        batchNumber, dosage, route, administrator,
        scheduledDate, administeredDate, nextDueDate, status,
        blocks || [], JSON.stringify(calves || []),
        boosterRequired, hasSideEffects, remarks, id, adminId,
      ]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Calf vaccination not found" });
    }
    res.json({ success: true, message: "Updated", data: result.rows[0] });
  } catch (err) {
    console.error("Calf vaccination update error:", err);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// PATCH /api/calf-vaccinations/:id/status — Quick status change
// ----------------------------------------------------------------------------
app.patch("/api/calf-vaccinations/:id/status", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const { status, administeredDate } = req.body;

    const result = await client.query(
      `UPDATE vaccinations SET
         status = $1, administered_date = $2, updated_at = CURRENT_TIMESTAMP
       WHERE id = $3 AND admin_id = $4 AND calf_id IS NOT NULL
       RETURNING *`,
      [status, administeredDate || null, id, adminId]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Calf vaccination not found" });
    }
    res.json({ success: true, message: "Status updated", data: result.rows[0] });
  } catch (err) {
    console.error("Calf vaccination status error:", err);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// DELETE /api/calf-vaccinations/:id — Soft delete
// ----------------------------------------------------------------------------
app.delete("/api/calf-vaccinations/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const result = await client.query(
      `UPDATE vaccinations SET is_active = false, updated_at = CURRENT_TIMESTAMP
       WHERE id = $1 AND admin_id = $2 AND calf_id IS NOT NULL
       RETURNING id`,
      [id, adminId]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Calf vaccination not found" });
    }
    res.json({ success: true, message: "Calf vaccination deleted" });
  } catch (err) {
    console.error("Calf vaccination delete error:", err);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});


// ============================================================================
// ============================================================================
//                       CALF HEALTH ISSUES
// ============================================================================
// ============================================================================

// ----------------------------------------------------------------------------
// POST /api/calf-healthissue — Report a health issue for a calf
// ----------------------------------------------------------------------------
app.post("/api/calf-healthissue", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const {
      calfTag, issueType, issueName, notes, treatmentGiven,
      priority, immediateAction, description,
    } = req.body;
    const adminId = req.admin_id; // ← fixed: was req.admin_id

    if (!calfTag || !issueType || !issueName || !priority || !description) {
      return res.status(400).json({ success: false, message: "Missing required fields" });
    }

    const calf = await resolveCalfByTag(calfTag, adminId, client);
    if (!calf) {
      return res.status(404).json({ success: false, message: "Calf not found" });
    }

    const result = await client.query(
      `INSERT INTO issues_reports (
         calf_tag, calf_id, issue_type, issue_name, notes, treatment_given,
         priority, immediate_action_required, description,
         admin_id, is_active, created_at
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10, true, NOW())
       RETURNING *`,
      // ↑ added is_active and created_at, removed resolved
      [
        calfTag, calf.id, issueType, issueName,
        notes || null, treatmentGiven || null,
        priority, immediateAction || false, description, adminId,
      ]
    );

    res.status(201).json({
      success: true,
      message: "Calf health issue reported",
      data: result.rows[0],
    });
  } catch (err) {
    console.error("Calf health issue error:", err);
    res.status(500).json({ success: false, message: "Server error" });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/calf-healthissues — All calf health issues
// ----------------------------------------------------------------------------
app.get("/api/calf-healthissues", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    if (await pageIfRequested(req, res, client, { sql: `SELECT i.*, c.tag_number as calf_tag_ref, c.breed FROM issues_reports i JOIN calves c ON i.calf_id = c.id WHERE i.admin_id = $1 AND i.calf_id IS NOT NULL AND c.is_active = true AND COALESCE(i.is_active, true) = true`, params: [req.admin_id], sort: ['created_at', 'priority'], search: ['issue_name', 'issue_type', 'calf_tag_ref', 'description'], date: 'created_at', extra: rows => ({ count: rows.length }) })) return; // opt-in pagination
    const result = await client.query(
      `SELECT i.*, c.tag_number as calf_tag_ref, c.breed
       FROM issues_reports i
       JOIN calves c ON i.calf_id = c.id
       WHERE i.admin_id = $1
         AND i.calf_id IS NOT NULL
         AND c.is_active = true
         AND COALESCE(i.is_active, true) = true
       ORDER BY i.created_at DESC`,
      [adminId]
    );
    res.json({ success: true, count: result.rows.length, data: result.rows });
  } catch (err) {
    console.error("Fetch calf issues error:", err);
    res.status(500).json({ success: false, message: "Failed to fetch issues" });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/calf-healthissues/calf/:calfTag — Issues for one calf
// ----------------------------------------------------------------------------
app.get("/api/calf-healthissues/calf/:calfTag", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { calfTag } = req.params;
    const adminId = req.admin_id;

    // issues_reports has no resolved / resolved_date / resolution columns (the
    // query used to fail with HTTP 500); keep the keys in the response as NULL.
    if (await pageIfRequested(req, res, client, { sql: `SELECT id, issue_type, issue_name, notes, treatment_given, priority, immediate_action_required, description, created_at, NULL::boolean AS resolved, NULL::date AS resolved_date, NULL::text AS resolution FROM issues_reports WHERE calf_tag = $1 AND admin_id = $2 AND COALESCE(is_active, true) = true`, params: [req.params.calfTag, req.admin_id], sort: ['created_at'], date: 'created_at' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT id, issue_type, issue_name, notes, treatment_given, priority,
              immediate_action_required, description, created_at,
              NULL::boolean AS resolved, NULL::date AS resolved_date, NULL::text AS resolution
       FROM issues_reports
       WHERE calf_tag = $1 AND admin_id = $2
         AND COALESCE(is_active, true) = true
       ORDER BY created_at DESC`,
      [calfTag, adminId]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("Calf issue history error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// PATCH /api/calf-healthissue/:id — Update/resolve a calf issue
// ----------------------------------------------------------------------------
app.patch("/api/calf-healthissue/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const {
      treatment_given, notes, resolved, resolution,
      resolvedBy,
    } = req.body;

    const result = await client.query(
      `UPDATE issues_reports SET
         treatment_given = COALESCE($1, treatment_given),
         notes = COALESCE($2, notes),
         resolved = COALESCE($3, resolved),
         resolution = COALESCE($4, resolution),
         resolved_by = COALESCE($5, resolved_by),
         resolved_date = CASE WHEN $3 = true THEN NOW() ELSE resolved_date END
       WHERE id = $6 AND admin_id = $7 AND calf_id IS NOT NULL
       RETURNING *`,
      [treatment_given, notes, resolved, resolution, resolvedBy, id, adminId]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Issue not found" });
    }
    res.json({ success: true, message: "Issue updated", data: result.rows[0] });
  } catch (err) {
    console.error("Calf issue update error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// DELETE /api/calf-healthissue/:id — Soft delete
// ----------------------------------------------------------------------------
app.delete("/api/calf-healthissue/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const result = await client.query(
      `UPDATE issues_reports SET is_active = false
       WHERE id = $1 AND admin_id = $2 AND calf_id IS NOT NULL
       RETURNING id`,
      [id, adminId]
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Issue not found" });
    }
    res.json({ success: true, message: "Issue deleted" });
  } catch (err) {
    console.error("Calf issue delete error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});


// ============================================================================
// ============================================================================
//                    CALF INVENTORY (link a calf to a stock txn)
// ============================================================================
// ============================================================================

// ----------------------------------------------------------------------------
// POST /api/inventory/:id/calf-transaction — Out/In txn linked to a calf
// ----------------------------------------------------------------------------
app.post("/api/inventory/:id/calf-transaction", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { id } = req.params;
    const { transaction_type, quantity, reason, calf_id } = req.body;

    if (!transaction_type || !quantity || !reason) {
      return res.status(400).json({ error: "Missing required fields" });
    }

    await client.query("BEGIN");

    // Verify calf belongs to this admin (if provided)
    if (calf_id) {
      const r = await client.query(
        `SELECT id FROM calves WHERE id = $1 AND admin_id = $2 AND is_active = true`,
        [calf_id, adminId]
      );
      if (r.rows.length === 0) {
        throw new Error("Calf not found or does not belong to this admin");
      }
    }

    const itemRes = await client.query(
      `SELECT current_stock FROM inventory_items WHERE id = $1 AND admin_id = $2`,
      [id, adminId]
    );
    if (itemRes.rows.length === 0) throw new Error("Item not found");

    const currentStock = parseFloat(itemRes.rows[0].current_stock);
    const qty = parseFloat(quantity);
    const newStock = transaction_type === "In" ? currentStock + qty : currentStock - qty;
    if (newStock < 0) throw new Error("Insufficient stock");

    await client.query(
      `INSERT INTO inventory_transactions
       (inventory_item_id, transaction_type, quantity, reason, admin_id, calf_id)
       VALUES ($1,$2,$3,$4,$5,$6)`,
      [id, transaction_type, qty, reason, adminId, calf_id || null]
    );

    await client.query(
      `UPDATE inventory_items
       SET current_stock = $1, last_updated = CURRENT_TIMESTAMP
       WHERE id = $2 AND admin_id = $3`,
      [newStock, id, adminId]
    );

    await client.query("COMMIT");
    res.json({ success: true, newStock });
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Calf inventory txn error:", err);
    res.status(400).json({ error: err.message });
  } finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/calves/:calfId/inventory-history — All txns linked to a calf
// ----------------------------------------------------------------------------
app.get("/api/calves/:calfId/inventory-history", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { calfId } = req.params;

    if (await pageIfRequested(req, res, client, { pathIds: [req.params.calfId], sql: `SELECT t.id, t.transaction_type, t.quantity, t.reason, t.transaction_date, i.name as item_name, i.category, i.unit FROM inventory_transactions t JOIN inventory_items i ON t.inventory_item_id = i.id WHERE t.calf_id = $1 AND t.admin_id = $2`, params: [req.params.calfId, req.admin_id], sort: ['transaction_date'], search: ['item_name', 'reason'], date: 'transaction_date', filters: { transaction_type: 'transaction_type' } })) return; // opt-in pagination
    const result = await client.query(
      `SELECT t.id, t.transaction_type, t.quantity, t.reason, t.transaction_date,
              i.name as item_name, i.category, i.unit
       FROM inventory_transactions t
       JOIN inventory_items i ON t.inventory_item_id = i.id
       WHERE t.calf_id = $1 AND t.admin_id = $2
       ORDER BY t.transaction_date DESC`,
      [calfId, adminId]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("Calf inventory history error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});


// ============================================================================
// ============================================================================
//                    CALF FEED CONSUMPTION
// ============================================================================
// ============================================================================

// ----------------------------------------------------------------------------
// POST /api/calf-feed — Record feed for a single calf or all calves in a block
// ----------------------------------------------------------------------------
app.post("/api/calf-feed", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const {
      blockId, calfId, sameFeedForAll, date,
      dynamicFeeds = [],
      morning_dry_grass, evening_dry_grass,
      morning_green_grass, evening_green_grass,
      morning_maize, evening_maize,
      morning_mineral, evening_mineral,
      morning_protein, evening_protein,
    } = req.body;
    const adminId = req.admin_id;

    await client.query("BEGIN");

    // Resolve calf list
    let calfIds = [];
    let resolvedBlockId = blockId || null;
    if (sameFeedForAll) {
      if (!blockId) throw new Error("blockId required");
      const r = await client.query(
        `SELECT id FROM calves WHERE block_id = $1 AND admin_id = $2 AND is_active = true`,
        [blockId, adminId]
      );
      calfIds = r.rows.map(x => x.id);
      if (calfIds.length === 0) throw new Error("No calves found in block");
    } else {
      if (!calfId) throw new Error("calfId required");
      const r = await client.query(
        `SELECT id, block_id FROM calves WHERE id = $1 AND admin_id = $2 AND is_active = true`,
        [calfId, adminId]
      );
      if (r.rowCount === 0) throw new Error("Calf not found");
      resolvedBlockId = r.rows[0].block_id;
      calfIds = [calfId];
    }

    const calfCount = calfIds.length;

    // Insert main feed entry (re-uses feed_consumption_entries; cow_id stays null
    // for calf-only entries, the link is on feed_item_entries.calf_id)
    const feedEntryRes = await client.query(
      `INSERT INTO feed_consumption_entries (
         block_id, cow_id, same_feed_for_all, entry_date,
         morning_dry_grass, evening_dry_grass,
         morning_green_grass, evening_green_grass,
         morning_maize, evening_maize,
         morning_mineral, evening_mineral,
         morning_protein, evening_protein,
         admin_id
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)
       RETURNING id`,
      [
        resolvedBlockId, null, sameFeedForAll, date,
        morning_dry_grass || 0, evening_dry_grass || 0,
        morning_green_grass || 0, evening_green_grass || 0,
        morning_maize || 0, evening_maize || 0,
        morning_mineral || 0, evening_mineral || 0,
        morning_protein || 0, evening_protein || 0,
        adminId,
      ]
    );
    const feedEntryId = feedEntryRes.rows[0].id;

    // Inventory feeds
    if (Array.isArray(dynamicFeeds) && dynamicFeeds.length > 0) {
      for (const item of dynamicFeeds) {
        const morning = Number(item.morning || 0);
        const evening = Number(item.evening || 0);
        if (morning <= 0 && evening <= 0) continue;

        const perCalf = morning + evening;
        const totalDeduction = perCalf * calfCount;

        // Deduct from stock
        await client.query(
          `UPDATE inventory_items
           SET current_stock = current_stock - $1, last_updated = NOW()
           WHERE id = $2 AND admin_id = $3`,
          [totalDeduction, item.inventoryItemId, adminId]
        );

        // Inventory txn (no cow/calf — it's an aggregate)
        await client.query(
          `INSERT INTO inventory_transactions
           (inventory_item_id, transaction_type, quantity, reason, admin_id)
           VALUES ($1, 'Out', $2, 'Calf Feed Consumption', $3)`,
          [item.inventoryItemId, totalDeduction, adminId]
        );

        // Per-calf feed item entries: one statement (was one INSERT per calf)
        await client.query(
          `INSERT INTO feed_item_entries
           (feed_entry_id, inventory_item_id, morning_quantity, evening_quantity,
            admin_id, calf_id)
           SELECT $1,$2,$3,$4,$5, a.id
             FROM unnest($6::uuid[]) WITH ORDINALITY AS a(id, n)
            ORDER BY a.n`,
          [feedEntryId, item.inventoryItemId, morning, evening, adminId, calfIds]
        );
      }
    }

    await client.query("COMMIT");
    res.status(201).json({ success: true, calvesAffected: calfCount });
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Calf feed error:", err);
    res.status(500).json({ success: false, error: err.message });
  } finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/calves/:calfId/feed — Feed history for one calf
// ----------------------------------------------------------------------------
app.get("/api/calves/:calfId/feed", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { calfId } = req.params;
    const adminId = req.admin_id;

    if (await pageIfRequested(req, res, client, { pathIds: [req.params.calfId], sql: `SELECT fce.id, fce.entry_date, COALESCE(json_agg(json_build_object('id', fie.id, 'feed_name', ii.name, 'morning_quantity', COALESCE(fie.morning_quantity, 0), 'evening_quantity', COALESCE(fie.evening_quantity, 0), 'unit', COALESCE(ii.unit, 'kg'))) FILTER (WHERE fie.id IS NOT NULL), '[]'::json) as items FROM feed_consumption_entries fce LEFT JOIN feed_item_entries fie ON fie.feed_entry_id = fce.id LEFT JOIN inventory_items ii ON ii.id = fie.inventory_item_id WHERE fie.calf_id = $1 AND fce.admin_id = $2 GROUP BY fce.id, fce.entry_date`, params: [req.params.calfId, req.admin_id], sort: ['entry_date'], date: 'entry_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT fce.id, fce.entry_date,
              COALESCE(
                json_agg(
                  json_build_object(
                    'id', fie.id,
                    'feed_name', ii.name,
                    'morning_quantity', COALESCE(fie.morning_quantity, 0),
                    'evening_quantity', COALESCE(fie.evening_quantity, 0),
                    'unit', COALESCE(ii.unit, 'kg')
                  )
                ) FILTER (WHERE fie.id IS NOT NULL),
                '[]'::json
              ) as items
       FROM feed_consumption_entries fce
       LEFT JOIN feed_item_entries fie ON fie.feed_entry_id = fce.id
       LEFT JOIN inventory_items ii ON ii.id = fie.inventory_item_id
       WHERE fie.calf_id = $1 AND fce.admin_id = $2
       GROUP BY fce.id, fce.entry_date
       ORDER BY fce.entry_date DESC`,
      [calfId, adminId]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) {
    console.error("Calf feed history error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});


// ============================================================================
// ============================================================================
//                  CALF REPORTS (mirrors cow reports)
// ============================================================================
// ============================================================================

// ----------------------------------------------------------------------------
// GET /api/reports/calves/treatments?filter=day|week|month
// ----------------------------------------------------------------------------
app.get("/api/reports/calves/treatments", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { filter = "month" } = req.query;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    let dateCondition;
    if (filter === "day") {
      dateCondition = "t.treatment_date = CURRENT_DATE";
    } else if (filter === "week") {
      dateCondition = "t.treatment_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else {
      dateCondition = "t.treatment_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    const whereClause = `t.admin_id = $1 AND t.calf_id IS NOT NULL
                         AND COALESCE(t.is_active, true) = true
                         AND (${dateCondition})`;

    const summary = await client.query(
      `SELECT
         COUNT(*) AS total_treatments,
         COUNT(DISTINCT t.calf_id) AS treated_calves,
         COUNT(DISTINCT t.medication_name) AS unique_medications,
         COUNT(CASE WHEN t.requires_followup = true THEN 1 END) AS followup_required
       FROM treatments t
       WHERE ${whereClause}`,
      [adminId]
    );

    const daily = await client.query(
      `SELECT t.treatment_date::date AS date, COUNT(*) AS count
       FROM treatments t
       WHERE ${whereClause}
       GROUP BY t.treatment_date::date
       ORDER BY t.treatment_date::date ASC`,
      [adminId]
    );

    const data = await client.query(
      `SELECT t.id, t.calf_tag, t.treatment_type, t.medication_name,
              t.diagnosis, t.dosage, t.treatment_date,
              t.requires_followup, t.next_treatment_date, t.notes
       FROM treatments t
       WHERE ${whereClause}
       ORDER BY t.treatment_date DESC
       LIMIT 100`,
      [adminId]
    );

    res.json({
      success: true,
      filter,
      summary: summary.rows[0],
      daily_data: daily.rows,
      data: data.rows,
    });
  } catch (err) {
    console.error("Calf treatment report error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/reports/calves/vaccinations?filter=...
// ----------------------------------------------------------------------------
app.get("/api/reports/calves/vaccinations", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { filter = "month" } = req.query;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    let dateCondition;
    if (filter === "day") {
      dateCondition = "DATE(v.scheduled_date) = CURRENT_DATE";
    } else if (filter === "week") {
      dateCondition = "v.scheduled_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else {
      dateCondition = "v.scheduled_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    const whereClause = `v.admin_id = $1 AND v.is_active = true
                         AND (v.calf_id IS NOT NULL OR v.animal_category = 'Calf')
                         AND (${dateCondition})`;

    const list = await client.query(
      `SELECT DATE(v.scheduled_date) AS date, v.vaccine_name, v.disease,
              v.status, c.tag_number AS calf_tag, b.block_name,
              v.dosage, v.administrator
       FROM vaccinations v
       LEFT JOIN calves c ON v.calf_id = c.id
       LEFT JOIN blocks b ON v.block_id = b.id
       WHERE ${whereClause}
       ORDER BY DATE(v.scheduled_date) ASC, v.id ASC
       LIMIT ${REPORT_DETAIL_CAP + 1}`,
      [adminId]
    );
    const detailTruncated = list.rows.length > REPORT_DETAIL_CAP;
    if (detailTruncated) list.rows.length = REPORT_DETAIL_CAP;

    const daily = await client.query(
      `SELECT DATE(v.scheduled_date) AS date, COUNT(*) AS count
       FROM vaccinations v
       WHERE ${whereClause}
       GROUP BY DATE(v.scheduled_date) ORDER BY date ASC`,
      [adminId]
    );

    // Summary in SQL over the whole period (exact even when the list is capped)
    const sm = (await client.query(`
      SELECT COUNT(*)::int AS total,
             COUNT(*) FILTER (WHERE v.status IN ('Completed','Administered'))::int AS completed,
             COUNT(*) FILTER (WHERE v.status = 'Scheduled')::int AS scheduled,
             COUNT(*) FILTER (WHERE v.status = 'Missed')::int AS missed,
             COUNT(*) FILTER (WHERE v.status = 'Overdue')::int AS overdue
      FROM vaccinations v WHERE ${whereClause}`, [adminId])).rows[0];
    const total = sm.total, completed = sm.completed, scheduled = sm.scheduled, missed = sm.missed, overdue = sm.overdue;

    res.json({
      success: true,
      filter,
      summary: { total_vaccinations: total, completed, scheduled, missed, overdue },
      data: list.rows,
      daily_data: daily.rows,
      detail_truncated: detailTruncated,
      detail_limit: REPORT_DETAIL_CAP,
      detail_total: total,
    });
  } catch (err) {
    console.error("Calf vaccination report error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/reports/calves/health?filter=...
// ----------------------------------------------------------------------------
app.get("/api/reports/calves/health", verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { filter = "month", priority, issueType } = req.query;

  let client;
  try {
    client = await getClientDb(req.schema_name);
    let dateCondition;
    if (filter === "day") {
      dateCondition = "i.created_at::date = CURRENT_DATE";
    } else if (filter === "week") {
      dateCondition = "i.created_at >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "year") {
      dateCondition = "i.created_at >= DATE_TRUNC('year', CURRENT_DATE)";
    } else {
      dateCondition = "i.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    let where = `i.admin_id = $1 AND i.calf_id IS NOT NULL
                 AND COALESCE(i.is_active, true) = true
                 AND (${dateCondition})`;
    const params = [adminId];
    let idx = 2;
    if (priority && priority !== "All") { where += ` AND i.priority = $${idx++}`; params.push(priority); }
    if (issueType && issueType !== "All") { where += ` AND i.issue_type = $${idx++}`; params.push(issueType); }

    const summary = await client.query(
      `SELECT
         COUNT(*) AS total_issues,
         COUNT(CASE WHEN i.priority = 'High' THEN 1 END) AS high_priority,
         COUNT(CASE WHEN i.priority = 'Medium' THEN 1 END) AS medium_priority,
         COUNT(CASE WHEN i.priority = 'Low' THEN 1 END) AS low_priority,
         COUNT(DISTINCT i.calf_id) AS affected_calves,
         COUNT(CASE WHEN i.is_active = true THEN 1 END) AS resolved_count
       FROM issues_reports i WHERE ${where}`,
      params
    );

    const data = await client.query(
      `SELECT i.id, i.calf_tag, i.issue_type, i.issue_name, i.priority,
              i.created_at, i.is_active
       FROM issues_reports i WHERE ${where}
       ORDER BY i.created_at DESC LIMIT 100`,
      params
    );

    const daily = await client.query(
      `SELECT i.created_at::date AS date, COUNT(*) AS count
       FROM issues_reports i WHERE ${where}
       GROUP BY i.created_at::date ORDER BY i.created_at::date ASC`,
      params
    );

    res.json({
      success: true,
      filter,
      summary: summary.rows[0],
      daily_data: daily.rows,
      data: data.rows,
    });
  } catch (err) {
    console.error("Calf health report error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// GET /api/reports/calves/count — Dashboard widget
// ----------------------------------------------------------------------------
app.get("/api/reports/calves/count", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const result = await client.query(
      `SELECT
         COUNT(*) AS total_calves,
         COUNT(CASE WHEN gender = 'Male' THEN 1 END) AS male_count,
         COUNT(CASE WHEN gender = 'Female' THEN 1 END) AS female_count
       FROM calves
       WHERE admin_id = $1 AND is_active = true`,
      [adminId]
    );
    res.json({ success: true, ...result.rows[0] });
  } catch (err) {
    console.error("Calf count error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});


// ============================================================================
// ============================================================================
//                    CALF — UPDATE & DELETE (CRUD completeness)
// ============================================================================
// ============================================================================

// ----------------------------------------------------------------------------
// PUT /api/calves/:id — Update calf
// ----------------------------------------------------------------------------
app.put("/api/calves/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const data = req.body;

    const allowed = [
      "tag_number", "serial_number", "breed", "birth_date", "gender",
      "parent_cow_id", "block_id", "notes", "is_active",
    ];
    const updates = [];
    const values = [];
    let idx = 1;
    for (const f of allowed) {
      if (data[f] !== undefined) { updates.push(`${f} = $${idx++}`); values.push(data[f]); }
    }
    if (updates.length === 0) {
      return res.status(400).json({ success: false, message: "No fields to update" });
    }
    values.push(id, adminId);

    const result = await client.query(
      `UPDATE calves
       SET ${updates.join(", ")}, updated_at = CURRENT_TIMESTAMP
       WHERE id = $${idx} AND admin_id = $${idx + 1}
       RETURNING *`,
      values
    );
    if (result.rows.length === 0) {
      return res.status(404).json({ success: false, message: "Calf not found" });
    }
    res.json({ success: true, message: "Calf updated", data: result.rows[0] });
  } catch (err) {
    console.error("Calf update error:", err);
    if (err.code === "23505") {
      return res.status(409).json({ success: false, message: "Tag number already exists" });
    }
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ----------------------------------------------------------------------------
// DELETE /api/calves/:id — Soft delete
// ----------------------------------------------------------------------------
app.delete("/api/calves/:id", verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { id } = req.params;
    const adminId = req.admin_id;
    const result = await client.query(
      `UPDATE calves SET is_active = false, updated_at = NOW()
       WHERE id = $1 AND admin_id = $2 RETURNING id`,
      [id, adminId]
    );
    if (result.rowCount === 0) {
      return res.status(404).json({ success: false, message: "Calf not found" });
    }
    res.json({ success: true, message: "Calf deleted" });
  } catch (err) {
    console.error("Calf delete error:", err);
    res.status(500).json({ success: false, error: err.message });
  }
  finally {
    if (client) client.release();
  }
});

   // ================================================================
  //  1. COW FULL PROFILE (uses VIEW)
  // ================================================================
  app.get('/api/cows/:id/full-profile', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const { id } = req.params;
      const adminId = req.admin_id;
      const result = await client.query(
        `SELECT * FROM cow_full_profile WHERE id = $1 AND admin_id = $2 AND is_active = true`,
        [id, adminId]
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ success: false, message: 'Cow not found' });
      }
      res.json({ success: true, data: result.rows[0] });
    } catch (err) {
      console.error('Full profile error:', err);
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  // ================================================================
  //  2. LINEAGE (2-gen pedigree)
  // ================================================================
  app.get('/api/cows/:id/lineage', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const { id } = req.params;
      const adminId = req.admin_id;
      const cow = await client.query(
        `SELECT tag_number, dam_tag, sire_tag, maternal_grandsire FROM cows WHERE id = $1 AND admin_id = $2`,
        [id, adminId]
      );
      if (cow.rows.length === 0) {
        return res.status(404).json({ success: false, message: 'Cow not found' });
      }
      const c = cow.rows[0];
      let damInfo = null;
      if (c.dam_tag) {
        const dam = await client.query(
          `SELECT id, tag_number, breed, dam_tag, sire_tag FROM cows WHERE tag_number = $1 AND admin_id = $2`,
          [c.dam_tag, adminId]
        );
        if (dam.rows.length > 0) damInfo = dam.rows[0];
      }
      res.json({
        success: true,
        data: {
          self: c.tag_number,
          dam_tag: c.dam_tag,
          sire_tag: c.sire_tag,
          maternal_grandsire: c.maternal_grandsire,
          dam_info: damInfo
        }
      });
    } catch (err) {
      console.error('Lineage error:', err);
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  // ================================================================
  //  3. HERD GROUPS
  // ================================================================
  app.get('/api/herd/groups', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const result = await client.query(
        `SELECT * FROM herd_groups WHERE admin_id = $1 AND is_active = true ORDER BY name`,
        [adminId]
      );
      res.json({ success: true, data: result.rows });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  app.get('/api/herd/groups/counts', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const result = await client.query(`
        SELECT
          COUNT(*) FILTER (WHERE status = 'Lactating' AND is_active = true) AS milking,
          COUNT(*) FILTER (WHERE status = 'Dry' AND is_active = true) AS dry,
          COUNT(*) FILTER (WHERE status = 'Pregnant' AND is_active = true) AS pregnant,
          COUNT(*) FILTER (WHERE lactation_count = 0 AND status != 'Calf' AND is_active = true) AS heifers,
          COUNT(*) FILTER (WHERE status = 'Sick' AND is_active = true) AS sick,
          COUNT(*) FILTER (WHERE status = 'Open' AND is_active = true) AS open
        FROM cows WHERE admin_id = $1
      `, [adminId]);
      const calves = await client.query(
        `SELECT COUNT(*) AS total FROM calves WHERE admin_id = $1 AND is_active = true`,
        [adminId]
      );
      res.json({
        success: true,
        data: {
          ...result.rows[0],
          calves: parseInt(calves.rows[0].total)
        }
      });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  app.get('/api/herd/groups/:groupType/cows', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { groupType } = req.params;
      let condition;
      switch (groupType) {
        case 'milking': condition = "status = 'Lactating'"; break;
        case 'dry': condition = "status = 'Dry'"; break;
        case 'pregnant': condition = "status = 'Pregnant'"; break;
        case 'heifers': condition = "lactation_count = 0 AND status != 'Calf'"; break;
        case 'sick': condition = "status = 'Sick'"; break;
        case 'open': condition = "status = 'Open'"; break;
        default: return res.status(400).json({ success: false, message: 'Invalid group type' });
      }
      if (await pageIfRequested(req, res, client, { sql: `SELECT * FROM cow_full_profile WHERE admin_id = $1 AND is_active = true AND ${condition}`, params: [req.admin_id], sort: ['tag_number'], sortDir: 'ASC', search: ['tag_number', 'breed'] })) return; // opt-in pagination
      const result = await client.query(
        `SELECT * FROM cow_full_profile WHERE admin_id = $1 AND is_active = true AND ${condition} ORDER BY tag_number`,
        [adminId]
      );
      res.json({ success: true, data: result.rows });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

    // ================================================================
  //  4. HERD EVENTS (lifecycle timeline)
  // ================================================================
  app.get('/api/herd-events/cow/:cowId', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const { cowId } = req.params;
      const adminId = req.admin_id;
      if (wantsPagination(req.query)) {
        // Timeline: cursor (keyset) pagination on (event_date, id) — stable
        // while new events are being recorded.
        const pg = parsePagination(req.query);
        validateQuery(req.params, { cowId: 'uuid' }); validateQuery(req.query, { event_type: 'text' });
        const conds = ['cow_id = $1::uuid', 'admin_id = $2'];
        const params = [cowId, adminId];
        if (req.query.event_type) { params.push(req.query.event_type); conds.push(`event_type = $${params.length}`); }
        addDateRange(conds, params, 'event_date::date', req.query);
        const sort = parseSort(req.query, ['event_date', 'created_at'], 'event_date');
        return sendPage(res, await runPaginatedQuery(client, {
          baseSql: `SELECT * FROM herd_events WHERE ${conds.join(' AND ')}`, params, sort, pg }));
      }
      // Legacy: latest 50 events
      const result = await client.query(
        `SELECT * FROM herd_events WHERE cow_id = $1 AND admin_id = $2 ORDER BY event_date DESC LIMIT $3`,
        [cowId, adminId, 50]
      );
      res.json({ success: true, data: result.rows });
    } catch (err) {
      if (isPaginationError(err)) return sendPaginationError(res, err);
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  app.get('/api/herd-events/calf/:calfId', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const { calfId } = req.params;
      const adminId = req.admin_id;
      const pg = parsePagination(req.query);
      if (pg.enabled) {
        validateQuery(req.params, { calfId: 'uuid' }); validateQuery(req.query, { event_type: 'text' });
        const conds = ['calf_id = $1::uuid', 'admin_id = $2'];
        const params = [calfId, adminId];
        if (req.query.event_type) { params.push(req.query.event_type); conds.push(`event_type = $${params.length}`); }
        addDateRange(conds, params, 'event_date::date', req.query);
        const sort = parseSort(req.query, ['event_date', 'created_at'], 'event_date');
        return sendPage(res, await runPaginatedQuery(client, {
          baseSql: `SELECT * FROM herd_events WHERE ${conds.join(' AND ')}`, params, sort, pg }));
      }
      const result = await client.query(
        `SELECT * FROM herd_events WHERE calf_id = $1 AND admin_id = $2 ORDER BY event_date DESC`,
        [calfId, adminId]
      );
      res.json({ success: true, data: result.rows });
    } catch (err) {
      if (isPaginationError(err)) return sendPaginationError(res, err);
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });
  // ================================================================
  //  5. REPRODUCTION — heat, service, pregnancy check
  // ================================================================

  // Log heat detection
  app.post('/api/reproduction/heat', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, heat_date, heat_intensity, heat_signs, notes } = req.body;
      if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });

      await client.query('BEGIN');
      const rr = await client.query(
        `INSERT INTO reproduction_records (admin_id, cow_id, record_type, event_date, heat_intensity, heat_signs, notes)
         VALUES ($1, $2, 'heat', $3, $4, $5, $6) RETURNING *`,
        [adminId, cow_id, heat_date || new Date(), heat_intensity || null, heat_signs || null, notes || null]
      );
      await client.query(
        `UPDATE cows SET last_heat_date = $1, updated_at = NOW() WHERE id = $2 AND admin_id = $3`,
        [heat_date || new Date(), cow_id, adminId]
      );
      await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload)
         VALUES ($1, $2, 'heat_detected', $3, $4)`,
        [adminId, cow_id, heat_date || new Date(), JSON.stringify({ heat_intensity, heat_signs })]
      );
      await client.query('COMMIT');
      res.status(201).json({ success: true, data: rr.rows[0] });
    } catch (err) {
      await client.query('ROLLBACK');
      console.error('Heat detection error:', err);
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  // Log AI / natural service
  app.post('/api/reproduction/service', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, service_type, service_date, bull_code, semen_batch, technician, service_number, straw_cost, notes } = req.body;
      if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });
      const recordType = service_type === 'natural' ? 'natural_service' : 'ai_service';

      await client.query('BEGIN');
      const rr = await client.query(
        `INSERT INTO reproduction_records (admin_id, cow_id, record_type, event_date, bull_code, semen_batch, technician, service_number, straw_cost, notes)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING *`,
        [adminId, cow_id, recordType, service_date || new Date(), bull_code||null, semen_batch||null, technician||null, service_number||null, straw_cost||null, notes||null]
      );
      await client.query(
        `UPDATE cows SET last_service_date = $1, last_service_bull = $2,
         service_count = COALESCE(service_count,0) + 1, updated_at = NOW()
         WHERE id = $3 AND admin_id = $4`,
        [service_date || new Date(), bull_code, cow_id, adminId]
      );
      await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload)
         VALUES ($1,$2,$3,$4,$5)`,
        [adminId, cow_id, recordType, service_date || new Date(),
         JSON.stringify({ bull_code, semen_batch, technician, service_number })]
      );
      await client.query('COMMIT');
      res.status(201).json({ success: true, data: rr.rows[0] });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  // Pregnancy check
  app.post('/api/reproduction/pregnancy-check', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, check_date, result: pregResult, method, preg_days, expected_calving_date, notes } = req.body;
      if (!cow_id || !pregResult) return res.status(400).json({ success: false, message: 'cow_id and result required' });
      const isPositive = pregResult.toLowerCase() === 'positive';

      await client.query('BEGIN');
      const rr = await client.query(
        `INSERT INTO reproduction_records (admin_id, cow_id, record_type, event_date, preg_method, preg_result, preg_days, notes)
         VALUES ($1,$2,'pregnancy_check',$3,$4,$5,$6,$7) RETURNING *`,
        [adminId, cow_id, check_date || new Date(), method||null, pregResult, preg_days||null, notes||null]
      );

      if (isPositive) {
        const eta = expected_calving_date || null;
        await client.query(
          `UPDATE cows SET status = 'Pregnant', pregnancy_confirmed = TRUE, pregnancy_check_date = $1,
           expected_delivery_date = $2, updated_at = NOW()
           WHERE id = $3 AND admin_id = $4`,
          [check_date || new Date(), eta, cow_id, adminId]
        );
      } else {
        await client.query(
          `UPDATE cows SET status = 'Open', pregnancy_confirmed = FALSE, pregnancy_check_date = $1, updated_at = NOW()
           WHERE id = $2 AND admin_id = $3`,
          [check_date || new Date(), cow_id, adminId]
        );
      }

      const eventType = isPositive ? 'pregnancy_check_positive' : 'pregnancy_check_negative';
      await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload)
         VALUES ($1,$2,$3,$4,$5)`,
        [adminId, cow_id, eventType, check_date || new Date(), JSON.stringify({ method, preg_days, result: pregResult })]
      );
      await client.query('COMMIT');
      res.status(201).json({ success: true, data: rr.rows[0] });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  // Reproduction history for one cow
  app.get('/api/reproduction/cow/:cowId', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const { cowId } = req.params;
      const adminId = req.admin_id;
      if (await pageIfRequested(req, res, client, { pathIds: [req.params.cowId], sql: `SELECT * FROM reproduction_records WHERE cow_id = $1 AND admin_id = $2`, params: [req.params.cowId, req.admin_id], sort: ['event_date', 'created_at'], date: 'event_date', filters: { record_type: 'record_type' } })) return; // opt-in pagination
      const result = await client.query(
        `SELECT * FROM reproduction_records WHERE cow_id = $1 AND admin_id = $2 ORDER BY event_date DESC`,
        [cowId, adminId]
      );
      res.json({ success: true, data: result.rows });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  // Reproduction KPIs
  app.get('/api/reproduction/kpis', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const result = await client.query(`
        WITH services AS (
          SELECT cow_id, COUNT(*) AS svc_count,
                 COUNT(*) FILTER (WHERE record_type = 'ai_service') AS ai_count
          FROM reproduction_records WHERE admin_id = $1 AND record_type IN ('ai_service','natural_service')
          GROUP BY cow_id
        ),
        preg_checks AS (
          SELECT COUNT(*) AS total_checks,
                 COUNT(*) FILTER (WHERE preg_result = 'positive') AS positive_checks
          FROM reproduction_records WHERE admin_id = $1 AND record_type = 'pregnancy_check'
        ),
        calvings AS (
          SELECT cow_id, MAX(event_date) AS last_calving
          FROM reproduction_records WHERE admin_id = $1 AND record_type = 'calving'
          GROUP BY cow_id
        ),
        open_cows AS (
          SELECT c.id, c.delivery_date
          FROM cows c WHERE c.admin_id = $1 AND c.is_active = true AND c.pregnancy_confirmed = FALSE
            AND c.delivery_date IS NOT NULL
        )
        SELECT
          (SELECT CASE WHEN total_checks > 0 THEN ROUND(positive_checks::numeric / total_checks * 100, 1) ELSE 0 END FROM preg_checks) AS conception_rate,
          (SELECT COALESCE(ROUND(AVG(CURRENT_DATE - delivery_date)), 0) FROM open_cows) AS avg_days_open,
          (SELECT COALESCE(ROUND(AVG(svc_count)::numeric, 1), 0) FROM services) AS avg_services_per_conception,
          (SELECT COUNT(*) FROM cows WHERE admin_id = $1 AND is_active = true AND last_heat_date >= CURRENT_DATE - INTERVAL '21 days') AS heats_last_21d
      `, [adminId]);
      res.json({ success: true, data: result.rows[0] });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });
  // ================================================================
  //  6. LIFECYCLE — calving, dry-off, cull, sell
  // ================================================================

  // Calving (transactional)
  app.post('/api/herd/calving', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, calving_date, calving_ease, calf_data, notes } = req.body;
      if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });
      const cDate = calving_date || new Date().toISOString().split('T')[0];

      await client.query('BEGIN');

      // Update cow
      await client.query(
        `UPDATE cows SET status = 'Lactating', lactation_count = COALESCE(lactation_count,0) + 1,
         delivery_date = $1, pregnancy_confirmed = FALSE, pregnancy_month = NULL,
         expected_delivery_date = NULL, service_count = 0, has_calf = $2, updated_at = NOW()
         WHERE id = $3 AND admin_id = $4`,
        [cDate, !!calf_data, cow_id, adminId]
      );

      let calfId = null;
      if (calf_data && calf_data.tag_number && calf_data.birth_date) {
        const calfRes = await client.query(
          `INSERT INTO calves (tag_number, serial_number, breed, birth_date, gender, parent_cow_id,
           block_id, birth_weight_kg, sire_tag, admin_id)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING id`,
          [calf_data.tag_number, calf_data.serial_number||null, calf_data.breed||null,
           calf_data.birth_date, calf_data.gender||null, cow_id,
           calf_data.block_id||null, calf_data.birth_weight_kg||null, calf_data.sire_tag||null, adminId]
        );
        calfId = calfRes.rows[0].id;
      }

      // Reproduction record
      await client.query(
        `INSERT INTO reproduction_records (admin_id, cow_id, record_type, event_date, calving_ease, calf_id, calf_sex, calf_alive, notes)
         VALUES ($1,$2,'calving',$3,$4,$5,$6,$7,$8)`,
        [adminId, cow_id, cDate, calving_ease||null, calfId,
         calf_data?.gender||null, calf_data ? true : null, notes||null]
      );

      // Herd event
      await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload, notes)
         VALUES ($1,$2,'calving',$3,$4,$5)`,
        [adminId, cow_id, cDate, JSON.stringify({ calving_ease, calf_id: calfId }), notes||null]
      );

      await client.query('COMMIT');
      res.status(201).json({ success: true, data: { cow_id, calf_id: calfId }, message: 'Calving recorded' });
    } catch (err) {
      await client.query('ROLLBACK');
      console.error('Calving error:', err);
      if (err.code === '23505') return res.status(409).json({ success: false, message: 'Calf tag already exists' });
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  // Dry-off
  app.post('/api/herd/dry-off', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, dry_off_date, notes } = req.body;
      if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });

      await client.query('BEGIN');
      await client.query(
        `UPDATE cows SET status = 'Dry', updated_at = NOW() WHERE id = $1 AND admin_id = $2`,
        [cow_id, adminId]
      );
      await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, notes)
         VALUES ($1,$2,'dry_off',$3,$4)`,
        [adminId, cow_id, dry_off_date || new Date(), notes||null]
      );
      await client.query('COMMIT');
      res.json({ success: true, message: 'Dry-off recorded' });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  // Cull
  app.post('/api/herd/cull', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, reason, cull_date, notes } = req.body;
      if (!cow_id || !reason) return res.status(400).json({ success: false, message: 'cow_id and reason required' });

      await client.query('BEGIN');
      await client.query(
        `UPDATE cows SET is_active = false, exit_date = $1, exit_reason = $2, updated_at = NOW()
         WHERE id = $3 AND admin_id = $4`,
        [cull_date || new Date(), reason, cow_id, adminId]
      );
      await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload, notes)
         VALUES ($1,$2,'culling',$3,$4,$5)`,
        [adminId, cow_id, cull_date || new Date(), JSON.stringify({ reason }), notes||null]
      );
      await client.query('COMMIT');
      res.json({ success: true, message: 'Culling recorded' });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  // Sell
  app.post('/api/herd/sell', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, buyer, price, sale_date, notes } = req.body;
      if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });

      await client.query('BEGIN');
      await client.query(
        `UPDATE cows SET is_active = false, exit_date = $1, exit_reason = 'sale',
         exit_buyer = $2, exit_price = $3, updated_at = NOW()
         WHERE id = $4 AND admin_id = $5`,
        [sale_date || new Date(), buyer||null, price||null, cow_id, adminId]
      );
      const evR = await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload, notes)
         VALUES ($1,$2,'sale',$3,$4,$5) RETURNING id`,
        [adminId, cow_id, sale_date || new Date(), JSON.stringify({ buyer, price }), notes||null]
      );
      // ── Auto-finance: animal sale income ──
      if (price && parseFloat(price) > 0) {
        const cowInfo = await client.query(`SELECT tag_number FROM cows WHERE id=$1 AND admin_id=$2`, [cow_id, adminId]);
        const tag = cowInfo.rows[0]?.tag_number || cow_id;
        await autoFinance(client, adminId, 'income', 'cull_cow', price,
          'herd_sell', evR.rows[0].id,
          `Cow sale: ${tag}${buyer ? ` to ${buyer}` : ''}`,
          sale_date || new Date());
      }
      await client.query('COMMIT');
      res.json({ success: true, message: 'Sale recorded' });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });
  // ================================================================
  //  7. BCS / WEIGHT
  // ================================================================
  app.post('/api/bcs', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, bcs_score, lameness_score, hygiene_score, score_date, scorer_name, notes } = req.body;
      if (!cow_id || bcs_score == null) return res.status(400).json({ success: false, message: 'cow_id and bcs_score required' });

      // The cow must belong to this farm
      const cowRow = await client.query(`SELECT tag_number FROM cows WHERE id = $1 AND admin_id = $2`, [cow_id, adminId]);
      if (cowRow.rows.length === 0) return res.status(404).json({ success: false, message: 'Cow not found' });

      await client.query('BEGIN');
      const ins = await client.query(
        `INSERT INTO bcs_records (admin_id, cow_id, score_date, bcs_score, lameness_score, hygiene_score, scorer_name, stage, notes)
         VALUES ($1,$2,COALESCE($3::timestamptz, NOW()),$4,$5,$6,$7,'general',$8) RETURNING id`,
        [adminId, cow_id, score_date || null, bcs_score, lameness_score ?? null, hygiene_score ?? null, scorer_name || null, notes || null]
      );
      const r = await client.query(`${BCS_RECORD_SELECT} WHERE b.id = $1`, [ins.rows[0].id]);
      await client.query(
        `UPDATE cows SET current_bcs = $1, last_bcs_date = $2, updated_at = NOW() WHERE id = $3 AND admin_id = $4`,
        [bcs_score, score_date || new Date(), cow_id, adminId]
      ).catch(() => {});
      try {
        await client.query(
          `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload)
           VALUES ($1,$2,'bcs_scored',$3,$4)`,
          [adminId, cow_id, score_date || new Date(), JSON.stringify({ bcs_score, lameness_score, hygiene_score })]
        );
      } catch (_) {}
      await client.query('COMMIT');
      res.status(201).json({ success: true, data: r.rows[0] });
    } catch (err) {
      try { await client.query('ROLLBACK'); } catch (_) {}
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  app.get('/api/bcs/cow/:cowId', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const r = await client.query(
        `${BCS_RECORD_SELECT} WHERE b.cow_id = $1::uuid AND b.admin_id = $2 ORDER BY b.score_date DESC, b.created_at DESC`,
        [req.params.cowId, req.admin_id]
      );
      res.json({ success: true, data: r.rows });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  app.post('/api/weight', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, calf_id, weight_kg, weigh_date, data_source, notes } = req.body;
      if (!weight_kg) return res.status(400).json({ success: false, message: 'weight_kg required' });
      if (!cow_id && !calf_id) return res.status(400).json({ success: false, message: 'cow_id or calf_id required' });

      await client.query('BEGIN');
      const r = await client.query(
        `INSERT INTO weight_records (admin_id, cow_id, calf_id, weigh_date, weight_kg, data_source, notes)
         VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
        [adminId, cow_id||null, calf_id||null, weigh_date || new Date(), weight_kg, data_source||'manual', notes||null]
      );
      if (cow_id) {
        await client.query(
          `UPDATE cows SET current_weight_kg = $1, last_weigh_date = $2, updated_at = NOW() WHERE id = $3 AND admin_id = $4`,
          [weight_kg, weigh_date || new Date(), cow_id, adminId]
        );
      }
      if (calf_id) {
        await client.query(
          `UPDATE calves SET current_weight_kg = $1, last_weigh_date = $2, updated_at = NOW() WHERE id = $3 AND admin_id = $4`,
          [weight_kg, weigh_date || new Date(), calf_id, adminId]
        );
      }
      await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, calf_id, event_type, event_date, payload)
         VALUES ($1,$2,$3,'weight_recorded',$4,$5)`,
        [adminId, cow_id||null, calf_id||null, weigh_date || new Date(), JSON.stringify({ weight_kg, data_source })]
      );
      await client.query('COMMIT');
      res.status(201).json({ success: true, data: r.rows[0] });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  // ================================================================
  //  8. CALF — colostrum, weaning
  // ================================================================
  app.post('/api/calves/:id/colostrum', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { id } = req.params;
      const { volume_l, colostrum_date, notes } = req.body;

      await client.query('BEGIN');
      await client.query(
        `UPDATE calves SET colostrum_given = TRUE, colostrum_date = $1, colostrum_volume_l = $2, updated_at = NOW()
         WHERE id = $3 AND admin_id = $4`,
        [colostrum_date || new Date(), volume_l||null, id, adminId]
      );
      await client.query(
        `INSERT INTO herd_events (admin_id, calf_id, event_type, event_date, payload, notes)
         VALUES ($1,$2,'colostrum_given',$3,$4,$5)`,
        [adminId, id, colostrum_date || new Date(), JSON.stringify({ volume_l }), notes||null]
      );
      await client.query('COMMIT');
      res.json({ success: true, message: 'Colostrum recorded' });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  app.post('/api/calves/:id/wean', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { id } = req.params;
      const { weaning_date, weaning_weight_kg, notes } = req.body;

      await client.query('BEGIN');
      await client.query(
        `UPDATE calves SET weaned = TRUE, weaning_date = $1, weaning_weight_kg = $2, updated_at = NOW()
         WHERE id = $3 AND admin_id = $4`,
        [weaning_date || new Date(), weaning_weight_kg||null, id, adminId]
      );
      await client.query(
        `INSERT INTO herd_events (admin_id, calf_id, event_type, event_date, payload, notes)
         VALUES ($1,$2,'weaning',$3,$4,$5)`,
        [adminId, id, weaning_date || new Date(), JSON.stringify({ weaning_weight_kg }), notes||null]
      );
      await client.query('COMMIT');
      res.json({ success: true, message: 'Weaning recorded' });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });
// ================================================================
  //  9. MOVEMENTS
  // ================================================================
  app.post('/api/movements', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { cow_id, calf_id, to_paddock, to_shed, to_block_id, latitude, longitude, data_source, reason } = req.body;
      if (!cow_id && !calf_id) return res.status(400).json({ success: false, message: 'cow_id or calf_id required' });

      // Get current location for "from" fields
      let fromPaddock = null, fromShed = null, fromBlockId = null;
      if (cow_id) {
        const c = await client.query(`SELECT current_paddock, current_shed, block_id FROM cows WHERE id = $1 AND admin_id = $2`, [cow_id, adminId]);
        if (c.rows.length > 0) { fromPaddock = c.rows[0].current_paddock; fromShed = c.rows[0].current_shed; fromBlockId = c.rows[0].block_id; }
      }

      await client.query('BEGIN');
      const r = await client.query(
        `INSERT INTO animal_movements (admin_id, cow_id, calf_id, movement_date, from_paddock, from_shed, from_block_id,
         to_paddock, to_shed, to_block_id, latitude, longitude, data_source, reason)
         VALUES ($1,$2,$3,NOW(),$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING *`,
        [adminId, cow_id||null, calf_id||null, fromPaddock, fromShed, fromBlockId,
         to_paddock||null, to_shed||null, to_block_id||null, latitude||null, longitude||null,
         data_source||'manual', reason||null]
      );

      if (cow_id) {
        const updates = ['current_paddock = $1', 'current_shed = $2', 'updated_at = NOW()'];
        const vals = [to_paddock, to_shed];
        let idx = 3;
        if (to_block_id) { updates.push(`block_id = $${idx++}`); vals.push(to_block_id); }
        if (latitude) { updates.push(`last_latitude = $${idx++}`); vals.push(latitude); }
        if (longitude) { updates.push(`last_longitude = $${idx++}`); vals.push(longitude); }
        updates.push(`last_location_update = NOW()`);
        vals.push(cow_id, adminId);
        await client.query(
          `UPDATE cows SET ${updates.join(', ')} WHERE id = $${idx++} AND admin_id = $${idx}`, vals
        );
      }
      if (calf_id) {
        await client.query(
          `UPDATE calves SET current_paddock = $1, current_shed = $2, block_id = COALESCE($3, block_id), updated_at = NOW()
           WHERE id = $4 AND admin_id = $5`,
          [to_paddock, to_shed, to_block_id||null, calf_id, adminId]
        );
      }

      await client.query(
        `INSERT INTO herd_events (admin_id, cow_id, calf_id, event_type, event_date, payload)
         VALUES ($1,$2,$3,'movement',NOW(),$4)`,
        [adminId, cow_id||null, calf_id||null, JSON.stringify({ from: fromPaddock, to: to_paddock, data_source })]
      );
      await client.query('COMMIT');
      res.status(201).json({ success: true, data: r.rows[0] });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

  app.get('/api/movements/cow/:cowId', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      if (await pageIfRequested(req, res, client, { pathIds: [req.params.cowId], sql: `SELECT * FROM animal_movements WHERE cow_id = $1 AND admin_id = $2`, params: [req.params.cowId, req.admin_id], sort: ['movement_date', 'created_at'], date: 'movement_date' })) return; // opt-in pagination
      const r = await client.query(
        `SELECT * FROM animal_movements WHERE cow_id = $1 AND admin_id = $2 ORDER BY movement_date DESC`,
        [req.params.cowId, req.admin_id]
      );
      res.json({ success: true, data: r.rows });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  // ================================================================
  //  10. PADDOCKS
  // ================================================================
  app.get('/api/paddocks', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      if (await pageIfRequested(req, res, client, { sql: `SELECT * FROM paddocks WHERE admin_id = $1 AND is_active = true`, params: [req.admin_id], sort: ['name', 'created_at'], sortDir: 'ASC', search: ['name'] })) return; // opt-in pagination
      const r = await client.query(
        `SELECT * FROM paddocks WHERE admin_id = $1 AND is_active = true ORDER BY name`,
        [req.admin_id]
      );
      res.json({ success: true, data: r.rows });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  app.post('/api/paddocks', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { name, paddock_type, capacity, area_acres } = req.body;
      if (!name) return res.status(400).json({ success: false, message: 'name required' });
      const r = await client.query(
        `INSERT INTO paddocks (admin_id, name, paddock_type, capacity, area_acres) VALUES ($1,$2,$3,$4,$5) RETURNING *`,
        [adminId, name, paddock_type||'paddock', capacity||null, area_acres||null]
      );
      res.status(201).json({ success: true, data: r.rows[0] });
    } catch (err) {
      res.status(500).json({ success: false, message: err.message });
    }
    finally {
      if (client) client.release();
    }
  });

  // Batch move group to block
  app.post('/api/herd/groups/move-batch', verifyToken, async (req, res) => {
    let client;
    try {
      client = await getClientDb(req.schema_name);
      const adminId = req.admin_id;
      const { group_type, target_block_id, target_paddock } = req.body;
      if (!group_type) return res.status(400).json({ success: false, message: 'group_type required' });

      let condition;
      switch (group_type) {
        case 'milking': condition = "status = 'Lactating'"; break;
        case 'dry': condition = "status = 'Dry'"; break;
        case 'pregnant': condition = "status = 'Pregnant'"; break;
        case 'sick': condition = "status = 'Sick'"; break;
        default: return res.status(400).json({ success: false, message: 'Invalid group' });
      }

      await client.query('BEGIN');
      const updates = [];
      const vals = [adminId];
      let idx = 2;
      if (target_block_id) { updates.push(`block_id = $${idx++}`); vals.push(target_block_id); }
      if (target_paddock) { updates.push(`current_paddock = $${idx++}`); vals.push(target_paddock); }
      if (updates.length === 0) {
        return res.status(400).json({ success: false, message: 'target_block_id or target_paddock required' });
      }
      updates.push('updated_at = NOW()');

      const r = await client.query(
        `UPDATE cows SET ${updates.join(', ')} WHERE admin_id = $1 AND is_active = true AND ${condition} RETURNING id`,
        vals
      );
      await client.query('COMMIT');
      res.json({ success: true, message: `Moved ${r.rowCount} cows`, count: r.rowCount });
    } catch (err) {
      await client.query('ROLLBACK');
      res.status(500).json({ success: false, message: err.message });
    } finally {
      if (client) client.release();
    }
  });

// ================================================================
//  11. ALERTS ENGINE — calving, dry-off, heat return, open cows, weaning, insurance
// ================================================================
app.get('/api/alerts/pending', verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const alerts = [];
    // All six lookups in one round trip (were six sequential queries; same SQL and rows)
    const [calvingDue, dryOffDue, heatReturn, openCows, weaningDue, insExpiry] = await queryBatch(client, [
      [`
      SELECT id, tag_number, expected_delivery_date,
        ROUND(EXTRACT(DAY FROM expected_delivery_date::timestamp - NOW()))::int AS days_until
      FROM cows
      WHERE admin_id = $1 AND is_active = true AND status = 'Pregnant'
        AND expected_delivery_date IS NOT NULL
        AND expected_delivery_date <= CURRENT_DATE + INTERVAL '14 days'
      ORDER BY expected_delivery_date ASC
    `, [adminId]],
      [`
      SELECT id, tag_number, delivery_date,
        ROUND(EXTRACT(DAY FROM NOW() - delivery_date::timestamp))::int AS dim
      FROM cows
      WHERE admin_id = $1 AND is_active = true AND status = 'Lactating'
        AND delivery_date IS NOT NULL
        AND delivery_date <= CURRENT_DATE - INTERVAL '245 days'
      ORDER BY delivery_date ASC
      LIMIT 30
    `, [adminId]],
      [`
      SELECT id, tag_number, last_service_date, service_count
      FROM cows
      WHERE admin_id = $1 AND is_active = true
        AND status NOT IN ('Pregnant','Dry')
        AND last_service_date IS NOT NULL
        AND last_service_date >= CURRENT_DATE - INTERVAL '24 days'
        AND last_service_date <= CURRENT_DATE - INTERVAL '18 days'
        AND pregnancy_confirmed = FALSE
      ORDER BY last_service_date ASC
    `, [adminId]],
      [`
      SELECT id, tag_number, delivery_date,
        ROUND(EXTRACT(DAY FROM NOW() - delivery_date::timestamp))::int AS days_open
      FROM cows
      WHERE admin_id = $1 AND is_active = true
        AND status IN ('Open','Lactating')
        AND delivery_date IS NOT NULL
        AND delivery_date <= CURRENT_DATE - INTERVAL '90 days'
        AND pregnancy_confirmed = FALSE
        AND (last_service_date IS NULL OR last_service_date < CURRENT_DATE - INTERVAL '45 days')
      ORDER BY delivery_date ASC LIMIT 20
    `, [adminId]],
      [`
      SELECT id, tag_number, birth_date,
        ROUND(EXTRACT(DAY FROM NOW() - birth_date::timestamp))::int AS age_days
      FROM calves
      WHERE admin_id = $1 AND is_active = true
        AND weaned = FALSE
        AND birth_date <= CURRENT_DATE - INTERVAL '60 days'
      ORDER BY birth_date ASC LIMIT 20
    `, [adminId]],
      [`
      SELECT id, tag_number, insurance_expiry_date,
        ROUND(EXTRACT(DAY FROM insurance_expiry_date::timestamp - NOW()))::int AS days_until
      FROM cows
      WHERE admin_id = $1 AND is_active = true
        AND insurance_expiry_date IS NOT NULL
        AND insurance_expiry_date >= CURRENT_DATE
        AND insurance_expiry_date <= CURRENT_DATE + INTERVAL '30 days'
      ORDER BY insurance_expiry_date ASC
    `, [adminId]],
    ]);

    // Calving due soon (pregnant cows with expected_delivery_date within 14 days)
    for (const row of calvingDue.rows) {
      const d = row.days_until;
      alerts.push({
        type: 'calving_due', is_calf: false,
        severity: d <= 0 ? 'critical' : d <= 3 ? 'critical' : d <= 7 ? 'high' : 'medium',
        cow_id: row.id, tag_number: row.tag_number,
        title: d < 0 ? `Calving Overdue (${Math.abs(d)}d)` : d === 0 ? 'Calving Due Today' : `Calving in ${d} Days`,
        message: `Expected: ${new Date(row.expected_delivery_date).toDateString()}`,
        due_date: row.expected_delivery_date, days_until: d,
      });
    }

    // Dry-off due: Lactating cows >= 245 DIM (60 days before end of 305-day lactation)
    for (const row of dryOffDue.rows) {
      const dim = row.dim;
      alerts.push({
        type: 'dry_off_due', is_calf: false,
        severity: dim >= 305 ? 'critical' : dim >= 280 ? 'high' : 'medium',
        cow_id: row.id, tag_number: row.tag_number,
        title: `Dry-Off Due — ${dim} DIM`,
        message: `${dim} days in milk. Recommended dry-off at 245+ DIM.`,
        due_date: row.delivery_date, days_until: 245 - dim,
      });
    }

    // Heat return watch: cows serviced 18-24 days ago, not confirmed pregnant
    for (const row of heatReturn.rows) {
      alerts.push({
        type: 'heat_return', is_calf: false,
        severity: 'medium',
        cow_id: row.id, tag_number: row.tag_number,
        title: 'Watch for Heat Return',
        message: `Serviced ${row.service_count}x. 21-day return expected now.`,
        due_date: row.last_service_date, days_until: null,
      });
    }

    // Open too long: open/lactating, 90+ days since calving, no recent service
    for (const row of openCows.rows) {
      alerts.push({
        type: 'open_cow', is_calf: false,
        severity: row.days_open >= 150 ? 'high' : 'low',
        cow_id: row.id, tag_number: row.tag_number,
        title: `Open Cow — ${row.days_open} Days`,
        message: `${row.days_open} days since calving, no confirmed pregnancy.`,
        due_date: row.delivery_date, days_until: null,
      });
    }

    // Weaning due: calves >= 60 days not weaned
    for (const row of weaningDue.rows) {
      alerts.push({
        type: 'weaning_due', is_calf: true,
        severity: row.age_days >= 90 ? 'high' : 'medium',
        cow_id: row.id, tag_number: row.tag_number,
        title: `Weaning Due — ${row.age_days} Days Old`,
        message: `Calf ${row.tag_number} is ${row.age_days} days old and not yet weaned.`,
        due_date: row.birth_date, days_until: null,
      });
    }

    // Insurance expiry: within 30 days
    for (const row of insExpiry.rows) {
      alerts.push({
        type: 'insurance_expiry', is_calf: false,
        severity: row.days_until <= 7 ? 'high' : 'medium',
        cow_id: row.id, tag_number: row.tag_number,
        title: `Insurance Expiring in ${row.days_until} Days`,
        message: `Expires ${new Date(row.insurance_expiry_date).toDateString()}.`,
        due_date: row.insurance_expiry_date, days_until: row.days_until,
      });
    }

    const order = { critical: 0, high: 1, medium: 2, low: 3 };
    alerts.sort((a, b) => (order[a.severity] ?? 3) - (order[b.severity] ?? 3));

    res.json({
      success: true,
      data: {
        total: alerts.length,
        alerts,
        summary: {
          calving_due:      alerts.filter(a => a.type === 'calving_due').length,
          dry_off_due:      alerts.filter(a => a.type === 'dry_off_due').length,
          heat_return:      alerts.filter(a => a.type === 'heat_return').length,
          open_cows:        alerts.filter(a => a.type === 'open_cow').length,
          weaning_due:      alerts.filter(a => a.type === 'weaning_due').length,
          insurance_expiry: alerts.filter(a => a.type === 'insurance_expiry').length,
        },
      },
    });
  } catch (err) {
    console.error('Alerts error:', err);
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ================================================================
//  12. WEIGHT HISTORY
// ================================================================
app.get('/api/weight/cow/:cowId', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { pathIds: [req.params.cowId], sql: `SELECT * FROM weight_records WHERE cow_id = $1 AND admin_id = $2`, params: [req.params.cowId, req.admin_id], sort: ['weigh_date', 'created_at'], sortDir: 'ASC', date: 'weigh_date' })) return; // opt-in pagination
    const r = await client.query(
      `SELECT * FROM weight_records WHERE cow_id = $1 AND admin_id = $2 ORDER BY weigh_date ASC`,
      [req.params.cowId, req.admin_id]
    );
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

app.get('/api/weight/calf/:calfId', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { pathIds: [req.params.calfId], sql: `SELECT * FROM weight_records WHERE calf_id = $1 AND admin_id = $2`, params: [req.params.calfId, req.admin_id], sort: ['weigh_date', 'created_at'], sortDir: 'ASC', date: 'weigh_date' })) return; // opt-in pagination
    const r = await client.query(
      `SELECT * FROM weight_records WHERE calf_id = $1 AND admin_id = $2 ORDER BY weigh_date ASC`,
      [req.params.calfId, req.admin_id]
    );
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ================================================================
//  13. UPCOMING CALVING LIST
// ================================================================
app.get('/api/reproduction/upcoming-calving', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const days = Math.min(parseInt(req.query.days) || 30, 365);
    if (await pageIfRequested(req, res, client, { sql: `SELECT id, tag_number, breed, expected_delivery_date, ROUND(EXTRACT(DAY FROM expected_delivery_date::timestamp - NOW()))::int AS days_until, pregnancy_check_date, last_service_bull, service_count, current_paddock FROM cows WHERE admin_id = $1 AND is_active = true AND status = 'Pregnant' AND expected_delivery_date IS NOT NULL AND expected_delivery_date <= CURRENT_DATE + ($2 || ' days')::interval`, params: [adminId, days], sort: ['expected_delivery_date', 'tag_number'], sortDir: 'ASC', search: ['tag_number', 'breed', 'current_paddock'] })) return; // opt-in pagination
    const r = await client.query(`
      SELECT id, tag_number, breed, expected_delivery_date,
        ROUND(EXTRACT(DAY FROM expected_delivery_date::timestamp - NOW()))::int AS days_until,
        pregnancy_check_date, last_service_bull, service_count, current_paddock
      FROM cows
      WHERE admin_id = $1 AND is_active = true AND status = 'Pregnant'
        AND expected_delivery_date IS NOT NULL
        AND expected_delivery_date <= CURRENT_DATE + ($2 || ' days')::interval
      ORDER BY expected_delivery_date ASC
    `, [adminId, days]);
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ================================================================
//  14. MILK PRODUCTION — EXTENDED ENDPOINTS
// ================================================================

// GET /api/milk/cow/:cowId  — history for one cow (last 90 days by default)
app.get('/api/milk/cow/:cowId', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { cowId } = req.params;
    const days = Math.min(parseInt(req.query.days) || 90, 365);
    if (await pageIfRequested(req, res, client, { pathIds: [req.params.cowId], sql: `SELECT id, entry_date, COALESCE(morning_milk,0) AS morning_milk, COALESCE(midday_milk,0) AS midday_milk, COALESCE(evening_milk,0) AS evening_milk, COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0) AS total_milk, scc, fat_pct, protein_pct, lactose_pct, parlour_lane, milking_duration_min FROM milk_production_entries WHERE admin_id=$1 AND cow_id=$2 AND entry_date >= CURRENT_DATE - ($3||' days')::interval`, params: [req.admin_id, req.params.cowId, days], sort: ['entry_date', 'total_milk'], date: 'entry_date', defaultLimit: 100 })) return; // opt-in pagination
    const r = await client.query(`
      SELECT id, entry_date,
             COALESCE(morning_milk,0) AS morning_milk,
             COALESCE(midday_milk,0)  AS midday_milk,
             COALESCE(evening_milk,0) AS evening_milk,
             COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0) AS total_milk,
             scc, fat_pct, protein_pct, lactose_pct, parlour_lane, milking_duration_min
      FROM milk_production_entries
      WHERE admin_id=$1 AND cow_id=$2
        AND entry_date >= CURRENT_DATE - ($3||' days')::interval
      ORDER BY entry_date DESC
    `, [adminId, cowId, days]);
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/milk/herd-summary  — daily totals for last N days
// Weekly milk summary used by PDF reports
app.get('/api/milk/weekly-summary', verifyToken, cache.cacheRoute({ group: 'milk', ttl: 60 }), async (req, res) => {
  let db;
  try {
    db = await getClientDb(req.schema_name);
    const weeks = Math.min(parseInt(req.query.weeks) || 8, 52);
    const { rows } = await db.query(
      `SELECT
         DATE_TRUNC('week', entry_date) AS week_start,
         SUM(morning_milk + COALESCE(midday_milk,0) + evening_milk) AS total_litres,
         COUNT(DISTINCT cow_id) AS cows_milked,
         ROUND(AVG(morning_milk + COALESCE(midday_milk,0) + evening_milk),2) AS avg_per_cow,
         ROUND(AVG(fat_pct),2) AS avg_fat,
         ROUND(AVG(protein_pct),2) AS avg_protein,
         ROUND(AVG(scc),0) AS avg_scc
       FROM milk_production_entries
       WHERE admin_id = $1
         AND entry_date >= CURRENT_DATE - ($2 * 7)
       GROUP BY week_start
       ORDER BY week_start DESC`,
      [req.admin_id, weeks]
    );
    res.json({ success: true, weeks: rows, period_weeks: weeks });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
  finally { if (db) try { await db.release(); } catch (_) {} }
});

app.get('/api/milk/herd-summary', verifyToken, cache.cacheRoute({ group: 'milk', ttl: 60 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const days = Math.min(parseInt(req.query.days) || 30, 365);
    const useSummary = milkSummary.ready(req.schema_name);
    const trend = await client.query(useSummary
      // daily summary (D1): one row per day; same columns, types and averages
      ? `SELECT entry_date,
               morning_sum + midday_sum + evening_sum AS total_milk,
               cow_count::int AS cow_count,
               CASE WHEN scc_nz_n > 0 THEN ROUND(scc_sum / scc_nz_n)::int END AS avg_scc,
               CASE WHEN fat_n > 0 THEN ROUND((fat_sum / fat_n)::numeric,2) END AS avg_fat,
               CASE WHEN protein_n > 0 THEN ROUND((protein_sum / protein_n)::numeric,2) END AS avg_protein
         FROM milk_daily_summary
         WHERE admin_id=$1 AND rows_n > 0
           AND entry_date >= CURRENT_DATE - ($2||' days')::interval
         ORDER BY entry_date ASC`
      : `
      SELECT entry_date,
             COALESCE(SUM(morning_milk),0)+COALESCE(SUM(midday_milk),0)+COALESCE(SUM(evening_milk),0) AS total_milk,
             COUNT(DISTINCT cow_id)::int AS cow_count,
             ROUND(AVG(NULLIF(scc,0)))::int  AS avg_scc,
             ROUND(AVG(fat_pct)::numeric,2)  AS avg_fat,
             ROUND(AVG(protein_pct)::numeric,2) AS avg_protein
      FROM milk_production_entries
      WHERE admin_id=$1
        AND entry_date >= CURRENT_DATE - ($2||' days')::interval
      GROUP BY entry_date
      ORDER BY entry_date ASC
    `, [adminId, days]);

    const today = await client.query(useSummary
      ? `SELECT COALESCE((SELECT morning_sum + midday_sum + evening_sum FROM milk_daily_summary
                           WHERE admin_id=$1 AND entry_date=CURRENT_DATE AND rows_n > 0), 0) AS total_milk,
                COALESCE((SELECT cow_count FROM milk_daily_summary
                           WHERE admin_id=$1 AND entry_date=CURRENT_DATE AND rows_n > 0), 0)::int AS cow_count`
      : `
      SELECT
        COALESCE(SUM(morning_milk),0)+COALESCE(SUM(midday_milk),0)+COALESCE(SUM(evening_milk),0) AS total_milk,
        COUNT(DISTINCT cow_id)::int AS cow_count
      FROM milk_production_entries
      WHERE admin_id=$1 AND entry_date=CURRENT_DATE
    `, [adminId]);

    res.json({
      success: true,
      data: {
        today:       today.rows[0],
        trend:       trend.rows,
      }
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/milk/lactation-curve/:cowId  — actual yield vs Wood's model
app.get('/api/milk/lactation-curve/:cowId', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { cowId } = req.params;

    // Get calving date for this lactation
    const cowR = await client.query(
      `SELECT delivery_date, lactation_count FROM cows WHERE id=$1 AND admin_id=$2`,
      [cowId, adminId]
    );
    if (cowR.rows.length === 0) return res.status(404).json({ success:false, message:'Cow not found' });
    const calvingDate = cowR.rows[0].delivery_date;

    // Get actual milk data (weekly averages)
    const milkR = await client.query(`
      SELECT entry_date,
             COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0) AS daily_milk,
             (entry_date::date - $3::date) AS dim  -- date - date = whole days (integer)
      FROM milk_production_entries
      WHERE admin_id=$1 AND cow_id=$2 AND entry_date >= $3::date
      ORDER BY entry_date ASC
    `, [adminId, cowId, calvingDate || new Date().toISOString().slice(0,10)]);

    // Wood's model: Y(t) = a * t^b * e^(-ct)
    const a=18, b=0.18, c=0.004;
    const woodY = (t) => t > 0 ? a * Math.pow(t,b) * Math.exp(-c*t) : 0;

    const actual = milkR.rows.map(r => ({
      dim:        r.dim,
      date:       r.entry_date,
      actual:     parseFloat(r.daily_milk),
      expected:   Math.round(woodY(r.dim) * 100) / 100,
    }));

    // Also generate expected curve for 305 days
    const curve = [];
    for (let t=1; t<=305; t+=5) {
      curve.push({ dim: t, expected: Math.round(woodY(t)*100)/100 });
    }

    res.json({ success: true, data: { actual, curve, calvingDate, lactationCount: cowR.rows[0].lactation_count } });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/milk/quality-alerts  — cows with recent readings outside thresholds
app.get('/api/milk/quality-alerts', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;

    // Get thresholds (or defaults)
    const tR = await client.query(
      `SELECT * FROM milk_quality_thresholds WHERE admin_id=$1`, [adminId]
    );
    const t = tR.rows[0] || { scc_warning:200000, scc_critical:400000, fat_min:3.0, fat_max:5.5, protein_min:2.8, protein_max:4.5 };

    // Optional paging (additive): ?limit=0..500&offset=N. limit=0 returns only
    // `total` (the milk dashboard needs just the count). Without `limit` the
    // response is the full list as before; `total` is always included.
    const hasLimit = req.query.limit !== undefined;
    const limit = hasLimit ? parseInt(req.query.limit, 10) : null;
    const offset = req.query.offset !== undefined ? parseInt(req.query.offset, 10) : 0;
    if (hasLimit && (!Number.isInteger(limit) || limit < 0 || limit > 500)) {
      return res.status(400).json({ success: false, message: 'limit must be an integer 0-500' });
    }
    if (!Number.isInteger(offset) || offset < 0 || offset > 1000000) {
      return res.status(400).json({ success: false, message: 'offset must be a non-negative integer' });
    }
    const where = `FROM milk_production_entries m
      JOIN cows c ON c.id=m.cow_id
      WHERE m.admin_id=$1
        AND m.entry_date >= CURRENT_DATE - interval '7 days'
        AND (
          m.scc > $2
          OR m.fat_pct < $3 OR m.fat_pct > $4
          OR m.protein_pct < $5 OR m.protein_pct > $6
        )`;
    const qp = [adminId, t.scc_warning, t.fat_min, t.fat_max, t.protein_min, t.protein_max];
    let r, total;
    if (hasLimit && limit === 0) {
      r = { rows: [] };
      total = (await client.query(`SELECT COUNT(*)::int AS n ${where}`, qp)).rows[0].n;
    } else if (hasLimit) {
      r = await client.query(`
        SELECT m.cow_id, c.tag_number, m.entry_date,
               m.scc, m.fat_pct, m.protein_pct,
               COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0) AS total_milk,
               COUNT(*) OVER ()::int AS _total
        ${where}
        ORDER BY m.entry_date DESC, m.id DESC
        LIMIT ${limit} OFFSET ${offset}`, qp);
      total = r.rows.length ? r.rows[0]._total
        : (await client.query(`SELECT COUNT(*)::int AS n ${where}`, qp)).rows[0].n;
      r.rows.forEach(row => { delete row._total; });
    } else {
      r = await client.query(`
        SELECT m.cow_id, c.tag_number, m.entry_date,
               m.scc, m.fat_pct, m.protein_pct,
               COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0) AS total_milk
        ${where}
        ORDER BY m.entry_date DESC
      `, qp);
      total = r.rows.length;
    }

    const alerts = r.rows.map(row => {
      const issues = [];
      if (row.scc > t.scc_critical)        issues.push({ field:'SCC', severity:'critical', value: row.scc, threshold: t.scc_critical });
      else if (row.scc > t.scc_warning)    issues.push({ field:'SCC', severity:'warning',  value: row.scc, threshold: t.scc_warning });
      if (row.fat_pct < t.fat_min)         issues.push({ field:'Fat%', severity:'warning', value: row.fat_pct, threshold: t.fat_min });
      if (row.fat_pct > t.fat_max)         issues.push({ field:'Fat%', severity:'warning', value: row.fat_pct, threshold: t.fat_max });
      if (row.protein_pct < t.protein_min) issues.push({ field:'Protein%', severity:'warning', value: row.protein_pct, threshold: t.protein_min });
      if (row.protein_pct > t.protein_max) issues.push({ field:'Protein%', severity:'warning', value: row.protein_pct, threshold: t.protein_max });
      return { ...row, issues };
    });

    const data = { alerts, thresholds: t, total };
    if (hasLimit) Object.assign(data, { limit, offset, has_more: offset + alerts.length < total });
    res.json({ success: true, data });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/milk/quality-thresholds
app.get('/api/milk/quality-thresholds', verifyToken, cache.cacheRoute({ group: 'reference', ttl: 600 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const r = await client.query(`SELECT * FROM milk_quality_thresholds WHERE admin_id=$1`, [req.admin_id]);
    const defaults = { scc_warning:200000, scc_critical:400000, fat_min:3.0, fat_max:5.5, protein_min:2.8, protein_max:4.5, milk_price_per_liter:35.00, feed_cost_per_cow_day:120.00 };
    res.json({ success: true, data: r.rows[0] || defaults });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// PUT /api/milk/quality-thresholds
app.put('/api/milk/quality-thresholds', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { scc_warning, scc_critical, fat_min, fat_max, protein_min, protein_max, milk_price_per_liter, feed_cost_per_cow_day } = req.body;
    const r = await client.query(`
      INSERT INTO milk_quality_thresholds
        (admin_id, scc_warning, scc_critical, fat_min, fat_max, protein_min, protein_max, milk_price_per_liter, feed_cost_per_cow_day, updated_at)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,NOW())
      ON CONFLICT (admin_id) DO UPDATE SET
        scc_warning=$2, scc_critical=$3, fat_min=$4, fat_max=$5,
        protein_min=$6, protein_max=$7, milk_price_per_liter=$8,
        feed_cost_per_cow_day=$9, updated_at=NOW()
      RETURNING *
    `, [req.admin_id, scc_warning||200000, scc_critical||400000, fat_min||3.0, fat_max||5.5, protein_min||2.8, protein_max||4.5, milk_price_per_liter||35, feed_cost_per_cow_day||120]);
    res.json({ success: true, data: r.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/milk/yield-vs-cost  — per-cow revenue vs estimated feed cost
app.get('/api/milk/yield-vs-cost', verifyToken, cache.cacheRoute({ group: 'milk', ttl: 60 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const days = Math.min(parseInt(req.query.days) || 30, 365);

    const tR = await client.query(`SELECT milk_price_per_liter, feed_cost_per_cow_day FROM milk_quality_thresholds WHERE admin_id=$1`, [adminId]);
    const pricePerL  = parseFloat(tR.rows[0]?.milk_price_per_liter  || 35);
    const feedPerDay = parseFloat(tR.rows[0]?.feed_cost_per_cow_day || 120);

    const r = await client.query(`
      SELECT c.id AS cow_id, c.tag_number, c.breed,
             COALESCE(SUM(m.morning_milk),0)+COALESCE(SUM(m.midday_milk),0)+COALESCE(SUM(m.evening_milk),0) AS total_milk,
             COUNT(DISTINCT m.entry_date)::int AS days_recorded,
             COALESCE(SUM(CASE WHEN it.transaction_type='Out'
               THEN it.quantity * ii.cost_per_unit ELSE 0 END), 0) AS actual_feed_cost
      FROM cows c
      LEFT JOIN milk_production_entries m
        ON m.cow_id=c.id AND m.admin_id=$1
        AND m.entry_date >= CURRENT_DATE - ($2||' days')::interval
      LEFT JOIN inventory_transactions it
        ON it.cow_id=c.id AND it.admin_id=$1
        AND it.transaction_date >= CURRENT_DATE - ($2||' days')::interval
      LEFT JOIN inventory_items ii
        ON ii.id=it.inventory_item_id AND ii.admin_id=$1
      WHERE c.admin_id=$1 AND c.is_active=true
      GROUP BY c.id, c.tag_number, c.breed
      HAVING COALESCE(SUM(m.morning_milk),0)+COALESCE(SUM(m.midday_milk),0)+COALESCE(SUM(m.evening_milk),0) > 0
      ORDER BY total_milk DESC
      LIMIT 50
    `, [adminId, days]);

    const data = r.rows.map(row => {
      const totalMilk      = parseFloat(row.total_milk);
      const revenue        = Math.round(totalMilk * pricePerL);
      const actualFeedCost = parseFloat(row.actual_feed_cost);
      // Use actual inventory cost if any cow-linked "Out" transactions exist, otherwise fall back to estimate
      const feedCost       = actualFeedCost > 0
        ? Math.round(actualFeedCost)
        : Math.round(row.days_recorded * feedPerDay);
      const feedSource     = actualFeedCost > 0 ? 'actual' : 'estimated';
      const profit         = revenue - feedCost;
      return { ...row, total_milk: totalMilk, revenue, feed_cost: feedCost, feed_source: feedSource, profit, price_per_liter: pricePerL };
    });

    res.json({ success: true, data: { rows: data, days, price_per_liter: pricePerL, feed_cost_per_cow_day: feedPerDay } });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/bulk-tank  — list bulk tank entries
app.get('/api/bulk-tank', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const days = Math.min(parseInt(req.query.days) || 30, 365);
    if (await pageIfRequested(req, res, client, { sql: `SELECT * FROM bulk_tank_entries WHERE admin_id=$1 AND entry_date >= CURRENT_DATE - ($2||' days')::interval`, params: [req.admin_id, days], sort: ['entry_date', 'volume_liters'], date: 'entry_date' })) return; // opt-in pagination
    const r = await client.query(`
      SELECT * FROM bulk_tank_entries
      WHERE admin_id=$1 AND entry_date >= CURRENT_DATE - ($2||' days')::interval
      ORDER BY entry_date DESC
    `, [req.admin_id, days]);
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// POST /api/bulk-tank
app.post('/api/bulk-tank', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { entry_date, volume_liters, fat_pct, protein_pct, scc, temperature_c, notes } = req.body;
    if (!entry_date || volume_liters === undefined) {
      return res.status(400).json({ success: false, message: 'entry_date and volume_liters required' });
    }
    const r = await client.query(`
      INSERT INTO bulk_tank_entries (admin_id, entry_date, volume_liters, fat_pct, protein_pct, scc, temperature_c, notes)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
      ON CONFLICT (admin_id, entry_date) DO UPDATE SET
        volume_liters=$3, fat_pct=$4, protein_pct=$5, scc=$6, temperature_c=$7, notes=$8
      RETURNING *
    `, [req.admin_id, entry_date, volume_liters, fat_pct||null, protein_pct||null, scc||null, temperature_c||null, notes||null]);
    res.json({ success: true, data: r.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// DELETE /api/bulk-tank/:id
app.delete('/api/bulk-tank/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query(`DELETE FROM bulk_tank_entries WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ================================================================
//  PHASE 04 — FEED & NUTRITION MANAGEMENT
// ================================================================

// ── 1. TMR RATION BUILDER ────────────────────────────────────────

// GET /api/rations — list all recipes with computed nutritional totals
app.get('/api/rations', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const r = await client.query(
      `SELECT rr.*,
        COALESCE(SUM(ri.quantity_kg),0) AS total_ingredients_kg,
        COUNT(ri.id)::int AS ingredient_count
       FROM ration_recipes rr
       LEFT JOIN ration_ingredients ri ON ri.recipe_id = rr.id
       WHERE rr.admin_id = $1 AND rr.is_active = true
       GROUP BY rr.id
       ORDER BY rr.created_at DESC`,
      [adminId]
    );
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/rations/:id — single recipe with all ingredients
app.get('/api/rations/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const rr = await client.query(
      `SELECT * FROM ration_recipes WHERE id = $1 AND admin_id = $2`,
      [req.params.id, adminId]
    );
    if (rr.rows.length === 0) return res.status(404).json({ success: false, message: 'Recipe not found' });
    const ri = await client.query(
      `SELECT * FROM ration_ingredients WHERE recipe_id = $1 ORDER BY created_at ASC`,
      [req.params.id]
    );
    res.json({ success: true, data: { ...rr.rows[0], ingredients: ri.rows } });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// POST /api/rations — create new recipe (optionally with ingredients array)
app.post('/api/rations', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { name, target_group, notes, ingredients } = req.body;
    if (!name) return res.status(400).json({ success: false, message: 'name required' });

    await client.query('BEGIN');
    const rr = await client.query(
      `INSERT INTO ration_recipes (admin_id, name, target_group, notes)
       VALUES ($1,$2,$3,$4) RETURNING *`,
      [adminId, name, target_group || 'All', notes || null]
    );
    const recipe = rr.rows[0];

    let ingredientRows = [];
    if (Array.isArray(ingredients) && ingredients.length > 0) {
      for (const ing of ingredients) {
        const ir = await client.query(
          `INSERT INTO ration_ingredients (recipe_id, admin_id, ingredient_name, quantity_kg, dm_pct, energy_mjme, protein_pct, ndf_pct, cost_per_kg)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
          [recipe.id, adminId, ing.ingredient_name, ing.quantity_kg || 0,
           ing.dm_pct || 0, ing.energy_mjme || 0, ing.protein_pct || 0, ing.ndf_pct || 0, ing.cost_per_kg || 0]
        );
        ingredientRows.push(ir.rows[0]);
      }
      // Recompute totals
      await _updateRationTotals(client, recipe.id);
    }
    await client.query('COMMIT');
    res.status(201).json({ success: true, data: { ...recipe, ingredients: ingredientRows } });
  } catch (err) {
    await client.query('ROLLBACK');
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// PUT /api/rations/:id — update recipe header
app.put('/api/rations/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { name, target_group, notes } = req.body;
    const r = await client.query(
      `UPDATE ration_recipes SET name=COALESCE($1,name), target_group=COALESCE($2,target_group),
       notes=COALESCE($3,notes), updated_at=NOW()
       WHERE id=$4 AND admin_id=$5 RETURNING *`,
      [name, target_group, notes, req.params.id, adminId]
    );
    if (r.rows.length === 0) return res.status(404).json({ success: false, message: 'Recipe not found' });
    res.json({ success: true, data: r.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// DELETE /api/rations/:id
app.delete('/api/rations/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query(
      `UPDATE ration_recipes SET is_active=false WHERE id=$1 AND admin_id=$2`,
      [req.params.id, req.admin_id]
    );
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// POST /api/rations/:id/ingredients — add ingredient to recipe
app.post('/api/rations/:id/ingredients', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { ingredient_name, quantity_kg, dm_pct, energy_mjme, protein_pct, ndf_pct, cost_per_kg } = req.body;
    if (!ingredient_name) return res.status(400).json({ success: false, message: 'ingredient_name required' });

    // Verify recipe belongs to admin
    const rr = await client.query(`SELECT id FROM ration_recipes WHERE id=$1 AND admin_id=$2`, [req.params.id, adminId]);
    if (rr.rows.length === 0) return res.status(404).json({ success: false, message: 'Recipe not found' });

    await client.query('BEGIN');
    const ir = await client.query(
      `INSERT INTO ration_ingredients (recipe_id, admin_id, ingredient_name, quantity_kg, dm_pct, energy_mjme, protein_pct, ndf_pct, cost_per_kg)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
      [req.params.id, adminId, ingredient_name, quantity_kg || 0,
       dm_pct || 0, energy_mjme || 0, protein_pct || 0, ndf_pct || 0, cost_per_kg || 0]
    );
    await _updateRationTotals(client, req.params.id);
    await client.query('COMMIT');
    res.status(201).json({ success: true, data: ir.rows[0] });
  } catch (err) {
    await client.query('ROLLBACK');
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// PUT /api/ration-ingredients/:id — update ingredient
app.put('/api/ration-ingredients/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { ingredient_name, quantity_kg, dm_pct, energy_mjme, protein_pct, ndf_pct, cost_per_kg } = req.body;
    await client.query('BEGIN');
    const r = await client.query(
      `UPDATE ration_ingredients
       SET ingredient_name=COALESCE($1,ingredient_name), quantity_kg=COALESCE($2,quantity_kg),
           dm_pct=COALESCE($3,dm_pct), energy_mjme=COALESCE($4,energy_mjme),
           protein_pct=COALESCE($5,protein_pct), ndf_pct=COALESCE($6,ndf_pct),
           cost_per_kg=COALESCE($7,cost_per_kg)
       WHERE id=$8 AND admin_id=$9 RETURNING *`,
      [ingredient_name, quantity_kg, dm_pct, energy_mjme, protein_pct, ndf_pct, cost_per_kg,
       req.params.id, req.admin_id]
    );
    if (r.rows.length === 0) return res.status(404).json({ success: false, message: 'Ingredient not found' });
    await _updateRationTotals(client, r.rows[0].recipe_id);
    await client.query('COMMIT');
    res.json({ success: true, data: r.rows[0] });
  } catch (err) {
    await client.query('ROLLBACK');
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// DELETE /api/ration-ingredients/:id
app.delete('/api/ration-ingredients/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query('BEGIN');
    const r = await client.query(
      `DELETE FROM ration_ingredients WHERE id=$1 AND admin_id=$2 RETURNING recipe_id`,
      [req.params.id, req.admin_id]
    );
    if (r.rows.length > 0) await _updateRationTotals(client, r.rows[0].recipe_id);
    await client.query('COMMIT');
    res.json({ success: true });
  } catch (err) {
    await client.query('ROLLBACK');
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// Helper: recompute ration totals weighted by quantity_kg
async function _updateRationTotals(client, recipeId) {
  await client.query(`
    UPDATE ration_recipes SET
      total_dm_pct = (SELECT CASE WHEN SUM(quantity_kg)>0 THEN ROUND(SUM(quantity_kg*dm_pct)/SUM(quantity_kg),2) ELSE 0 END FROM ration_ingredients WHERE recipe_id=$1),
      total_energy_mjme = (SELECT CASE WHEN SUM(quantity_kg)>0 THEN ROUND(SUM(quantity_kg*energy_mjme)/SUM(quantity_kg),3) ELSE 0 END FROM ration_ingredients WHERE recipe_id=$1),
      total_protein_pct = (SELECT CASE WHEN SUM(quantity_kg)>0 THEN ROUND(SUM(quantity_kg*protein_pct)/SUM(quantity_kg),2) ELSE 0 END FROM ration_ingredients WHERE recipe_id=$1),
      total_ndf_pct = (SELECT CASE WHEN SUM(quantity_kg)>0 THEN ROUND(SUM(quantity_kg*ndf_pct)/SUM(quantity_kg),2) ELSE 0 END FROM ration_ingredients WHERE recipe_id=$1),
      total_cost_per_cow = (SELECT ROUND(SUM(quantity_kg*cost_per_kg),2) FROM ration_ingredients WHERE recipe_id=$1),
      updated_at = NOW()
    WHERE id = $1`, [recipeId]);
}

// ── 2. PASTURE MANAGEMENT ────────────────────────────────────────

// GET /api/pasture-covers — list readings (last 90 days)
app.get('/api/pasture-covers', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const days = Math.min(parseInt(req.query.days) || 90, 365);
    if (await pageIfRequested(req, res, client, { sql: `SELECT * FROM pasture_covers WHERE admin_id=$1 AND cover_date >= CURRENT_DATE - ($2||' days')::interval`, params: [req.admin_id, days], sort: ['cover_date', 'paddock_name'], search: ['paddock_name', 'allocated_group'], date: 'cover_date' })) return; // opt-in pagination
    const r = await client.query(
      `SELECT * FROM pasture_covers
       WHERE admin_id=$1 AND cover_date >= CURRENT_DATE - ($2||' days')::interval
       ORDER BY cover_date DESC, paddock_name ASC`,
      [req.admin_id, days]
    );
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// GET /api/pasture-covers/summary — feed wedge + growth rates per paddock
app.get('/api/pasture-covers/summary', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const wedge = await client.query(`
      SELECT DISTINCT ON (paddock_name)
        paddock_name, cover_date,
        pre_grazing_kg_dm, post_grazing_kg_dm, growth_rate_kg_dm_day, area_ha, allocated_group
      FROM pasture_covers
      WHERE admin_id=$1
      ORDER BY paddock_name, cover_date DESC`, [adminId]);

    const trend = await client.query(`
      SELECT cover_date, AVG(pre_grazing_kg_dm)::NUMERIC(10,1) AS avg_pre,
             AVG(growth_rate_kg_dm_day)::NUMERIC(8,2) AS avg_growth
      FROM pasture_covers
      WHERE admin_id=$1 AND cover_date >= CURRENT_DATE - INTERVAL '30 days'
      GROUP BY cover_date ORDER BY cover_date ASC`, [adminId]);

    res.json({ success: true, data: { wedge: wedge.rows, trend: trend.rows } });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// POST /api/pasture-covers — log a reading
app.post('/api/pasture-covers', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { paddock_name, cover_date, pre_grazing_kg_dm, post_grazing_kg_dm,
            growth_rate_kg_dm_day, area_ha, allocated_group, notes } = req.body;
    if (!paddock_name) return res.status(400).json({ success: false, message: 'paddock_name required' });
    const r = await client.query(
      `INSERT INTO pasture_covers
        (admin_id, paddock_name, cover_date, pre_grazing_kg_dm, post_grazing_kg_dm,
         growth_rate_kg_dm_day, area_ha, allocated_group, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
      [adminId, paddock_name, cover_date || new Date().toISOString().slice(0,10),
       pre_grazing_kg_dm || null, post_grazing_kg_dm || null,
       growth_rate_kg_dm_day || null, area_ha || null, allocated_group || null, notes || null]
    );
    res.status(201).json({ success: true, data: r.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// DELETE /api/pasture-covers/:id
app.delete('/api/pasture-covers/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query(`DELETE FROM pasture_covers WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ── 3. FEED INVENTORY (enhanced view of inventory_items typed as feed) ──

// GET /api/feed/last?cowId=xxx — most recent full feed entry for a cow (for copy-yesterday)
app.get('/api/feed/last', verifyToken, async (req, res) => {
  const adminId = req.admin_id;
  const { cowId } = req.query;
  if (!cowId) return res.status(400).json({ error: 'cowId required' });
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const r = await client.query(
      `SELECT fce.*,
        COALESCE(
          json_agg(json_build_object(
            'inventoryItemId', fie.inventory_item_id::text,
            'morning', COALESCE(fie.morning_quantity,0),
            'evening', COALESCE(fie.evening_quantity,0)
          )) FILTER (WHERE fie.id IS NOT NULL),
          '[]'::json
        ) AS dynamic_feeds
       FROM feed_consumption_entries fce
       LEFT JOIN feed_item_entries fie ON fie.feed_entry_id = fce.id
       WHERE (fce.cow_id = $1 OR (fce.same_feed_for_all = true AND fce.block_id IN (
           SELECT block_id FROM cows WHERE id = $1 AND admin_id = $2)))
         AND fce.admin_id = $2
       GROUP BY fce.id
       ORDER BY fce.entry_date DESC
       LIMIT 1`,
      [cowId, adminId]
    );
    if (r.rows.length === 0) return res.json(null);
    res.json(r.rows[0]);
  } catch (err) {
    console.error('[feed/last]', err);
    res.status(500).json({ error: 'Failed to fetch last feed entry' });
  } finally {
    if (client) client.release();
  }
});

// GET /api/feed/inventory — inventory items with feed-relevant fields + stock status
app.get('/api/feed/inventory', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const r = await client.query(`
      SELECT ii.*,
        COALESCE((
          SELECT SUM(CASE WHEN it.transaction_type='In'  THEN it.quantity ELSE 0 END) -
                 SUM(CASE WHEN it.transaction_type='Out' THEN it.quantity ELSE 0 END)
          FROM inventory_transactions it WHERE it.inventory_item_id = ii.id
        ), ii.current_stock) AS current_stock,  -- was ii.quantity: no such column (500 on every call)
        COALESCE((
          SELECT SUM(it.quantity)
          FROM inventory_transactions it
          WHERE it.inventory_item_id = ii.id AND it.transaction_type = 'Out'
            AND it.transaction_date >= CURRENT_DATE - INTERVAL '7 days'
        ), 0) AS used_last_7d
      FROM inventory_items ii
      WHERE ii.admin_id = $1
      ORDER BY ii.name ASC`, [adminId]);
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ── 4. FEED COST PER LITRE ───────────────────────────────────────

// GET /api/feed/cost-per-litre — daily feed cost per cow and cost/L of milk (last N days)
app.get('/api/feed/cost-per-litre', verifyToken, cache.cacheRoute({ group: 'milk', ttl: 60 }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const days = Math.min(parseInt(req.query.days) || 30, 90);

    // Get price settings
    const tR = await client.query(
      `SELECT milk_price_per_liter, feed_cost_per_cow_day FROM milk_quality_thresholds WHERE admin_id=$1`, [adminId]
    );
    const pricePerL  = parseFloat(tR.rows[0]?.milk_price_per_liter  || 35);
    const estCostDay = parseFloat(tR.rows[0]?.feed_cost_per_cow_day || 120);

    // Daily milk totals
    const milkR = await client.query(milkSummary.ready(req.schema_name)
      ? `SELECT entry_date, morning_sum + midday_sum + evening_sum AS total_milk_l, cow_count::int AS cows_milked
         FROM milk_daily_summary
         WHERE admin_id=$1 AND rows_n > 0 AND entry_date >= CURRENT_DATE - ($2||' days')::interval
         ORDER BY entry_date ASC`
      : `
      SELECT entry_date,
        SUM(COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0)) AS total_milk_l,
        COUNT(DISTINCT cow_id)::int AS cows_milked
      FROM milk_production_entries
      WHERE admin_id=$1 AND entry_date >= CURRENT_DATE - ($2||' days')::interval
      GROUP BY entry_date ORDER BY entry_date ASC`, [adminId, days]);

    // Daily actual feed cost from inventory transactions
    const costR = await client.query(`
      SELECT it.transaction_date::date AS txn_date,
        SUM(it.quantity * COALESCE(ii.cost_per_unit,0)) AS feed_cost
      FROM inventory_transactions it
      JOIN inventory_items ii ON ii.id = it.inventory_item_id
      WHERE it.admin_id=$1 AND it.transaction_type='Out'
        AND it.transaction_date >= CURRENT_DATE - ($2||' days')::interval
      GROUP BY it.transaction_date::date ORDER BY txn_date ASC`, [adminId, days]);

    const costMap = {};
    for (const row of costR.rows) {
      costMap[row.txn_date.toISOString().slice(0,10)] = parseFloat(row.feed_cost);
    }

    const trend = milkR.rows.map(row => {
      const dateStr   = row.entry_date instanceof Date ? row.entry_date.toISOString().slice(0,10) : row.entry_date;
      const milkL     = parseFloat(row.total_milk_l);
      const cowsCount = row.cows_milked || 1;
      const actualFeedCost = costMap[dateStr];
      const feedCost  = actualFeedCost != null && actualFeedCost > 0
        ? actualFeedCost
        : cowsCount * estCostDay;
      const costPerL  = milkL > 0 ? Math.round((feedCost / milkL) * 100) / 100 : 0;
      return { date: dateStr, milk_l: milkL, cows: cowsCount, feed_cost: Math.round(feedCost), cost_per_litre: costPerL, source: actualFeedCost > 0 ? 'actual' : 'estimated' };
    });

    // Summary KPIs
    const avgCostPerL = trend.length > 0
      ? Math.round((trend.reduce((s,r) => s + r.cost_per_litre, 0) / trend.length) * 100) / 100
      : 0;
    const todayCost = trend.length > 0 ? trend[trend.length-1].feed_cost : 0;
    const todayCostPerL = trend.length > 0 ? trend[trend.length-1].cost_per_litre : 0;

    res.json({
      success: true,
      data: {
        trend,
        kpis: { avg_cost_per_litre: avgCostPerL, today_feed_cost: todayCost, today_cost_per_litre: todayCostPerL, est_cost_per_cow_day: estCostDay, milk_price_per_litre: pricePerL },
        days
      }
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ── 5. FORAGES & SUPPLEMENT LOG ──────────────────────────────────

// GET /api/supplement-logs
app.get('/api/supplement-logs', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const days = Math.min(parseInt(req.query.days) || 30, 365);
    const type = req.query.type; // optional filter
    if (await pageIfRequested(req, res, client, { sql: `SELECT * FROM supplement_logs WHERE admin_id=$1 AND log_date >= CURRENT_DATE - ($2||' days')::interval ${type ? 'AND supplement_type = $3' : ''}`, params: type ? [req.admin_id, days, type] : [req.admin_id, days], sort: ['log_date', 'created_at'], search: ['supplement_type', 'supplement_name', 'block_name'], date: 'log_date' })) return; // opt-in pagination
    const r = await client.query(
      `SELECT * FROM supplement_logs
       WHERE admin_id=$1 AND log_date >= CURRENT_DATE - ($2||' days')::interval
         ${type ? "AND supplement_type = $3" : ""}
       ORDER BY log_date DESC, created_at DESC`,
      type ? [req.admin_id, days, type] : [req.admin_id, days]
    );
    res.json({ success: true, data: r.rows });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// POST /api/supplement-logs
app.post('/api/supplement-logs', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;
    const { block_name, log_date, supplement_type, supplement_name, quantity, unit, notes } = req.body;
    if (!supplement_name) return res.status(400).json({ success: false, message: 'supplement_name required' });
    const r = await client.query(
      `INSERT INTO supplement_logs (admin_id, block_name, log_date, supplement_type, supplement_name, quantity, unit, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [adminId, block_name || null, log_date || new Date().toISOString().slice(0,10),
       supplement_type || 'supplement', supplement_name, quantity || 0,
       unit || 'kg', notes || null]
    );
    res.status(201).json({ success: true, data: r.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// DELETE /api/supplement-logs/:id
app.delete('/api/supplement-logs/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query(`DELETE FROM supplement_logs WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ── 6. NUTRITIONIST COLLABORATION ───────────────────────────────

// GET /api/nutritionist/summary — consolidated snapshot for sharing
app.get('/api/nutritionist/summary', verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;

    const [rationR, pastureR, supplementR, milkR, cowCountR, tR] = await Promise.all([
      client.query(`SELECT * FROM ration_recipes WHERE admin_id=$1 AND is_active=true ORDER BY updated_at DESC`, [adminId]),
      client.query(`SELECT DISTINCT ON (paddock_name) * FROM pasture_covers WHERE admin_id=$1 ORDER BY paddock_name, cover_date DESC`, [adminId]),
      client.query(`SELECT * FROM supplement_logs WHERE admin_id=$1 AND log_date >= CURRENT_DATE - INTERVAL '14 days' ORDER BY log_date DESC LIMIT 20`, [adminId]),
      client.query(`SELECT AVG(COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0)) AS avg_daily_cow FROM milk_production_entries WHERE admin_id=$1 AND entry_date >= CURRENT_DATE - INTERVAL '7 days'`, [adminId]),
      client.query(`SELECT COUNT(*)::int AS total FROM cows WHERE admin_id=$1 AND is_active=true AND status='Lactating'`, [adminId]),
      client.query(`SELECT feed_cost_per_cow_day, milk_price_per_liter FROM milk_quality_thresholds WHERE admin_id=$1`, [adminId]),
    ]);

    res.json({
      success: true,
      data: {
        generated_at: new Date().toISOString(),
        farm_summary: {
          lactating_cows: cowCountR.rows[0]?.total || 0,
          avg_milk_per_cow_l: parseFloat(milkR.rows[0]?.avg_daily_cow || 0).toFixed(1),
          feed_cost_per_cow_day: parseFloat(tR.rows[0]?.feed_cost_per_cow_day || 120),
          milk_price_per_litre: parseFloat(tR.rows[0]?.milk_price_per_liter || 35),
        },
        ration_recipes: rationR.rows,
        pasture_latest: pastureR.rows,
        recent_supplements: supplementR.rows,
      }
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
  finally {
    if (client) client.release();
  }
});

// ================================================================
// FINANCE & ANALYTICS ROUTES
// ================================================================

// GET /api/finance/transactions
app.get('/api/finance/transactions', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { days = 30, type, category } = req.query;
    const params = [req.admin_id, parseInt(days)];
    let filter = '';
    if (type) { params.push(type); filter += ` AND type = $${params.length}`; }
    if (category) { params.push(category); filter += ` AND category = $${params.length}`; }
    if (wantsPagination(req.query)) {
      // Paginated: transactions page + the same period summary as before (first page only)
      const sm = req.query.cursor ? null : (await client.query(`
        SELECT COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END),0) AS total_income,
               COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) AS total_expense,
               COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE -amount END),0) AS net
        FROM finance_transactions
        WHERE admin_id = $1 AND transaction_date >= CURRENT_DATE - ($2 || ' days')::INTERVAL`,
        [req.admin_id, parseInt(days)])).rows[0];
      await pageIfRequested(req, res, client, {
        sql: `SELECT * FROM finance_transactions WHERE admin_id = $1 AND transaction_date >= CURRENT_DATE - ($2 || ' days')::INTERVAL ${filter}`,
        params, sort: ['transaction_date', 'created_at', 'amount'], search: ['category', 'description'], date: 'transaction_date',
        extra: () => (sm ? { summary: {
          total_income: parseFloat(sm.total_income) || 0,
          total_expense: parseFloat(sm.total_expense) || 0,
          net_profit: parseFloat(sm.net) || 0,
        } } : {}),
      });
      return;
    }
    const r = await client.query(`
      SELECT * FROM finance_transactions
      WHERE admin_id = $1 AND transaction_date >= CURRENT_DATE - ($2 || ' days')::INTERVAL
      ${filter}
      ORDER BY transaction_date DESC, created_at DESC
    `, params);
    const summary = await client.query(`
      SELECT
        COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END),0) AS total_income,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) AS total_expense,
        COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE -amount END),0) AS net
      FROM finance_transactions
      WHERE admin_id = $1 AND transaction_date >= CURRENT_DATE - ($2 || ' days')::INTERVAL
    `, [req.admin_id, parseInt(days)]);
    const s = summary.rows[0];
    res.json({ success: true, data: {
      transactions: r.rows,
      summary: {
        total_income:   parseFloat(s.total_income)  || 0,
        total_expense:  parseFloat(s.total_expense) || 0,
        net_profit:     parseFloat(s.net)           || 0,
      }
    }});
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// POST /api/finance/transactions
app.post('/api/finance/transactions', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { transaction_date, type, category, amount, quantity, unit, description, reference_id } = req.body;
    if (!type || !category || !amount) return res.status(400).json({ success: false, message: 'type, category, amount required' });
    const r = await client.query(`
      INSERT INTO finance_transactions (admin_id, transaction_date, type, category, amount, quantity, unit, description, reference_id)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *
    `, [req.admin_id, transaction_date || new Date(), type, category, amount, quantity||null, unit||null, description||null, reference_id||null]);
    res.status(201).json({ success: true, data: r.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// DELETE /api/finance/transactions/:id
app.delete('/api/finance/transactions/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query('DELETE FROM finance_transactions WHERE id=$1 AND admin_id=$2', [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// GET /api/finance/summary
app.get('/api/finance/summary', verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const months = parseInt(req.query.months) || 6;
    const monthly = await client.query(`
      SELECT
        TO_CHAR(DATE_TRUNC('month', transaction_date), 'YYYY-MM') AS month,
        COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END),0) AS income,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) AS expense,
        COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE -amount END),0) AS net
      FROM finance_transactions
      WHERE admin_id=$1 AND transaction_date >= DATE_TRUNC('month', CURRENT_DATE) - (($2-1) || ' months')::INTERVAL
      GROUP BY 1 ORDER BY 1
    `, [req.admin_id, months]);
    const byCategory = await client.query(`
      SELECT type, category,
        SUM(amount) AS total,
        COUNT(*) AS count
      FROM finance_transactions
      WHERE admin_id=$1 AND transaction_date >= CURRENT_DATE - ($2 || ' months')::INTERVAL * 1
      GROUP BY type, category ORDER BY type, total DESC
    `, [req.admin_id, months]);
    res.json({ success: true, data: { monthly: monthly.rows, by_category: byCategory.rows } });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// GET /api/finance/kpi
app.get('/api/finance/kpi', verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const r = await client.query(`
      SELECT
        COALESCE(SUM(CASE WHEN type='income'  AND DATE_TRUNC('month',transaction_date)=DATE_TRUNC('month',CURRENT_DATE) THEN amount ELSE 0 END),0) AS month_income,
        COALESCE(SUM(CASE WHEN type='expense' AND DATE_TRUNC('month',transaction_date)=DATE_TRUNC('month',CURRENT_DATE) THEN amount ELSE 0 END),0) AS month_expense,
        COALESCE(SUM(CASE WHEN DATE_TRUNC('month',transaction_date)=DATE_TRUNC('month',CURRENT_DATE) THEN CASE WHEN type='income' THEN amount ELSE -amount END ELSE 0 END),0) AS month_net,
        COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END),0) AS year_income,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) AS year_expense
      FROM finance_transactions
      WHERE admin_id=$1 AND transaction_date >= DATE_TRUNC('year', CURRENT_DATE)
    `, [req.admin_id]);
    res.json({ success: true, data: r.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// GET /api/finance/cost-per-cow
app.get('/api/finance/cost-per-cow', verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const months = parseInt(req.query.months) || 12;
    const expenses = await client.query(`
      SELECT category, SUM(amount) AS total
      FROM finance_transactions
      WHERE admin_id=$1 AND type='expense'
        AND transaction_date >= CURRENT_DATE - ($2 || ' months')::INTERVAL * 1
      GROUP BY category ORDER BY total DESC
    `, [req.admin_id, months]);
    const cowCount = await client.query(
      `SELECT COUNT(*)::int AS active FROM cows WHERE admin_id=$1 AND is_active=true`, [req.admin_id]);
    const totalExpense = expenses.rows.reduce((s, r) => s + parseFloat(r.total), 0);
    const active = cowCount.rows[0].active || 1;
    const milkTotal = await client.query(`
      SELECT COALESCE(SUM(COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0)),0) AS litres
      FROM milk_production_entries
      WHERE admin_id=$1 AND entry_date >= CURRENT_DATE - ($2 || ' months')::INTERVAL * 1
    `, [req.admin_id, months]);
    const litres = parseFloat(milkTotal.rows[0].litres) || 1;
    res.json({ success: true, data: {
      total_expense: totalExpense,
      active_cows: active,
      cost_per_cow: totalExpense / active,
      cost_per_litre: totalExpense / litres,
      by_category: expenses.rows,
      months
    }});
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// GET /api/finance/milk-income
app.get('/api/finance/milk-income', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const days = parseInt(req.query.days) || 90;
    const r = await client.query(`
      SELECT * FROM milk_income_records
      WHERE admin_id=$1 AND record_date >= CURRENT_DATE - ($2 || ' days')::INTERVAL
      ORDER BY record_date DESC
    `, [req.admin_id, days]);
    const stats = await client.query(`
      SELECT COALESCE(SUM(litres),0) AS total_litres,
             COALESCE(SUM(total_amount),0) AS total_income,
             COALESCE(AVG(net_price_per_litre),0) AS avg_price
      FROM milk_income_records
      WHERE admin_id=$1 AND record_date >= CURRENT_DATE - ($2 || ' days')::INTERVAL
    `, [req.admin_id, days]);
    res.json({ success: true, data: r.rows, stats: stats.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// POST /api/finance/milk-income
app.post('/api/finance/milk-income', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { record_date, litres, base_price_per_litre, quality_bonus = 0, levies = 0, fat_pct, protein_pct, notes } = req.body;
    if (!litres || !base_price_per_litre) return res.status(400).json({ success: false, message: 'litres and base_price_per_litre required' });
    const net = parseFloat(base_price_per_litre) + parseFloat(quality_bonus) - parseFloat(levies);
    const total = parseFloat(litres) * net;
    const r = await client.query(`
      INSERT INTO milk_income_records (admin_id, record_date, litres, base_price_per_litre, quality_bonus, levies, net_price_per_litre, total_amount, fat_pct, protein_pct, notes)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) RETURNING *
    `, [req.admin_id, record_date||new Date(), litres, base_price_per_litre, quality_bonus, levies, net, total, fat_pct||null, protein_pct||null, notes||null]);
    // ── Auto-finance: milk sales income ──
    await autoFinance(client, req.admin_id, 'income', 'milk_sales', total,
      'milk_income', r.rows[0].id,
      `Milk payment: ${litres}L @ ₹${net.toFixed(3)}/L`,
      record_date || new Date());
    res.status(201).json({ success: true, data: r.rows[0] });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// DELETE /api/finance/milk-income/:id
app.delete('/api/finance/milk-income/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query('DELETE FROM milk_income_records WHERE id=$1 AND admin_id=$2', [req.params.id, req.admin_id]);
    await client.query(`DELETE FROM finance_transactions WHERE source_type='milk_income' AND source_id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// GET /api/finance/cash-flow
app.get('/api/finance/cash-flow', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const months = Math.min(parseInt(req.query.months) || 12, 24);

    // Actual monthly data
    const actualRes = await client.query(`
      SELECT
        TO_CHAR(DATE_TRUNC('month', transaction_date),'YYYY-MM') AS month,
        COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END),0)::numeric(12,2) AS income,
        COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0)::numeric(12,2) AS expense,
        COALESCE(SUM(CASE WHEN type='income' THEN amount ELSE 0 END) -
                 SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0)::numeric(12,2) AS net
      FROM finance_transactions
      WHERE admin_id=$1
        AND transaction_date >= DATE_TRUNC('month', CURRENT_DATE) - (($2-1)::text||' months')::INTERVAL
        AND transaction_date < DATE_TRUNC('month', CURRENT_DATE) + INTERVAL '1 month'
      GROUP BY 1 ORDER BY 1
    `, [req.admin_id, months]);

    const actual = actualRes.rows.map(r => ({ ...r, is_forecast: false }));

    // 3-month rolling monthly totals for forecast baseline
    const avgRes = await client.query(`
      SELECT
        COALESCE(AVG(monthly_income),0)  AS avg_income,
        COALESCE(AVG(monthly_expense),0) AS avg_expense
      FROM (
        SELECT
          DATE_TRUNC('month', transaction_date) AS m,
          SUM(CASE WHEN type='income'  THEN amount ELSE 0 END) AS monthly_income,
          SUM(CASE WHEN type='expense' THEN amount ELSE 0 END) AS monthly_expense
        FROM finance_transactions
        WHERE admin_id=$1
          AND transaction_date >= DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '3 months'
          AND transaction_date < DATE_TRUNC('month', CURRENT_DATE)
        GROUP BY 1
      ) monthly
    `, [req.admin_id]);

    const avgIncome  = Math.round(parseFloat(avgRes.rows[0]?.avg_income)  || 0);
    const avgExpense = Math.round(parseFloat(avgRes.rows[0]?.avg_expense) || 0);

    // 6-month forecast using rolling average with slight growth factor
    const forecast = [];
    for (let m = 1; m <= 6; m++) {
      const d = new Date();
      d.setDate(1);
      d.setMonth(d.getMonth() + m);
      const growthFactor = 1 + (m * 0.01); // 1% monthly growth assumption
      const fIncome  = Math.round(avgIncome  * growthFactor);
      const fExpense = Math.round(avgExpense);
      forecast.push({
        month:      d.toISOString().slice(0, 7),
        income:     fIncome,
        expense:    fExpense,
        net:        fIncome - fExpense,
        is_forecast: true,
      });
    }

    // Compute averages for summary cards
    const avgMonthlyIncome  = actual.length ? Math.round(actual.reduce((s,r)=>s+Number(r.income),0)/actual.length) : avgIncome;
    const avgMonthlyExpense = actual.length ? Math.round(actual.reduce((s,r)=>s+Number(r.expense),0)/actual.length) : avgExpense;
    const avgMonthlyNet     = avgMonthlyIncome - avgMonthlyExpense;

    res.json({
      success: true,
      actual,
      forecast,
      avg_monthly_income:  avgMonthlyIncome,
      avg_monthly_expense: avgMonthlyExpense,
      avg_monthly_net:     avgMonthlyNet,
    });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// GET /api/finance/custom-report
app.get('/api/finance/custom-report', verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const months = parseInt(req.query.months) || 3;
    const [finR, prevR, cowR, milkR] = await Promise.all([
      client.query(`
        SELECT
          COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END),0) AS income,
          COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) AS expense
        FROM finance_transactions
        WHERE admin_id=$1 AND transaction_date >= CURRENT_DATE - ($2||' months')::INTERVAL * 1
      `, [req.admin_id, months]),
      client.query(`
        SELECT
          COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END),0) AS income,
          COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END),0) AS expense
        FROM finance_transactions
        WHERE admin_id=$1
          AND transaction_date >= CURRENT_DATE - ($2*2||' months')::INTERVAL
          AND transaction_date <  CURRENT_DATE - ($2||' months')::INTERVAL * 1
      `, [req.admin_id, months]),
      client.query(`SELECT COUNT(*)::int AS active FROM cows WHERE admin_id=$1 AND is_active=true`, [req.admin_id]),
      client.query(`
        SELECT COALESCE(SUM(COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0)),0) AS litres
        FROM milk_production_entries
        WHERE admin_id=$1 AND entry_date >= CURRENT_DATE - ($2||' months')::INTERVAL * 1
      `, [req.admin_id, months]),
    ]);
    const income  = parseFloat(finR.rows[0].income)  || 0;
    const expense = parseFloat(finR.rows[0].expense) || 0;
    const net     = income - expense;
    const active  = cowR.rows[0].active || 1;
    const litres  = parseFloat(milkR.rows[0].litres) || 1;
    const prevIncome  = parseFloat(prevR.rows[0].income)  || 0;
    const prevExpense = parseFloat(prevR.rows[0].expense) || 0;
    res.json({ success: true, data: {
      period_months: months,
      income, expense, net,
      active_cows: active,
      total_litres: litres,
      revenue_per_cow:  income  / active,
      cost_per_cow:     expense / active,
      net_per_cow:      net     / active,
      revenue_per_litre: income  / litres,
      cost_per_litre:    expense / litres,
      gross_margin_pct:  income > 0 ? (net / income) * 100 : 0,
      vs_prev: {
        income_change_pct:  prevIncome  > 0 ? ((income  - prevIncome)  / prevIncome)  * 100 : null,
        expense_change_pct: prevExpense > 0 ? ((expense - prevExpense) / prevExpense) * 100 : null,
      }
    }});
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  } finally {
    if (client) client.release();
  }
});

// ═══════════════════════════════════════════════════════════
// TASK MANAGER
// ═══════════════════════════════════════════════════════════

app.get('/api/tasks', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { status, category } = req.query;
    const params = [req.admin_id];
    const where = ['admin_id = $1'];
    let p = 2;
    if (status) { where.push(`status = $${p++}`); params.push(status); }
    if (category) { where.push(`category = $${p++}`); params.push(category); }
    if (await pageIfRequested(req, res, client, { sql: `SELECT *, (CASE status WHEN 'pending' THEN 1 WHEN 'in_progress' THEN 2 WHEN 'completed' THEN 3 ELSE 4 END)::text || (CASE priority WHEN 'high' THEN 1 WHEN 'medium' THEN 2 WHEN 'low' THEN 3 ELSE 4 END)::text || COALESCE(to_char(due_date, 'YYYYMMDD'), '99999999') || lpad((9999999999 - floor(extract(epoch from COALESCE(created_at, 'epoch'::timestamp))))::bigint::text, 12, '0') AS list_order FROM farm_tasks WHERE ${where.join(' AND ')}`, params, sort: ['list_order', 'due_date', 'created_at', 'priority', 'status'], sortDir: 'ASC', search: ['title', 'description', 'assigned_to_name'], date: 'due_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT * FROM farm_tasks WHERE ${where.join(' AND ')}
       ORDER BY
         CASE status WHEN 'pending' THEN 1 WHEN 'in_progress' THEN 2 WHEN 'completed' THEN 3 ELSE 4 END,
         CASE priority WHEN 'high' THEN 1 WHEN 'medium' THEN 2 WHEN 'low' THEN 3 ELSE 4 END,
         due_date ASC NULLS LAST, created_at DESC`,
      params
    );
    res.json({ success: true, data: result.rows });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.get('/api/tasks/today', verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60, when: req => req.query.limit === '1' }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { sql: `SELECT *, (CASE priority WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 4 END)::text || lpad(floor(extract(epoch from COALESCE(created_at, 'epoch'::timestamp)))::bigint::text, 12, '0') AS list_order FROM farm_tasks WHERE admin_id = $1 AND due_date = CURRENT_DATE AND status != 'completed'`, params: [req.admin_id], sort: ['list_order', 'created_at', 'priority'], sortDir: 'ASC', search: ['title', 'description'] })) return; // opt-in pagination
    const result = await client.query(
      `SELECT * FROM farm_tasks
       WHERE admin_id = $1 AND due_date = CURRENT_DATE AND status != 'completed'
       ORDER BY CASE priority WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END, created_at ASC`,
      [req.admin_id]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.get('/api/tasks/overdue', verifyToken, cache.cacheRoute({ group: 'dashboard', ttl: 60, when: req => req.query.limit === '1' }), async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { sql: `SELECT * FROM farm_tasks WHERE admin_id = $1 AND due_date < CURRENT_DATE AND status != 'completed'`, params: [req.admin_id], sort: ['due_date', 'priority'], sortDir: 'ASC', search: ['title', 'description'] })) return; // opt-in pagination
    const result = await client.query(
      `SELECT * FROM farm_tasks
       WHERE admin_id = $1 AND due_date < CURRENT_DATE AND status != 'completed'
       ORDER BY due_date ASC, CASE priority WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END`,
      [req.admin_id]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.post('/api/tasks', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { title, description, assigned_to_name, due_date, due_time,
            priority = 'medium', category = 'general', notes } = req.body;
    if (!title) return res.status(400).json({ success: false, message: 'Title is required' });
    const result = await client.query(
      `INSERT INTO farm_tasks
         (admin_id, title, description, assigned_to_name, due_date, due_time, priority, category, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9)
       RETURNING *`,
      [req.admin_id, title, description || null, assigned_to_name || null,
       due_date || null, due_time || null, priority, category, notes || null]
    );
    res.status(201).json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.put('/api/tasks/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { title, description, assigned_to_name, due_date, due_time,
            priority, status, category, notes } = req.body;
    const result = await client.query(
      `UPDATE farm_tasks SET
         title = COALESCE($3, title),
         description = COALESCE($4, description),
         assigned_to_name = COALESCE($5, assigned_to_name),
         due_date = COALESCE($6, due_date),
         due_time = COALESCE($7, due_time),
         priority = COALESCE($8, priority),
         status = COALESCE($9, status),
         category = COALESCE($10, category),
         notes = COALESCE($11, notes),
         updated_at = NOW()
       WHERE id = $1 AND admin_id = $2
       RETURNING *`,
      [req.params.id, req.admin_id, title, description, assigned_to_name,
       due_date, due_time, priority, status, category, notes]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Task not found' });
    res.json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.patch('/api/tasks/:id/complete', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { completed_by_name, notes } = req.body;
    const result = await client.query(
      `UPDATE farm_tasks SET status = 'completed', completed_at = NOW(),
         completed_by_name = COALESCE($3, completed_by_name),
         notes = COALESCE($4, notes), updated_at = NOW()
       WHERE id = $1 AND admin_id = $2 RETURNING *`,
      [req.params.id, req.admin_id, completed_by_name || null, notes || null]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Task not found' });
    res.json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.delete('/api/tasks/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `DELETE FROM farm_tasks WHERE id = $1 AND admin_id = $2 RETURNING id`,
      [req.params.id, req.admin_id]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Task not found' });
    res.json({ success: true, message: 'Task deleted' });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

// ═══════════════════════════════════════════════════════════
// COMPLIANCE — MOVEMENT REGISTER
// ═══════════════════════════════════════════════════════════

app.get('/api/compliance/movements', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { animal_tag, movement_type, days } = req.query;
    const params = [req.admin_id];
    const where = ['admin_id = $1'];
    let p = 2;
    if (animal_tag) { where.push(`animal_tag ILIKE $${p++}`); params.push(`%${animal_tag}%`); }
    if (movement_type && movement_type !== 'all') { where.push(`movement_type = $${p++}`); params.push(movement_type); }
    if (days) { where.push(`movement_date >= CURRENT_DATE - INTERVAL '${parseInt(days)} days'`); }
    if (await pageIfRequested(req, res, client, { sql: `SELECT * FROM movement_register WHERE ${where.join(' AND ')}`, params, sort: ['movement_date', 'created_at'], search: ['animal_tag', 'counterparty_name', 'reference_number'], date: 'movement_date' })) return; // opt-in pagination
    const result = await client.query(
      `SELECT * FROM movement_register WHERE ${where.join(' AND ')}
       ORDER BY movement_date DESC, created_at DESC`,
      params
    );
    res.json({ success: true, data: result.rows });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.post('/api/compliance/movements', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { animal_tag, animal_type = 'cow', movement_type, movement_date,
            from_location, to_location, reference_number,
            counterparty_name, transport_details, notes } = req.body;
    if (!animal_tag || !movement_type) {
      return res.status(400).json({ success: false, message: 'animal_tag and movement_type are required' });
    }
    const result = await client.query(
      `INSERT INTO movement_register
         (admin_id, animal_tag, animal_type, movement_type, movement_date,
          from_location, to_location, reference_number, counterparty_name, transport_details, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
       RETURNING *`,
      [req.admin_id, animal_tag, animal_type, movement_type,
       movement_date || new Date().toISOString().split('T')[0],
       from_location || null, to_location || null, reference_number || null,
       counterparty_name || null, transport_details || null, notes || null]
    );
    res.status(201).json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.put('/api/compliance/movements/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { animal_tag, animal_type, movement_type, movement_date, from_location,
            to_location, reference_number, counterparty_name, transport_details, notes } = req.body;
    const result = await client.query(
      `UPDATE movement_register SET
         animal_tag = COALESCE($3, animal_tag), animal_type = COALESCE($4, animal_type),
         movement_type = COALESCE($5, movement_type), movement_date = COALESCE($6, movement_date),
         from_location = $7, to_location = $8, reference_number = $9,
         counterparty_name = $10, transport_details = $11, notes = $12
       WHERE id = $1 AND admin_id = $2 RETURNING *`,
      [req.params.id, req.admin_id, animal_tag, animal_type, movement_type, movement_date,
       from_location, to_location, reference_number, counterparty_name, transport_details, notes]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Record not found' });
    res.json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.delete('/api/compliance/movements/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `DELETE FROM movement_register WHERE id = $1 AND admin_id = $2 RETURNING id`,
      [req.params.id, req.admin_id]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Record not found' });
    res.json({ success: true, message: 'Movement record deleted' });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

// ═══════════════════════════════════════════════════════════
// COMPLIANCE — AUDIT EXPORT
// ═══════════════════════════════════════════════════════════

app.get('/api/compliance/audit-export', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const days = Math.max(1, Math.min(365, parseInt(req.query.days) || 90));
    // Optional ?preview=N (1–100, additive): the four record lists hold only their
    // first N rows (newest first) and the summary counts come from exact COUNTs —
    // the screen shows a preview; the complete data goes through /api/exports.
    // Without it the response is unchanged (complete lists).
    const preview = req.query.preview !== undefined ? Math.max(1, Math.min(100, parseInt(req.query.preview, 10) || 10)) : null;
    const lim = preview ? ` LIMIT ${preview}` : '';

    const [cows, treatments, vaccinations, movements, milkSummary, finance] = await Promise.all([
      client.query(
        `SELECT tag_number, '' AS name, breed, '' AS block_name, status, created_at FROM cows
         WHERE admin_id = $1 ORDER BY tag_number${lim}`, [req.admin_id]
      ),
      client.query(
        `SELECT cow_tag, diagnosis, medication_name, treatment_date, withdrawal_days, withdrawal_ends_at, vet_name, cost
         FROM treatments WHERE admin_id = $1 AND treatment_date >= CURRENT_DATE - INTERVAL '${days} days'
         ORDER BY treatment_date DESC${lim}`, [req.admin_id]
      ),
      // P3 fix: `vaccination_records` / `milk_production` never existed; the
      // failing query also aborted the shared transaction, so every later
      // section came back empty. Same response fields, real tables.
      client.query(
        `SELECT c.tag_number AS cow_tag, v.vaccine_name, v.administered_date AS date_given, v.next_due_date,
                v.administrator AS administered_by
         FROM vaccinations v LEFT JOIN cows c ON c.id = v.cow_id
         WHERE v.admin_id = $1 AND v.administered_date >= CURRENT_DATE - INTERVAL '${days} days'
         ORDER BY v.administered_date DESC${lim}`, [req.admin_id]
      ).catch(() => ({ rows: [] })),
      client.query(
        `SELECT animal_tag, animal_type, movement_type, movement_date, from_location, to_location, counterparty_name
         FROM movement_register WHERE admin_id = $1 AND movement_date >= CURRENT_DATE - INTERVAL '${days} days'
         ORDER BY movement_date DESC${lim}`, [req.admin_id]
      ).catch(() => ({ rows: [] })),
      client.query(
        `SELECT DATE_TRUNC('week', entry_date)::date AS week_start,
                SUM(COALESCE(morning_milk,0) + COALESCE(midday_milk,0) + COALESCE(evening_milk,0))::numeric(10,2) AS total_litres
         FROM milk_production_entries WHERE admin_id = $1 AND entry_date >= CURRENT_DATE - INTERVAL '${days} days'
         GROUP BY 1 ORDER BY 1`, [req.admin_id]
      ).catch(() => ({ rows: [] })),
      client.query(
        `SELECT type, category, SUM(amount)::numeric(10,2) AS total
         FROM finance_transactions WHERE admin_id = $1 AND transaction_date >= CURRENT_DATE - INTERVAL '${days} days'
         GROUP BY type, category ORDER BY type, category`, [req.admin_id]
      ).catch(() => ({ rows: [] })),
    ]);

    let counts = { total_cows: cows.rows.length, treatments_count: treatments.rows.length,
                   vaccinations_count: vaccinations.rows.length, movements_count: movements.rows.length };
    if (preview) {
      const c = (await client.query(
        `SELECT (SELECT COUNT(*) FROM cows WHERE admin_id = $1)::int AS total_cows,
                (SELECT COUNT(*) FROM treatments WHERE admin_id = $1 AND treatment_date >= CURRENT_DATE - INTERVAL '${days} days')::int AS treatments_count,
                (SELECT COUNT(*) FROM vaccinations WHERE admin_id = $1 AND administered_date >= CURRENT_DATE - INTERVAL '${days} days')::int AS vaccinations_count,
                (SELECT COUNT(*) FROM movement_register WHERE admin_id = $1 AND movement_date >= CURRENT_DATE - INTERVAL '${days} days')::int AS movements_count`,
        [req.admin_id])).rows[0];
      counts = c;
    }
    res.json({
      success: true,
      data: {
        generated_at: new Date().toISOString(),
        period_days: days,
        ...(preview ? { preview } : {}),
        summary: counts,
        cows: cows.rows,
        treatments: treatments.rows,
        vaccinations: vaccinations.rows,
        movements: movements.rows,
        milk_weekly: milkSummary.rows,
        finance_summary: finance.rows,
      }
    });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

// ═══════════════════════════════════════════════════════════
// BULLS & SEMEN INVENTORY
// ═══════════════════════════════════════════════════════════

app.get('/api/bulls', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { sql: `SELECT b.*, COALESCE(SUM(s.straw_count), 0)::int AS total_straws FROM bulls b LEFT JOIN semen_inventory s ON s.bull_id = b.id WHERE b.admin_id = $1 GROUP BY b.id`, params: [req.admin_id], sort: ['created_at', 'tag_number'], search: ['tag_number', 'name', 'breed'] })) return; // opt-in pagination
    const result = await client.query(
      `SELECT b.*, COALESCE(SUM(s.straw_count), 0)::int AS total_straws
       FROM bulls b LEFT JOIN semen_inventory s ON s.bull_id = b.id
       WHERE b.admin_id = $1
       GROUP BY b.id ORDER BY b.is_active DESC, b.created_at DESC`,
      [req.admin_id]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.post('/api/bulls', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { tag_number, name, breed, birth_date, purchase_date, is_active = true, notes } = req.body;
    if (!tag_number) return res.status(400).json({ success: false, message: 'tag_number is required' });
    const result = await client.query(
      `INSERT INTO bulls (admin_id, tag_number, name, breed, birth_date, purchase_date, is_active, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [req.admin_id, tag_number, name || null, breed || null,
       birth_date || null, purchase_date || null, is_active, notes || null]
    );
    res.status(201).json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.put('/api/bulls/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { tag_number, name, breed, birth_date, purchase_date, is_active, notes } = req.body;
    const result = await client.query(
      `UPDATE bulls SET
         tag_number = COALESCE($3, tag_number), name = COALESCE($4, name),
         breed = COALESCE($5, breed), birth_date = COALESCE($6, birth_date),
         purchase_date = COALESCE($7, purchase_date), is_active = COALESCE($8, is_active),
         notes = COALESCE($9, notes)
       WHERE id = $1 AND admin_id = $2 RETURNING *`,
      [req.params.id, req.admin_id, tag_number, name, breed, birth_date, purchase_date, is_active, notes]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Bull not found' });
    res.json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.delete('/api/bulls/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `DELETE FROM bulls WHERE id = $1 AND admin_id = $2 RETURNING id`,
      [req.params.id, req.admin_id]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Bull not found' });
    res.json({ success: true, message: 'Bull deleted' });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.get('/api/semen', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    if (await pageIfRequested(req, res, client, { sql: `SELECT s.*, b.tag_number AS bull_tag FROM semen_inventory s LEFT JOIN bulls b ON b.id = s.bull_id WHERE s.admin_id = $1`, params: [req.admin_id], sort: ['created_at'], search: ['bull_tag'] })) return; // opt-in pagination
    const result = await client.query(
      `SELECT s.*, b.tag_number AS bull_tag
       FROM semen_inventory s LEFT JOIN bulls b ON b.id = s.bull_id
       WHERE s.admin_id = $1 ORDER BY s.created_at DESC`,
      [req.admin_id]
    );
    res.json({ success: true, data: result.rows });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.post('/api/semen', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { bull_id, bull_name, breed, straw_count, supplier,
            batch_number, purchase_date, cost_per_straw, notes } = req.body;
    if (!straw_count || parseInt(straw_count) < 1) {
      return res.status(400).json({ success: false, message: 'straw_count must be at least 1' });
    }
    const result = await client.query(
      `INSERT INTO semen_inventory
         (admin_id, bull_id, bull_name, breed, straw_count, supplier, batch_number,
          purchase_date, cost_per_straw, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING *`,
      [req.admin_id, bull_id || null, bull_name || null, breed || null,
       parseInt(straw_count), supplier || null, batch_number || null,
       purchase_date || null, cost_per_straw ? parseFloat(cost_per_straw) : null, notes || null]
    );
    res.status(201).json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.put('/api/semen/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { bull_id, bull_name, breed, straw_count, supplier,
            batch_number, purchase_date, cost_per_straw, notes } = req.body;
    const result = await client.query(
      `UPDATE semen_inventory SET
         bull_id = COALESCE($3, bull_id), bull_name = COALESCE($4, bull_name),
         breed = COALESCE($5, breed), straw_count = COALESCE($6, straw_count),
         supplier = COALESCE($7, supplier), batch_number = COALESCE($8, batch_number),
         purchase_date = COALESCE($9, purchase_date),
         cost_per_straw = COALESCE($10, cost_per_straw), notes = COALESCE($11, notes)
       WHERE id = $1 AND admin_id = $2 RETURNING *`,
      [req.params.id, req.admin_id, bull_id, bull_name, breed,
       straw_count ? parseInt(straw_count) : null, supplier, batch_number,
       purchase_date, cost_per_straw ? parseFloat(cost_per_straw) : null, notes]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Semen record not found' });
    res.json({ success: true, data: result.rows[0] });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

app.delete('/api/semen/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const result = await client.query(
      `DELETE FROM semen_inventory WHERE id = $1 AND admin_id = $2 RETURNING id`,
      [req.params.id, req.admin_id]
    );
    if (!result.rows.length) return res.status(404).json({ success: false, message: 'Semen record not found' });
    res.json({ success: true, message: 'Semen record deleted' });
  } catch (err) { res.status(500).json({ success: false, message: err.message }); }
  finally { if (client) client.release(); }
});

// ─── HEAT DETECTION ─────────────────────────────────────────────────────────
app.get('/api/heat-detection', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { action, cow_tag } = req.query;
    let q = 'SELECT * FROM heat_detection_log WHERE admin_id=$1';
    const params = [req.admin_id];
    if (action && action !== 'all') { params.push(action); q += ` AND action_taken=$${params.length}`; }
    if (cow_tag) { params.push(`%${cow_tag}%`); q += ` AND LOWER(cow_tag) LIKE LOWER($${params.length})`; }
    if (await pageIfRequested(req, res, db, { sql: q, params, sort: ['observation_date', 'created_at'], search: ['cow_tag', 'observed_by', 'heat_signs'], date: 'observation_date' })) return; // opt-in pagination
    q += ' ORDER BY observation_date DESC, created_at DESC';
    const { rows } = await db.query(q, params);
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/heat-detection', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag, observation_date, observation_time, heat_signs, intensity, observed_by, action_taken, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO heat_detection_log (admin_id, cow_tag, observation_date, observation_time, heat_signs, intensity, observed_by, action_taken, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
      [req.admin_id, cow_tag, observation_date, observation_time||null, heat_signs||'', intensity||'moderate', observed_by||null, action_taken||'none', notes||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/heat-detection/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM heat_detection_log WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── CALVING RECORDS ─────────────────────────────────────────────────────────
app.get('/api/calving-records', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag } = req.query;
    let q = 'SELECT * FROM calving_records WHERE admin_id=$1';
    const params = [req.admin_id];
    if (cow_tag) { params.push(`%${cow_tag}%`); q += ` AND LOWER(cow_tag) LIKE LOWER($${params.length})`; }
    if (await pageIfRequested(req, res, db, { sql: q, params, sort: ['calving_date', 'created_at'], search: ['cow_tag', 'calf_tag'], date: 'calving_date', filters: { cow_tag_exact: 'cow_tag', calf_alive: { col: 'calf_alive', type: 'bool' } }, summarySelect: `COUNT(*) FILTER (WHERE date_trunc('month', calving_date) = date_trunc('month', CURRENT_DATE))::int AS this_month, COUNT(*) FILTER (WHERE date_trunc('month', calving_date) = date_trunc('month', CURRENT_DATE) AND calf_alive = true)::int AS alive_this_month` })) return; // opt-in pagination
    q += ' ORDER BY calving_date DESC, created_at DESC';
    const { rows } = await db.query(q, params);
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/calving-records', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag, calving_date, calf_tag, calf_sex, birth_weight_kg, calving_ease, calf_alive, colostrum_given, complications, recorded_by, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO calving_records (admin_id, cow_tag, calving_date, calf_tag, calf_sex, birth_weight_kg, calving_ease, calf_alive, colostrum_given, complications, recorded_by, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12) RETURNING *`,
      [req.admin_id, cow_tag, calving_date, calf_tag||null, calf_sex||'unknown', birth_weight_kg||null, calving_ease||'normal', calf_alive !== false, colostrum_given !== false, complications||null, recorded_by||null, notes||null]
    );
    // 1. Auto-remove cow from dry_cow_log
    try {
      await db.query(
        `UPDATE dry_cow_log SET actual_calving_date=$1
         WHERE admin_id=$2 AND cow_tag=$3 AND actual_calving_date IS NULL`,
        [calving_date, req.admin_id, cow_tag]
      );
    } catch (_) {}

    // 2. Auto-create birth movement record if calf_tag provided
    if (calf_tag) {
      try {
        await db.query(
          `INSERT INTO movement_register
           (admin_id, animal_tag, animal_type, movement_type, movement_date, from_location, notes)
           VALUES ($1,$2,'calf','birth',$3,'born on farm','Auto-created from calving record')`,
          [req.admin_id, calf_tag, calving_date]
        );
      } catch (_) {}
    }

    // 3. Auto-create post-calving health check task
    try {
      await db.query(
        `INSERT INTO farm_tasks (admin_id, title, description, due_date, priority, category, status)
         VALUES ($1,$2,$3,$4,'high','health','pending')`,
        [req.admin_id,
         `Post-calving check — ${cow_tag}`,
         `Check dam and calf health after calving recorded on ${calving_date}`,
         calving_date]
      );
    } catch (_) {}
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/calving-records/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM calving_records WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── BODY CONDITION SCORING ───────────────────────────────────────────────────
app.get('/api/bcs-records', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { cow_tag } = req.query;
    let q = `${BCS_RECORD_SELECT} WHERE b.admin_id=$1`;
    const params = [req.admin_id];
    if (cow_tag) { params.push(`%${cow_tag}%`); q += ` AND LOWER(c.tag_number) LIKE LOWER($${params.length})`; }
    if (await pageIfRequested(req, res, client, { sql: q, params, sort: ['assessment_date', 'created_at', 'bcs_score'], search: ['cow_tag', 'assessed_by', 'stage'], date: 'assessment_date', filters: { stage: 'stage' } })) return; // opt-in pagination
    q += ' ORDER BY b.score_date DESC, b.created_at DESC';
    const { rows } = await client.query(q, params);
    res.json({ success: true, data: rows });
  } catch (err) {
    console.error('[bcs-records GET]', err.message);
    res.status(500).json({ success: false, error: err.message });
  } finally { if (client) client.release(); }
});

app.post('/api/bcs-records', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { cow_tag, assessment_date, bcs_score, assessed_by, assign_to, stage, notes } = req.body;
    if (!cow_tag || bcs_score == null || bcs_score === '') {
      return res.status(400).json({ success: false, error: 'cow_tag and bcs_score are required' });
    }
    // bcs_records stores the cow's id — resolve the tag within this farm
    const cow = await client.query(
      `SELECT id FROM cows WHERE tag_number = $1 AND admin_id = $2 ORDER BY is_active DESC LIMIT 1`,
      [cow_tag, req.admin_id]);
    if (cow.rows.length === 0) return res.status(404).json({ success: false, error: `Cow ${cow_tag} not found` });
    const ins = await client.query(
      `INSERT INTO bcs_records (admin_id, cow_id, score_date, bcs_score, scorer_name, assign_to, stage, notes)
       VALUES ($1,$2,COALESCE($3::date::timestamptz, NOW()),$4,$5,$6,$7,$8) RETURNING id`,
      [req.admin_id, cow.rows[0].id, assessment_date || null, parseFloat(bcs_score), assessed_by||null, assign_to||null, stage||'general', notes||null]
    );
    const { rows } = await client.query(`${BCS_RECORD_SELECT} WHERE b.id = $1`, [ins.rows[0].id]);
    // Update cow's current_bcs if the column exists
    await client.query(
      `UPDATE cows SET current_bcs=$1, last_bcs_date=$2, updated_at=NOW() WHERE tag_number=$3 AND admin_id=$4`,
      [parseFloat(bcs_score), assessment_date, cow_tag, req.admin_id]
    ).catch(() => {});
    res.json({ success: true, data: rows[0] });
  } catch (err) {
    console.error('[bcs-records POST]', err.message);
    res.status(500).json({ success: false, error: err.message });
  } finally { if (client) client.release(); }
});

app.delete('/api/bcs-records/:id', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    await client.query(`DELETE FROM bcs_records WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) {
    console.error('[bcs-records DELETE]', err.message);
    res.status(500).json({ success: false, error: err.message });
  } finally { if (client) client.release(); }
});

// ─── BCS ALL-COWS STATUS (recorded + auto-estimated) ─────────────────────────
app.get('/api/bcs/herd-bcs', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;

    // Step 1: all active cows + their latest BCS record (if any) in one query
    const { rows: cowRows } = await client.query(`
      SELECT c.tag_number AS cow_tag, c.breed, c.status,
             b.id          AS record_id,
             b.bcs_score::float AS bcs_score,
             b.assessment_date, b.stage,
             b.assessed_by, b.assign_to, b.notes AS record_notes
      FROM cows c
      LEFT JOIN LATERAL (
        SELECT id, bcs_score, to_char(score_date, 'YYYY-MM-DD') AS assessment_date, COALESCE(stage, 'general') AS stage,
               scorer_name AS assessed_by, assign_to, notes
        FROM bcs_records
        WHERE cow_id = c.id AND admin_id = $1
        ORDER BY score_date DESC, created_at DESC
        LIMIT 1
      ) b ON true
      WHERE c.admin_id = $1
        AND LOWER(COALESCE(c.status,'active')) NOT IN ('sold','deceased','culled')
      ORDER BY (b.bcs_score IS NOT NULL) DESC, c.tag_number ASC
    `, [adminId]);

    if (cowRows.length === 0) return res.json({ success: true, data: [] });

    // Step 2: batch-fetch calving + milk for cows that need estimates
    const unrecorded = cowRows.filter(r => r.bcs_score == null).map(r => r.cow_tag);
    let calvingMap = {}, milkMap = {};

    if (unrecorded.length > 0) {
      const { rows: calvRows } = await client.query(`
        SELECT DISTINCT ON (cow_tag) cow_tag,
               EXTRACT(EPOCH FROM (NOW() - calving_date::timestamptz))/86400 AS dim
        FROM calving_records
        WHERE cow_tag = ANY($1) AND admin_id = $2
        ORDER BY cow_tag, calving_date DESC
      `, [unrecorded, adminId]);
      calvRows.forEach(r => { calvingMap[r.cow_tag] = r.dim != null ? Math.floor(parseFloat(r.dim)) : null; });

      const { rows: milkRows } = await client.query(`
        SELECT cow_tag,
               ROUND(AVG(morning_milk + COALESCE(midday_milk,0) + evening_milk)::numeric,1) AS avg_yield
        FROM (SELECT m.*, c.tag_number AS cow_tag FROM milk_production_entries m JOIN cows c ON c.id = m.cow_id) milk_production_entries /* milk has cow_id only — expose the cow tag */
        WHERE cow_tag = ANY($1) AND admin_id = $2
          AND entry_date >= CURRENT_DATE - INTERVAL '7 days'
        GROUP BY cow_tag
      `, [unrecorded, adminId]);
      milkRows.forEach(r => { milkMap[r.cow_tag] = r.avg_yield != null ? parseFloat(r.avg_yield) : null; });
    }

    // Step 3: build final result
    const result = cowRows.map(row => {
      if (row.bcs_score != null) {
        return {
          cow_tag: row.cow_tag, breed: row.breed, status: row.status,
          record_id: row.record_id, bcs_score: parseFloat(row.bcs_score),
          assessment_date: row.assessment_date, stage: row.stage,
          assessed_by: row.assessed_by, assign_to: row.assign_to,
          notes: row.record_notes, is_estimated: false, confidence: 'actual',
        };
      }
      const dim = calvingMap[row.cow_tag] ?? null;
      const avgYield = milkMap[row.cow_tag] ?? null;
      const est = _computeBcsEstimate(dim, avgYield, row.breed);
      return {
        cow_tag: row.cow_tag, breed: row.breed, status: row.status,
        record_id: null, bcs_score: est.bcs, assessment_date: null,
        stage: null, assessed_by: null, assign_to: null,
        notes: est.reason, is_estimated: true,
        confidence: est.confidence, reason: est.reason, dim, avg_yield_7d: avgYield,
      };
    });

    res.json({ success: true, data: result });
  } catch (err) {
    console.error('[bcs/herd-bcs]', err.message);
    res.status(500).json({ success: false, error: err.message });
  } finally { if (client) client.release(); }
});

// ─── BCS AUTO-ESTIMATE ────────────────────────────────────────────────────────
function _bcsExpectedYield(dim, breed) {
  const b = (breed || '').toLowerCase();
  const peak = /jersey/.test(b) ? 18 : /hf|holstein|friesian/.test(b) ? 30 : 22;
  if (dim <= 0)   return peak * 0.5;
  if (dim <= 60)  return peak * (0.5 + dim * (0.5 / 60));
  if (dim <= 150) return peak * (1.0 - (dim - 60) * (0.15 / 90));
  if (dim <= 305) return peak * (0.85 - (dim - 150) * (0.25 / 155));
  return peak * 0.5;
}

function _computeBcsEstimate(dim, avgYield, breed) {
  let base, stage;
  if (dim === null || dim === undefined)  { base = 3.0; stage = 'no calving record'; }
  else if (dim <= 0)   { base = 3.25; stage = 'pre-fresh'; }
  else if (dim <= 14)  { base = 3.0;  stage = 'fresh cow (0–14 DIM)'; }
  else if (dim <= 45)  { base = 3.0 - (dim - 14) * (0.5 / 31); stage = 'early lactation'; }
  else if (dim <= 100) { base = 2.5;  stage = 'peak milk (45–100 DIM)'; }
  else if (dim <= 200) { base = 2.5 + (dim - 100) * (0.5 / 100); stage = 'mid lactation'; }
  else if (dim <= 305) { base = 3.0 + (dim - 200) * (0.5 / 105); stage = 'late lactation'; }
  else                 { base = 3.5;  stage = 'dry / late'; }

  let adj = 0, yieldNote = '', confidence = 'low';
  if (avgYield != null && dim != null) {
    const expected = _bcsExpectedYield(dim, breed);
    const ratio = avgYield / expected;
    if      (ratio < 0.70) { adj = -0.50; yieldNote = `, low yield (${avgYield.toFixed(1)}L, expected ~${expected.toFixed(1)}L)`; }
    else if (ratio < 0.85) { adj = -0.25; yieldNote = `, below-avg yield (${avgYield.toFixed(1)}L)`; }
    else if (ratio > 1.30) { adj =  0.25; yieldNote = `, above-avg yield (${avgYield.toFixed(1)}L)`; }
    else                   {              yieldNote = ` (${avgYield.toFixed(1)}L/day avg)`; }
    confidence = 'high';
  } else if (dim != null) {
    confidence = 'medium';
  }

  const bcs = Math.max(1.0, Math.min(5.0, Math.round((base + adj) * 4) / 4));
  return { bcs, confidence, reason: `${dim != null ? dim + ' DIM — ' + stage : stage}${yieldNote}` };
}

app.get('/api/bcs/estimate', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const { cow_tag } = req.query;
    if (!cow_tag) return res.status(400).json({ success: false, error: 'cow_tag required' });

    const { rows: cowRows } = await client.query(
      `SELECT breed FROM cows WHERE tag_number=$1 AND admin_id=$2 LIMIT 1`,
      [cow_tag, req.admin_id]
    );
    const breed = cowRows[0]?.breed || '';

    const { rows: calvRows } = await client.query(
      `SELECT calving_date FROM calving_records WHERE cow_tag=$1 AND admin_id=$2 ORDER BY calving_date DESC LIMIT 1`,
      [cow_tag, req.admin_id]
    );
    let dim = null;
    if (calvRows.length > 0) {
      dim = Math.floor((Date.now() - new Date(calvRows[0].calving_date).getTime()) / 86400000);
    }

    const { rows: milkRows } = await client.query(
      `SELECT ROUND(AVG(morning_milk + COALESCE(midday_milk,0) + evening_milk)::numeric, 1) AS avg_yield,
              COUNT(*) AS day_count
       FROM (SELECT m.*, c.tag_number AS cow_tag FROM milk_production_entries m JOIN cows c ON c.id = m.cow_id) milk_production_entries /* milk has cow_id only — expose the cow tag */
       WHERE cow_tag=$1 AND admin_id=$2 AND entry_date >= CURRENT_DATE - INTERVAL '7 days'`,
      [cow_tag, req.admin_id]
    );
    const avgYield = milkRows[0]?.avg_yield != null ? parseFloat(milkRows[0].avg_yield) : null;
    const dayCount = parseInt(milkRows[0]?.day_count) || 0;

    const result = _computeBcsEstimate(dim, avgYield, breed);
    res.json({ success: true, data: { ...result, dim, avg_yield: avgYield, milk_days_used: dayCount, breed } });
  } catch (err) {
    console.error('[bcs/estimate]', err.message);
    res.status(500).json({ success: false, error: err.message });
  } finally { if (client) client.release(); }
});

// ─── BCS BULK ESTIMATE (batch queries — no per-cow loop) ─────────────────────
app.get('/api/bcs/estimate-all', verifyToken, async (req, res) => {
  let client;
  try {
    client = await getClientDb(req.schema_name);
    const adminId = req.admin_id;

    const { rows: cowRows } = await client.query(
      `SELECT tag_number, breed FROM cows WHERE admin_id=$1 ORDER BY tag_number`,
      [adminId]
    );
    if (cowRows.length === 0) return res.json({ success: true, data: [], total: 0 });

    const tags = cowRows.map(r => r.tag_number);

    const { rows: calvRows } = await client.query(`
      SELECT DISTINCT ON (cow_tag) cow_tag,
             EXTRACT(EPOCH FROM (NOW() - calving_date::timestamptz))/86400 AS dim
      FROM calving_records
      WHERE cow_tag = ANY($1) AND admin_id = $2
      ORDER BY cow_tag, calving_date DESC
    `, [tags, adminId]);
    const calvMap = {};
    calvRows.forEach(r => { calvMap[r.cow_tag] = r.dim != null ? Math.floor(parseFloat(r.dim)) : null; });

    const { rows: milkRows } = await client.query(`
      SELECT cow_tag,
             ROUND(AVG(morning_milk + COALESCE(midday_milk,0) + evening_milk)::numeric, 1) AS avg_yield,
             COUNT(*) AS day_count
      FROM (SELECT m.*, c.tag_number AS cow_tag FROM milk_production_entries m JOIN cows c ON c.id = m.cow_id) milk_production_entries /* milk has cow_id only — expose the cow tag */
      WHERE cow_tag = ANY($1) AND admin_id = $2
        AND entry_date >= CURRENT_DATE - INTERVAL '7 days'
      GROUP BY cow_tag
    `, [tags, adminId]);
    const milkMap = {};
    milkRows.forEach(r => { milkMap[r.cow_tag] = { avg: r.avg_yield != null ? parseFloat(r.avg_yield) : null, days: parseInt(r.day_count) || 0 }; });

    const estimates = cowRows.map(cow => {
      const dim = calvMap[cow.tag_number] ?? null;
      const mData = milkMap[cow.tag_number];
      const avgYield = mData?.avg ?? null;
      const result = _computeBcsEstimate(dim, avgYield, cow.breed || '');
      return { cow_tag: cow.tag_number, ...result, dim, avg_yield: avgYield, milk_days_used: mData?.days ?? 0, breed: cow.breed || '' };
    });

    res.json({ success: true, data: estimates, total: cowRows.length });
  } catch (err) {
    console.error('[bcs/estimate-all]', err.message);
    res.status(500).json({ success: false, error: err.message });
  } finally { if (client) client.release(); }
});

// ─── MASTITIS RECORDS ─────────────────────────────────────────────────────────
app.get('/api/mastitis', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { status, cow_tag } = req.query;
    let q = 'SELECT * FROM mastitis_records WHERE admin_id=$1';
    const params = [req.admin_id];
    if (status === 'active') q += ' AND resolved_date IS NULL';
    else if (status === 'resolved') q += ' AND resolved_date IS NOT NULL';
    if (cow_tag) { params.push(`%${cow_tag}%`); q += ` AND LOWER(cow_tag) LIKE LOWER($${params.length})`; }
    if (await pageIfRequested(req, res, db, { sql: q, params, sort: ['detection_date', 'created_at'], search: ['cow_tag', 'severity', 'detection_method'], date: 'detection_date' })) return; // opt-in pagination
    q += ' ORDER BY detection_date DESC, created_at DESC';
    const { rows } = await db.query(q, params);
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/mastitis', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag, detection_date, quarters_affected, severity, detection_method, treatment_started, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO mastitis_records (admin_id, cow_tag, detection_date, quarters_affected, severity, detection_method, treatment_started, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [req.admin_id, cow_tag, detection_date, quarters_affected||'', severity||'mild', detection_method||'visual', treatment_started === true, notes||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.patch('/api/mastitis/:id/resolve', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { resolved_date } = req.body;
    const { rows } = await db.query(
      `UPDATE mastitis_records SET resolved_date=$1 WHERE id=$2 AND admin_id=$3 RETURNING *`,
      [resolved_date || new Date().toISOString().split('T')[0], req.params.id, req.admin_id]
    );
    if (!rows.length) return res.status(404).json({ success: false, error: 'Not found' });
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/mastitis/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM mastitis_records WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── MASTITIS AUTO-ESTIMATE ───────────────────────────────────────────────────
app.get('/api/mastitis/estimate', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag } = req.query;
    if (!cow_tag) return res.status(400).json({ success: false, error: 'cow_tag required' });

    // Latest SCC record
    const { rows: sccRows } = await db.query(
      `SELECT scc_value FROM cow_scc_records WHERE cow_tag=$1 AND admin_id=$2 ORDER BY test_date DESC LIMIT 1`,
      [cow_tag, req.admin_id]
    );
    const lastScc = sccRows.length > 0 ? parseInt(sccRows[0].scc_value) : null;

    // 7-day vs prior 7-day milk yield drop
    const { rows: milkRows } = await db.query(
      `SELECT
         ROUND(AVG(morning_milk + COALESCE(midday_milk,0) + evening_milk) FILTER (WHERE entry_date >= CURRENT_DATE - INTERVAL '7 days')::numeric,1) AS recent_avg,
         ROUND(AVG(morning_milk + COALESCE(midday_milk,0) + evening_milk) FILTER (WHERE entry_date BETWEEN CURRENT_DATE - INTERVAL '14 days' AND CURRENT_DATE - INTERVAL '8 days')::numeric,1) AS prior_avg
       FROM (SELECT m.*, c.tag_number AS cow_tag FROM milk_production_entries m JOIN cows c ON c.id = m.cow_id) milk_production_entries /* milk has cow_id only — expose the cow tag */ WHERE cow_tag=$1 AND admin_id=$2
       AND entry_date >= CURRENT_DATE - INTERVAL '14 days'`,
      [cow_tag, req.admin_id]
    );
    const recentAvg = milkRows[0]?.recent_avg != null ? parseFloat(milkRows[0].recent_avg) : null;
    const priorAvg  = milkRows[0]?.prior_avg  != null ? parseFloat(milkRows[0].prior_avg)  : null;
    const yieldDropPct = (recentAvg != null && priorAvg != null && priorAvg > 0)
      ? Math.round(((priorAvg - recentAvg) / priorAvg) * 100) : null;

    // DIM from latest calving
    const { rows: calvRows } = await db.query(
      `SELECT calving_date FROM calving_records WHERE cow_tag=$1 AND admin_id=$2 ORDER BY calving_date DESC LIMIT 1`,
      [cow_tag, req.admin_id]
    );
    const dim = calvRows.length > 0
      ? Math.floor((Date.now() - new Date(calvRows[0].calving_date).getTime()) / 86400000)
      : null;

    // Previous mastitis within 90 days
    const { rows: prevRows } = await db.query(
      `SELECT severity FROM mastitis_records WHERE cow_tag=$1 AND admin_id=$2
       AND detection_date >= CURRENT_DATE - INTERVAL '90 days' ORDER BY detection_date DESC LIMIT 1`,
      [cow_tag, req.admin_id]
    );
    const priorMastitis = prevRows.length > 0 ? prevRows[0].severity : null;

    // ── Compute estimate ─────────────────────────────────────────────────────
    let severity = 'mild', detection_method = 'visual', treatment_started = false;
    const factors = [], warnings = [];

    if (lastScc !== null) {
      if      (lastScc >= 1000000) { severity = 'severe';      detection_method = 'SCC'; factors.push(`SCC ${(lastScc/1000).toFixed(0)}k — critical`); treatment_started = true; }
      else if (lastScc >= 800000)  { severity = 'moderate';    detection_method = 'SCC'; factors.push(`SCC ${(lastScc/1000).toFixed(0)}k — high`); treatment_started = true; }
      else if (lastScc >= 400000)  { severity = 'subclinical'; detection_method = 'SCC'; factors.push(`SCC ${(lastScc/1000).toFixed(0)}k — elevated`); }
      else if (lastScc >= 200000)  { severity = 'mild';        detection_method = 'SCC'; factors.push(`SCC ${(lastScc/1000).toFixed(0)}k — borderline`); }
    }

    if (yieldDropPct !== null && yieldDropPct > 0) {
      if (yieldDropPct >= 30) {
        if (['mild','subclinical'].includes(severity)) severity = 'moderate';
        if (detection_method === 'visual') detection_method = 'clinical_signs';
        factors.push(`${yieldDropPct}% milk drop`); treatment_started = true;
      } else if (yieldDropPct >= 15) {
        factors.push(`${yieldDropPct}% milk drop`);
        if (detection_method === 'visual') detection_method = 'clinical_signs';
      }
    }

    if (dim !== null && dim <= 30) {
      factors.push(`fresh cow (${dim} DIM)`);
      warnings.push('Fresh cows are at highest mastitis risk — check all quarters');
    }

    if (priorMastitis) {
      factors.push(`recurrence (prior ${priorMastitis})`);
      warnings.push('Recurrent mastitis — consider culture & sensitivity test');
      if (['mild','subclinical'].includes(severity)) severity = 'moderate';
      treatment_started = true;
    }

    const confidence = lastScc !== null
      ? (yieldDropPct !== null ? 'high' : 'medium')
      : yieldDropPct !== null ? 'medium' : 'low';

    const reason = factors.length > 0 ? factors.join(' · ') : 'No SCC or milk data — clinical observation needed';

    res.json({ success: true, data: {
      severity, detection_method, treatment_started,
      confidence, reason, warnings,
      last_scc: lastScc, yield_drop_pct: yieldDropPct, dim, prior_mastitis: priorMastitis,
    }});
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── INSEMINATION LOG ───────────────────────────────────────────────────────
app.get('/api/insemination', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { outcome, cow_tag } = req.query;
    let q = 'SELECT * FROM insemination_log WHERE admin_id=$1';
    const params = [req.admin_id];
    if (outcome && outcome !== 'all') { params.push(outcome); q += ` AND outcome=$${params.length}`; }
    if (cow_tag) { params.push(`%${cow_tag}%`); q += ` AND LOWER(cow_tag) LIKE LOWER($${params.length})`; }
    if (await pageIfRequested(req, res, db, { sql: q, params, sort: ['insemination_date', 'created_at'], search: ['cow_tag', 'technician_name', 'bull_ref'], date: 'insemination_date' })) return; // opt-in pagination
    q += ' ORDER BY insemination_date DESC, created_at DESC';
    const { rows } = await db.query(q, params);
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/insemination', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag, bull_id, semen_batch_id, insemination_date, method, technician_name, outcome, pregnancy_check_date, notes, bull_ref } = req.body;
    const { rows } = await db.query(
      `INSERT INTO insemination_log (admin_id, cow_tag, bull_id, semen_batch_id, insemination_date, method, technician_name, outcome, pregnancy_check_date, notes, bull_ref)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) RETURNING *`,
      [req.admin_id, cow_tag, bull_id||null, semen_batch_id||null, insemination_date, method||'ai', technician_name||null, outcome||'pending', pregnancy_check_date||null, notes||null, bull_ref||null]
    );
    if (semen_batch_id) {
      await db.query(`UPDATE semen_inventory SET straw_count = GREATEST(0, straw_count - 1) WHERE id=$1 AND admin_id=$2`, [semen_batch_id, req.admin_id]).catch(() => {});
    }
    // Auto-create pregnancy check task (60 days after AI)
    try {
      const checkDate = new Date(insemination_date);
      checkDate.setDate(checkDate.getDate() + 60);
      const checkDateStr = checkDate.toISOString().split('T')[0];
      await db.query(
        `INSERT INTO farm_tasks (admin_id, title, description, due_date, priority, category, status)
         VALUES ($1, $2, $3, $4, 'high', 'breeding', 'pending')
         ON CONFLICT DO NOTHING`,
        [req.admin_id,
         `Pregnancy check due — ${cow_tag}`,
         `Check pregnancy status for cow ${cow_tag} (inseminated ${insemination_date})`,
         checkDateStr]
      );
    } catch (_) {}
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.put('/api/insemination/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { outcome, pregnancy_check_date, notes, technician_name, bull_ref } = req.body;
    const { rows } = await db.query(
      `UPDATE insemination_log SET outcome=$1, pregnancy_check_date=$2, notes=$3, technician_name=$4, bull_ref=$5, updated_at=NOW()
       WHERE id=$6 AND admin_id=$7 RETURNING *`,
      [outcome, pregnancy_check_date||null, notes||null, technician_name||null, bull_ref||null, req.params.id, req.admin_id]
    );
    if (!rows.length) return res.status(404).json({ success: false, error: 'Not found' });
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/insemination/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM insemination_log WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── DRY COW MANAGEMENT ─────────────────────────────────────────────────────
app.get('/api/herd/dry-cows', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    // calving_window: overdue (<0 days) | soon (0–14 days) | later — same rule as the app's tabs/chips
    if (await pageIfRequested(req, res, db, { sql: `SELECT *, (expected_calving_date - CURRENT_DATE) AS days_until_calving, CASE WHEN expected_calving_date - CURRENT_DATE < 0 THEN 'overdue' WHEN expected_calving_date - CURRENT_DATE <= 14 THEN 'soon' ELSE 'later' END AS calving_window FROM dry_cow_log WHERE admin_id=$1 AND actual_calving_date IS NULL`, params: [req.admin_id], sort: ['expected_calving_date', 'dry_off_date'], sortDir: 'ASC', search: ['cow_tag'], filters: { calving_window: { col: 'calving_window', type: ['overdue', 'soon', 'later'] } }, summarySelect: `COUNT(*) FILTER (WHERE calving_window = 'soon')::int AS calving_soon, COUNT(*) FILTER (WHERE calving_window = 'overdue')::int AS overdue` })) return; // opt-in pagination
    const { rows } = await db.query(
      `SELECT *, (expected_calving_date - CURRENT_DATE) AS days_until_calving
       FROM dry_cow_log
       WHERE admin_id=$1 AND actual_calving_date IS NULL
       ORDER BY expected_calving_date ASC`,
      [req.admin_id]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/herd/dry-cows', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag, dry_off_date, expected_calving_date, recorded_by, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO dry_cow_log (admin_id, cow_tag, dry_off_date, expected_calving_date, recorded_by, notes)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
      [req.admin_id, cow_tag, dry_off_date, expected_calving_date, recorded_by||null, notes||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.patch('/api/herd/dry-cows/:id/calved', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { actual_calving_date, notes } = req.body;
    const calvDate = actual_calving_date || new Date().toISOString().split('T')[0];
    const { rows } = await db.query(
      `UPDATE dry_cow_log SET actual_calving_date=$1, notes=COALESCE($2, notes)
       WHERE id=$3 AND admin_id=$4 RETURNING *`,
      [calvDate, notes||null, req.params.id, req.admin_id]
    );
    if (!rows.length) return res.status(404).json({ success: false, error: 'Not found' });
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/herd/dry-cows/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM dry_cow_log WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.get('/api/herd/dry-cows/estimate', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const cow_tag = req.query.cow_tag;
    if (!cow_tag) return res.status(400).json({ error: 'cow_tag required' });

    const today = new Date();
    let expectedCalvingDate = null;
    let dryOffDate = null;
    let confidence = 'low';
    let source = null;
    let reason = null;

    // 1. Try confirmed pregnancy scan first (most accurate)
    const scanRows = await db.query(
      `SELECT scan_date,
              scan_date + MAKE_INTERVAL(days => GREATEST(0, 280 - gestation_weeks * 7)) AS expected_calving_date
       FROM pregnancy_scans
       WHERE admin_id=$1 AND cow_tag=$2 AND LOWER(result)='pregnant' AND gestation_weeks IS NOT NULL
       ORDER BY scan_date DESC LIMIT 1`,
      [req.admin_id, cow_tag]
    );
    if (scanRows.rows.length > 0) {
      const scan = scanRows.rows[0];
      if (scan.expected_calving_date) {
        expectedCalvingDate = new Date(scan.expected_calving_date);
        confidence = 'high';
        source = 'pregnancy_scan';
        reason = `From confirmed pregnancy scan on ${new Date(scan.scan_date).toLocaleDateString('en-GB', {day:'2-digit',month:'short',year:'numeric'})}`;
      }
    }

    // 2. Fall back to last insemination + 280 days
    if (!expectedCalvingDate) {
      const insemRows = await db.query(
        `SELECT insemination_date FROM insemination_log
         WHERE admin_id=$1 AND cow_tag=$2
         ORDER BY insemination_date DESC LIMIT 1`,
        [req.admin_id, cow_tag]
      );
      if (insemRows.rows.length > 0) {
        const insemDate = new Date(insemRows.rows[0].insemination_date);
        expectedCalvingDate = new Date(insemDate.getTime() + 280 * 86400000);
        confidence = 'medium';
        source = 'insemination';
        reason = `Estimated 280 days from last AI on ${insemDate.toLocaleDateString('en-GB', {day:'2-digit',month:'short',year:'numeric'})}`;
      }
    }

    // 3. Fall back to calving history: last calving + ~365 days
    if (!expectedCalvingDate) {
      const calvRows = await db.query(
        `SELECT calving_date FROM calving_records
         WHERE admin_id=$1 AND cow_tag=$2
         ORDER BY calving_date DESC LIMIT 1`,
        [req.admin_id, cow_tag]
      );
      if (calvRows.rows.length > 0) {
        const lastCalving = new Date(calvRows.rows[0].calving_date);
        expectedCalvingDate = new Date(lastCalving.getTime() + 365 * 86400000);
        confidence = 'low';
        source = 'calving_history';
        reason = `Estimated 365 days from last calving on ${lastCalving.toLocaleDateString('en-GB', {day:'2-digit',month:'short',year:'numeric'})}`;
      }
    }

    if (!expectedCalvingDate) {
      return res.json({
        dry_off_date: null, expected_calving_date: null,
        confidence: 'none', reason: 'No insemination, pregnancy scan, or calving data found for this cow.'
      });
    }

    // Dry-off = expected calving - 60 days (standard dry period)
    dryOffDate = new Date(expectedCalvingDate.getTime() - 60 * 86400000);

    // If estimated dry-off is in the past, set to today
    if (dryOffDate < today) {
      dryOffDate = today;
      reason = (reason || '') + ' (dry-off adjusted to today as estimated date has passed)';
    }

    const fmt = d => d.toISOString().split('T')[0];
    res.json({
      dry_off_date: fmt(dryOffDate),
      expected_calving_date: fmt(expectedCalvingDate),
      confidence,
      source,
      reason
    });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

// ─── STAFF ATTENDANCE ────────────────────────────────────────────────────────
app.get('/api/staff/attendance', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const targetDate = req.query.date || new Date().toISOString().split('T')[0];
    const { rows } = await db.query(
      `SELECT * FROM staff_attendance WHERE admin_id=$1 AND attendance_date=$2`,
      [req.admin_id, targetDate]
    );
    res.json({ success: true, data: rows, date: targetDate });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/staff/attendance', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { staff_id, staff_name, attendance_date, status, check_in, check_out, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO staff_attendance (admin_id, staff_id, staff_name, attendance_date, status, check_in, check_out, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
       ON CONFLICT (admin_id, staff_id, attendance_date) DO UPDATE
       SET status=EXCLUDED.status, check_in=EXCLUDED.check_in, check_out=EXCLUDED.check_out, notes=EXCLUDED.notes, updated_at=NOW()
       RETURNING *`,
      [req.admin_id, staff_id, staff_name, attendance_date, status||'present', check_in||null, check_out||null, notes||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.get('/api/staff/attendance/summary', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const targetMonth = req.query.month || new Date().toISOString().slice(0, 7);
    const { rows } = await db.query(
      `SELECT staff_name, status, COUNT(*) as count
       FROM staff_attendance
       WHERE admin_id=$1 AND TO_CHAR(attendance_date, 'YYYY-MM')=$2
       GROUP BY staff_name, status ORDER BY staff_name, status`,
      [req.admin_id, targetMonth]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── PREGNANCY SCANS ─────────────────────────────────────────────────────────
app.get('/api/pregnancy-scans', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    let q = 'SELECT * FROM pregnancy_scans WHERE admin_id=$1';
    const params = [req.admin_id];
    if (req.query.cow_tag) { q += ` AND cow_tag=$${params.length+1}`; params.push(req.query.cow_tag); }
    if (req.query.result)  { q += ` AND result=$${params.length+1}`; params.push(req.query.result); }
    if (await pageIfRequested(req, res, db, { sql: q, params, sort: ['scan_date', 'created_at'], search: ['cow_tag', 'scanned_by'], date: 'scan_date' })) return; // opt-in pagination
    q += ' ORDER BY scan_date DESC';
    const { rows } = await db.query(q, params);
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/pregnancy-scans', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag, scan_date, scan_method, result, gestation_weeks, scanned_by, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO pregnancy_scans (admin_id, cow_tag, scan_date, scan_method, result, gestation_weeks, scanned_by, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [req.admin_id, cow_tag, scan_date, scan_method||'ultrasound', result||'pending', gestation_weeks||null, scanned_by||null, notes||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/pregnancy-scans/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM pregnancy_scans WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── COW SCC ──────────────────────────────────────────────────────────────────
app.get('/api/cow-scc', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    let q = 'SELECT * FROM cow_scc_records WHERE admin_id=$1';
    const params = [req.admin_id];
    if (req.query.cow_tag) { q += ` AND cow_tag=$${params.length+1}`; params.push(req.query.cow_tag); }
    if (req.query.month)   { q += ` AND TO_CHAR(test_date,'YYYY-MM')=$${params.length+1}`; params.push(req.query.month); }
    if (await pageIfRequested(req, res, db, { sql: q, params, sort: ['test_date', 'scc_value'], search: ['cow_tag'], date: 'test_date', summarySelect: `COALESCE(FLOOR(AVG(COALESCE(scc_value, 0))), 0)::int AS avg_scc, COUNT(DISTINCT NULLIF(cow_tag, '')) FILTER (WHERE scc_value >= 400000)::int AS high_risk_cows` })) return; // opt-in pagination
    q += ' ORDER BY test_date DESC';
    const { rows } = await db.query(q, params);
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/cow-scc', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag, test_date, scc_value, recorded_by, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO cow_scc_records (admin_id, cow_tag, test_date, scc_value, recorded_by, notes)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
      [req.admin_id, cow_tag, test_date, scc_value, recorded_by||null, notes||null]
    );
    const sccAlert = parseInt(scc_value) >= 400000;
    // Return flag in response — Flutter will use it to suggest mastitis creation
    res.json({ success: true, data: rows[0], scc_alert: sccAlert });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/cow-scc/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM cow_scc_records WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── SCC AUTO-ESTIMATE ────────────────────────────────────────────────────────
app.get('/api/scc/estimate', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag } = req.query;
    if (!cow_tag) return res.status(400).json({ success: false, error: 'cow_tag required' });

    // 1. DIM from latest calving
    const { rows: calvRows } = await db.query(
      `SELECT calving_date FROM calving_records WHERE cow_tag=$1 AND admin_id=$2 ORDER BY calving_date DESC LIMIT 1`,
      [cow_tag, req.admin_id]
    );
    let dim = null;
    if (calvRows.length > 0) {
      dim = Math.floor((Date.now() - new Date(calvRows[0].calving_date).getTime()) / 86400000);
    }

    // 2. Parity (number of calvings)
    const { rows: parityRows } = await db.query(
      `SELECT COUNT(*) AS parity FROM calving_records WHERE cow_tag=$1 AND admin_id=$2`,
      [cow_tag, req.admin_id]
    );
    const parity = parseInt(parityRows[0]?.parity) || 0;

    // 3. Active mastitis (within last 30 days)
    const { rows: mastRows } = await db.query(
      `SELECT severity FROM mastitis_records WHERE cow_tag=$1 AND admin_id=$2
       AND detection_date >= CURRENT_DATE - INTERVAL '30 days'
       AND (resolved_date IS NULL OR resolved_date >= CURRENT_DATE)
       ORDER BY detection_date DESC LIMIT 1`,
      [cow_tag, req.admin_id]
    );
    const activeMastitis = mastRows.length > 0 ? mastRows[0].severity : null;

    // 4. Last known SCC
    const { rows: lastSccRows } = await db.query(
      `SELECT scc_value FROM cow_scc_records WHERE cow_tag=$1 AND admin_id=$2
       ORDER BY test_date DESC LIMIT 1`,
      [cow_tag, req.admin_id]
    );
    const lastScc = lastSccRows.length > 0 ? parseInt(lastSccRows[0].scc_value) : null;

    // 5. Milk yield drop: compare 7-day avg vs prior 7-day avg
    const { rows: milkRows } = await db.query(
      `SELECT
         ROUND(AVG(morning_milk + COALESCE(midday_milk,0) + evening_milk) FILTER (WHERE entry_date >= CURRENT_DATE - INTERVAL '7 days')::numeric, 1) AS recent_avg,
         ROUND(AVG(morning_milk + COALESCE(midday_milk,0) + evening_milk) FILTER (WHERE entry_date BETWEEN CURRENT_DATE - INTERVAL '14 days' AND CURRENT_DATE - INTERVAL '8 days')::numeric, 1) AS prior_avg
       FROM (SELECT m.*, c.tag_number AS cow_tag FROM milk_production_entries m JOIN cows c ON c.id = m.cow_id) milk_production_entries /* milk has cow_id only — expose the cow tag */ WHERE cow_tag=$1 AND admin_id=$2
         AND entry_date >= CURRENT_DATE - INTERVAL '14 days'`,
      [cow_tag, req.admin_id]
    );
    const recentAvg = milkRows[0]?.recent_avg != null ? parseFloat(milkRows[0].recent_avg) : null;
    const priorAvg  = milkRows[0]?.prior_avg  != null ? parseFloat(milkRows[0].prior_avg)  : null;
    const yieldDropPct = (recentAvg != null && priorAvg != null && priorAvg > 0)
      ? ((priorAvg - recentAvg) / priorAvg) * 100 : null;

    // ── Compute estimate ─────────────────────────────────────────────────────
    let base, stage;
    if (dim === null)    { base = 200000; stage = 'no calving record'; }
    else if (dim <= 14)  { base = 300000; stage = 'fresh cow (0–14 DIM)'; }
    else if (dim <= 45)  { base = 200000; stage = 'early lactation'; }
    else if (dim <= 100) { base = 150000; stage = 'peak milk'; }
    else if (dim <= 200) { base = 180000; stage = 'mid lactation'; }
    else if (dim <= 305) { base = 250000; stage = 'late lactation'; }
    else                 { base = 220000; stage = 'late / dry'; }

    const factors = [];
    let adj = 0;

    // Mastitis adjustment
    if (activeMastitis === 'severe')   { adj += 500000; factors.push('active severe mastitis'); }
    else if (activeMastitis === 'moderate') { adj += 300000; factors.push('active mastitis'); }
    else if (activeMastitis === 'mild') { adj += 150000; factors.push('mild mastitis'); }

    // Yield drop adjustment
    if (yieldDropPct !== null && yieldDropPct > 20) {
      const dropAdj = Math.round(yieldDropPct * 3000);
      adj += dropAdj;
      factors.push(`${Math.round(yieldDropPct)}% milk drop`);
    }

    // Last SCC trend
    if (lastScc !== null && lastScc > 400000) { adj += 80000; factors.push(`prev SCC ${(lastScc/1000).toFixed(0)}k`); }
    else if (lastScc !== null && lastScc < 100000) { adj -= 30000; factors.push('prior low SCC'); }

    // Parity (older cows have higher SCC)
    if (parity >= 4) { adj += 50000; factors.push(`high parity (${parity})`); }

    const rawScc = Math.max(50000, base + adj);
    // Round to nearest 10,000
    const estimated_scc = Math.round(rawScc / 10000) * 10000;

    const confidence = dim !== null && (activeMastitis !== null || recentAvg !== null) ? 'high'
                     : dim !== null ? 'medium' : 'low';
    const factorStr = factors.length > 0 ? ` · factors: ${factors.join(', ')}` : '';
    const reason = `${dim !== null ? dim + ' DIM — ' + stage : stage}${factorStr}`;

    res.json({ success: true, data: {
      estimated_scc, confidence, reason,
      dim, parity,
      active_mastitis: activeMastitis,
      last_scc: lastScc,
      recent_avg_yield: recentAvg,
      yield_drop_pct: yieldDropPct != null ? Math.round(yieldDropPct) : null,
    }});
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── EQUIPMENT ────────────────────────────────────────────────────────────────
app.get('/api/equipment/overdue', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { rows } = await db.query(
      `SELECT id, name, next_service_date,
              (CURRENT_DATE - next_service_date) AS days_overdue
       FROM equipment_items
       WHERE admin_id=$1 AND next_service_date IS NOT NULL AND next_service_date <= CURRENT_DATE
       ORDER BY next_service_date ASC`,
      [req.admin_id]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.get('/api/equipment', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    if (await pageIfRequested(req, res, db, { sql: `SELECT * FROM equipment_items WHERE admin_id=$1`, params: [req.admin_id], sort: ['name', 'created_at'], sortDir: 'ASC', search: ['name'] })) return; // opt-in pagination
    const { rows } = await db.query(
      `SELECT * FROM equipment_items WHERE admin_id=$1 ORDER BY name`, [req.admin_id]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/equipment', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { name, type, status, purchase_date, last_service_date, next_service_date, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO equipment_items (admin_id, name, type, status, purchase_date, last_service_date, next_service_date, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [req.admin_id, name, type||'other', status||'operational', purchase_date||null, last_service_date||null, next_service_date||null, notes||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.put('/api/equipment/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { name, type, status, purchase_date, last_service_date, next_service_date, notes } = req.body;
    const { rows } = await db.query(
      `UPDATE equipment_items SET name=$1, type=$2, status=$3, purchase_date=$4,
       last_service_date=$5, next_service_date=$6, notes=$7, updated_at=NOW()
       WHERE id=$8 AND admin_id=$9 RETURNING *`,
      [name, type||'other', status||'operational', purchase_date||null, last_service_date||null, next_service_date||null, notes||null, req.params.id, req.admin_id]
    );
    if (!rows.length) return res.status(404).json({ success: false, error: 'Not found' });
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/equipment/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM equipment_items WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.get('/api/equipment/:id/maintenance', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    if (await pageIfRequested(req, res, db, { pathIds: [req.params.id], sql: `SELECT m.*, e.name AS equipment_name FROM maintenance_log m JOIN equipment_items e ON e.id=m.equipment_id WHERE m.equipment_id=$1 AND m.admin_id=$2`, params: [req.params.id, req.admin_id], sort: ['maintenance_date', 'created_at'], date: 'maintenance_date' })) return; // opt-in pagination
    const { rows } = await db.query(
      `SELECT m.*, e.name AS equipment_name FROM maintenance_log m
       JOIN equipment_items e ON e.id=m.equipment_id
       WHERE m.equipment_id=$1 AND m.admin_id=$2 ORDER BY m.maintenance_date DESC`,
      [req.params.id, req.admin_id]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.get('/api/maintenance', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    if (await pageIfRequested(req, res, db, { sql: `SELECT m.*, e.name AS equipment_name FROM maintenance_log m LEFT JOIN equipment_items e ON e.id=m.equipment_id WHERE m.admin_id=$1`, params: [req.admin_id], sort: ['maintenance_date', 'created_at'], search: ['equipment_name', 'maintenance_type', 'technician'], date: 'maintenance_date' })) return; // opt-in pagination
    const { rows } = await db.query(
      `SELECT m.*, e.name AS equipment_name FROM maintenance_log m
       LEFT JOIN equipment_items e ON e.id=m.equipment_id
       WHERE m.admin_id=$1 ORDER BY m.maintenance_date DESC`,
      [req.admin_id]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/equipment/:id/maintenance', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { maintenance_type, maintenance_date, cost, technician, description, parts_replaced } = req.body;
    const { rows } = await db.query(
      `INSERT INTO maintenance_log (admin_id, equipment_id, maintenance_type, maintenance_date, cost, technician, description, parts_replaced)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [req.admin_id, req.params.id, maintenance_type||'routine', maintenance_date, cost||null, technician||null, description||null, parts_replaced||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/maintenance/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM maintenance_log WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── WATER READINGS ───────────────────────────────────────────────────────────
app.get('/api/water-readings', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    let q = 'SELECT * FROM water_readings WHERE admin_id=$1';
    const params = [req.admin_id];
    if (req.query.source) { q += ` AND source=$${params.length+1}`; params.push(req.query.source); }
    if (req.query.month)  { q += ` AND TO_CHAR(reading_date,'YYYY-MM')=$${params.length+1}`; params.push(req.query.month); }
    if (await pageIfRequested(req, res, db, { sql: q, params, sort: ['reading_date', 'usage_liters'], search: ['source', 'quality'], date: 'reading_date', summarySelect: `AVG(usage_liters) FILTER (WHERE usage_liters > 0)::float AS avg_usage_liters, (ARRAY_AGG(quality ORDER BY reading_date DESC NULLS LAST))[1] AS latest_quality` })) return; // opt-in pagination
    q += ' ORDER BY reading_date DESC';
    const { rows } = await db.query(q, params);
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/water-readings', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { source, reading_date, usage_liters, quality, ph_value, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO water_readings (admin_id, source, reading_date, usage_liters, quality, ph_value, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
      [req.admin_id, source, reading_date, usage_liters||null, quality||'untested', ph_value||null, notes||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.delete('/api/water-readings/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    await db.query(`DELETE FROM water_readings WHERE id=$1 AND admin_id=$2`, [req.params.id, req.admin_id]);
    res.json({ success: true });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── STAFF PAYROLL ────────────────────────────────────────────────────────────
app.get('/api/staff/payroll', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const targetMonth = req.query.month || new Date().toISOString().slice(0, 7);
    const { rows } = await db.query(
      `SELECT p.*, s.role FROM payroll_records p
       LEFT JOIN public.staff_users s ON s.id=p.staff_id
       WHERE p.admin_id=$1 AND p.pay_month=$2 ORDER BY p.staff_name`,
      [req.admin_id, targetMonth]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/staff/payroll', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { staff_id, staff_name, pay_month, base_salary, days_worked, days_absent, overtime_hours, overtime_pay, deductions, net_pay, status, notes } = req.body;
    const { rows } = await db.query(
      `INSERT INTO payroll_records (admin_id, staff_id, staff_name, pay_month, base_salary, days_worked, days_absent, overtime_hours, overtime_pay, deductions, net_pay, status, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13)
       ON CONFLICT (admin_id, staff_id, pay_month) DO UPDATE
       SET base_salary=EXCLUDED.base_salary, days_worked=EXCLUDED.days_worked, days_absent=EXCLUDED.days_absent,
           overtime_hours=EXCLUDED.overtime_hours, overtime_pay=EXCLUDED.overtime_pay, deductions=EXCLUDED.deductions,
           net_pay=EXCLUDED.net_pay, status=EXCLUDED.status, notes=EXCLUDED.notes, updated_at=NOW()
       RETURNING *`,
      [req.admin_id, staff_id, staff_name, pay_month, base_salary||0, days_worked||0, days_absent||0, overtime_hours||0, overtime_pay||0, deductions||0, net_pay||0, status||'pending', notes||null]
    );
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.put('/api/staff/payroll/:id', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { status, notes } = req.body;
    const { rows } = await db.query(
      `UPDATE payroll_records SET status=$1, notes=$2, updated_at=NOW() WHERE id=$3 AND admin_id=$4 RETURNING *`,
      [status, notes||null, req.params.id, req.admin_id]
    );
    if (!rows.length) return res.status(404).json({ success: false, error: 'Not found' });
    res.json({ success: true, data: rows[0] });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─── LOOKUP ENDPOINTS (for dropdowns) ─────────────────────────────────────────
// GET /api/herd/tags — returns all active cow tags for dropdowns
// GET /api/staff/simple — returns staff name list for dropdowns
// GET /api/insemination/last-for-cow — returns last AI date for a cow_tag
// POST /api/staff/payroll/generate — auto-generates payroll from attendance records

app.get('/api/herd/tags', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    if (await pageIfRequested(req, res, db, { sql: `SELECT id, tag_number, '' as name, status, breed FROM cows WHERE admin_id=$1 AND is_active=true`, params: [req.admin_id], sort: ['tag_number'], sortDir: 'ASC', search: ['tag_number', 'breed'], filters: { status: 'status' } })) return; // opt-in pagination
    const { rows } = await db.query(
      `SELECT id, tag_number, '' as name, status, breed
       FROM cows
       WHERE admin_id=$1 AND is_active=true
       ORDER BY tag_number ASC`,
      [req.admin_id]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.get('/api/staff/simple', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    if (await pageIfRequested(req, res, db, { sql: `SELECT id, username as name, role FROM public.staff_users WHERE admin_id=$1 AND is_active=true`, params: [req.admin_id], sort: ['name'], sortDir: 'ASC', search: ['name', 'role'], filters: { role: 'role' } })) return; // opt-in pagination
    const { rows } = await db.query(
      `SELECT id, username as name, role FROM public.staff_users WHERE admin_id=$1 AND is_active=true ORDER BY username`,
      [req.admin_id]
    );
    res.json({ success: true, data: rows });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.get('/api/insemination/last-for-cow', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { cow_tag } = req.query;
    const { rows } = await db.query(
      `SELECT * FROM insemination_log
       WHERE admin_id=$1 AND cow_tag=$2
       ORDER BY insemination_date DESC LIMIT 1`,
      [req.admin_id, cow_tag]
    );
    res.json({ success: true, data: rows[0] || null });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

app.post('/api/staff/payroll/generate', verifyToken, async (req, res) => {
  try {
    const db = await getClientDb(req.schema_name, res);
    const { pay_month } = req.body;
    // 1. Get all active staff
    const { rows: staffList } = await db.query(
      `SELECT id, username as name FROM public.staff_users WHERE admin_id=$1 AND is_active=true`,
      [req.admin_id]
    );
    let generated = 0;
    for (const staff of staffList) {
      // 2. Count attendance for the month
      const { rows: att } = await db.query(
        `SELECT
           COUNT(*) FILTER (WHERE status='present') as present_days,
           COUNT(*) FILTER (WHERE status='absent') as absent_days,
           COUNT(*) FILTER (WHERE status='late') as late_days,
           COUNT(*) FILTER (WHERE status='half_day') as half_days
         FROM staff_attendance
         WHERE admin_id=$1 AND staff_id=$2 AND TO_CHAR(attendance_date,'YYYY-MM')=$3`,
        [req.admin_id, staff.id, pay_month]
      );
      const a = att[0];
      const present_days = parseInt(a.present_days) || 0;
      const absent_days  = parseInt(a.absent_days)  || 0;
      const late_days    = parseInt(a.late_days)    || 0;
      const half_days    = parseInt(a.half_days)    || 0;
      // 3. Calculate days_worked
      const days_worked = present_days + late_days + (half_days * 0.5);
      // 4. Look up existing base_salary
      const { rows: existing } = await db.query(
        `SELECT base_salary FROM payroll_records
         WHERE admin_id=$1 AND staff_id=$2 AND pay_month=$3`,
        [req.admin_id, staff.id, pay_month]
      );
      const base_salary = existing.length ? (parseFloat(existing[0].base_salary) || 0) : 0;
      // 5. Calculate net_pay
      const net_pay = base_salary > 0 ? (base_salary / 26) * days_worked : 0;
      // 6. UPSERT payroll record
      await db.query(
        `INSERT INTO payroll_records
           (admin_id, staff_id, staff_name, pay_month, base_salary, days_worked, days_absent, net_pay, status)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,'pending')
         ON CONFLICT (admin_id, staff_id, pay_month) DO UPDATE
         SET days_worked=EXCLUDED.days_worked, days_absent=EXCLUDED.days_absent,
             net_pay=EXCLUDED.net_pay, updated_at=NOW()`,
        [req.admin_id, staff.id, staff.name, pay_month, base_salary, days_worked, absent_days, net_pay]
      );
      generated++;
    }
    // 7. Return result
    res.json({ success: true, data: { generated, month: pay_month } });
  } catch (err) { res.status(500).json({ success: false, error: err.message }); }
});

// ─────────────────────────────────────────────────────────────────────────────
// FINANCE REPORT
// ─────────────────────────────────────────────────────────────────────────────
app.get("/api/reports/finance", verifyToken, async (req, res) => {
  const { filter = "month", startDate, endDate } = req.query;
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    // admin_id is always $1 — extra date condition appended after
    let extraCondition = "";
    const params = [adminId];

    if (filter === "day") {
      extraCondition = "AND DATE(transaction_date) = CURRENT_DATE";
    } else if (filter === "week") {
      extraCondition = "AND transaction_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "year") {
      extraCondition = "AND transaction_date >= DATE_TRUNC('year', CURRENT_DATE)";
    } else if (filter === "custom" && startDate && endDate) {
      extraCondition = "AND DATE(transaction_date) BETWEEN $2::date AND $3::date";
      params.push(startDate, endDate);
    } else {
      extraCondition = "AND transaction_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    const [summaryRes, categoryRes, dailyRes, txRes] = await Promise.all([
      client.query(`
        SELECT
          COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END), 0) AS total_income,
          COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END), 0) AS total_expense,
          COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE -amount END), 0) AS net_profit
        FROM finance_transactions
        WHERE admin_id = $1 ${extraCondition}
      `, params),
      client.query(`
        SELECT category, type,
          COALESCE(SUM(amount), 0) AS total
        FROM finance_transactions
        WHERE admin_id = $1 ${extraCondition}
        GROUP BY category, type
        ORDER BY total DESC
        LIMIT 10
      `, params),
      client.query(`
        SELECT
          DATE(transaction_date) AS date,
          COALESCE(SUM(CASE WHEN type='income'  THEN amount ELSE 0 END), 0) AS income,
          COALESCE(SUM(CASE WHEN type='expense' THEN amount ELSE 0 END), 0) AS expense
        FROM finance_transactions
        WHERE admin_id = $1 ${extraCondition}
        GROUP BY DATE(transaction_date)
        ORDER BY date ASC
      `, params),
      client.query(`
        SELECT id, transaction_date, type, category, amount, description
        FROM finance_transactions
        WHERE admin_id = $1 ${extraCondition}
        ORDER BY transaction_date DESC
        LIMIT 50
      `, params),
    ]);

    const s = summaryRes.rows[0];
    const totalIncome  = parseFloat(s.total_income)  || 0;
    const totalExpense = parseFloat(s.total_expense) || 0;
    const netProfit    = parseFloat(s.net_profit)    || 0;
    const profitMargin = totalIncome > 0 ? parseFloat((netProfit / totalIncome * 100).toFixed(1)) : 0;

    res.json({
      summary: { total_income: totalIncome, total_expense: totalExpense, net_profit: netProfit, profit_margin_pct: profitMargin },
      category_breakdown: categoryRes.rows,
      daily_data: dailyRes.rows,
      data: txRes.rows,
    });
  } catch (err) {
    console.error("Finance Report Error:", err);
    res.status(500).json({ error: "Finance report failed" });
  } finally {
    if (client) client.release();
  }
});

// ─────────────────────────────────────────────────────────────────────────────
// REPRODUCTION REPORT
// ─────────────────────────────────────────────────────────────────────────────
app.get("/api/reports/reproduction", verifyToken, cache.cacheRoute({ group: 'reports', ttl: 300, lock: true }), async (req, res) => {
  const { filter = "month", startDate, endDate } = req.query;
  const adminId = req.admin_id;
  let client;
  try {
    client = await getClientDb(req.schema_name);
    // admin_id is always $1 — extra date condition appended after
    let extraCondition = "";
    const params = [adminId];

    if (filter === "day") {
      extraCondition = "AND DATE(event_date) = CURRENT_DATE";
    } else if (filter === "week") {
      extraCondition = "AND event_date >= CURRENT_DATE - INTERVAL '7 days'";
    } else if (filter === "month") {
      extraCondition = "AND event_date >= DATE_TRUNC('month', CURRENT_DATE)";
    } else if (filter === "year") {
      extraCondition = "AND event_date >= DATE_TRUNC('year', CURRENT_DATE)";
    } else if (filter === "custom" && startDate && endDate) {
      extraCondition = "AND DATE(event_date) BETWEEN $2::date AND $3::date";
      params.push(startDate, endDate);
    } else {
      extraCondition = "AND event_date >= DATE_TRUNC('month', CURRENT_DATE)";
    }

    const [summaryRes, conceptionRes, daysOpenRes, monthlyRes, upcomingRes, eventsRes] = await Promise.all([
      client.query(`
        SELECT
          COUNT(*) FILTER (WHERE record_type IN ('ai_service','natural_service')) AS total_services,
          COUNT(*) FILTER (WHERE record_type = 'ai_service')                       AS total_ai,
          COUNT(*) FILTER (WHERE record_type = 'calving')                          AS total_calvings,
          COUNT(*) FILTER (WHERE record_type = 'heat')                             AS total_heats,
          COUNT(*) FILTER (WHERE record_type = 'pregnancy_check' AND preg_result = 'positive') AS pregnancies_confirmed
        FROM reproduction_records
        WHERE admin_id = $1 ${extraCondition}
      `, params),
      client.query(`
        SELECT
          COUNT(*) FILTER (WHERE record_type = 'pregnancy_check' AND preg_result = 'positive') AS positive,
          COUNT(*) FILTER (WHERE record_type = 'pregnancy_check') AS total_checks
        FROM reproduction_records WHERE admin_id = $1 ${extraCondition}
      `, params),
      client.query(`
        SELECT COALESCE(ROUND(AVG(CURRENT_DATE - delivery_date)), 0) AS avg_days_open
        FROM cows
        WHERE admin_id = $1 AND is_active = true AND pregnancy_confirmed = FALSE AND delivery_date IS NOT NULL
      `, [adminId]),
      client.query(`
        SELECT
          TO_CHAR(DATE_TRUNC('month', event_date), 'Mon YYYY') AS month,
          DATE_TRUNC('month', event_date) AS month_date,
          COUNT(*) FILTER (WHERE record_type IN ('ai_service','natural_service')) AS services,
          COUNT(*) FILTER (WHERE record_type = 'calving')                          AS calvings,
          COUNT(*) FILTER (WHERE record_type = 'heat')                             AS heats
        FROM reproduction_records
        WHERE admin_id = $1 AND event_date >= DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '5 months'
        GROUP BY DATE_TRUNC('month', event_date)
        ORDER BY month_date ASC
      `, [adminId]),
      client.query(`
        SELECT tag_number AS cow_tag, expected_delivery_date,
          (expected_delivery_date - CURRENT_DATE) AS days_remaining
        FROM cows
        WHERE admin_id = $1 AND is_active = true AND pregnancy_confirmed = TRUE
          AND expected_delivery_date IS NOT NULL AND expected_delivery_date >= CURRENT_DATE
        ORDER BY expected_delivery_date ASC LIMIT 10
      `, [adminId]),
      client.query(`
        SELECT rr.id, rr.record_type, rr.event_date,
          c.tag_number AS cow_tag,
          rr.preg_result, rr.technician, rr.calving_ease,
          rr.calf_sex, rr.calf_alive, rr.heat_intensity, rr.notes
        FROM reproduction_records rr
        LEFT JOIN cows c ON rr.cow_id = c.id
        WHERE rr.admin_id = $1 ${extraCondition}
        ORDER BY rr.event_date DESC LIMIT 50
      `, params),
    ]);

    const s  = summaryRes.rows[0];
    const c  = conceptionRes.rows[0];
    const cr = c.total_checks > 0 ? parseFloat((c.positive / c.total_checks * 100).toFixed(1)) : 0;

    res.json({
      summary: {
        total_services:        parseInt(s.total_services)       || 0,
        total_ai:              parseInt(s.total_ai)             || 0,
        total_calvings:        parseInt(s.total_calvings)       || 0,
        total_heats:           parseInt(s.total_heats)          || 0,
        pregnancies_confirmed: parseInt(s.pregnancies_confirmed)|| 0,
        conception_rate:       cr,
        avg_days_open:         parseInt(daysOpenRes.rows[0]?.avg_days_open) || 0,
      },
      monthly_events:   monthlyRes.rows,
      upcoming_calvings: upcomingRes.rows,
      data: eventsRes.rows,
    });
  } catch (err) {
    console.error("Reproduction Report Error:", err);
    res.status(500).json({ error: "Reproduction report failed" });
  } finally {
    if (client) client.release();
  }
});

// ═══════════════════════════════════════════════════════════════════════════════
// OCR — Extract cattle fields from uploaded PDF or image (free, no AI required)
// npm install multer pdf-parse tesseract.js
// ═══════════════════════════════════════════════════════════════════════════════

let _multer, _pdfParse, _Tesseract;
try { _multer    = require('multer');     } catch(e) { console.warn('[OCR] multer not installed'); }
try { _pdfParse  = require('pdf-parse'); } catch(e) { console.warn('[OCR] pdf-parse not installed'); }
try { _Tesseract = require('tesseract.js'); } catch(e) { console.warn('[OCR] tesseract.js not installed'); }

// ── helpers ─────────────────────────────────────────────────────────────────

function _ocrNormalizeDate(s) {
  if (!s) return null;
  const months = { jan:1,feb:2,mar:3,apr:4,may:5,jun:6,jul:7,aug:8,sep:9,oct:10,nov:11,dec:12 };
  // "12 Jan 2023" / "12-Jan-2023"
  const wordM = s.match(/(\d{1,2})\s*[-\s]+([A-Za-z]{3,9})\s*[-\s]+(\d{4})/);
  if (wordM) {
    const m = months[wordM[2].toLowerCase().slice(0,3)];
    if (m) return `${String(wordM[1]).padStart(2,'0')}/${String(m).padStart(2,'0')}/${wordM[3]}`;
  }
  // DD/MM/YYYY or DD-MM-YYYY or DD.MM.YYYY
  const dmy = s.match(/(\d{1,2})[\/\-.](\d{1,2})[\/\-.](\d{4})/);
  if (dmy) {
    const [,d,m,y] = dmy;
    if (+d>=1 && +d<=31 && +m>=1 && +m<=12 && +y>=1950 && +y<=2035)
      return `${d.padStart(2,'0')}/${m.padStart(2,'0')}/${y}`;
  }
  // YYYY/MM/DD
  const ymd = s.match(/(\d{4})[\/\-.](\d{1,2})[\/\-.](\d{1,2})/);
  if (ymd) {
    const [,y,m,d] = ymd;
    if (+d>=1 && +d<=31 && +m>=1 && +m<=12 && +y>=1950 && +y<=2035)
      return `${d.padStart(2,'0')}/${m.padStart(2,'0')}/${y}`;
  }
  return null;
}

function _ocrExtractPhone(text) {
  const m =
    text.match(/(?:\+91|91)[\s\-]?([6-9]\d{9})/) ||
    text.match(/(?:ph|phone|mob(?:ile)?|contact|cell)\s*[:\-#]?\s*(\+?91[\s\-]?)?([6-9]\d{9})/i) ||
    text.match(/\b([6-9]\d{9})\b/);
  if (!m) return null;
  return (m[2] || m[1]).replace(/\D/g,'');
}

function _ocrExtractBreed(tl) {
  const map = [
    { name:'Holstein Friesian', keys:['holstein friesian','holstein','friesian','h.f.','hf breed','hf cross','h f'] },
    { name:'Jersey',            keys:['jersey'] },
    { name:'Brown Swiss',       keys:['brown swiss'] },
    { name:'Guernsey',          keys:['guernsey'] },
    { name:'Ayrshire',          keys:['ayrshire'] },
    { name:'Sahiwal',           keys:['sahiwal'] },
    { name:'Gir',               keys:['gir cow','gir breed','gyr','\bgir\b'] },
    { name:'Red Sindhi',        keys:['red sindhi','sindhi'] },
    { name:'Crossbred',         keys:['crossbred','cross bred','cross-bred','mixed breed','mixed'] },
  ];
  for (const b of map) {
    for (const k of b.keys) {
      if (new RegExp(k,'i').test(tl)) return b.name;
    }
  }
  return null;
}

function _ocrExtractDate(text, ...labels) {
  for (const label of labels) {
    // separator allows parens/brackets between label and value e.g. "D.O.B) :" or "Date of Birth (D.O.B) :"
    const re = new RegExp(
      `(?:${label})[^A-Za-z0-9\\n]{0,12}([\\d]{1,2}[\\s\\-\\/\\.][\\w]{1,9}[\\s\\-\\/\\.][\\d]{2,4})`, 'i');
    const m = text.match(re);
    if (m && m[1]) { const d = _ocrNormalizeDate(m[1]); if (d) return d; }
  }
  return null;
}

function _ocrCowFields(text) {
  const tl = text.toLowerCase();
  const r  = {};

  // TAG NUMBER — handles "Ear Tag No :", "Tag No :", "Tag :", "Ear Tag :"
  for (const p of [
    /(?:ear[\s\-]*tag(?:[\s\-]*no\.?)?|tag[\s\-]*(?:no\.?|number|#|id)|cattle[\s\-]*id|animal[\s\-]*id|id[\s\-]*no\.?)[^A-Za-z0-9\n]{0,8}([A-Z0-9][A-Z0-9\-\/]{2,19})/i,
    /\bTAG\s*[:\-#]\s*([A-Z0-9][A-Z0-9\-\/]{2,19})\b/i,
    /^[Tt]ag\s*[:\-]\s*([A-Z0-9][A-Z0-9\-\/]+)/m,
  ]) {
    const m = text.match(p);
    if (m?.[1]?.length >= 3) { r.tag_number = m[1].trim().toUpperCase(); break; }
  }

  // SERIAL NUMBER
  const sn = text.match(/(?:serial[\s\-]*(?:no\.?|number|#)|s\.?no\.?|reg(?:istration)?[\s\-]*(?:no\.?|number))\s*[:\-\s]+([A-Z0-9][A-Z0-9\-\/]{0,29})/i);
  if (sn?.[1]) r.serial_number = sn[1].trim();

  // BREED
  r.breed = _ocrExtractBreed(tl);

  // AGE
  const ageY = text.match(/(?:age\s*[:\-]?\s*)(\d+)\s*(?:years?|yrs?)/i);
  if (ageY) r.age = `${ageY[1]} years`;
  else {
    const ageM = text.match(/(?:age\s*[:\-]?\s*)(\d+)\s*months?/i);
    if (ageM) r.age = `${ageM[1]} months`;
  }

  // BIRTH DATE
  r.birth_date = _ocrExtractDate(text,
    'd\\.?o\\.?b\\.?','date\\s*of\\s*birth','born\\s*(?:on)?','birth\\s*date','calved\\s*on','calving\\s*date');

  // PURCHASE DATE — labeled first, then plain "Date:"
  r.purchase_date = _ocrExtractDate(text,
    'date\\s*of\\s*purchase','purchase\\s*date','invoice\\s*date','bill\\s*date','bought\\s*on');
  if (!r.purchase_date) {
    const pd = text.match(/\bdate\s*[:\-]\s*(\d{1,2}[\-\/\.]\d{1,2}[\-\/\.]\d{4})/i);
    if (pd?.[1]) r.purchase_date = _ocrNormalizeDate(pd[1]);
  }

  // SELLER NAME
  const sellerM = text.match(
    /(?:seller|vendor|sold\s*by|purchased\s*from|owner|farmer|name\s*of\s*(?:seller|vendor)|transferor)\s*[:\-\s]+([A-Za-z][A-Za-z\s\.]{2,49})/i);
  if (sellerM?.[1]) {
    r.seller_name = sellerM[1].trim()
      .split('\n')[0]
      .replace(/\s*(address|phone|mob|contact|signature|date|place|village|invoice|purchase|mode|payment)\s*.*$/i,'').trim()
      .replace(/\s+/g,' ').slice(0,60);
  }

  // SELLER CONTACT
  r.seller_contact = _ocrExtractPhone(text);

  // PURCHASE AREA
  const areaM = text.match(
    /(?:village|town|city|place|taluk|district|location|address|purchased?\s*from|bought\s*from)\s*[:\-\s]+([A-Za-z][A-Za-z\s\-\,\.]{2,79})/i);
  if (areaM?.[1]) {
    r.purchase_area = areaM[1].trim()
      .split('\n')[0]
      // strip known label keywords that get merged with no space (e.g. "IndiaAddress :")
      .replace(/(?:address|phone|mob|contact|mode|payment|seller|invoice)\s*:.*$/i,'').trim()
      // strip any remaining "Word :" pattern
      .replace(/\s+[A-Za-z][A-Za-z\s]*\s*:\s*.*$/,'').trim()
      .replace(/\s+/g,' ').slice(0,100);
  }

  // LACTATION COUNT
  const lacM = text.match(/(?:lactation|parity|l\/c|no\.?\s*of\s*lactations?|calving\s*no\.?)\s*[:\-\s]+(\d{1,2})/i);
  if (lacM?.[1]) r.lactation_count = lacM[1];

  // STATUS inference
  const statusMap = {
    Lactating: ['lactating','milking','in milk','giving milk','milk yield','daily production'],
    Pregnant:  ['pregnant','in-calf','gestation','gestating','confirmed pregnant'],
    Dry:       ['dry cow','dry period','non-milking','not milking'],
    Sick:      ['sick','ill','diseased','under treatment'],
    Open:      ['open cow','not pregnant','open cattle'],
  };
  for (const [s,ks] of Object.entries(statusMap)) {
    if (ks.some(k => tl.includes(k))) { r.status = s; break; }
  }
  // PREGNANCY MONTH (only when status=Pregnant)
  if (r.status === 'Pregnant') {
    const pmM = text.match(/(?:gestation|preg\.?\s*month|month\s*of\s*preg(?:nancy)?|pregnant\s*(?:for)?)\s*[:\-\s]+(\d)/i);
    if (pmM) {
      const pm = parseInt(pmM[1]);
      if (pm >= 1 && pm <= 9) r.pregnancy_month = `${pm} Month${pm>1?'s':''}`;
    }
  }

  // INSURANCE
  r.insurance_purchase_date = _ocrExtractDate(text,
    'policy\\s*date','insurance\\s*date','insured\\s*(?:from|date)','from\\s*date','policy\\s*from');
  r.insurance_expiry_date = _ocrExtractDate(text,
    'expiry\\s*date','valid\\s*(?:till|upto|until|to)','expires?\\s*on','policy\\s*(?:expiry|end)');

  const cvM = text.match(/(?:sum\s*insured|covered?\s*value|claim\s*value|insurance\s*value|market\s*value)\s*[:\-\s₹Rs.]+(\d[\d,\.]+)/i);
  if (cvM?.[1]) r.claim_value = cvM[1].replace(/,/g,'');

  const pvM = text.match(/(?:annual\s*premium|premium\s*(?:amount|paid|:)|premium)\s*[:\-\s₹Rs.]+(\d[\d,\.]+)/i);
  if (pvM?.[1]) r.premium_value = pvM[1].replace(/,/g,'');

  // Remove nulls
  return Object.fromEntries(Object.entries(r).filter(([,v]) => v != null && v !== ''));
}

function _ocrCalfFields(text) {
  const tl = text.toLowerCase();
  const r  = {};

  // TAG NUMBER
  for (const p of [
    /(?:ear[\s\-]*tag|tag[\s\-]*(?:no\.?|number|#)|calf[\s\-]*id|id[\s\-]*no\.?)\s*[:\-\s#]+([A-Z0-9][A-Z0-9\-\/]{1,19})/i,
    /\bTAG\s*[:\-#]\s*([A-Z0-9][A-Z0-9\-\/]{1,19})\b/i,
  ]) {
    const m = text.match(p);
    if (m?.[1]?.length >= 2) { r.tag_number = m[1].trim().toUpperCase(); break; }
  }

  // SERIAL
  const sn = text.match(/(?:serial[\s\-]*(?:no\.?|number)|s\.?no\.?)\s*[:\-\s]+([A-Z0-9][A-Z0-9\-\/]{0,29})/i);
  if (sn?.[1]) r.serial_number = sn[1].trim();

  // BREED
  r.breed = _ocrExtractBreed(tl);

  // GENDER
  if (/\b(?:male|bull\s*calf|he[\s\-]calf)\b/i.test(text)) r.gender = 'Male';
  else if (/\b(?:female|heifer[\s\-]?calf|heifer|she[\s\-]calf)\b/i.test(text)) r.gender = 'Female';

  // BIRTH DATE
  r.birth_date = _ocrExtractDate(text,
    'd\\.?o\\.?b\\.?','date\\s*of\\s*birth','born\\s*(?:on)?','birth\\s*date');

  // DAM TAG (mother)
  const damM = text.match(
    /(?:dam\s*(?:tag|no\.?|id)|mother\s*(?:tag|no\.?|id|cow)|cow\s*(?:tag|no\.?)|parent\s*(?:tag|cow))\s*[:\-\s]+([A-Z0-9][A-Z0-9\-\/]{1,19})/i);
  if (damM?.[1]) r.dam_tag = damM[1].trim().toUpperCase();

  return Object.fromEntries(Object.entries(r).filter(([,v]) => v != null && v !== ''));
}

// ── Vaccination batch label ────────────────────────────────────────────────
function _ocrVaccinationLabel(text) {
  const r = {};
  const vn = text.match(/(?:vaccine\s*name|product\s*name|trade\s*name|brand\s*name|name\s*of\s*vaccine|vaccine)\s*[:\-\s]+([A-Za-z][^\n\r]{2,60})/i);
  if (vn?.[1]) r.vaccine_name = vn[1].trim().replace(/\s{2,}/g,' ').substring(0,60);

  const dis = text.match(/(?:disease|indicated\s*for|against|protects?\s*against|for\s*(?:control|prevention)\s*of|target\s*disease|disease\s*covered|diseases?\s*protected)\s*[:\-\s]+([A-Za-z][^\n\r]{2,80})/i);
  if (dis?.[1]) r.disease = dis[1].trim().replace(/\s{2,}/g,' ').substring(0,80);

  const mfr = text.match(/(?:manufactured\s*by|manufacturer|mfr\.?|producer|produced\s*by|made\s*by|marketed\s*by)\s*[:\-\s]+([A-Za-z][^\n\r]{2,60})/i);
  if (mfr?.[1]) r.manufacturer = mfr[1].trim().replace(/\s{2,}/g,' ').substring(0,60);

  const bn = text.match(/(?:batch\s*(?:no\.?|number|#)|lot\s*(?:no\.?|number|#|code)|b\.?\s*no\.?|b\/no\.?)\s*[:\-\s#]+([A-Z0-9][A-Z0-9\-\/]{1,29})/i);
  if (bn?.[1]) r.batch_number = bn[1].trim();

  const ds = text.match(/(?:dose|dosage|dose\s*(?:per\s*animal|per\s*head|volume)|single\s*dose|recommended\s*dose)\s*[:\-\s]+([0-9][^\n\r]{0,40})/i);
  if (ds?.[1]) r.dosage = ds[1].trim().split(/\s{2,}/)[0].substring(0,40);

  r.expiry_date = _ocrExtractDate(text,
    'exp(?:iry)?(?:\\.\\s*date)?', 'use\\s*before', 'best\\s*before',
    'valid\\s*(?:till|until|through|upto)', 'expiration\\s*date', 'exp\\.?\\s*dt\\.?');

  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Milk collection slip / bulk tank report ────────────────────────────────
function _ocrMilkSlip(text) {
  const r = {};
  r.date = _ocrExtractDate(text, 'date', 'dt\\.?', 'collection\\s*date', 'slip\\s*date');

  const vol = text.match(/(?:qty|quantity|volume|milk|litres?|liters?|kg|kgs)\s*[:\-\s]+([0-9]+(?:\.[0-9]{1,3})?)/i);
  if (vol?.[1]) r.volume_liters = vol[1];

  const fat = text.match(/(?:fat|f\.?a\.?t\.?|fat\s*%?)\s*[:\-\s%]+([0-9]+(?:\.[0-9]{1,2})?)/i);
  if (fat?.[1]) r.fat_pct = fat[1];

  const snf = text.match(/(?:snf|s\.n\.f\.?|total\s*solids?|protein\s*%?)\s*[:\-\s%]+([0-9]+(?:\.[0-9]{1,2})?)/i);
  if (snf?.[1]) r.snf_pct = snf[1];

  const scc = text.match(/(?:scc|somatic\s*cell\s*count|cell\s*count)\s*[:\-\s]+([0-9]+(?:,[0-9]+)*)/i);
  if (scc?.[1]) r.scc = scc[1].replace(/,/g,'');

  const amt = text.match(/(?:amount|total|net\s*payment|payment|payable)\s*[:\-\s₹Rs.]+([0-9,]+(?:\.[0-9]{1,2})?)/i);
  if (amt?.[1]) r.amount = amt[1].replace(/,/g,'');

  const temp = text.match(/(?:temp(?:erature)?|°c|celsius)\s*[:\-\s]+([0-9]+(?:\.[0-9]{1,1})?)/i);
  if (temp?.[1]) r.temperature_c = temp[1];

  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── AI / insemination slip ─────────────────────────────────────────────────
function _ocrInsemination(text) {
  const r = {};
  for (const p of [
    /(?:cow\s*tag|animal\s*tag|ear\s*tag|tag\s*(?:no\.?|number|#)|animal\s*id)\s*[:\-\s#]+([A-Z0-9][A-Z0-9\-\/]{1,19})/i,
    /\bTAG\s*[:\-#]\s*([A-Z0-9][A-Z0-9\-\/]{1,19})\b/i,
  ]) {
    const m = text.match(p);
    if (m?.[1]?.length >= 3) { r.cow_tag = m[1].trim().toUpperCase(); break; }
  }

  const bull = text.match(/(?:bull|sire|semen\s*(?:lot|batch|id|no\.?)|straw\s*(?:no\.?|id|code)|bull\s*(?:id|no\.?|code)|ai\s*no\.?)\s*[:\-\s#]+([A-Za-z0-9][A-Za-z0-9\-\/\s]{1,29})/i);
  if (bull?.[1]) r.bull_semen = bull[1].trim().replace(/\s+/g,' ').split('\n')[0];

  r.insemination_date = _ocrExtractDate(text,
    'date', 'ai\\s*date', 'service\\s*date', 'date\\s*of\\s*(?:ai|service|insemination)', 'bred\\s*date');

  const tech = text.match(/(?:technician|ai\s*tech(?:nician)?|inseminator|performed\s*by|done\s*by|service\s*by)\s*[:\-\s]+([A-Za-z][A-Za-z\s\.]{2,40})/i);
  if (tech?.[1]) r.technician = tech[1].trim().split('\n')[0].trim();

  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Animal movement certificate ────────────────────────────────────────────
function _ocrMovement(text) {
  const r = {};
  for (const p of [
    /(?:animal\s*tag|ear\s*tag|tag\s*(?:no\.?|number|#)|animal\s*id|livestock\s*id)\s*[:\-\s#]+([A-Z0-9][A-Z0-9\-\/]{1,19})/i,
    /\bTAG\s*[:\-#]\s*([A-Z0-9][A-Z0-9\-\/]{1,19})\b/i,
  ]) {
    const m = text.match(p);
    if (m?.[1]?.length >= 3) { r.animal_tag = m[1].trim().toUpperCase(); break; }
  }

  const from = text.match(/(?:^from|origin|dispatched\s*from|source\s*farm|consignor(?:\s*address)?|purchased?\s*from|moved?\s*from)\s*[:\-\s]+([A-Za-z][^\n\r]{2,60})/im);
  if (from?.[1]) r.from_location = from[1].trim().replace(/\s{2,}/g,' ').substring(0,60);

  const to = text.match(/(?:^to(?:\s*farm|\s*address)?|destination|dispatched\s*to|consignee(?:\s*address)?|delivered\s*to|moved?\s*to)\s*[:\-\s]+([A-Za-z][^\n\r]{2,60})/im);
  if (to?.[1]) r.to_location = to[1].trim().replace(/\s{2,}/g,' ').substring(0,60);

  r.movement_date = _ocrExtractDate(text,
    'date', 'movement\\s*date', 'transfer\\s*date', 'dispatch\\s*date', 'transit\\s*date');

  const party = text.match(/(?:buyer|seller|owner|consignee|consignor|party\s*name|purchaser)\s*(?:name)?\s*[:\-\s]+([A-Za-z][A-Za-z\s\.]{2,50})/i);
  if (party?.[1]) r.counterparty_name = party[1].trim().split('\n')[0].trim();

  const ref = text.match(/(?:form\s*no\.?|cert(?:ificate)?\s*no\.?|reference\s*(?:no\.?|#)|permit\s*no\.?|doc(?:ument)?\s*(?:no\.?|#)|reg\s*no\.?)\s*[:\-\s]+([A-Z0-9][A-Z0-9\-\/]{1,29})/i);
  if (ref?.[1]) r.reference_number = ref[1].trim();

  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Vet visit invoice / bill ──────────────────────────────────────────────
function _ocrVetVisit(text) {
  const r = {};

  const vet = text.match(/(?:vet(?:erinarian)?(?:\s*name)?|doctor|dr\.?|veterinary\s*officer|v\.?o\.?|consultant|clinician)\s*[:\-\s]+([A-Za-z][^\n\r]{2,50})/i);
  if (vet?.[1]) r.vet_name = vet[1].trim().split('\n')[0].trim().substring(0, 50);

  const phone = text.match(/(?:(?:mob(?:ile)?|tel(?:ephone)?|ph(?:one)?|contact|cell|whatsapp)\s*[:\-\s]*)?(\+?(?:91[\s\-]?)?[6-9]\d{9}|\+?[1-9]\d{6,14})/i);
  if (phone?.[1]) r.vet_phone = phone[1].replace(/\s/g,'').trim();

  const datePatterns = [
    /(?:date\s*of\s*visit|visit\s*date|invoice\s*date|bill\s*date|dated?)\s*[:\-\s]+(\d{1,2}[\/\-\.]\d{1,2}[\/\-\.]\d{2,4})/i,
    /(\d{1,2}[\/\-\.]\d{1,2}[\/\-\.]\d{2,4})/,
  ];
  for (const p of datePatterns) {
    const m = text.match(p);
    if (m?.[1]) { r.visit_date = m[1].replace(/[.\-]/g, '/').trim(); break; }
  }

  const purpose = text.match(/(?:purpose|reason|chief\s*complaint|diagnosis|condition|ailment|visit\s*reason|presenting\s*complaint)\s*[:\-\s]+([A-Za-z][^\n\r]{3,100})/i);
  if (purpose?.[1]) r.purpose = purpose[1].trim().replace(/\s{2,}/g, ' ').substring(0, 100);

  const cost = text.match(/(?:total|amount|fees?|charges?|consultation|bill\s*amount|grand\s*total)\s*[:\-₹$€£\s]+([0-9,]+(?:\.[0-9]{1,2})?)/i);
  if (cost?.[1]) r.cost = cost[1].replace(/,/g, '').trim();

  const rx = text.match(/(?:rx|prescription|medicines?\s*prescribed|treatment|advised)\s*[:\-\s]*([A-Za-z][^\n\r]{5,200})/i);
  if (rx?.[1]) r.prescription_text = rx[1].trim().replace(/\s{2,}/g, ' ').substring(0, 200);

  const followUp = text.match(/(?:follow[\s\-]?up|next\s*visit|review\s*(?:date|on)?|revisit)\s*[:\-\s]+(\d{1,2}[\/\-\.]\d{1,2}[\/\-\.]\d{2,4})/i);
  if (followUp?.[1]) r.follow_up_date = followUp[1].replace(/[.\-]/g, '/').trim();

  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Vet prescription / treatment record ──────────────────────────────────
function _ocrVetPrescription(text) {
  const r = {};
  const med = text.match(/(?:drug|medicine|medication|rx|prescription|tab(?:let)?|inj(?:ection)?|antibiotic|treatment)\s*[:\-\s]+([A-Za-z][^\n\r]{2,60})/i);
  if (med?.[1]) r.medication_name = med[1].trim().replace(/\s{2,}/g,' ').substring(0,60);

  const diag = text.match(/(?:diagnosis|condition|disease|ailment|complaint|chief\s*complaint|dx|assessment|problem)\s*[:\-\s]+([A-Za-z][^\n\r]{3,80})/i);
  if (diag?.[1]) r.diagnosis = diag[1].trim().replace(/\s{2,}/g,' ').substring(0,80);

  const vet = text.match(/(?:vet(?:erinarian)?(?:\s*name)?|doctor|dr\.?|veterinary\s*officer|v\.?o\.?)\s*[:\-\s]+([A-Za-z][^\n\r]{2,50})/i);
  if (vet?.[1]) r.vet_name = vet[1].trim().split('\n')[0].trim().substring(0,50);

  const batch = text.match(/(?:batch\s*(?:no\.?|#|number)|lot\s*(?:no\.?|#)|b\.?\s*no\.?|reg(?:\.|istration)?\s*no\.?)\s*[:\-\s]+([A-Z0-9][A-Z0-9\-\/]{1,20})/i);
  if (batch?.[1]) r.batch_number = batch[1].trim();

  const cost = text.match(/(?:total|amount|cost|charges?|fees?|bill)\s*[:\-₹$€£\s]+([0-9]+(?:\.[0-9]{1,2})?)/i);
  if (cost?.[1]) r.cost = cost[1].trim();

  const wd = text.match(/(?:withdrawal\s*(?:period|days?|time)|milk\s*withhold(?:ing)?|meat\s*withhold(?:ing)?)\s*[:\-\s]+([0-9]{1,3})/i);
  if (wd?.[1]) r.withdrawal_days = wd[1].trim();

  const dose = text.match(/(?:dose|dosage)\s*[:\-\s]+([0-9]+(?:\.[0-9]{1,2})?\s*(?:ml|mg|g|cc|IU))/i);
  if (dose?.[1]) r.dosage = dose[1].trim();

  const typeMap = {
    'antibiotic': 'Antibiotic', 'anti-inflam': 'Anti-inflammatory', 'nsaid': 'Anti-inflammatory',
    'dewormer': 'Dewormer', 'anthelmintic': 'Dewormer', 'vitamin': 'Vitamins',
    'mineral': 'Minerals', 'electrolyte': 'Electrolytes', 'pain': 'Pain Relief',
    'topical': 'Topical Ointment', 'vaccine': 'Vaccine', 'hormone': 'Hormone Therapy',
    'antiparasitic': 'Antiparasitic', 'antifungal': 'Antifungal', 'probiotic': 'Probiotic',
  };
  for (const [k, v] of Object.entries(typeMap)) {
    if (text.toLowerCase().includes(k)) { r.treatment_type = v; break; }
  }

  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Feed / medicine purchase bill ─────────────────────────────────────────
function _ocrFeedBill(text) {
  const r = {};
  const item = text.match(/(?:item\s*(?:name)?|product\s*(?:name)?|description|particular|material|commodity)\s*[:\-\s]+([A-Za-z][^\n\r]{2,50})/i);
  if (item?.[1]) r.item_name = item[1].trim().replace(/\s{2,}/g,' ').substring(0,50);

  const qty = text.match(/(?:qty|quantity|bags?|weight|kgs?|kilograms?|units?|pieces?)\s*[:\-\s]+([0-9]+(?:\.[0-9]{1,3})?)/i);
  if (qty?.[1]) r.quantity = qty[1];

  const unitM = text.match(/\b([0-9]+(?:\.[0-9]+)?\s*(?:kg|bags?|litres?|liters?|units?|tons?|mt|doses?))\b/i);
  if (unitM) {
    const u = unitM[1].toLowerCase();
    if (/bag/.test(u))  r.unit = 'bags';
    else if (/kg|kilo|ton|mt/.test(u)) r.unit = 'kg';
    else if (/litre|liter/.test(u)) r.unit = 'L';
    else if (/dose/.test(u)) r.unit = 'doses';
    else r.unit = 'units';
  }

  const rate = text.match(/(?:rate|unit\s*price|price\s*(?:per\s*)?(?:unit|bag|kg)|per\s*(?:bag|kg|unit)|unit\s*cost)\s*[:\-\s₹Rs.]+([0-9,]+(?:\.[0-9]{1,2})?)/i);
  if (rate?.[1]) r.cost_per_unit = rate[1].replace(/,/g,'');

  const total = text.match(/(?:total\s*(?:amount|cost)?|grand\s*total|bill\s*amount|net\s*amount|amount\s*(?:payable|due)?|invoice\s*total)\s*[:\-\s₹Rs.]+([0-9,]+(?:\.[0-9]{1,2})?)/i);
  if (total?.[1]) r.total_amount = total[1].replace(/,/g,'');

  r.purchase_date = _ocrExtractDate(text,
    'date', 'bill\\s*date', 'invoice\\s*date', 'purchase\\s*date', 'order\\s*date');

  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Finance receipt / invoice ─────────────────────────────────────────────
function _ocrReceipt(text) {
  const r = {};
  const tl = text.toLowerCase();
  const total = text.match(/(?:total\s*(?:amount|cost)?|grand\s*total|bill\s*amount|net\s*amount|amount\s*(?:payable|due)?|invoice\s*total)\s*[:\-\s₹Rs.]*([0-9,]+(?:\.[0-9]{1,2})?)/i);
  if (total?.[1]) r.amount = total[1].replace(/,/g,'');
  else {
    const rs = text.match(/[₹Rs.]+\s*([0-9,]+(?:\.[0-9]{1,2})?)/);
    if (rs?.[1]) r.amount = rs[1].replace(/,/g,'');
  }
  r.date = _ocrExtractDate(text, 'date', 'bill\\s*date', 'invoice\\s*date', 'purchase\\s*date', 'dt\\.?', 'transaction\\s*date');
  const vendor = text.match(/(?:vendor|supplier|from|shop|store|sold\s*by|company|firm)\s*[:\-\s]+([A-Za-z][^\n\r]{2,50})/i);
  if (vendor?.[1]) r.vendor = vendor[1].trim().replace(/\s{2,}/g,' ').substring(0,50);
  if (/feed|fodder|silage|hay|bran|maize|soya|wheat|cattle\s*feed/.test(tl)) r.category = 'feed';
  else if (/vet|medicine|drug|injection|antibiotic|vaccine|pharma/.test(tl)) r.category = 'vet_medicine';
  else if (/fuel|diesel|petrol/.test(tl)) r.category = 'fuel';
  else if (/labour|labor|wages|worker/.test(tl)) r.category = 'labour';
  else if (/milk|dairy/.test(tl)) r.category = 'milk_sales';
  const inv = text.match(/(?:invoice\s*(?:no\.?|number|#)|bill\s*no\.?|receipt\s*no\.?|ref\.?\s*no\.?)\s*[:\-\s#]+([A-Z0-9][A-Z0-9\-\/]{1,20})/i);
  if (inv?.[1]) r.description = 'Invoice: ' + inv[1].trim();
  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Mastitis CMT / SCC lab report ──────────────────────────────────────────
function _ocrMastitis(text) {
  const r = {};
  const tl = text.toLowerCase();
  r.detection_date = _ocrExtractDate(text, 'date', 'test\\s*date', 'sample\\s*date', 'collection\\s*date');
  const scc = text.match(/(?:scc|somatic\s*cell\s*count)\s*[:\-\s]+([0-9,]+)/i);
  if (scc?.[1]) {
    const val = parseInt(scc[1].replace(/,/g,''));
    r.scc_count = scc[1].replace(/,/g,'');
    if (val >= 1000) r.severity = 'severe';
    else if (val >= 400) r.severity = 'moderate';
    else r.severity = 'subclinical';
    r.detection_method = 'SCC';
  }
  if (/cmt|california\s*mastitis\s*test/.test(tl)) {
    r.detection_method = 'CMT';
    const grade = text.match(/(?:cmt\s*(?:result|grade|score)|grade|result)\s*[:\-\s]+([+]+|trace|negative|positive|\d)/i);
    if (grade?.[1]) {
      const g = grade[1];
      if (/\+\+\+|3/.test(g)) r.severity = 'severe';
      else if (/\+\+|2/.test(g)) r.severity = 'moderate';
      else if (/\+|1|trace/i.test(g)) r.severity = 'subclinical';
    }
  }
  const quarters = [];
  if (/\blf\b|left\s*front/.test(tl)) quarters.push('LF');
  if (/\blr\b|left\s*rear/.test(tl)) quarters.push('LR');
  if (/\brf\b|right\s*front/.test(tl)) quarters.push('RF');
  if (/\brr\b|right\s*rear/.test(tl)) quarters.push('RR');
  if (quarters.length) r.quarters_affected = quarters.join(',');
  for (const p of [
    /(?:animal\s*tag|ear\s*tag|tag\s*(?:no\.?|number|#)|cow\s*id)\s*[:\-\s#]+([A-Z0-9][A-Z0-9\-\/]{1,19})/i,
  ]) { const m = text.match(p); if (m?.[1]) { r.cow_tag = m[1].trim(); break; } }
  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Pregnancy / ultrasound scan report ───────────────────────────────────────
function _ocrPregnancyScan(text) {
  const r = {};
  const tl = text.toLowerCase();
  r.scan_date = _ocrExtractDate(text, 'date', 'scan\\s*date', 'examination\\s*date', 'exam\\s*date', 'report\\s*date');
  if (/pregnant|positive|gravid|foetus|fetus|gestation|conceptus/.test(tl)) r.result = 'pregnant';
  else if (/open|not\s*pregnant|negative|empty|non[\s-]?pregnant/.test(tl)) r.result = 'open';
  else if (/repeat|repeat\s*breed/.test(tl)) r.result = 'repeat';
  if (/ultrasound|ultra\s*sound|usg|sonography/.test(tl)) r.method = 'ultrasound';
  else if (/rectal\s*palp|palpation/.test(tl)) r.method = 'rectal';
  else if (/blood\s*test|progesterone/.test(tl)) r.method = 'blood_test';
  const gestW = text.match(/(?:gestation|pregnant\s*for)\s*[:\-\s]+([0-9]+)\s*(?:weeks?|wks?)/i);
  if (gestW?.[1]) r.gestation_weeks = gestW[1];
  else {
    const gestD = text.match(/(?:gestation|days?\s*(?:pregnant|post\s*ai))\s*[:\-\s]+([0-9]+)\s*(?:days?|d)\b/i);
    if (gestD?.[1]) r.gestation_weeks = String(Math.round(parseInt(gestD[1]) / 7));
  }
  const ct = text.match(/(?:animal\s*tag|ear\s*tag|tag\s*(?:no\.?|number|#)|cow\s*id)\s*[:\-\s#]+([A-Z0-9][A-Z0-9\-\/]{1,19})/i);
  if (ct?.[1]) r.cow_tag = ct[1].trim();
  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── Semen delivery certificate ────────────────────────────────────────────
function _ocrSemenCert(text) {
  const r = {};
  const tl = text.toLowerCase();
  const batch = text.match(/(?:batch\s*(?:no\.?|number|#)|lot\s*(?:no\.?|number)|container\s*no\.?|canister\s*no\.?)\s*[:\-\s#]+([A-Z0-9][A-Z0-9\-\/]{1,20})/i);
  if (batch?.[1]) r.batch_number = batch[1].trim();
  const supplier = text.match(/(?:supplier|vendor|from|manufactured\s*by|produced\s*by|sold\s*by|company|firm)\s*[:\-\s]+([A-Za-z][^\n\r]{2,50})/i);
  if (supplier?.[1]) r.supplier = supplier[1].trim().replace(/\s{2,}/g,' ').substring(0,50);
  const straws = text.match(/(?:straw\s*(?:count|no\.?|qty|quantity)|number\s*of\s*straws?|straws?\s*delivered|straws?\s*[:\-\s]+)([0-9]+)/i);
  if (straws?.[1]) r.straw_count = straws[1];
  const cost = text.match(/(?:cost\s*(?:per\s*straw|\/\s*straw)|price\s*(?:per\s*straw|\/\s*straw)|rate\s*(?:per\s*straw)?|unit\s*price)\s*[:\-\s₹Rs.]+([0-9,]+(?:\.[0-9]{1,2})?)/i);
  if (cost?.[1]) r.cost_per_straw = cost[1].replace(/,/g,'');
  r.purchase_date = _ocrExtractDate(text, 'date', 'delivery\\s*date', 'purchase\\s*date', 'invoice\\s*date', 'dispatch\\s*date');
  const bull = text.match(/(?:bull\s*(?:name|id)?|sire\s*(?:name)?|donor\s*(?:bull)?)\s*[:\-\s]+([A-Za-z][^\n\r]{2,40})/i);
  if (bull?.[1]) r.bull_name = bull[1].trim().replace(/\s{2,}/g,' ').substring(0,40);
  r.breed = _ocrExtractBreed(tl);
  return Object.fromEntries(Object.entries(r).filter(([,v]) => v));
}

// ── endpoint ────────────────────────────────────────────────────────────────

if (_multer) {
  const _ocrUpload = _multer({
    storage: _multer.memoryStorage(),
    limits: { fileSize: 15 * 1024 * 1024 },
    fileFilter: (_req, file, cb) => {
      const ok = ['image/jpeg','image/png','image/jpg','image/webp','application/pdf'];
      ok.includes(file.mimetype) ? cb(null, true) : cb(new Error('Unsupported type. Use PDF, JPG, PNG, or WEBP.'));
    },
  });

  app.post('/api/ocr/extract', verifyToken, _ocrUpload.single('file'), async (req, res) => {
    const file = req.file;
    if (!file) return res.status(400).json({ success: false, message: 'No file uploaded.' });

    const type = (req.query.type || 'cow').toLowerCase();

    try {
      let rawText = '';
      let method  = '';

      // ── PDF path ──────────────────────────────────────────────────────────
      if (file.mimetype === 'application/pdf') {
        if (!_pdfParse) return res.status(503).json({ success: false, message: 'pdf-parse not installed on server.' });
        let data;
        try { data = await _pdfParse(file.buffer); } catch(e) { return res.status(422).json({ success: false, message: 'Could not read PDF: ' + e.message }); }
        rawText = data.text || '';
        method  = 'pdf-text';

        // Scanned PDF detection (< 40 non-whitespace chars)
        if (rawText.replace(/\s/g,'').length < 40) {
          return res.status(422).json({
            success: false,
            message: 'This looks like a scanned/image PDF with no embedded text. Please take a clear photo of the document (JPG/PNG) and try again.',
            hint: 'use_image',
          });
        }

      // ── Image path ────────────────────────────────────────────────────────
      } else {
        if (!_Tesseract) return res.status(503).json({ success: false, message: 'tesseract.js not installed on server.' });
        let _worker;
        try {
          // Worker API — compatible with tesseract.js v4 and v5
          _worker = await _Tesseract.createWorker('eng');
          const { data: { text, confidence } } = await _worker.recognize(file.buffer);
          rawText = text || '';
          method  = `tesseract-ocr (confidence: ${Math.round(confidence)}%)`;
          if (confidence < 20) {
            return res.status(422).json({ success: false, message: 'Image quality too low for OCR. Please use a clearer, well-lit photo.' });
          }
        } catch(e) {
          return res.status(422).json({ success: false, message: 'OCR failed: ' + e.message });
        } finally {
          if (_worker) await _worker.terminate().catch(() => {});
        }
      }

      // ── Field extraction ─────────────────────────────────────────────────
      const _ocrExtractorsMap = {
        cow:              _ocrCowFields,
        calf:             _ocrCalfFields,
        vaccination:      _ocrVaccinationLabel,
        milk_slip:        _ocrMilkSlip,
        insemination:     _ocrInsemination,
        movement:         _ocrMovement,
        feed_bill:        _ocrFeedBill,
        vet_prescription: _ocrVetPrescription,
        vet_visit:        _ocrVetVisit,
        receipt:          _ocrReceipt,
        mastitis:         _ocrMastitis,
        pregnancy_scan:   _ocrPregnancyScan,
        semen_cert:       _ocrSemenCert,
      };
      const fields = (_ocrExtractorsMap[type] || _ocrCowFields)(rawText);
      const foundCount = Object.keys(fields).length;

      return res.json({
        success: true,
        fields,
        found_count: foundCount,
        method,
        message: foundCount === 0
          ? 'No fields could be extracted. Please check the document and try again.'
          : `${foundCount} field${foundCount > 1 ? 's' : ''} extracted successfully.`,
      });

    } catch (err) {
      console.error('[OCR] error:', err);
      return res.status(500).json({ success: false, message: 'OCR processing failed: ' + err.message });
    }
  });
}
// ── Public trial signup rate limiter ─────────────────────────────────────
// Stricter than the general API limiter since this route has no auth guard.
const publicSignupLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 5,
  standardHeaders: true,
  legacyHeaders: false,
  message: { message: "Too many signup attempts. Please try again later." },
});

// ── Public trial signup — no auth required ───────────────────────────────
// Used by the marketing site's "Start Free Trial" form. schema_name is
// generated automatically by the trg_auto_provision_schema DB trigger.
app.post("/api/public/signup", publicSignupLimiter, async (req, res) => {
  try {
    const { first_name, last_name, email, phone, organization_name, password } = req.body;
const clientIp = (req.headers['x-forwarded-for'] || req.socket.remoteAddress || '').split(',')[0].trim();
const geo = geoip.lookup(clientIp);
const location = geo ? `${geo.city || ''}, ${geo.region || ''}, ${geo.country || ''}`.replace(/^,\s*|,\s*,/g, '') : 'Unknown';
    if (!first_name || !email || !password || !organization_name) {
      return res.status(400).json({ message: "Required fields missing" });
    }
    if (password.length < 8) {
      return res.status(400).json({ message: "Password must be at least 8 characters" });
    }

    const normalizedEmail = email.trim().toLowerCase();

    const emailCheck = await pool.query(
      `SELECT id FROM public.admins WHERE LOWER(email) = $1`,
      [normalizedEmail]
    );
    if (emailCheck.rows.length > 0) {
      return res.status(409).json({ message: "Email already exists" });
    }

    // Derive a unique username from the email's local part.
    const baseUsername = normalizedEmail.split("@")[0].replace(/[^a-z0-9_]/g, "") || "user";
    let username = baseUsername;
    for (let attempt = 0; attempt < 5; attempt++) {
      const usernameCheck = await pool.query(
        `SELECT id FROM public.admins WHERE LOWER(username) = $1`,
        [username]
      );
      if (usernameCheck.rows.length === 0) break;
      username = `${baseUsername}${Math.floor(1000 + Math.random() * 9000)}`;
    }

    const passwordHash = await bcrypt.hash(password, 10);

    const trialExpiry = new Date();
    trialExpiry.setDate(trialExpiry.getDate() + 14);

    const result = await pool.query(
      `INSERT INTO public.admins
        (first_name, last_name, username, email, phone, organization_name, password_hash, created_by, plan_type, trial_expiry)
       VALUES ($1,$2,$3,$4,$5,$6,$7,NULL,$8,$9)
       RETURNING id, username, email, first_name, last_name, organization_name, plan_type, trial_expiry`,
      [
        first_name,
        last_name || null,
        username,
        normalizedEmail,
        phone || null,
        organization_name,
        passwordHash,
        "trial",
        trialExpiry,
      ]
    );

    const newAdmin = result.rows[0];
    provisionNewTenant(newAdmin.id); // extra tables, columns, indexes for the new farm
    auditLog(req, 'admin_signup', { adminId: newAdmin.id, actorId: null, actorName: 'Self signup', details: { plan: 'trial' } });

    createNotification(
      "signup",
      "New trial signup",
      `${first_name} ${last_name || ""} (${organization_name}) started a free trial.`,
      newAdmin.id
    );
     sendSignupNotification({ first_name, last_name, email: normalizedEmail, phone, organization_name, clientIp, location });

    res.status(201).json({ message: "Account created successfully", data: newAdmin });
  } catch (err) {
    console.error("❌ Public signup error:", err);
    if (err.code === "23505") {
      return res.status(409).json({ message: "An account with these details already exists" });
    }
    res.status(500).json({ message: "Server error", error: err.message });
  }
});

// ── Trial Expiry Notification Cron ──────────────────────────────────────────
// Runs daily at 8 AM. Notifies tenant admin + info@impacgo.com when a trial
// is exactly 3 days or 1 day away from expiry. No existing logic is touched.
cron.schedule('0 8 * * *', async () => {
  console.log('🕒 Running trial expiry notification check...');
  try {
    const { rows } = await directPool.query(`
      SELECT id, email, username, schema_name, trial_expiry,
             DATE(trial_expiry) - CURRENT_DATE AS days_left
      FROM public.admins
      WHERE plan_type = 'trial'
        AND is_active = true
        AND trial_expiry IS NOT NULL
        AND DATE(trial_expiry) - CURRENT_DATE IN (3, 1)
    `);

    if (rows.length === 0) {
      console.log('✅ No trial expiry notifications needed today.');
      return;
    }

    for (const admin of rows) {
      const daysLeft = Number(admin.days_left);
      const expiryDate = new Date(admin.trial_expiry).toDateString();
      const displayName = admin.username || admin.email;

      const adminHtml = `
        <h3>Your CALVIQ Trial is Expiring Soon</h3>
        <p>Hi <b>${displayName}</b>,</p>
        <p>Your free trial will expire in <b>${daysLeft} day${daysLeft > 1 ? 's' : ''}</b> on <b>${expiryDate}</b>.</p>
        <p>To continue using CALVIQ without interruption, please upgrade your plan before the trial ends.</p>
        <p>If you have any questions, reply to this email or contact us at info@impacgo.com.</p>
        <br/><p>— The CALVIQ Team</p>
      `;

      const internalHtml = `
        <h3>Trial Expiry Alert — ${daysLeft} Day${daysLeft > 1 ? 's' : ''} Remaining</h3>
        <p><b>Tenant:</b> ${admin.schema_name || 'N/A'}</p>
        <p><b>Admin Email:</b> ${admin.email}</p>
        <p><b>Username:</b> ${admin.username || 'N/A'}</p>
        <p><b>Trial Expiry:</b> ${expiryDate}</p>
        <p><b>Days Left:</b> ${daysLeft}</p>
      `;

      // Notify the tenant admin
      await mailTransporter.sendMail({
        from: process.env.SMTP_USER,
        to: admin.email,
        subject: `Your CALVIQ trial expires in ${daysLeft} day${daysLeft > 1 ? 's' : ''}`,
        html: adminHtml,
      }).catch(err => console.error(`❌ Failed to notify tenant ${admin.email}:`, err.message));

      // Notify info@impacgo.com
      await mailTransporter.sendMail({
        from: process.env.SMTP_USER,
        to: process.env.NOTIFY_EMAIL,
        subject: `Trial Expiry Alert: ${admin.schema_name || admin.email} — ${daysLeft} day${daysLeft > 1 ? 's' : ''} left`,
        html: internalHtml,
      }).catch(err => console.error(`❌ Failed to send internal expiry alert:`, err.message));

      console.log(`📧 Trial expiry notification sent for ${admin.email} (${daysLeft} days left)`);
    }

    console.log(`✅ Trial expiry check done. Notified ${rows.length} tenant(s).`);
  } catch (err) {
    console.error('❌ Trial expiry cron failed:', err.message);
  }
});

// ============================================================================
// 📦 ASYNC REPORT EXPORTS (REPORT_EXPORT_AUDIT.md) — PostgreSQL job queue,
// CSV/XLSX files on private disk with retention, authenticated downloads.
// The worker runs in this process unless EXPORT_WORKER=external (then run
// `node export-worker.js --env=<env>` as its own process).
// ============================================================================
const exportsStore = require('./utils/exports/store');
const exportsRunner = require('./utils/exports/runner');
require('./utils/exports/routes')(app, { pool, verifyToken });

// "Export ready" → in-app notification + push (existing notification system)
async function notifyExportReady(job) {
  if (!job.user_id) return;
  const title = 'Export ready';
  const body = `${job.file_name} (${job.row_count} rows) is ready to download.`;
  const data = { type: 'export_ready', job_id: String(job.id) };
  try {
    const tokens = (await pool.query('SELECT fcm_token FROM user_fcm_tokens WHERE user_id = $1', [job.user_id])).rows.map(r => r.fcm_token);
    if (tokens.length && firebaseAdmin) await admin.messaging().sendEachForMulticast({ tokens, notification: { title, body }, data });
  } catch (e) { console.error('export push:', e.message); }
  try {
    await pool.query(`INSERT INTO notification_history (user_id, title, body, notification_type, data, status) VALUES ($1,$2,$3,'export_ready',$4,'sent')`,
      [job.user_id, title, body, data]);
  } catch (e) { console.error('export notification:', e.message); }
}

exportsStore.ensureSchema(pool)
  .then(() => {
    if (process.env.EXPORT_WORKER !== 'external') {
      exportsRunner.startWorker(pool, { notify: notifyExportReady });
      console.log('📦 Export worker running in-process');
    }
    // retention cleanup: hourly (independent of ENABLE_CRON so files never pile up)
    setInterval(() => exportsRunner.cleanup(pool).catch(e => console.error('export cleanup:', e.message)), 3600e3).unref();
    exportsRunner.cleanup(pool).catch(() => {});
  })
  .catch(e => console.error('❌ export_jobs setup failed:', e.message));

// Start server
const PORT = parseInt(process.env.PORT || '3000');
cache.init().catch(e => console.warn("cache init:", e.message));
app.listen(PORT, "0.0.0.0", () => {
  console.log(`Server is running on port ${PORT}`);
  console.log(`🌍 APP_ENV=${APP_ENV} | DB=${pool.options.host}:${pool.options.port}/${pool.options.database}`);
});
