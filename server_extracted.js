// const express = require('express');
// const cors = require('cors');
// const pg = require('pg');
// const bcrypt = require('bcrypt');
// const cron = require("node-cron");
// const jwt = require('jsonwebtoken'); 
// const compression = require("compression");
// // 👈 ADDED
// require('dotenv').config();                // 👈 ADDED
// const morgan = require("morgan");
// const rateLimit = require("express-rate-limit");

// const { Pool } = require("pg");
// const app = express();
// const pool = new pg.Pool({
//   user: 'postgres',
//   host: '**********',
//   database: 'cowfarm-test',
//   password: '******',
//   port: ****,
//   ssl: {
//     rejectUnauthorized: false
//   },
//   max: 5,                // max connections
//   idleTimeoutMillis: 30000,
//   connectionTimeoutMillis: 2000
// });

// // ===============================
// // JWT CONFIGURATION - ADDED HERE
// // ===============================
// const JWT_SECRET = process.env.JWT_SECRET_KEY;
// const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '7d';

// console.log('🔐 JWT Configuration loaded');
// console.log('📦 JWT Secret:', JWT_SECRET ? '✅ Present' : '❌ Missing');
// console.log('⏰ JWT Expires:', JWT_EXPIRES_IN);
// // ===============================

// // ===============================
// // JWT TOKEN VERIFICATION MIDDLEWARE (for admins & staff)
// // ===============================
// const verifyToken = (req, res, next) => {
//   try {
//     const authHeader = req.headers['authorization'];
//     const token = authHeader && authHeader.split(' ')[1];
//     if (!token) {
//       return res.status(401).json({
//         success: false,
//         message: "No token provided. Please login first."
//       });
//     }
//     jwt.verify(token, JWT_SECRET, (err, decoded) => {
//       if (err) {
//         console.error("❌ Token verification error:", err.message);
//         if (err.name === 'TokenExpiredError') {
//           return res.status(403).json({
//             success: false,
//             message: "Token expired. Please login again."
//           });
//         }
//         return res.status(403).json({
//           success: false,
//           message: "Invalid token. Please login again."
//         });
//       }
//       // ✅ Existing fields (keep)
//       req.userId = decoded.userId;
//       req.userEmail = decoded.email;
//       req.userRole = decoded.role;
//       req.admin_id = decoded.admin_id;

//       // ✅ Required for req.user.userId access
//       req.user = decoded;

//       console.log(`✅ Token verified for user: ${decoded.userId} (${decoded.role})`);
//       console.log("👉 ADMIN ID:", decoded.admin_id);

//       next();
//     });
//   } catch (error) {
//     console.error("❌ Middleware error:", error);
//     return res.status(500).json({
//       success: false,
//       message: "Server error in authentication"
//     });
//   }
// };

// const verifySuperAdminToken = (req, res, next) => {
//   const authHeader = req.headers['authorization'];
//   const token = authHeader && authHeader.split(' ')[1];
//   if (!token) {
//     return res.status(401).json({
//       success: false,
//       message: "No token provided. Please login first."
//     });
//   }

//   jwt.verify(token, JWT_SECRET, (err, decoded) => {
//     if (err) {
//       console.error("❌ Super admin token verification error:", err.message);
//       if (err.name === 'TokenExpiredError') {
//         return res.status(403).json({
//           success: false,
//           message: "Token expired. Please login again."
//         });
//       }
//       return res.status(403).json({
//         success: false,
//         message: "Invalid token. Please login again."
//       });
//     }

//     // Ensure the user has super_admin role
//     if (decoded.role !== 'super_admin') {
//       console.error(`❌ Access denied: user ${decoded.super_admin_id} (${decoded.role}) attempted super admin endpoint`);
//       return res.status(403).json({
//         success: false,
//         message: "Access denied. Super admin privileges required."
//       });
//     }

//     // Add super admin info to request
//     req.superAdminId = decoded.super_admin_id;
//     req.superAdminRole = decoded.role;

//     console.log(`✅ Super admin token verified: ${req.superAdminId}`);
//     next();
//   });
// };
// // ===============================
// // UUID VALIDATOR (REQUIRED)
// // ===============================
// const isValidUUID = (uuid) => {
//   const uuidRegex =
//     /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
//   return uuidRegex.test(uuid);
// };
// // module.exports = function (app, pool, verifyToken) {
// //   const { isValidUUID } = require('./helpers') || {};
 
// //   // Inline UUID validator if helpers not available
// //   const validateUUID = (uuid) => {
// //     if (typeof isValidUUID === 'function') return isValidUUID(uuid);
// //     return /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(uuid);
// //   };
// // const app=express();
// app.use(express.json());
// app.use(express.urlencoded({extended:true}));
// app.use(express.json());
// app.use(cors());

// // Test route
// app.get("/api/test", (req, res) => {
//   res.status(200).json({
//     success: true,
//       message: "API is working 🚀",
//   });
// });
// async function convertCalves() {
//   const today = new Date();
//   const twoYearsAgo = new Date();
//   twoYearsAgo.setFullYear(today.getFullYear() - 2);

//   const result = await pool.query(
//     `UPDATE cows 
//      SET status = 'Open', updated_at = CURRENT_TIMESTAMP
//      WHERE status = 'Calf' 
//        AND birth_date IS NOT NULL 
//        AND birth_date <= $1
//      RETURNING id, tag_number`,
//     [twoYearsAgo]
//   );

//   console.log(`🐮 Converted ${result.rowCount} calves to cows`);
//   return result.rowCount;
// }

// // Schedule: every Sunday at 2:00 AM
// cron.schedule('0 2 * * 0', async () => {
//   console.log('🕒 Running weekly calf conversion...');
//   try {
//     const count = await convertCalves();
//     console.log(`✅ Weekly conversion completed. ${count} calves updated.`);
//   } catch (err) {
//     console.error('❌ Cron job failed:', err);
//   }
// });

// async function resolveCalfByTag(tagNumber, adminId) {
//   const r = await pool.query(
//     `SELECT id, block_id FROM calves
//      WHERE tag_number = $1 AND admin_id = $2 AND is_active = true
//      LIMIT 1`,
//     [tagNumber, adminId]
//   );
//   return r.rows[0] || null;
// }

// async function query(sql, params) {

//   const start = Date.now();

//   const result = await pool.query(sql, params);

//   const duration = Date.now() - start;

//   if (duration > 200) {
//     console.log("⚠️ Slow Query Detected");
//     console.log("Query:", sql);
//     console.log("Execution Time:", duration, "ms");
//   }

//   return result;

// }
// // ===============================
// // STAFF LOGIN
// // ===============================
// // ===============================
// // GET all staff for this admin
// app.get('/api/staff', verifyToken, async (req, res) => {
//   try {
//     const result = await pool.query(`
//       SELECT username, email, role, is_active
//       FROM staff_users
//       WHERE admin_id = $1
//       ORDER BY username ASC
//     `, [req.admin_id]);

//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error('❌ Error fetching staff:', err);
//     res.status(500).json({ success: false, message: 'Failed to fetch staff' });
//   }
// });
// // ===============================
// // CREATE STAFF
// // ===============================
// app.post('/api/staff', verifyToken, async (req, res) => {
//   const { email, username, password, role } = req.body;

//   // Validation
//   if (!email || !username || !password) {
//     return res.status(400).json({
//       success: false,
//       message: 'Email, username, and password are required'
//     });
//   }

//   if (!role || !['admin', 'staff'].includes(role)) {
//     return res.status(400).json({
//       success: false,
//       message: 'Role must be admin or staff'
//     });
//   }

//   const trimmedEmail = email.trim().toLowerCase();
//   const trimmedUsername = username.trim();

//   try {
//     // Check existing user
//     const existing = await pool.query(
//       `SELECT id FROM staff_users 
//        WHERE (LOWER(email) = $1 OR LOWER(username) = $2) 
//        AND admin_id = $3`,
//       [trimmedEmail, trimmedUsername.toLowerCase(), req.admin_id]
//     );

//     if (existing.rows.length > 0) {
//       return res.status(409).json({
//         success: false,
//         message: 'Email or username already exists for this account'
//       });
//     }

//     // Hash password
//     const passwordHash = await bcrypt.hash(password, 10);

//     // Insert staff
//     await pool.query(
//       `INSERT INTO staff_users 
//        (email, username, password_hash, admin_id, is_active, role)
//        VALUES ($1, $2, $3, $4, $5, $6)`,
//       [
//         trimmedEmail,
//         trimmedUsername,
//         passwordHash,
//         req.admin_id,
//         true,
//         role
//       ]
//     );

//     // Success response
//     res.status(201).json({
//       success: true,
//       message: 'Staff created successfully'
//     });

//   } catch (err) {
//     console.error('❌ Create staff error:', err);

//     // Unique violation
//     if (err.code === '23505') {

//       if (err.constraint === 'unique_email_per_admin') {
//         return res.status(409).json({
//           success: false,
//           message: 'Email already exists for this account'
//         });

//       } else if (err.constraint === 'unique_username_per_admin') {
//         return res.status(409).json({
//           success: false,
//           message: 'Username already exists for this account'
//         });

//       } else {
//         return res.status(409).json({
//           success: false,
//           message: 'Email or username already exists for this account'
//         });
//       }
//     }

//     // Foreign key violation
//     if (err.code === '23503') {
//       return res.status(400).json({
//         success: false,
//         message: 'Invalid admin account. Please login again.'
//       });
//     }

//     // Server error
//     res.status(500).json({
//       success: false,
//       message: 'Server error. Please try again later.'
//     });
//   }
// });
// // ============================================================
// // POST /api/cows — Create a cow (with optional calf in same transaction)
// // ============================================================
// app.post("/api/cows", verifyToken, async (req, res) => {
//   const client = await pool.connect();
//   try {
//     const data = req.body;
//     const adminId = req.user.admin_id; // ← fixed: req.user.admin_id not req.admin_id

//     if (!data.tag_number) {
//       return res.status(400).json({ success: false, message: "tag_number is required." });
//     }

//     await client.query("BEGIN");

//     const cowResult = await client.query(
//       `INSERT INTO cows (
//           serial_number, tag_number, breed, age, lactation_count, status,
//           block_id, purchase_date, purchase_area, seller_name, seller_contact,
//           pregnancy_month, delivery_date, expected_delivery_date,
//           insurance_purchase_date, insurance_expiry_date,
//           claim_value, premium_value,
//           notes, has_calf, is_active, admin_id
//         ) VALUES (
//           $1,$2,$3,$4,$5,$6,
//           $7,$8,$9,$10,$11,
//           $12,$13,$14,
//           $15,$16,
//           $17,$18,
//           $19,$20,$21,$22
//         ) RETURNING id`,
//       [
//         data.serial_number           ?? null,
//         data.tag_number,
//         data.breed                   ?? null,
//         data.age                     ?? null,
//         data.lactation_count         ?? null,
//         data.status                  ?? null,
//         data.block_id                ?? null,
//         data.purchase_date           ?? null,
//         data.purchase_area           ?? null,
//         data.seller_name             ?? null,
//         data.seller_contact          ?? null,
//         data.pregnancy_month         ?? null,
//         data.delivery_date           ?? null,
//         data.expected_delivery_date  ?? null,
//         data.insurance_purchase_date ?? null,
//         data.insurance_expiry_date   ?? null,
//         data.claim_value             ?? null,
//         data.premium_value           ?? null,
//         data.notes                   ?? null,
//         false,
//         data.is_active !== undefined ? data.is_active : true,
//         adminId,
//       ]
//     );

//     const cowId = cowResult.rows[0].id;
//     let calfId = null;

//     if (data.calf) {
//       const c = data.calf;
//       if (!c.tag_number || !c.birth_date) {
//         await client.query("ROLLBACK");
//         return res.status(400).json({ success: false, message: "Calf requires tag_number and birth_date." });
//       }
//       const calfResult = await client.query(
//         `INSERT INTO calves (
//             tag_number, serial_number, breed, birth_date, gender,
//             parent_cow_id, block_id, is_active, notes, admin_id
//           ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING id`,
//         [
//           c.tag_number,
//           c.serial_number ?? null,
//           c.breed ?? data.breed ?? null,
//           c.birth_date,
//           c.gender ?? null,
//           cowId,
//           c.block_id ?? data.block_id ?? null,
//           c.is_active !== undefined ? c.is_active : true,
//           c.notes ?? null,
//           adminId,
//         ]
//       );
//       calfId = calfResult.rows[0].id;
//     }

//     await client.query("COMMIT");
//     return res.status(201).json({
//       success: true,
//       data: { cow_id: cowId, ...(calfId ? { calf_id: calfId } : {}) },
//     });
//   } catch (error) {
//     await client.query("ROLLBACK");
//     console.error("Add cow error:", error);
//     if (error.code === "23505") {
//       return res.status(409).json({ success: false, message: "Tag number already exists." });
//     }
//     return res.status(500).json({ success: false, message: error.message });
//   } finally {
//     client.release();
//   }
// });


// // ============================================================
// // POST /api/calves — Add a calf to an already-existing cow
// // ============================================================
// app.post("/api/calves", verifyToken, async (req, res) => {

//   const client = await pool.connect();

//   try {

//     const data = req.body;

//     const adminId = req.admin_id;
 
//     if (!data.tag_number || !data.birth_date) {

//       return res.status(400).json({ success: false, message: "tag_number and birth_date are required." });

//     }
 
//     let motherBlockId = null;
 
//     // Verify parent cow only if ID is provided

//     if (data.parent_cow_id) {

//       const motherCheck = await client.query(

//         "SELECT id, admin_id, block_id FROM cows WHERE id = $1 AND is_active = true",

//         [data.parent_cow_id]

//       );
 
//       if (motherCheck.rows.length === 0) {

//         return res.status(404).json({ success: false, message: "Mother cow not found or is inactive." });

//       }

//       motherBlockId = motherCheck.rows[0].block_id;

//     }
 
//     await client.query("BEGIN");
 
//     const calfResult = await client.query(

//       `INSERT INTO calves (

//           tag_number, serial_number, breed, birth_date, gender,

//           parent_cow_id, block_id, is_active, notes, admin_id

//         ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)

//         RETURNING id, tag_number, created_at`,

//       [

//         data.tag_number,

//         data.serial_number ?? null,

//         data.breed ?? null,

//         data.birth_date,

//         data.gender ?? null,

//         data.parent_cow_id ?? null, // Now handles NULL for independent calves

//         data.block_id ?? motherBlockId ?? null,

//         data.is_active !== undefined ? data.is_active : true,

//         data.notes ?? null,

//         adminId,

//       ]

//     );
 
//     await client.query("COMMIT");

//     return res.status(201).json({ success: true, data: calfResult.rows[0] });
 
//   } catch (error) {

//     await client.query("ROLLBACK");

//     if (error.code === "23505") {

//       return res.status(409).json({ success: false, message: "Calf tag number already exists." });

//     }

//     return res.status(500).json({ success: false, message: error.message });

//   } finally {

//     client.release();

//   }

// });

 
// // GET /api/calves - List all calves for the admin
// app.get("/api/calves", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `SELECT 
//          id, tag_number, serial_number, breed, birth_date, gender,
//          parent_cow_id, block_id, notes, is_active, created_at
//        FROM calves
//        WHERE is_active = true AND admin_id = $1
//        ORDER BY created_at DESC`,
//       [adminId]
//     );
//     res.json(result.rows);
//   } catch (err) {
//     console.error("Error fetching calves:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// // GET /api/calves/:id - Single calf details

// // GET /api/calves/:id - Single calf details
// app.get("/api/calves/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `SELECT 
//          id, tag_number, serial_number, breed, birth_date, gender,
//          parent_cow_id, block_id, notes, is_active, created_at
//        FROM calves
//        WHERE id = $1 AND admin_id = $2`,
//       [id, adminId]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ message: "Calf not found" });
//     }
//     res.json(result.rows[0]);
//   } catch (err) {
//     console.error("Error fetching calf:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// // GET /api/cows - List all cows (including calves) with pagination
// app.get("/api/cows", verifyToken, async (req, res) => {
//   try {
//     const page = parseInt(req.query.page) || 1;
//     const limit = parseInt(req.query.limit) || 50;
//     const safeLimit = Math.min(limit, 100);
//     const offset = (page - 1) * safeLimit;
//     const admin_id = req.user.admin_id;

//     const result = await pool.query(
//       `SELECT 
//         id, tag_number, serial_number, breed, age, lactation_count, status,
//         block_id, purchase_date, purchase_area, seller_name, seller_contact,
//         pregnancy_month, delivery_date, expected_delivery_date,
//         insurance_purchase_date, insurance_expiry_date,
//         claim_value, premium_value, notes, has_calf, is_active, created_at
//        FROM cows
//        WHERE is_active = true AND admin_id = $1
//        ORDER BY created_at DESC
//        LIMIT $2 OFFSET $3`,
//       [admin_id, safeLimit, offset]
//     );

//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Error fetching cows:", err);
//     res.status(500).json({ error: err.message });
//   }
// });

// app.get("/api/cows/adults", verifyToken, async (req, res) => {
//   try {
//     const admin_id = req.admin_id;
//     const result = await pool.query(
//       `SELECT id, tag_number, serial_number, breed, status
//        FROM cows
//        WHERE is_active = true AND admin_id = $1 AND status != 'Calf'
//        ORDER BY tag_number ASC`,
//       [admin_id]
//     );
//     res.json(result.rows);
//   } catch (err) {
//     console.error("Error fetching adult cows:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// // ============================================================
// // 1. STATIC / FIXED ROUTES (must come before parameterised ones)
// // ============================================================

// app.get("/api/cows/count", verifyToken, async (req, res) => {
//   try {
//     const admin_id = req.admin_id;

//     // Total cows
//     const cowsResult = await pool.query(
//       `SELECT COUNT(*) AS total
//        FROM cows
//        WHERE is_active = true
//        AND admin_id = $1`,
//       [admin_id]
//     );

//     // Total calves
//     const calvesResult = await pool.query(
//       `SELECT COUNT(*) AS total
//        FROM calves
//        WHERE is_active = true
//        AND admin_id = $1`,
//       [admin_id]
//     );

//     const totalCows = parseInt(cowsResult.rows[0].total);
//     const totalCalves = parseInt(calvesResult.rows[0].total);

//     res.json({
//       totalCows,
//       totalCalves,
//       totalAnimals: totalCows + totalCalves,
//     });

//   } catch (error) {
//     console.error("Animals count error:", error.message);

//     res.status(500).json({
//       message: "Failed to fetch animals count",
//     });
//   }
// });
// app.get("/api/milk/today", verifyToken, async (req, res) => {
//   try {
//     const admin_id = req.admin_id;
//     const result = await pool.query(
//       `SELECT COALESCE(
//   SUM(COALESCE(morning_milk, 0) + COALESCE(evening_milk, 0)), 0) as total_milk
// FROM milk_production_entries
// WHERE admin_id = $1 AND entry_date = CURRENT_DATE`,
//       [admin_id]
//     );
//     res.status(200).json({ totalMilk: parseFloat(result.rows[0].total_milk) });
//   } catch (error) {
//     console.error("Today's milk error:", error);
//     res.status(500).json({ message: "Failed to fetch today's milk" });
//   }
// });

// app.get("/api/dashboard/summary", verifyToken, async (req, res) => {
//   try {
//     const admin_id = req.admin_id;
//     const cowsResult = await pool.query(
//       `SELECT COUNT(*)::int AS total_cows FROM cows WHERE is_active = true AND admin_id = $1`,
//       [admin_id]
//     );
//     const milkResult = await pool.query(
//       `SELECT COALESCE(SUM(morning_milk), 0) + COALESCE(SUM(evening_milk), 0) AS total_milk
//        FROM milk_production_entries
//        WHERE admin_id = $1 AND entry_date = CURRENT_DATE`,
//       [admin_id]
//     );
//     res.json({
//       total_cows: cowsResult.rows[0].total_cows,
//       total_milk: Number(milkResult.rows[0].total_milk) || 0,
//       date: new Date().toISOString().slice(0, 10),
//     });
//   } catch (err) {
//     console.error("Dashboard Summary Error:", err);
//     res.status(500).json({ error: "Dashboard summary failed" });
//   }
// });
// app.post("/api/milk", verifyToken, async (req, res) => {
//   const { cowId, date, morningMilk, eveningMilk } = req.body;
//   const admin_id = req.admin_id;

//   if (!cowId || !date || morningMilk === undefined || eveningMilk === undefined) {
//     return res.status(400).json({ error: "Missing required fields: cowId, date, morningMilk, eveningMilk" });
//   }

//   try {
//     // Verify the cow belongs to this admin
//     const cowCheck = await pool.query(
//       "SELECT id FROM cows WHERE id = $1 AND admin_id = $2",
//       [cowId, admin_id]
//     );
//     if (cowCheck.rows.length === 0) {
//       return res.status(404).json({ error: "Cow not found or unauthorized" });
//     }

//     // Upsert – insert or update if already exists for this cow+date
//     const query = `
//       INSERT INTO milk_production_entries (cow_id, entry_date, morning_milk, evening_milk, admin_id)
//       VALUES ($1, $2, $3, $4, $5)
//       ON CONFLICT (admin_id, cow_id, entry_date) 
//       WHERE cow_id IS NOT NULL
//       DO UPDATE SET 
//         morning_milk = EXCLUDED.morning_milk,
//         evening_milk = EXCLUDED.evening_milk
//       RETURNING id
//     `;
//     const params = [cowId, date, morningMilk, eveningMilk, admin_id];
//     const result = await pool.query(query, params);

//     res.status(200).json({ id: result.rows[0].id, message: "Milk entry saved successfully" });
//   } catch (err) {
//     console.error("Error saving milk entry:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// // GET /api/cows/:id - Single cow details (without deleted columns)
// app.get("/api/cows/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const admin_id = req.user.admin_id; // ← must be req.user.admin_id

//     const result = await pool.query(
//       `SELECT 
//         id, tag_number, serial_number, breed, age, lactation_count, status,
//         block_id, purchase_date, purchase_area, seller_name, seller_contact,
//         pregnancy_month, delivery_date, expected_delivery_date,
//         insurance_purchase_date, insurance_expiry_date,
//         claim_value, premium_value, notes, has_calf, is_active, created_at
//        FROM cows
//        WHERE id = $1 AND admin_id = $2 AND is_active = true`,
//       [id, admin_id]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Cow not found" });
//     }

//     res.json({ success: true, data: result.rows[0] });
//   } catch (err) {
//     console.error("Error fetching cow by id:", err);
//     res.status(500).json({ error: err.message });
//   }
// });

// app.get("/api/milk/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;
//   const admin_id = req.admin_id;

//   try {
//     const result = await pool.query(
//       `SELECT id, cow_id, entry_date, morning_milk, evening_milk, created_at, updated_at
//        FROM milk_production_entries
//        WHERE id = $1 AND admin_id = $2`,
//       [id, admin_id]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({ error: "Milk entry not found" });
//     }

//     res.json(result.rows[0]);
//   } catch (error) {
//     console.error("Error fetching milk entry:", error);
//     res.status(500).json({ error: "Failed to fetch milk entry" });
//   }
// });


// app.delete("/api/cows/:id", verifyToken, async (req, res) => {
//   try {
//     const admin_id = req.admin_id;
//     await pool.query(
//       `UPDATE cows 
//        SET is_active = false, updated_at = NOW() 
//        WHERE id = $1 AND admin_id = $2`,
//       [req.params.id, admin_id]
//     );
//     res.json({ message: "Animal removed successfully" });
//   } catch (err) {
//     console.error("Error deleting cow:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// app.put("/api/cows/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const admin_id = req.admin_id;
//     const {
//       serial_number, tag_number, breed, age, lactation_count, status,
//       block_id, purchase_date, purchase_area, seller_name, seller_contact,
//       pregnancy_month, delivery_date, expected_delivery_date,
//       has_calf,
//       insurance_purchase_date, insurance_expiry_date,
//       claim_value, premium_value, notes,
//       birth_date, parent_cow_id
//     } = req.body;

//     const result = await pool.query(
//       `UPDATE cows SET
//           serial_number = $1, tag_number = $2, breed = $3, age = $4,
//           lactation_count = $5, status = $6, block_id = $7,
//           purchase_date = $8, purchase_area = $9, seller_name = $10,
//           seller_contact = $11, pregnancy_month = $12, delivery_date = $13,
//           expected_delivery_date = $14, has_calf = $15,
//           insurance_purchase_date = $16, insurance_expiry_date = $17,
//           claim_value = $18, premium_value = $19, notes = $20,
//           birth_date = $21, parent_cow_id = $22,
//           updated_at = CURRENT_TIMESTAMP
//        WHERE id = $23 AND admin_id = $24
//        RETURNING *`,
//       [
//         serial_number, tag_number, breed, age, lactation_count, status,
//         block_id, purchase_date, purchase_area, seller_name, seller_contact,
//         pregnancy_month, delivery_date, expected_delivery_date,
//         has_calf,
//         insurance_purchase_date, insurance_expiry_date,
//         claim_value, premium_value, notes,
//         birth_date, parent_cow_id,
//         id, admin_id
//       ]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ message: "Animal not found" });
//     }
//     res.json({ success: true, message: "Animal updated successfully", data: result.rows[0] });
//   } catch (err) {
//     console.error("Error updating cow:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// // ============================================================================
// // reports HEALTH ISSUE APIs
// // ============================================================================
// app.post("/api/healthissue", verifyToken, async (req, res) => {
//   try {
//     const {
//       cowTag,
//       animalId,
//       issueType,
//       issueName,
//       notes,
//       treatmentGiven,
//       priority,
//       immediateAction,
//       description,
//     } = req.body;
//     const adminId = req.user.admin_id;

//     if (!cowTag || !animalId || !issueName || !description) {
//       return res.status(400).json({
//         success: false,
//         message: "cowTag, animalId, issueName, and description are required"
//       });
//     }

//     const result = await pool.query(
//       `INSERT INTO issues_reports
//          (cow_tag, cow_id, issue_type, issue_name, notes, treatment_given,
//           priority, immediate_action_required, description,
//           admin_id, is_active, created_at)
//        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, true, NOW())
//        RETURNING *`,
//       [
//         cowTag,
//         animalId,
//         issueType  || 'General Illness',
//         issueName,
//         notes          || null,
//         treatmentGiven || null,
//         priority   || 'Medium',
//         immediateAction === true || immediateAction === 'true' || false,
//         description,
//         adminId,
//       ]
//     );

//     res.status(201).json({
//       success: true,
//       message: "Issue reported successfully",
//       data: result.rows[0]
//     });
//   } catch (err) {
//     console.error("Error creating issue:", err);
//     res.status(500).json({
//       success: false,
//       message: err.message
//     });
//   }
// });
// // PATCH /api/healthissue/:id/resolve
// app.patch("/api/healthissue/:id/resolve", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.user.admin_id;

//     const issueCheck = await pool.query(
//       `SELECT id FROM issues_reports WHERE id = $1 AND admin_id = $2`,
//       [id, adminId]
//     );
//     if (issueCheck.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Issue not found" });
//     }

//     const result = await pool.query(
//       `UPDATE issues_reports
//        SET is_active = false
//        WHERE id = $1 AND admin_id = $2
//        RETURNING *`,
//       [id, adminId]
//     );

//     res.status(200).json({
//       success: true,
//       message: "Issue resolved successfully",
//       data: result.rows[0]
//     });
//   } catch (err) {
//     console.error("Error resolving issue:", err);
//     res.status(500).json({ success: false, message: "Failed to resolve issue" });
//   }
// });
// app.patch("/api/healthissue/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;
//   const { treatment_given, notes } = req.body;

//   try {
//     const result = await pool.query(`
//       UPDATE issues_reports
//       SET
//         treatment_given = COALESCE($1, treatment_given),
//         notes = COALESCE($2, notes)
//       WHERE id = $3
//       RETURNING *
//     `, [treatment_given, notes, id]);

//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Issue not found" });
//     }

//     res.json({ success: true, data: result.rows[0] });
//   } catch (err) {
//     console.error("PATCH /api/healthissue/:id error:", err);
//     res.status(500).json({ success: false, message: "Failed to update issue" });
//   }
// });
// app.post("/api/vaccinations", verifyToken, async (req, res) => {
//   try {
//     const {
//       vaccineName,
//       disease,
//       vaccineType,
//       animalCategory,
//       manufacturer,
//       batchNumber,
//       dosage,
//       route,
//       administrator,
//       scheduledDate,
//       administeredDate,
//       nextDueDate,
//       status,
//       blocks,
//       cows,        // array of { cow_id, cow_tag }
//       calves,      // array of { calf_id, calf_tag }
//       boosterRequired,
//       hasSideEffects,
//       remarks
//     } = req.body;

//     const adminId = req.user.admin_id;

//     // Validation (required fields)
//     if (!vaccineName || !disease || !vaccineType || !animalCategory || !scheduledDate) {
//       return res.status(400).json({
//         success: false,
//         message: "Missing required fields"
//       });
//     }

//     // Resolve block_id from first block name (if any)
//     let blockId = null;
//     if (blocks && blocks.length > 0) {
//       const firstBlock = String(blocks[0]).trim();
//       const blockResult = await pool.query(
//         `SELECT id FROM blocks WHERE block_name = $1 AND admin_id = $2`,
//         [firstBlock, adminId]
//       );
//       if (blockResult.rows.length > 0) {
//         blockId = blockResult.rows[0].id;
//       }
//     }

//     // Base values shared by all inserted rows
//     const baseValues = [
//       vaccineName,
//       disease,
//       vaccineType,
//       animalCategory,
//       manufacturer || null,
//       batchNumber || null,
//       dosage || null,
//       route || null,
//       administrator || null,
//       scheduledDate,
//       administeredDate || null,
//       nextDueDate || null,
//       status || "Scheduled",
//       blocks || [],
//       boosterRequired || false,
//       hasSideEffects || false,
//       remarks || null,
//       adminId,
//       blockId
//     ];

//     const insertedRows = [];

//     // Insert one row per cow
//     if (cows && cows.length > 0) {
//       for (const cow of cows) {
//         if (!cow.cow_id) continue;
//         const result = await pool.query(
//           `INSERT INTO vaccinations (
//             vaccine_name, disease, vaccine_type, animal_category,
//             manufacturer, batch_number, dosage, route, administrator,
//             scheduled_date, administered_date, next_due_date, status,
//             blocks, booster_required, has_side_effects, remarks,
//             admin_id, block_id, cow_id
//           ) VALUES (
//             $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,
//             $14,$15,$16,$17,$18,$19,$20
//           ) RETURNING *;`,
//           [...baseValues, cow.cow_id]
//         );
//         insertedRows.push(result.rows[0]);
//       }
//     }

//     // Insert one row per calf
//     if (calves && calves.length > 0) {
//       for (const calf of calves) {
//         if (!calf.calf_id) continue;
//         const result = await pool.query(
//           `INSERT INTO vaccinations (
//             vaccine_name, disease, vaccine_type, animal_category,
//             manufacturer, batch_number, dosage, route, administrator,
//             scheduled_date, administered_date, next_due_date, status,
//             blocks, booster_required, has_side_effects, remarks,
//             admin_id, block_id, calf_id
//           ) VALUES (
//             $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,
//             $14,$15,$16,$17,$18,$19,$21
//           ) RETURNING *;`,
//           [...baseValues, calf.calf_id]
//         );
//         insertedRows.push(result.rows[0]);
//       }
//     }

//     if (insertedRows.length === 0) {
//       return res.status(400).json({
//         success: false,
//         message: "No valid cows or calves selected"
//       });
//     }

//     res.status(201).json({
//       success: true,
//       message: `Vaccination added for ${insertedRows.length} animal(s)`,
//       data: insertedRows
//     });

//   } catch (error) {
//     console.error("Vaccination insert error:", error);
//     res.status(500).json({
//       success: false,
//       message: error.message
//     });
//   }
// });
// app.get("/api/vaccinations", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.user.admin_id;
//     const { status } = req.query;

//     let query = `
//       SELECT *
//       FROM vaccinations
//       WHERE admin_id = $1
//       AND is_active = true
//     `;

//     const values = [adminId];

//     if (status) {
//       query += ` AND status = $2`;
//       values.push(status);
//     }

//     query += ` ORDER BY scheduled_date DESC`;

//     const result = await pool.query(query, values);

//     res.json({
//       success: true,
//       count: result.rows.length,
//       data: result.rows
//     });

//   } catch (error) {
//     console.error(error);

//     res.status(500).json({
//       success: false,
//       message: error.message
//     });
//   }
// });
// app.get("/api/vaccinations/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.user.admin_id;

//     const result = await pool.query(
//       `
//       SELECT *
//       FROM vaccinations
//       WHERE id = $1
//       AND admin_id = $2
//       LIMIT 1
//       `,
//       [id, adminId]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Vaccination not found"
//       });
//     }

//     res.json({
//       success: true,
//       data: result.rows[0]
//     });

//   } catch (error) {
//     console.error(error);

//     res.status(500).json({
//       success: false,
//       message: error.message
//     });
//   }
// });
// app.put("/api/vaccinations/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.user.admin_id;

//     const {
//       vaccineName,
//       disease,
//       vaccineType,
//       animalCategory,
//       manufacturer,
//       batchNumber,
//       dosage,
//       route,
//       administrator,
//       scheduledDate,
//       administeredDate,
//       nextDueDate,
//       status,
//       blocks,
//       cows,
//       calves,
//       boosterRequired,
//       hasSideEffects,
//       remarks
//     } = req.body;

//     const result = await pool.query(
//       `
//       UPDATE vaccinations
//       SET
//         vaccine_name = $1,
//         disease = $2,
//         vaccine_type = $3,
//         animal_category = $4,
//         manufacturer = $5,
//         batch_number = $6,
//         dosage = $7,
//         route = $8,
//         administrator = $9,
//         scheduled_date = $10,
//         administered_date = $11,
//         next_due_date = $12,
//         status = $13,
//         blocks = $14,
//         cows = $15,
//         calves = $16,
//         booster_required = $17,
//         has_side_effects = $18,
//         remarks = $19,
//         updated_at = CURRENT_TIMESTAMP
//       WHERE id = $20
//       AND admin_id = $21
//       RETURNING *;
//       `,
//       [
//         vaccineName,
//         disease,
//         vaccineType,
//         animalCategory,
//         manufacturer,
//         batchNumber,
//         dosage,
//         route,
//         administrator,
//         scheduledDate,
//         administeredDate,
//         nextDueDate,
//         status,
//         blocks || [],
//         JSON.stringify(cows || []),
//         JSON.stringify(calves || []),
//         boosterRequired,
//         hasSideEffects,
//         remarks,
//         id,
//         adminId
//       ]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Vaccination not found"
//       });
//     }

//     res.json({
//       success: true,
//       message: "Vaccination updated",
//       data: result.rows[0]
//     });

//   } catch (error) {
//     console.error(error);

//     res.status(500).json({
//       success: false,
//       message: error.message
//     });
//   }
// });
// app.patch("/api/vaccinations/:id/status", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const { status, administeredDate } = req.body;

//     const adminId = req.user.admin_id;

//     const result = await pool.query(
//       `
//       UPDATE vaccinations
//       SET
//         status = $1,
//         administered_date = $2,
//         updated_at = CURRENT_TIMESTAMP
//       WHERE id = $3
//       AND admin_id = $4
//       RETURNING *;
//       `,
//       [
//         status,
//         administeredDate || null,
//         id,
//         adminId
//       ]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Vaccination not found"
//       });
//     }

//     res.json({
//       success: true,
//       message: "Vaccination status updated",
//       data: result.rows[0]
//     });

//   } catch (error) {
//     console.error(error);

//     res.status(500).json({
//       success: false,
//       message: error.message
//     });
//   }
// });
// app.delete("/api/vaccinations/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.user.admin_id;

//     const result = await pool.query(
//       `
//       UPDATE vaccinations
//       SET
//         is_active = false,
//         updated_at = CURRENT_TIMESTAMP
//       WHERE id = $1
//       AND admin_id = $2
//       RETURNING *;
//       `,
//       [id, adminId]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Vaccination not found"
//       });
//     }

//     res.json({
//       success: true,
//       message: "Vaccination deleted successfully"
//     });

//   } catch (error) {
//     console.error(error);

//     res.status(500).json({
//       success: false,
//       message: error.message
//     });
//   }
// });
// app.post("/api/treatments", verifyToken, async (req, res) => {
//   try {
//     const {
//       cowTag, treatmentType, medicationName, diagnosis, dosage, route, frequency,
//       duration, treatmentDate, treatmentTime, requiresFollowup, nextTreatmentDate,
//       followupInstructions, notes
//     } = req.body;
//     const adminId = req.user.admin_id;

//     if (!cowTag || !medicationName || !diagnosis || !treatmentDate) {
//       return res.status(400).json({ success: false, message: "Required fields missing" });
//     }

//     // Get cow_id
//     const cowResult = await pool.query(`SELECT id FROM cows WHERE tag_number = $1 AND admin_id = $2`, [cowTag, adminId]);
//     if (cowResult.rows.length === 0) return res.status(404).json({ success: false, message: "Cow not found" });
//     const cowId = cowResult.rows[0].id;

//     // Insert into treatments
//     const treatmentResult = await pool.query(
//       `INSERT INTO treatments (
//         cow_tag, cow_id, treatment_type, medication_name, diagnosis, dosage,
//         administration_route, frequency, duration, treatment_date, treatment_time,
//         requires_followup, next_treatment_date, followup_instructions, notes, admin_id
//       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)
//       RETURNING *`,
//       [
//         cowTag, cowId, treatmentType, medicationName, diagnosis, dosage,
//         route, frequency, duration, treatmentDate, treatmentTime,
//         requiresFollowup || false, nextTreatmentDate || null, followupInstructions || null, notes || null, adminId
//       ]
//     );
//     const newTreatment = treatmentResult.rows[0];

//     // 🔥 Auto‑create administration detail record
//     await pool.query(
//       `INSERT INTO treatment_administration_details (
//         treatment_id, administration_date, administration_time, administration_route,
//         frequency, duration, notes, admin_id
//       ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
//       [
//         newTreatment.id,
//         treatmentDate,
//         treatmentTime || null,
//         route,
//         frequency,
//         duration,
//         notes || null,
//         adminId
//       ]
//     );

//     res.status(201).json({ success: true, message: "Treatment record created", data: newTreatment });
//   } catch (err) {
//     console.error("❌ Treatment creation error:", err);
//     res.status(500).json({ success: false, message: "Failed to create treatment" });
//   }
// });
// app.get("/api/treatments", verifyToken, async (req, res) => {
//   const adminId = req.user.admin_id;
//   try {
//     const result = await pool.query(
//       `SELECT t.id, t.cow_tag, t.treatment_type, t.medication_name, t.diagnosis, t.treatment_date, t.next_treatment_date, t.requires_followup
//        FROM treatments t
//        JOIN cows c ON t.cow_id = c.id
//        WHERE t.admin_id = $1 AND c.is_active = true
//        ORDER BY t.treatment_date DESC`,
//       [adminId]
//     );
//     res.json(result.rows);
//   } catch (err) {
//     console.error("Error fetching treatments:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// // ============================================================================
// // BLOCK APIs (protected)
// // ============================================================================

// app.get("/api/blocks", verifyToken, async (req, res) => {
//   try {
//     const result = await pool.query(
//       `
//       SELECT
//         id,
//         block_name,
//         description,
//         block_type,
//         capacity,
//         is_active,
//         created_at
//       FROM blocks
//       WHERE is_active = true AND admin_id = $1
//       ORDER BY block_name
//       `,
//       [req.admin_id]
//     );
//     res.json(result.rows);
//   } catch (err) {
//     console.error("Error fetching blocks:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// app.get("/api/blocks/:id/details", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;

//     // Block details
//     const blockResult = await pool.query(
//       `
//       SELECT
//         id,
//         block_name,
//         description,
//         block_type,
//         capacity,
//         created_at
//       FROM blocks
//       WHERE id = $1
//       AND admin_id = $2
//       AND is_active = true
//       `,
//       [id, req.admin_id]
//     );

//     if (blockResult.rows.length === 0) {
//       return res.status(404).json({
//         message: "Block not found",
//       });
//     }

//     // Cows in block
//     const cowsResult = await pool.query(
//       `
//       SELECT
//         id,
//         tag_number,
//         breed,
//         age,
//         status
//       FROM cows
//       WHERE block_id = $1
//       AND is_active = true
//       `,
//       [id]
//     );

//     // Calves in block
//     const calvesResult = await pool.query(
//       `
//       SELECT
//         id,
//         tag_number,
//         breed,
//         gender
//       FROM calves
//       WHERE block_id = $1
//       AND is_active = true
//       `,
//       [id]
//     );

//     res.json({
//       block: blockResult.rows[0],
//       cows: cowsResult.rows,
//       calves: calvesResult.rows,
//       totalCows: cowsResult.rows.length,
//       totalCalves: calvesResult.rows.length,
//       totalAnimals:
//         cowsResult.rows.length + calvesResult.rows.length,
//     });

//   } catch (err) {
//     console.error("Block details error:", err.message);

//     res.status(500).json({
//       message: "Failed to fetch block details",
//     });
//   }
// });

// app.post("/api/blocks", verifyToken, async (req, res) => {
//   try {
//     const { block_name, description, block_type, capacity, initial_status } = req.body;

//     if (!block_name || !block_name.trim()) {
//       return res.status(400).json({ message: "Block name is required" });
//     }

//     if (capacity && (isNaN(capacity) || capacity <= 0)) {
//       return res.status(400).json({ message: "Capacity must be a positive number" });
//     }

//     // Check duplicate block name within this admin's blocks
//     const duplicate = await pool.query(
//       `SELECT 1 FROM blocks WHERE LOWER(block_name) = LOWER($1) AND admin_id = $2 AND is_active = true`,
//       [block_name.trim(), req.admin_id]
//     );
//     if (duplicate.rows.length > 0) {
//       return res.status(400).json({ message: "Block name already exists" });
//     }

//     const result = await pool.query(
//       `INSERT INTO blocks (
//         block_name, description, block_type, capacity, initial_status, admin_id
//       )
//       VALUES ($1,$2,$3,$4,$5,$6)
//       RETURNING
//         id::text, block_name, description, block_type,
//         capacity, initial_status, is_active, created_at`,
//       [
//         block_name.trim(),
//         description?.trim() || null,
//         block_type || "General",
//         capacity || 50,
//         initial_status || "available",
//         req.admin_id, // ✅ This is the key fix – adds admin_id
//       ]
//     );

//     res.status(201).json(result.rows[0]);
//   } catch (err) {
//     console.error("Error creating block:", err);
//     res.status(500).json({ error: err.message });
//   }
// });

// app.get("/api/blocks/stats", verifyToken, async (req, res) => {
//   try {
//     const result = await pool.query(`
//       SELECT 
//         b.id::text,
//         b.block_name,
//         b.block_type,
//         b.capacity,
//         b.initial_status,
//         COUNT(c.id) AS animal_count,
//         COALESCE(
//           SUM(CASE WHEN c.status = 'Lactating' THEN 1 ELSE 0 END),
//           0
//         ) AS lactating_count,
//         b.created_at
//       FROM blocks b
//       LEFT JOIN cows c ON b.id = c.block_id AND c.is_active = true
//       WHERE b.is_active = true AND b.admin_id = $1
//       GROUP BY
//         b.id, b.block_name, b.block_type,
//         b.capacity, b.initial_status, b.created_at
//       ORDER BY b.block_name
//     `, [req.admin_id]);

//     res.json(result.rows);
//   } catch (err) {
//     console.error("BLOCK STATS ERROR:", err);
//     res.status(500).json({ error: err.message });
//   }
// });
// app.get("/api/blocks/types", verifyToken, async (req, res) => {
//   try {
//     const result = await pool.query(`
//       SELECT 
//         block_type,
//         COUNT(*) AS block_count,
//         SUM(capacity) AS total_capacity,
//         SUM(COALESCE(animal_count,0)) AS total_animals
//       FROM blocks b
//       LEFT JOIN (
//         SELECT block_id, COUNT(*) AS animal_count
//         FROM cows
//         WHERE is_active = true
//         GROUP BY block_id
//       ) c ON b.id = c.block_id
//       WHERE b.is_active = true AND b.admin_id = $1
//       GROUP BY block_type
//       ORDER BY block_type
//     `, [req.admin_id]);

//     res.json(result.rows);
//   } catch (err) {
//     console.error("Error fetching block types:", err);
//     res.status(500).json({ error: err.message });
//   }
// });

// app.get("/api/blocks/:id/animals", verifyToken, async (req, res) => {
//   const { id } = req.params;

//   if (!isValidUUID(id)) {
//     return res.status(400).json({ error: "Invalid block ID format" });
//   }

//   try {
//     // Ensure the block belongs to this admin
//     const blockCheck = await pool.query(
//       `SELECT id FROM blocks WHERE id = $1 AND admin_id = $2 AND is_active = true`,
//       [id, req.admin_id]
//     );
//     if (blockCheck.rows.length === 0) {
//       return res.status(404).json({ error: "Block not found" });
//     }

//     const result = await pool.query(`
//       SELECT
//         c.id::text,
//         c.tag_number,
//         c.breed,
//         c.age,
//         c.status
//       FROM cows c
//       WHERE c.block_id = $1 AND c.is_active = true
//       ORDER BY c.tag_number
//     `, [id]);

//     res.json(result.rows);
//   } catch (err) {
//     console.error("Error fetching block animals:", err);
//     res.status(500).json({ error: err.message });
//   }
// });

// app.get("/api/blocks/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;

//   if (!isValidUUID(id)) {
//     return res.status(400).json({ error: "Invalid block ID format" });
//   }

//   try {
//     const result = await pool.query(`
//       SELECT
//         id::text, block_name, description,
//         block_type, capacity, initial_status,
//         is_active, created_at
//       FROM blocks
//       WHERE id = $1 AND admin_id = $2 AND is_active = true
//     `, [id, req.admin_id]);

//     if (result.rows.length === 0) {
//       return res.status(404).json({ message: "Block not found" });
//     }

//     res.json(result.rows[0]);
//   } catch (err) {
//     console.error("Error fetching block:", err);
//     res.status(500).json({ error: err.message });
//   }
// });

// app.put("/api/blocks/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;

//   if (!isValidUUID(id)) {
//     return res.status(400).json({ error: "Invalid block ID format" });
//   }

//   try {
//     const { block_name, description, block_type, capacity, initial_status, is_active } = req.body;

//     // Ensure the block belongs to this admin
//     const blockCheck = await pool.query(
//       `SELECT id FROM blocks WHERE id = $1 AND admin_id = $2`,
//       [id, req.admin_id]
//     );
//     if (blockCheck.rows.length === 0) {
//       return res.status(404).json({ message: "Block not found or not owned by you" });
//     }

//     const result = await pool.query(
//       `UPDATE blocks
//        SET
//          block_name = COALESCE($1, block_name),
//          description = COALESCE($2, description),
//          block_type = COALESCE($3, block_type),
//          capacity = COALESCE($4, capacity),
//          initial_status = COALESCE($5, initial_status),
//          is_active = COALESCE($6, is_active)
//        WHERE id = $7
//        RETURNING id::text, block_name, description, block_type,
//                  capacity, initial_status, is_active, created_at`,
//       [
//         block_name?.trim() || null,
//         description?.trim() || null,
//         block_type || null,
//         capacity || null,
//         initial_status || null,
//         is_active,
//         id,
//       ]
//     );

//     res.json(result.rows[0]);
//   } catch (err) {
//     console.error("Error updating block:", err);
//     res.status(500).json({ error: err.message });
//   }
// });

// app.delete("/api/blocks/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;

//   if (!isValidUUID(id)) {
//     return res.status(400).json({ error: "Invalid block ID format" });
//   }

//   try {
//     // Ensure the block belongs to this admin
//     const blockCheck = await pool.query(
//       `SELECT id FROM blocks WHERE id = $1 AND admin_id = $2`,
//       [id, req.admin_id]
//     );
//     if (blockCheck.rows.length === 0) {
//       return res.status(404).json({ message: "Block not found or not owned by you" });
//     }

//     const result = await pool.query(
//       `UPDATE blocks SET is_active = false WHERE id = $1 RETURNING id`,
//       [id]
//     );

//     res.json({ message: "Block deleted successfully" });
//   } catch (err) {
//     console.error("Error deleting block:", err);
//     res.status(500).json({ error: err.message });
//   }
// });

// // ============================================================================
// // TREATMENT APIs
// // ============================================================================
// // ============================================================================
// // POST /api/treatments – Create treatment record + administration details
// // ============================================================================
// app.post("/api/treatments", verifyToken, async (req, res) => {
//   try {
//     const {
//       cowTag,
//       treatmentType,
//       medicationName,
//       diagnosis,
//       dosage,
//       route,               // administration_route
//       frequency,
//       duration,
//       treatmentDate,       // administration_date
//       treatmentTime,       // administration_time
//       requiresFollowup,
//       nextTreatmentDate,
//       followupInstructions,
//       notes,
//     } = req.body;

//     const adminId = req.user.admin_id;

//     // ===============================
//     // VALIDATION (unchanged)
//     // ===============================
//     if (!cowTag || !medicationName || !diagnosis || !treatmentDate) {
//       return res.status(400).json({
//         success: false,
//         message: "Required fields missing",
//       });
//     }

//     // ===============================
//     // GET cow_id (unchanged)
//     // ===============================
//     const cowResult = await pool.query(
//       `SELECT id FROM cows WHERE tag_number = $1 AND admin_id = $2`,
//       [cowTag, adminId]
//     );

//     if (cowResult.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Cow not found",
//       });
//     }
//     const cowId = cowResult.rows[0].id;

//     // ===============================
//     // INSERT into treatments (unchanged)
//     // ===============================
//     const treatmentResult = await pool.query(
//       `
//       INSERT INTO treatments (
//         cow_tag,
//         cow_id,
//         treatment_type,
//         medication_name,
//         diagnosis,
//         dosage,
//         administration_route,
//         frequency,
//         duration,
//         treatment_date,
//         treatment_time,
//         requires_followup,
//         next_treatment_date,
//         followup_instructions,
//         notes,
//         admin_id
//       )
//       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)
//       RETURNING *
//       `,
//       [
//         cowTag,
//         cowId,
//         treatmentType,
//         medicationName,
//         diagnosis,
//         dosage,
//         route,
//         frequency,
//         duration,
//         treatmentDate,
//         treatmentTime,
//         requiresFollowup || false,
//         nextTreatmentDate || null,
//         followupInstructions || null,
//         notes || null,
//         adminId
//       ]
//     );

//     const newTreatment = treatmentResult.rows[0];

//     // ===============================
//     // ✅ NEW: Insert into treatment_administration_details
//     // ===============================
//     await pool.query(
//       `
//       INSERT INTO treatment_administration_details (
//         treatment_id,
//         administration_date,
//         administration_time,
//         administration_route,
//         frequency,
//         duration,
//         notes,
//         admin_id
//       )
//       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
//       `,
//       [
//         newTreatment.id,
//         treatmentDate,
//         treatmentTime || null,
//         route,
//         frequency,
//         duration,
//         notes || null,
//         adminId
//       ]
//     );

//     // ===============================
//     // RESPONSE (unchanged format)
//     // ===============================
//     res.status(201).json({
//       success: true,
//       message: "Treatment record created",
//       data: newTreatment,
//     });

//   } catch (err) {
//     console.error("❌ Treatment creation error:", err);
//     res.status(500).json({
//       success: false,
//       message: "Failed to create treatment",
//     });
//   }
// });
// app.get("/api/treatments", verifyToken, async (req, res) => {

//   const adminId = req.user.admin_id;

//   try {

//     const result = await pool.query(
//       `
//       SELECT
//         id,
//         cow_tag,
//         treatment_type,
//         medication_name,
//         diagnosis,
//         treatment_date,
//         next_treatment_date,
//         requires_followup
//       FROM treatments
//       WHERE admin_id = $1
//       ORDER BY treatment_date DESC
//       `,
//       [adminId]
//     );

//     res.json(result.rows);

//   } catch (err) {

//     console.error("Error fetching treatments:", err);

//     res.status(500).json({
//       error: err.message
//     });

//   }
// });

// // GET /api/treatments/cow/:cowTag
// // app.get("/api/treatments/cow/:cowTag", verifyToken, async (req, res) => {
// //   const { cowTag } = req.params;
// //   const adminId = req.admin_id;
// //   try {
// //   const result = await pool.query(
// //   `SELECT t.id, t.treatment_type, t.treatment_date, t.medication_name, 
// //           t.diagnosis, t.dosage, t.administration_route, t.notes
// //    FROM treatments t
// //    JOIN cows c ON t.cow_tag = c.tag_number
// //    WHERE t.cow_tag = $1 AND t.admin_id = $2 AND c.is_active = true
// //    ORDER BY t.treatment_date DESC`,
// //   [cowTag, adminId]
// // );
// //     res.json({ success: true, data: result.rows });
// //   } catch (err) {
// //     console.error("Treatments fetch error:", err);
// //     res.status(500).json({ success: false, error: err.message });
// //   }
// // });
// app.get("/api/treatments/cow/:cowTag", verifyToken, async (req, res) => {
//   const { cowTag } = req.params;
//   const adminId = req.admin_id;
  
//   console.log(`[DEBUG] Fetching treatments for cowTag: ${cowTag}, adminId: ${adminId}`);
  
//   try {
//     const result = await pool.query(
//       `SELECT t.id, t.treatment_type, t.treatment_date, t.medication_name, 
//               t.diagnosis, t.dosage, t.administration_route, t.notes
//        FROM treatments t
//        JOIN cows c ON t.cow_id = c.id
//        WHERE t.cow_tag = $1 AND t.admin_id = $2 AND c.is_active = true
//        ORDER BY t.treatment_date DESC`,
//       [cowTag, adminId]
//     );
//     console.log(`[DEBUG] Found ${result.rows.length} treatment records for cow ${cowTag}`);
//     if (result.rows.length === 0) {
//       console.log(`[DEBUG] No records. Check: cow exists? cow_tag='${cowTag}'? admin_id='${adminId}'? cow.is_active=true?`);
//     }
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("[DEBUG] Treatments fetch error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
// app.get("/api/treatments/followups", verifyToken, async (req, res) => {
//   const adminId = req.user.admin_id;
//   try {
//     const result = await pool.query(
//       `
//       SELECT *
//       FROM treatments
//       WHERE requires_followup = true
//       AND next_treatment_date IS NOT NULL
//       AND admin_id = $1
//       ORDER BY next_treatment_date ASC
//       `,
//       [adminId]
//     );
//     res.json({
//       success: true,
//       data: result.rows,
//     });
//   } catch (err) {
//     res.status(500).json({ success: false });
//   }
// });
// app.delete("/api/treatments/:id", verifyToken, async (req, res) => {

//   const { id } = req.params;
//   const adminId = req.user.admin_id;

//   try {

//     const result = await pool.query(
//       `DELETE FROM treatments WHERE id = $1 AND admin_id = $2`,
//       [id, adminId]
//     );

//     if (result.rowCount === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Treatment not found"
//       });
//     }

//     res.json({
//       success: true,
//       message: "Treatment deleted",
//     });

//   } catch (err) {

//     res.status(500).json({ success: false });

//   }

// });
// app.post("/api/treatments/:id/administer", verifyToken, async (req, res) => {

//   const { id } = req.params;
//   const adminId = req.user.admin_id;

//   const {
//     administration_date,
//     administration_time,
//     administration_route,
//     frequency,
//     duration,
//     notes
//   } = req.body;

//   try {

//     const result = await pool.query(
//       `
//       INSERT INTO treatment_administration_details (
//         treatment_id,
//         administration_date,
//         administration_time,
//         administration_route,
//         frequency,
//         duration,
//         notes,
//         admin_id
//       )
//       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
//       RETURNING *
//       `,
//       [
//         id,
//         administration_date,
//         administration_time,
//         administration_route,
//         frequency,
//         duration,
//         notes,
//         adminId
//       ]
//     );

//     res.json({
//       success: true,
//       data: result.rows[0]
//     });

//   } catch (err) {

//     console.error(err);
//     res.status(500).json({ success: false });

//   }

// });
// app.patch("/api/treatments/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.user.admin_id; // ✅ IMPORTANT

//     const {
//       requiresFollowup,
//       nextTreatmentDate,
//       followupInstructions,
//       notes
//     } = req.body;

//     // ===============================
//     // BUILD DYNAMIC QUERY
//     // ===============================
//     let updateFields = [];
//     let values = [];
//     let paramIndex = 1;

//     if (requiresFollowup !== undefined) {
//       updateFields.push(`requires_followup = $${paramIndex}`);
//       values.push(requiresFollowup);
//       paramIndex++;
//     }

//     if (nextTreatmentDate !== undefined) {
//       updateFields.push(`next_treatment_date = $${paramIndex}`);
//       values.push(nextTreatmentDate);
//       paramIndex++;
//     }

//     if (followupInstructions !== undefined) {
//       updateFields.push(`followup_instructions = $${paramIndex}`);
//       values.push(followupInstructions);
//       paramIndex++;
//     }

//     if (notes !== undefined) {
//       updateFields.push(`notes = $${paramIndex}`);
//       values.push(notes);
//       paramIndex++;
//     }

//     if (updateFields.length === 0) {
//       return res.status(400).json({
//         success: false,
//         message: "No fields to update"
//       });
//     }

//     // ✅ Add id + admin filter
//     values.push(id);
//     values.push(adminId);

//     const query = `
//       UPDATE treatments
//       SET ${updateFields.join(', ')},
//           updated_at = NOW()
//       WHERE id = $${paramIndex} AND admin_id = $${paramIndex + 1}
//       RETURNING *;
//     `;

//     const result = await pool.query(query, values);

//     if (result.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Treatment not found or access denied"
//       });
//     }

//     res.json({
//       success: true,
//       message: "Treatment updated successfully",
//       data: result.rows[0]
//     });

//   } catch (err) {
//     console.error("Error updating treatment:", err);

//     res.status(500).json({
//       success: false,
//       message: "Failed to update treatment",
//       error: err.message
//     });
//   }
// });
// // ============================================================================
// // INVENTORY APIs (JWT BASED - SaaS READY)
// // ============================================================================
// // ===============================
// // GET ALL INVENTORY ITEMS
// // ===============================
// app.get("/api/inventory", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `SELECT
//          id,
//          name,
//          category,
//          opening_balance,
//          current_stock,
//          min_threshold,
//          unit,
//          last_updated
//        FROM inventory_items
//        WHERE admin_id = $1
//        ORDER BY name`,
//       [adminId]
//     );
//     res.json(result.rows);
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Failed to fetch inventory" });
//   }
// });


// // ===============================
// // ADD INVENTORY ITEM
// // ===============================
// app.post("/api/inventory", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const {
//       name,
//       category,
//       opening_balance,
//       current_stock,
//       min_threshold,
//       unit,
//     } = req.body;
 
//     // Validate required fields
//     if (
//       !name ||
//       !category ||
//       opening_balance == null ||
//       current_stock == null ||
//       min_threshold == null ||
//       !unit
//     ) {
//       return res.status(400).json({ error: "Missing required fields" });
//     }
 
//     // Convert numeric values
//     const openingBalanceNum = parseFloat(opening_balance);
//     const currentStockNum   = parseFloat(current_stock);
//     const minThresholdNum   = parseFloat(min_threshold);
 
//     // Validate numeric fields
//     if (
//       isNaN(openingBalanceNum) ||
//       isNaN(currentStockNum)   ||
//       isNaN(minThresholdNum)
//     ) {
//       return res.status(400).json({ error: "Invalid numeric values" });
//     }
 
//     // Insert inventory item (cow_id removed — column does not exist in table)
//     const result = await pool.query(
//       `INSERT INTO inventory_items
//          (name, category, opening_balance, current_stock, min_threshold, unit, admin_id)
//        VALUES ($1, $2, $3, $4, $5, $6, $7)
//        RETURNING *`,
//       [
//         name,
//         category,
//         openingBalanceNum,
//         currentStockNum,
//         minThresholdNum,
//         unit,
//         adminId,
//       ]
//     );
 
//     res.status(201).json(result.rows[0]);
//   } catch (err) {
//     console.error("Inventory add error:", err);
//     res.status(500).json({ error: "Failed to add item" });
//   }
// });
 
// // ===============================
// // UPDATE INVENTORY ITEM
// // ===============================
// app.put("/api/inventory/:id", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const { id } = req.params;
//     const { name, category, current_stock, min_threshold, unit, cow_id } = req.body;

//     const result = await pool.query(
//       `
//       UPDATE inventory_items
//       SET
//         name = $1,
//         category = $2,
//         current_stock = $3,
//         min_threshold = $4,
//         unit = $5,
//         cow_id = $6,
//         last_updated = CURRENT_TIMESTAMP
//       WHERE id = $7 AND admin_id = $8
//       RETURNING *
//       `,
//       [name, category, current_stock, min_threshold, unit, cow_id || null, id, adminId]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({ error: "Item not found" });
//     }

//     res.json(result.rows[0]);
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Update failed" });
//   }
// });

// // ===============================
// // DELETE INVENTORY ITEM
// // ===============================
// app.delete("/api/inventory/:id", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const { id } = req.params;

//     await pool.query(
//       `DELETE FROM inventory_items WHERE id = $1 AND admin_id = $2`,
//       [id, adminId]
//     );

//     res.json({ success: true });
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Delete failed" });
//   }
// });

// // ===============================
// // GET TRANSACTIONS FOR AN ITEM
// // ===============================
// app.get("/api/inventory/:id/transactions", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const { id } = req.params;

//     const result = await pool.query(
//       `
//       SELECT *
//       FROM inventory_transactions
//       WHERE inventory_item_id = $1 AND admin_id = $2
//       ORDER BY transaction_date DESC
//       `,
//       [id, adminId]
//     );

//     res.json(result.rows);
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Failed to fetch transactions" });
//   }
// });

// // ===============================
// // ADD TRANSACTION (IN/OUT)
// // ===============================
// app.post("/api/inventory/:id/transaction", verifyToken, async (req, res) => {
//   const client = await pool.connect();

//   try {
//     const adminId = req.admin_id;
//     const { id } = req.params;
//     const { transaction_type, quantity, reason, cow_id } = req.body;

//     // Validate required fields
//     if (!transaction_type || !quantity || !reason) {
//       return res.status(400).json({ error: "Missing required fields" });
//     }

//     await client.query("BEGIN");

//     // Get current stock
//     const itemRes = await client.query(
//       `SELECT current_stock FROM inventory_items WHERE id = $1 AND admin_id = $2`,
//       [id, adminId]
//     );

//     if (itemRes.rows.length === 0) {
//       throw new Error("Item not found");
//     }

//     let currentStock = parseFloat(itemRes.rows[0].current_stock);
//     let newStock =
//       transaction_type === "In"
//         ? currentStock + quantity
//         : currentStock - quantity;

//     if (newStock < 0) throw new Error("Insufficient stock");

//     // Insert transaction
//     await client.query(
//       `
//       INSERT INTO inventory_transactions
//       (inventory_item_id, transaction_type, quantity, reason, admin_id, cow_id)
//       VALUES ($1, $2, $3, $4, $5, $6)
//       `,
//       [id, transaction_type, quantity, reason, adminId, cow_id || null]
//     );

//     // Update stock
//     await client.query(
//       `
//       UPDATE inventory_items
//       SET current_stock = $1, last_updated = CURRENT_TIMESTAMP
//       WHERE id = $2 AND admin_id = $3
//       `,
//       [newStock, id, adminId]
//     );

//     await client.query("COMMIT");

//     res.json({ success: true, newStock });
//   } catch (err) {
//     await client.query("ROLLBACK");
//     console.error(err);
//     res.status(400).json({ error: err.message });
//   } finally {
//     client.release();
//   }
// });

// app.get("/api/cows/:cowId/milk", verifyToken, async (req, res) => {
//   const { cowId } = req.params;

//   try {
//     const admin_id = req.admin_id; // ✅ IMPORTANT

//     const result = await pool.query(
//       `
//       SELECT 
//         id,
//         entry_date,
//         morning_milk,
//         COALESCE(evening_milk, 0) as evening_milk,
//         COALESCE(total_milk, morning_milk + COALESCE(evening_milk, 0)) as total_milk
//       FROM milk_production_entries
//       WHERE cow_id = $1
//       AND admin_id = $2   -- ✅ ADDED
//       ORDER BY entry_date DESC
//       `,
//       [cowId, admin_id]
//     );

//     res.status(200).json(result.rows);

//   } catch (error) {
//     console.error("Milk fetch error:", error);
//     res.status(500).json({
//       message: "Failed to fetch milk records",
//     });
//   }
// });

// // ===============================
// // HEALTH REPORTS API
// // ===============================

// // Get health reports with filters (Day/Week/Month/Custom)
// app.get("/api/reports/health", async (req, res) => {
//   const { filter = "month", startDate, endDate, priority, issueType } = req.query;

//   try {
//     let dateCondition = "";
//     let groupBy = "";
//     let params = [];
//     let paramIndex = 1;

//     // Date filtering logic
//     if (filter === "day") {
//       dateCondition = "DATE(created_at) = CURRENT_DATE";
//       groupBy = "DATE(created_at)";
//     } else if (filter === "week") {
//       dateCondition = "created_at >= CURRENT_DATE - INTERVAL '7 days'";
//       groupBy = "DATE(created_at)";
//     } else if (filter === "month") {
//       dateCondition = "created_at >= DATE_TRUNC('month', CURRENT_DATE)";
//       groupBy = "DATE(created_at)";
//     } else if (filter === "year") {
//       dateCondition = "created_at >= DATE_TRUNC('year', CURRENT_DATE)";
//       groupBy = "TO_CHAR(created_at, 'YYYY-MM')";
//     } else if (filter === "custom" && startDate && endDate) {
//       dateCondition = `DATE(created_at) BETWEEN $${paramIndex} AND $${paramIndex + 1}`;
//       params.push(startDate, endDate);
//       paramIndex += 2;
//       groupBy = "DATE(created_at)";
//     }

//     // Base query for summary
//     let summaryQuery = `
//       SELECT 
//         COUNT(*) as total_issues,
//         COUNT(CASE WHEN priority = 'High' THEN 1 END) as high_priority,
//         COUNT(CASE WHEN priority = 'Medium' THEN 1 END) as medium_priority,
//         COUNT(CASE WHEN priority = 'Low' THEN 1 END) as low_priority,
//         COUNT(CASE WHEN immediate_action_required = true THEN 1 END) as immediate_action_needed,
//         COUNT(DISTINCT cow_tag) as affected_cows,
//         COUNT(DISTINCT issue_type) as issue_types,
//         COUNT(CASE WHEN treatment_given IS NOT NULL AND treatment_given != '' THEN 1 END) as treated_count,
//         MIN(created_at) as earliest_issue,
//         MAX(created_at) as latest_issue
//       FROM issues_reports
//       WHERE ${dateCondition}
//     `;

//     // Add priority filter if provided
//     if (priority && priority !== 'All') {
//       summaryQuery += ` AND priority = $${paramIndex}`;
//       params.push(priority);
//       paramIndex++;
//     }

//     // Add issue type filter if provided
//     if (issueType && issueType !== 'All') {
//       summaryQuery += ` AND issue_type = $${paramIndex}`;
//       params.push(issueType);
//       paramIndex++;
//     }

//     const summaryResult = await pool.query(summaryQuery, params);

//     // Get daily breakdown
//     let dailyQuery = `
//       SELECT 
//         ${groupBy} as date,
//         COUNT(*) as total,
//         COUNT(CASE WHEN priority = 'High' THEN 1 END) as high_count,
//         COUNT(CASE WHEN priority = 'Medium' THEN 1 END) as medium_count,
//         COUNT(CASE WHEN priority = 'Low' THEN 1 END) as low_count,
//         COUNT(CASE WHEN immediate_action_required = true THEN 1 END) as urgent_count
//       FROM issues_reports
//       WHERE ${dateCondition}
//     `;

//     // Reset params for daily query
//     params = params.slice(0, paramIndex - 1);
    
//     if (priority && priority !== 'All') {
//       dailyQuery += ` AND priority = $${paramIndex}`;
//       params.push(priority);
//       paramIndex++;
//     }

//     if (issueType && issueType !== 'All') {
//       dailyQuery += ` AND issue_type = $${paramIndex}`;
//       params.push(issueType);
//       paramIndex++;
//     }

//     dailyQuery += ` GROUP BY ${groupBy} ORDER BY date DESC`;

//     const dailyResult = await pool.query(dailyQuery, params);

//     // Get issue type breakdown
//     const typeQuery = `
//       SELECT 
//         issue_type,
//         COUNT(*) as count,
//         COUNT(CASE WHEN priority = 'High' THEN 1 END) as high_priority,
//         COUNT(CASE WHEN immediate_action_required = true THEN 1 END) as urgent,
//         MAX(created_at) as latest_occurrence
//       FROM issues_reports
//       WHERE ${dateCondition}
//       GROUP BY issue_type
//       ORDER BY count DESC
//     `;

//     const typeResult = await pool.query(typeQuery, params.slice(0, paramIndex - 1));

//     // Get priority distribution
//     const priorityQuery = `
//       SELECT 
//         priority,
//         COUNT(*) as count,
//         COUNT(CASE WHEN immediate_action_required = true THEN 1 END) as requires_action,
//         ROUND(AVG(EXTRACT(EPOCH FROM (NOW() - created_at))/3600)::numeric, 1) as avg_hours_ago
//       FROM issues_reports
//       WHERE ${dateCondition}
//       GROUP BY priority
//       ORDER BY 
//         CASE priority 
//           WHEN 'High' THEN 1 
//           WHEN 'Medium' THEN 2 
//           WHEN 'Low' THEN 3 
//         END
//     `;

//     const priorityResult = await pool.query(priorityQuery, params.slice(0, paramIndex - 1));

//     // Get top issues
//     const topIssuesQuery = `
//       SELECT 
//         issue_name,
//         COUNT(*) as occurrence_count,
//         COUNT(CASE WHEN priority = 'High' THEN 1 END) as high_priority_count,
//         MAX(created_at) as last_reported
//       FROM issues_reports
//       WHERE ${dateCondition}
//       GROUP BY issue_name
//       ORDER BY occurrence_count DESC
//       LIMIT 10
//     `;

//     const topIssuesResult = await pool.query(topIssuesQuery, params.slice(0, paramIndex - 1));

//     // Calculate trends
//     const trendsQuery = `
//       WITH weekly_stats AS (
//         SELECT 
//           DATE_TRUNC('week', created_at) as week,
//           COUNT(*) as weekly_count
//         FROM issues_reports
//         WHERE created_at >= CURRENT_DATE - INTERVAL '8 weeks'
//         GROUP BY DATE_TRUNC('week', created_at)
//         ORDER BY week DESC
//         LIMIT 2
//       )
//       SELECT 
//         MAX(CASE WHEN week = (SELECT MAX(week) FROM weekly_stats) THEN weekly_count END) as current_week,
//         MAX(CASE WHEN week = (SELECT MIN(week) FROM weekly_stats) THEN weekly_count END) as previous_week
//       FROM weekly_stats
//     `;

//     const trendsResult = await pool.query(trendsQuery);

//     const currentWeek = trendsResult.rows[0]?.current_week || 0;
//     const previousWeek = trendsResult.rows[0]?.previous_week || 0;
//     const trend = previousWeek > 0 
//       ? ((currentWeek - previousWeek) / previousWeek * 100).toFixed(1)
//       : 0;

//     res.json({
//       success: true,
//       filter,
//       summary: {
//         total_issues: parseInt(summaryResult.rows[0].total_issues) || 0,
//         high_priority: parseInt(summaryResult.rows[0].high_priority) || 0,
//         medium_priority: parseInt(summaryResult.rows[0].medium_priority) || 0,
//         low_priority: parseInt(summaryResult.rows[0].low_priority) || 0,
//         immediate_action_needed: parseInt(summaryResult.rows[0].immediate_action_needed) || 0,
//         affected_cows: parseInt(summaryResult.rows[0].affected_cows) || 0,
//         issue_types: parseInt(summaryResult.rows[0].issue_types) || 0,
//         treated_count: parseInt(summaryResult.rows[0].treated_count) || 0,
//         trend_percentage: trend,
//         trend_direction: trend > 0 ? 'up' : trend < 0 ? 'down' : 'stable'
//       },
//       daily_data: dailyResult.rows,
//       issue_type_breakdown: typeResult.rows,
//       priority_breakdown: priorityResult.rows,
//       top_issues: topIssuesResult.rows
//     });

//   } catch (error) {
//     console.error("Health Report Error:", error);
//     res.status(500).json({ 
//       success: false, 
//       error: "Failed to generate health report" 
//     });
//   }
// });

// // Get detailed health issues with pagination
// app.get("/api/reports/health/details", async (req, res) => {
//   const { 
//     page = 1, 
//     limit = 20, 
//     priority, 
//     issueType, 
//     status,
//     startDate,
//     endDate 
//   } = req.query;

//   try {
//     const offset = (page - 1) * limit;
//     let conditions = [];
//     let params = [];
//     let paramIndex = 1;

//     if (priority && priority !== 'All') {
//       conditions.push(`priority = $${paramIndex}`);
//       params.push(priority);
//       paramIndex++;
//     }

//     if (issueType && issueType !== 'All') {
//       conditions.push(`issue_type = $${paramIndex}`);
//       params.push(issueType);
//       paramIndex++;
//     }

//     if (startDate && endDate) {
//       conditions.push(`DATE(created_at) BETWEEN $${paramIndex} AND $${paramIndex + 1}`);
//       params.push(startDate, endDate);
//       paramIndex += 2;
//     }

//     const whereClause = conditions.length > 0 
//       ? `WHERE ${conditions.join(' AND ')}` 
//       : '';

//     // Get total count
//     const countQuery = `
//       SELECT COUNT(*) as total 
//       FROM issues_reports 
//       ${whereClause}
//     `;
//     const countResult = await pool.query(countQuery, params);
//     const total = parseInt(countResult.rows[0].total);

//     // Get paginated data
//     const dataQuery = `
//       SELECT 
//         id,
//         cow_tag,
//         issue_type,
//         issue_name,
//         notes,
//         treatment_given,
//         priority,
//         immediate_action_required as immediate_action,
//         description,
//         created_at,
//         EXTRACT(DAY FROM (NOW() - created_at))::integer as days_ago
//       FROM issues_reports
//       ${whereClause}
//       ORDER BY 
//         CASE priority 
//           WHEN 'High' THEN 1 
//           WHEN 'Medium' THEN 2 
//           WHEN 'Low' THEN 3 
//         END,
//         created_at DESC
//       LIMIT $${paramIndex} OFFSET $${paramIndex + 1}
//     `;

//     params.push(limit, offset);
//     const dataResult = await pool.query(dataQuery, params);

//     res.json({
//       success: true,
//       data: dataResult.rows,
//       pagination: {
//         page: parseInt(page),
//         limit: parseInt(limit),
//         total,
//         pages: Math.ceil(total / limit)
//       }
//     });

//   } catch (error) {
//     console.error("Health Details Error:", error);
//     res.status(500).json({ 
//       success: false, 
//       error: "Failed to fetch health details" 
//     });
//   }
// });

// // Get health statistics overview
// app.get("/api/reports/health/statistics", async (req, res) => {
//   try {
//     const result = await pool.query(`
//       WITH current_month AS (
//         SELECT 
//           COUNT(*) as monthly_total,
//           COUNT(CASE WHEN priority = 'High' THEN 1 END) as monthly_high,
//           COUNT(CASE WHEN immediate_action_required = true THEN 1 END) as monthly_urgent
//         FROM issues_reports
//         WHERE created_at >= DATE_TRUNC('month', CURRENT_DATE)
//       ),
//       previous_month AS (
//         SELECT COUNT(*) as prev_month_total
//         FROM issues_reports
//         WHERE created_at >= DATE_TRUNC('month', CURRENT_DATE - INTERVAL '1 month')
//           AND created_at < DATE_TRUNC('month', CURRENT_DATE)
//       ),
//       issue_stats AS (
//         SELECT 
//           COUNT(DISTINCT issue_type) as unique_issue_types,
//           COUNT(DISTINCT issue_name) as unique_issue_names,
//           COUNT(DISTINCT cow_tag) as unique_cows_affected,
//           AVG(EXTRACT(EPOCH FROM (NOW() - created_at))/3600)::numeric(10,1) as avg_age_hours,
//           MAX(created_at) as latest_issue,
//           MIN(created_at) as earliest_issue
//         FROM issues_reports
//       ),
//       priority_stats AS (
//         SELECT 
//           priority,
//           COUNT(*) as count,
//           ROUND(AVG(EXTRACT(EPOCH FROM (NOW() - created_at))/3600)::numeric, 1) as avg_resolution_hours
//         FROM issues_reports
//         WHERE created_at >= CURRENT_DATE - INTERVAL '30 days'
//         GROUP BY priority
//       )
//       SELECT 
//         cm.*,
//         pm.prev_month_total,
//         iss.*,
//         COALESCE(
//           (SELECT json_agg(json_build_object(
//             'priority', priority,
//             'count', count,
//             'avg_age', avg_resolution_hours
//           )) FROM priority_stats
//         ) as priority_breakdown
//       FROM current_month cm, previous_month pm, issue_stats iss
//     `);

//     const stats = result.rows[0];
//     const monthlyChange = stats.prev_month_total > 0 
//       ? ((stats.monthly_total - stats.prev_month_total) / stats.prev_month_total * 100).toFixed(1)
//       : 100;

//     res.json({
//       success: true,
//       data: {
//         ...stats,
//         monthly_change: monthlyChange,
//         monthly_change_direction: monthlyChange > 0 ? 'up' : 'down'
//       }
//     });

//   } catch (error) {
//     console.error("Health Statistics Error:", error);
//     res.status(500).json({ 
//       success: false, 
//       error: "Failed to fetch health statistics" 
//     });
//   }
// });

// // Get issues by cow
// app.get("/api/reports/health/cow/:cowTag", async (req, res) => {
//   const { cowTag } = req.params;

//   try {
//     const result = await pool.query(`
//       SELECT 
//         id,
//         issue_type,
//         issue_name,
//         notes,
//         treatment_given,
//         priority,
//         immediate_action_required,
//         description,
//         created_at,
//         EXTRACT(DAY FROM (NOW() - created_at))::integer as days_ago,
//         CASE 
//           WHEN created_at >= CURRENT_DATE - INTERVAL '7 days' THEN 'Recent'
//           WHEN created_at >= CURRENT_DATE - INTERVAL '30 days' THEN 'This Month'
//           ELSE 'Older'
//         END as period
//       FROM issues_reports
//       WHERE cow_tag = $1
//       ORDER BY created_at DESC
//     `, [cowTag]);

//     // Group by period
//     const grouped = {
//       recent: result.rows.filter(r => r.period === 'Recent'),
//       thisMonth: result.rows.filter(r => r.period === 'This Month'),
//       older: result.rows.filter(r => r.period === 'Older')
//     };

//     res.json({
//       success: true,
//       cow_tag: cowTag,
//       total_issues: result.rows.length,
//       grouped,
//       data: result.rows
//     });

//   } catch (error) {
//     console.error("Cow Health Issues Error:", error);
//     res.status(500).json({ 
//       success: false, 
//       error: "Failed to fetch cow health issues" 
//     });
//   }
// });

// // Get health issues summary for dashboard
// app.get("/api/reports/health/summary", async (req, res) => {
//   try {
//     const result = await pool.query(`
//       WITH recent_issues AS (
//         SELECT 
//           COUNT(*) as total_recent,
//           COUNT(CASE WHEN priority = 'High' THEN 1 END) as recent_high,
//           COUNT(CASE WHEN immediate_action_required = true THEN 1 END) as recent_urgent
//         FROM issues_reports
//         WHERE created_at >= CURRENT_DATE - INTERVAL '7 days'
//       ),
//       priority_counts AS (
//         SELECT 
//           priority,
//           COUNT(*) as count
//         FROM issues_reports
//         WHERE created_at >= CURRENT_DATE - INTERVAL '30 days'
//         GROUP BY priority
//       ),
//       top_issues AS (
//         SELECT 
//           issue_name,
//           COUNT(*) as occurrence
//         FROM issues_reports
//         WHERE created_at >= CURRENT_DATE - INTERVAL '30 days'
//         GROUP BY issue_name
//         ORDER BY occurrence DESC
//         LIMIT 5
//       ),
//       daily_trend AS (
//         SELECT 
//           DATE(created_at) as date,
//           COUNT(*) as count
//         FROM issues_reports
//         WHERE created_at >= CURRENT_DATE - INTERVAL '7 days'
//         GROUP BY DATE(created_at)
//         ORDER BY date DESC
//       )
//       SELECT 
//         (SELECT row_to_json(recent_issues) FROM recent_issues) as recent,
//         (SELECT json_agg(priority_counts) FROM priority_counts) as priority_breakdown,
//         (SELECT json_agg(top_issues) FROM top_issues) as top_issues,
//         (SELECT json_agg(daily_trend) FROM daily_trend) as daily_trend
//     `);

//     res.json({
//       success: true,
//       data: result.rows[0]
//     });

//   } catch (error) {
//     console.error("Health Summary Error:", error);
//     res.status(500).json({ 
//       success: false, 
//       error: "Failed to fetch health summary" 
//     });
//   }
// });

// // Update issue status/treatment
// app.patch("/api/healthissue/:id", async (req, res) => {
//   const { id } = req.params;
//   const { 
//     treatment_given, 
//     notes, 
//     status,
//     resolved,
//     resolution,
//     resolvedById,
//     resolvedByRole
//   } = req.body;

//   try {
//     const result = await pool.query(`
//       UPDATE issues_reports
//       SET 
//         treatment_given = COALESCE($1, treatment_given),
//         notes = COALESCE($2, notes),
//         status = COALESCE($3, status),

//         resolved = COALESCE($4, resolved),
//         resolution = COALESCE($5, resolution),
//         resolved_by_id = COALESCE($6, resolved_by_id),
//         resolved_by_role = COALESCE($7, resolved_by_role),
//         resolved_date = CASE 
//           WHEN $4 = true THEN NOW() 
//           ELSE resolved_date 
//         END

//       WHERE id = $8
//       RETURNING *
//     `, [
//       treatment_given,
//       notes,
//       status,
//       resolved,
//       resolution,
//       resolvedById,
//       resolvedByRole,
//       id
//     ]);

//     if (result.rows.length === 0) {
//       return res.status(404).json({ 
//         success: false, 
//         message: "Issue not found" 
//       });
//     }

//     res.json({
//       success: true,
//       message: "Issue updated successfully",
//       data: result.rows[0]
//     });

//   } catch (error) {
//     console.error("Update Issue Error:", error);
//     res.status(500).json({ 
//       success: false, 
//       error: "Failed to update issue" 
//     });
//   }
// });
// // ============================================================================
// // GET all health issues (for listing / dashboard)
// // ============================================================================
// app.get("/api/healthissue", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.user.admin_id;
//     const { priority, cowTag, limit = 50, offset = 0 } = req.query;

//     let query = `
//       SELECT
//         ir.id,
//         ir.cow_tag,
//         ir.cow_id,
//         ir.calf_id,
//         ir.calf_tag,
//         ir.issue_type,
//         ir.issue_name,
//         ir.notes,
//         ir.treatment_given,
//         ir.priority,
//         ir.immediate_action_required,
//         ir.description,
//         ir.created_at,
//         ir.is_active,
//         ir.admin_id
//       FROM issues_reports ir
//       WHERE ir.admin_id = $1
//     `;

//     const params = [adminId];
//     let paramIndex = 2;

//     if (priority) {
//       query += ` AND ir.priority = $${paramIndex}`;
//       params.push(priority);
//       paramIndex++;
//     }
//     if (cowTag) {
//       query += ` AND ir.cow_tag = $${paramIndex}`;
//       params.push(cowTag);
//       paramIndex++;
//     }

//     query += ` ORDER BY ir.created_at DESC LIMIT $${paramIndex} OFFSET $${paramIndex + 1}`;
//     params.push(parseInt(limit), parseInt(offset));

//     const result = await pool.query(query, params);

//     res.json({
//       success: true,
//       data: result.rows,
//       pagination: { limit: parseInt(limit), offset: parseInt(offset), total: result.rows.length }
//     });
//   } catch (error) {
//     console.error("GET /api/healthissue error:", error);
//     res.status(500).json({ success: false, message: "Failed to fetch health issues" });
//   }
// });

// // ============================================================================
// // GET single health issue by ID (for clicking on a specific report)
// // ============================================================================
// // Get single health issue by ID
// app.get("/api/healthissue/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.user.admin_id;

//     const uuidRegex = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
//     if (!uuidRegex.test(id)) {
//       return res.status(400).json({ success: false, message: "Invalid issue ID format" });
//     }

//     const result = await pool.query(`
//       SELECT
//         id, cow_tag, cow_id, calf_id, calf_tag,
//         issue_type, issue_name, notes, treatment_given,
//         priority, immediate_action_required, description,
//         created_at, is_active, admin_id
//       FROM issues_reports
//       WHERE id = $1 AND admin_id = $2
//     `, [id, adminId]);

//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Health issue not found" });
//     }

//     res.json({ success: true, data: result.rows[0] });
//   } catch (err) {
//     console.error("GET /api/healthissue/:id error:", err);
//     res.status(500).json({ success: false, message: "Failed to fetch issue" });
//   }
// });
// // Update treatment record
// app.put("/api/treatments/:id", async (req, res) => {
//   try {
//     const { id } = req.params;
//     const {
//       treatmentType,
//       medicationName,
//       diagnosis,
//       dosage,
//       route,
//       frequency,
//       duration,
//       treatmentDate,
//       treatmentTime,
//       requiresFollowup,
//       nextTreatmentDate,
//       followupInstructions,
//       notes,
//     } = req.body;

//     const result = await pool.query(
//       `
//       UPDATE treatments
//       SET 
//         treatment_type = COALESCE($1, treatment_type),
//         medication_name = COALESCE($2, medication_name),
//         diagnosis = COALESCE($3, diagnosis),
//         dosage = COALESCE($4, dosage),
//         administration_route = COALESCE($5, administration_route),
//         frequency = COALESCE($6, frequency),
//         duration = COALESCE($7, duration),
//         treatment_date = COALESCE($8, treatment_date),
//         treatment_time = COALESCE($9, treatment_time),
//         requires_followup = COALESCE($10, requires_followup),
//         next_treatment_date = COALESCE($11, next_treatment_date),
//         followup_instructions = COALESCE($12, followup_instructions),
//         notes = COALESCE($13, notes),
//         updated_at = CURRENT_TIMESTAMP
//       WHERE id = $14
//       RETURNING *
//       `,
//       [
//         treatmentType,
//         medicationName,
//         diagnosis,
//         dosage,
//         route,
//         frequency,
//         duration,
//         treatmentDate,
//         treatmentTime,
//         requiresFollowup,
//         nextTreatmentDate,
//         followupInstructions,
//         notes,
//         id
//       ]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({ 
//         success: false, 
//         message: "Treatment not found" 
//       });
//     }

//     res.json({
//       success: true,
//       message: "Treatment updated successfully",
//       data: result.rows[0]
//     });

//   } catch (err) {
//     console.error("Update treatment error:", err);
//     res.status(500).json({ 
//       success: false, 
//       message: "Failed to update treatment" 
//     });
//   }
// });

// // DELETE staff member by ID
// app.delete("/api/staff/:id", async (req, res) => {
//   try {
//     const { id } = req.params;

//     const result = await pool.query(
//       "DELETE FROM staff_users WHERE id = $1 RETURNING id",
//       [id]
//     );

//     if (result.rowCount === 0) {
//       return res.status(404).json({ message: "Staff member not found" });
//     }

//     res.status(200).json({ success: true, message: "Staff deleted successfully" });
//   } catch (error) {
//     console.error("Delete staff error:", error);
//     res.status(500).json({ message: "Server error" });
//   }
// });

// /* =======================
//    FEED CONSUMPTION API
// ======================= */
// app.post("/api/feed", verifyToken, async (req, res) => {
//   const {
//     blockId,
//     cowId,
//     calfId,
//     sameFeedForAll,
//     date,
//     dynamicFeeds = [],

//     // ── static feed fields ───────────────────────────────────────────────
//     morning_dry_grass = 0,
//     evening_dry_grass = 0,

//     morning_green_grass = 0,
//     evening_green_grass = 0,

//     morning_rm = 0,
//     evening_rm = 0,

//     morning_maize = 0,
//     evening_maize = 0,

//     morning_protein = 0,
//     evening_protein = 0,

//     morning_oil_cakes = 0,
//     evening_oil_cakes = 0,

//     morning_mineral = 0,
//     evening_mineral = 0,

//     morning_salts = 0,
//     evening_salts = 0,

//     // ── supplements ──────────────────────────────────────────────────────
//     calcium = 0,
//     magnesium = 0,
//     jaggery = 0,
//     mustard_oil = 0,
//   } = req.body;

//   const adminId = req.admin_id;
//   const client = await pool.connect();

//   try {
//     await client.query("BEGIN");

//     // ─────────────────────────────────────────────────────────────────────
//     // Resolve affected animals
//     // ─────────────────────────────────────────────────────────────────────

//     let cows = [];
//     let calves = [];

//     if (sameFeedForAll) {
//       if (!blockId) {
//         throw new Error("blockId required");
//       }

//       // cows
//       const cowResult = await client.query(
//         `SELECT id
//          FROM cows
//          WHERE block_id = $1
//          AND admin_id = $2`,
//         [blockId, adminId]
//       );

//       cows = cowResult.rows.map((c) => c.id);

//       // calves
//       const calfResult = await client.query(
//         `SELECT id
//          FROM calves
//          WHERE block_id = $1
//          AND admin_id = $2`,
//         [blockId, adminId]
//       );

//       calves = calfResult.rows.map((c) => c.id);

//       if (cows.length === 0 && calves.length === 0) {
//         throw new Error("No animals found in block");
//       }

//     } else {

//       // Individual cow
//       if (cowId) {
//         const cowResult = await client.query(
//           `SELECT id
//            FROM cows
//            WHERE id = $1
//            AND admin_id = $2`,
//           [cowId, adminId]
//         );

//         if (cowResult.rowCount === 0) {
//           throw new Error("Cow not found");
//         }

//         cows = [cowId];
//       }

//       // Individual calf
//       if (calfId) {
//         const calfResult = await client.query(
//           `SELECT id
//            FROM calves
//            WHERE id = $1
//            AND admin_id = $2`,
//           [calfId, adminId]
//         );

//         if (calfResult.rowCount === 0) {
//           throw new Error("Calf not found");
//         }

//         calves = [calfId];
//       }

//       if (!cowId && !calfId) {
//         throw new Error("cowId or calfId required");
//       }
//     }

//     const totalAnimals = cows.length + calves.length;

//     // ─────────────────────────────────────────────────────────────────────
//     // Insert main feed entry
//     // ─────────────────────────────────────────────────────────────────────

//     const feedEntryResult = await client.query(
//       `
//       INSERT INTO feed_consumption_entries (
//         block_id,
//         cow_id,
//         calf_id,
//         same_feed_for_all,
//         entry_date,

//         morning_dry_grass,
//         evening_dry_grass,

//         morning_green_grass,
//         evening_green_grass,

//         morning_rm,
//         evening_rm,

//         morning_maize,
//         evening_maize,

//         morning_protein,
//         evening_protein,

//         morning_oil_cakes,
//         evening_oil_cakes,

//         morning_mineral,
//         evening_mineral,

//         morning_salts,
//         evening_salts,

//         calcium,
//         magnesium,
//         jaggery,
//         mustard_oil,

//         admin_id
//       )
//       VALUES (
//         $1,  $2,  $3,  $4,  $5,
//         $6,  $7,  $8,  $9,  $10,
//         $11, $12, $13, $14, $15,
//         $16, $17, $18, $19, $20,
//         $21, $22, $23, $24, $25,
//         $26
//       )
//       RETURNING id
//       `,
//       [
//         blockId,

//         sameFeedForAll ? null : (cowId || null),
//         sameFeedForAll ? null : (calfId || null),

//         sameFeedForAll,
//         date,

//         Number(morning_dry_grass) || 0,
//         Number(evening_dry_grass) || 0,

//         Number(morning_green_grass) || 0,
//         Number(evening_green_grass) || 0,

//         Number(morning_rm) || 0,
//         Number(evening_rm) || 0,

//         Number(morning_maize) || 0,
//         Number(evening_maize) || 0,

//         Number(morning_protein) || 0,
//         Number(evening_protein) || 0,

//         Number(morning_oil_cakes) || 0,
//         Number(evening_oil_cakes) || 0,

//         Number(morning_mineral) || 0,
//         Number(evening_mineral) || 0,

//         Number(morning_salts) || 0,
//         Number(evening_salts) || 0,

//         Number(calcium) || 0,
//         Number(magnesium) || 0,
//         Number(jaggery) || 0,
//         Number(mustard_oil) || 0,

//         adminId,
//       ]
//     );

//     const feedEntryId = feedEntryResult.rows[0].id;

//     // ─────────────────────────────────────────────────────────────────────
//     // Dynamic inventory feed handling
//     // ─────────────────────────────────────────────────────────────────────

//     if (dynamicFeeds && dynamicFeeds.length > 0) {

//       for (const item of dynamicFeeds) {

//         const morning = Number(item.morning || 0);
//         const evening = Number(item.evening || 0);

//         if (morning <= 0 && evening <= 0) {
//           continue;
//         }

//         const totalPerAnimal = morning + evening;
//         const totalDeduction = totalPerAnimal * totalAnimals;

//         // Deduct inventory stock
//         await client.query(
//           `
//           UPDATE inventory_items
//           SET current_stock = current_stock - $1,
//               last_updated = NOW()
//           WHERE id = $2
//           AND admin_id = $3
//           `,
//           [totalDeduction, item.inventoryItemId, adminId]
//         );

//         // Inventory transaction
//         await client.query(
//           `
//           INSERT INTO inventory_transactions (
//             inventory_item_id,
//             transaction_type,
//             quantity,
//             reason,
//             admin_id
//           )
//           VALUES (
//             $1,
//             'Out',
//             $2,
//             'Feed Consumption',
//             $3
//           )
//           `,
//           [
//             item.inventoryItemId,
//             totalDeduction,
//             adminId,
//           ]
//         );

//         // Cow feed item entries
//         for (const cId of cows) {
//           await client.query(
//             `
//             INSERT INTO feed_item_entries (
//               feed_entry_id,
//               inventory_item_id,
//               morning_quantity,
//               evening_quantity,
//               admin_id,
//               cow_id
//             )
//             VALUES (
//               $1, $2, $3, $4, $5, $6
//             )
//             `,
//             [
//               feedEntryId,
//               item.inventoryItemId,
//               morning,
//               evening,
//               adminId,
//               cId,
//             ]
//           );
//         }

//         // Calf feed item entries
//         for (const calf of calves) {
//           await client.query(
//             `
//             INSERT INTO feed_item_entries (
//               feed_entry_id,
//               inventory_item_id,
//               morning_quantity,
//               evening_quantity,
//               admin_id,
//               calf_id
//             )
//             VALUES (
//               $1, $2, $3, $4, $5, $6
//             )
//             `,
//             [
//               feedEntryId,
//               item.inventoryItemId,
//               morning,
//               evening,
//               adminId,
//               calf,
//             ]
//           );
//         }
//       }
//     }

//     await client.query("COMMIT");

//     res.status(201).json({
//       success: true,
//       animalsAffected: totalAnimals,
//       cowsAffected: cows.length,
//       calvesAffected: calves.length,
//     });

//   } catch (err) {

//     await client.query("ROLLBACK");

//     console.error("Feed Error:", err);

//     res.status(500).json({
//       success: false,
//       error: err.message,
//     });

//   } finally {
//     client.release();
//   }
// });
// app.get("/api/feed", verifyToken, async (req, res) => {
//   const adminId = req.user.admin_id;
//   try {
//     const result = await pool.query(
//       `SELECT *
//        FROM feed_consumption_entries
//        WHERE admin_id = $1
//        ORDER BY entry_date DESC`,
//       [adminId]
//     );
//     res.json(result.rows);
//   } catch (err) {
//     console.error("Feed Fetch Error:", err);
//     res.status(500).json({ error: "Failed to fetch feed entries" });
//   }
// });
// // GET /api/cows/:cowId/feed
// app.get("/api/cows/:cowId/feed", verifyToken, async (req, res) => {
//   const { cowId } = req.params;
//   const adminId = req.admin_id;
//   try {
//     const result = await pool.query(
//       `SELECT 
//          fce.id, fce.entry_date,
//          COALESCE(
//            json_agg(
//              json_build_object(
//                'id', fie.id,
//                'feed_name', ii.name,
//                'morning_quantity', COALESCE(fie.morning_quantity, 0),
//                'evening_quantity', COALESCE(fie.evening_quantity, 0),
//                'unit', COALESCE(ii.unit, 'kg')
//              )
//            ) FILTER (WHERE fie.id IS NOT NULL),
//            '[]'::json
//          ) as items
//        FROM feed_consumption_entries fce
//        LEFT JOIN feed_item_entries fie ON fie.feed_entry_id = fce.id
//        LEFT JOIN inventory_items ii ON ii.id = fie.inventory_item_id
//        WHERE (fce.cow_id = $1 OR (fce.same_feed_for_all = true AND fce.block_id IN (SELECT block_id FROM cows WHERE id = $1 AND admin_id = $2)))
//          AND fce.admin_id = $2
//        GROUP BY fce.id, fce.entry_date
//        ORDER BY fce.entry_date DESC`,
//       [cowId, adminId]
//     );
//     res.json(result.rows);
//   } catch (err) {
//     console.error("Cow Feed Error:", err);
//     res.status(500).json({ error: "Failed to fetch cow feed data" });
//   }
// });

// app.get("/api/blocks/:blockId/feed", verifyToken, async (req, res) => {
//   const { blockId } = req.params;
//   const adminId = req.user.admin_id;

//   try {
//     const result = await pool.query(
//       `SELECT *
//        FROM feed_consumption_entries
//        WHERE block_id = $1 AND admin_id = $2
//        ORDER BY entry_date DESC`,
//       [blockId, adminId]
//     );

//     res.json(result.rows);
//   } catch (err) {
//     console.error("Block Feed Error:", err);
//     res.status(500).json({ error: "Failed to fetch block feed data" });
//   }
// });
// app.put("/api/feed/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;
//   const { date } = req.body;
//   const adminId = req.user.admin_id;

//   try {
//     const result = await pool.query(
//       `UPDATE feed_consumption_entries
//        SET entry_date = $1,
//            updated_at = NOW()
//        WHERE id = $2 AND admin_id = $3
//        RETURNING *`,
//       [date, id, adminId]
//     );

//     if (result.rowCount === 0) {
//       return res.status(404).json({ error: "Feed entry not found" });
//     }

//     res.json(result.rows[0]);
//   } catch (err) {
//     console.error("Feed Update Error:", err);
//     res.status(500).json({ error: "Failed to update feed entry" });
//   }
// });
// app.delete("/api/feed/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;
//   const adminId = req.user.admin_id;

//   try {
//     const result = await pool.query(
//       `DELETE FROM feed_consumption_entries
//        WHERE id = $1 AND admin_id = $2`,
//       [id, adminId]
//     );

//     if (result.rowCount === 0) {
//       return res.status(404).json({ error: "Feed entry not found" });
//     }

//     res.json({ success: true });
//   } catch (err) {
//     console.error("Feed Delete Error:", err);
//     res.status(500).json({ error: "Failed to delete feed entry" });
//   }
// });
// app.get("/api/feed-items", verifyToken, async (req, res) => {
//   const adminId = req.user.admin_id;

//   try {
//     const result = await pool.query(
//       `SELECT id, name, category, unit
//        FROM inventory_items
//        WHERE admin_id = $1
//        AND category IN ('Feed', 'Supplement')
//        ORDER BY name ASC`,
//       [adminId]
//     );

//     res.json({
//       success: true,
//       items: result.rows
//     });

//   } catch (err) {
//     console.error("Feed Items Fetch Error:", err);
//     res.status(500).json({
//       success: false,
//       error: "Failed to fetch feed items"
//     });
//   }
// });

// // ============================================================================
// // ADDITIONAL STAFF APIs
// // ============================================================================
// app.post("/api/staff", verifyToken, async (req, res) => {
//   try {
//     let { email, username, password, role } = req.body;

//     // ✅ 1. BASIC VALIDATION (UNCHANGED)
//     if (!email || !username || !password) {
//       return res.status(400).json({ message: "All fields are required" });
//     }

//     // ✅ 2. 🔥 BLOCK STAFF FROM CREATING USERS (NEW)
//     if (req.userRole === "staff") {
//       return res.status(403).json({
//         message: "Access denied. Staff cannot create users",
//       });
//     }

//     // ✅ 3. 🔥 ROLE VALIDATION (NEW)
//     if (!role || !["admin", "staff"].includes(role)) {
//       return res.status(400).json({
//         message: "Role must be 'admin' or 'staff'",
//       });
//     }

//     // ✅ 4. NORMALIZE (UNCHANGED)
//     email = email.trim().toLowerCase();
//     username = username.trim().toLowerCase();

//     // ✅ 5. EMAIL VALIDATION (UNCHANGED)
//     const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
//     if (!emailRegex.test(email)) {
//       return res.status(400).json({ message: "Invalid email format" });
//     }

//     // ✅ 6. DUPLICATE CHECK (UNCHANGED LOGIC + admin scope)
//     const existingUser = await pool.query(
//       `
//       SELECT id 
//       FROM staff_users 
//       WHERE (LOWER(email) = $1 OR LOWER(username) = $2)
//       AND admin_id = $3
//       `,
//       [email, username, req.admin_id] // 🔥 important
//     );

//     if (existingUser.rows.length > 0) {
//       return res.status(409).json({
//         message: "Staff with this email or username already exists",
//       });
//     }

//     // ✅ 7. HASH PASSWORD (UNCHANGED)
//     const passwordHash = await bcrypt.hash(password, 10);

//     // ✅ 8. INSERT (ONLY SMALL CHANGE)
//     const result = await pool.query(
//       `
//       INSERT INTO staff_users (email, username, password_hash, role, admin_id)
//       VALUES ($1, $2, $3, $4, $5)
//       RETURNING id, email, username, role, created_at
//       `,
//       [email, username, passwordHash, role, req.admin_id] // 🔥 important
//     );

//     res.status(201).json({
//       message: "User added successfully",
//       staff: result.rows[0],
//     });

//   } catch (error) {
//     console.error("Add staff error:", error);

//     if (error.code === "23505") {
//       return res.status(409).json({
//         message: "Staff with this email or username already exists",
//       });
//     }

//     res.status(500).json({ message: "Server error" });
//   }
// });
// app.delete("/api/staff/:id", async (req, res) => {

//   try {

//     const { id } = req.params;

//     await query(`
//       DELETE FROM staff_users
//       WHERE id = $1
//     `, [id]);

//     res.json({
//       success: true,
//       message: "Staff deleted"
//     });

//   } catch (err) {

//     console.error(err);

//     res.status(500).json({
//       success: false,
//       message: "Delete failed"
//     });

//   }

// });

// // ============================================================================
// // LICENSE ACCEPTANCE API
// // ============================================================================
// app.post('/api/license/accept', async (req, res) => {
//   const { userId, acceptedAt } = req.body;

//   try {
//     await pool.query(
//       `INSERT INTO license_acceptance (user_id, accepted_at)
//        VALUES ($1, $2)`,
//       [userId, acceptedAt]
//     );

//     res.status(200).json({ message: "License accepted successfully" });
//   } catch (err) {
//     console.error("License accept error:", err);
//     res.status(500).json({ error: "Failed to store license acceptance" });
//   }
// });

// /* ================================
//    GET ALL ISSUES REPORTS
//    GET /api/issues
// ================================ */
// app.get("/api/issues", async (req, res) => {
//   try {
//     const result = await pool.query(
//       `SELECT i.*
//        FROM issues_reports i
//        JOIN cows c ON i.cow_id = c.id
//        WHERE c.is_active = true
//        ORDER BY i.created_at DESC`
//     );
//     res.json({
//       success: true,
//       count: result.rows.length,
//       data: result.rows
//     });
//   } catch (err) {
//     console.error("Error fetching issues:", err);
//     res.status(500).json({
//       success: false,
//       message: "Failed to fetch issues"
//     });
//   }
// });
// /* ================================
//    GET ISSUE BY ID
//    GET /api/issues/:id
// ================================ */
// app.get("/api/issues/:id", async (req, res) => {
//   try {
//     const { id } = req.params;
//     const result = await pool.query(
//       `SELECT i.*
//        FROM issues_reports i
//        JOIN cows c ON i.cow_id = c.id
//        WHERE i.id = $1 AND c.is_active = true`,
//       [id]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Issue not found"
//       });
//     }
//     res.json({
//       success: true,
//       data: result.rows[0]
//     });
//   } catch (err) {
//     console.error("Error fetching issue:", err);
//     res.status(500).json({
//       success: false,
//       message: "Failed to fetch issue"
//     });
//   }
// });
// /* ================================
//    RESOLVE ISSUE (PATCH)
//    PATCH /api/issues/:id/resolve
// ================================ */
// app.patch("/api/issues/:id/resolve", async (req, res) => {
//   try {
//     const { id } = req.params;
//     const { resolution, resolvedBy } = req.body;

//     // You might want to add a 'resolved' column to your issues_reports table
//     // For now, we'll just return success
//     // To add the column, run:
//     // ALTER TABLE issues_reports ADD COLUMN resolved boolean DEFAULT false;
//     // ALTER TABLE issues_reports ADD COLUMN resolved_date timestamp;
//     // ALTER TABLE issues_reports ADD COLUMN resolution text;
//     // ALTER TABLE issues_reports ADD COLUMN resolved_by varchar(100);

//     const result = await pool.query(
//       `UPDATE issues_reports 
//        SET resolved = true,
//            resolved_date = CURRENT_TIMESTAMP,
//            resolution = COALESCE($1, resolution),
//            resolved_by = COALESCE($2, resolved_by)
//        WHERE id = $3
//        RETURNING *`,
//       [resolution || null, resolvedBy || null, id]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Issue not found"
//       });
//     }

//     res.json({
//       success: true,
//       message: "Issue resolved successfully",
//       data: result.rows[0]
//     });

//   } catch (err) {
//     console.error("Error resolving issue:", err);
//     res.status(500).json({
//       success: false,
//       message: "Failed to resolve issue",
//       error: err.message
//     });
//   }
// });

// /* ================================
//    DELETE ISSUE
//    DELETE /api/issues/:id
// ================================ */
// app.delete("/api/issues/:id", async (req, res) => {
//   try {
//     const { id } = req.params;

//     const result = await pool.query(
//       "DELETE FROM issues_reports WHERE id = $1 RETURNING id",
//       [id]
//     );

//     if (result.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Issue not found"
//       });
//     }

//     res.json({
//       success: true,
//       message: "Issue deleted successfully"
//     });

//   } catch (err) {
//     console.error("Error deleting issue:", err);
//     res.status(500).json({
//       success: false,
//       message: "Failed to delete issue"
//     });
//   }
// });


// app.get("/api/milk/all", async (req, res) => {
//   try {
//     const result = await pool.query(`
//       SELECT entry_date, morning_milk, evening_milk, total_milk
//       FROM milk_production_entries
//       ORDER BY entry_date DESC
//     `);

//     res.status(200).json(result.rows);
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Failed to fetch all milk data" });
//   }
// });
// app.get("/api/reports/milk", verifyToken, async (req, res) => {
//   const { filter = "day" } = req.query;
//   const adminId = req.admin_id;

//   try {
//     let dateCondition = "";

//     if (filter === "day") {
//       dateCondition = "m.entry_date = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition =
//         "m.entry_date >= CURRENT_DATE - INTERVAL '7 days'";
//     } else if (filter === "month") {
//       dateCondition =
//         "m.entry_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     }

//     // ✅ BUILD QUERY STRING PROPERLY
//     const query = `
//       SELECT 
//         m.entry_date AS date,
//         c.tag_number AS cow_name,
//         b.block_name AS block_name,
//         SUM(COALESCE(m.morning_milk,0)) AS morning,
//         SUM(COALESCE(m.evening_milk,0)) AS evening,
//         SUM(COALESCE(m.morning_milk,0) + COALESCE(m.evening_milk,0)) AS total_milk
//       FROM milk_production_entries m
//       JOIN cows c ON c.id = m.cow_id
//       LEFT JOIN blocks b ON b.id = c.block_id
//       WHERE ${dateCondition}   -- ✅ NOW VALID (JS builds string)
//       AND m.admin_id = $1
//       GROUP BY m.entry_date, c.tag_number, b.block_name
//       ORDER BY m.entry_date ASC
//     `;

//     const result = await pool.query(query, [adminId]);

//     // ✅ TOTAL CALCULATION
//     let totalMorning = 0;
//     let totalEvening = 0;
//     let totalMilk = 0;

//     result.rows.forEach(r => {
//       totalMorning += Number(r.morning);
//       totalEvening += Number(r.evening);
//       totalMilk += Number(r.total_milk);
//     });

//     res.json({
//       summary: {
//         total_morning: totalMorning,
//         total_evening: totalEvening,
//         total_milk: totalMilk,
//       },
//       data: result.rows,
//     });

//   } catch (err) {
//     console.error("Milk Report Error:", err);
//     res.status(500).json({ error: "Milk report failed" });
//   }
// });
// // POST /api/cows/convert-calve
// app.post('/api/cows/convert-calves', verifySuperAdminToken, async (req, res) => {
//   try {
//     const today = new Date();
//     const twoYearsAgo = new Date();
//     twoYearsAgo.setFullYear(today.getFullYear() - 2);

//     const result = await pool.query(
//       `UPDATE cows 
//        SET status = 'Open', updated_at = CURRENT_TIMESTAMP
//        WHERE status = 'Calf' 
//          AND birth_date IS NOT NULL 
//          AND birth_date <= $1
//        RETURNING id, tag_number`,
//       [twoYearsAgo]
//     );

//     res.json({
//       message: `${result.rowCount} calves converted to cows`,
//       updated: result.rows
//     });
//   } catch (err) {
//     console.error('Error converting calves:', err);
//     res.status(500).json({ error: 'Conversion failed' });
//   }
// });

// // In your Express backend (server.js or app.js)
// app.get("/api/milk/all", async (req, res) => {
//   try {
//     const result = await pool.query(`
//       SELECT 
//         mpe.id,
//         mpe.entry_date,
//         mpe.morning_milk,
//         mpe.evening_milk,
//         mpe.total_milk,
//         c.id as cow_id,
//         c.tag_number,
//         c.serial_number
//       FROM milk_production_entries mpe
//       JOIN cows c ON mpe.cow_id = c.id
//       WHERE c.is_active = true
//       ORDER BY mpe.entry_date DESC
//     `);
 
//     res.status(200).json(result.rows);
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Failed to fetch all milk data" });
//   }
// });

// app.get("/api/reports/inventory", verifyToken, async (req, res) => {
//   const { filter = "month" } = req.query;
//   const adminId = req.admin_id;

//   try {
//     let dateCondition = "";

//     if (filter === "day") {
//       dateCondition = "DATE(t.transaction_date) = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition =
//         "t.transaction_date >= CURRENT_DATE - INTERVAL '7 days'";
//     } else if (filter === "month") {
//       dateCondition =
//         "t.transaction_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     }

//     const query = `
//       SELECT 
//         DATE(t.transaction_date) AS date,
//         i.name AS item_name,
//         i.category,
//         i.unit,
//         SUM(CASE WHEN t.transaction_type = 'In' THEN t.quantity ELSE 0 END) AS total_in,
//         SUM(CASE WHEN t.transaction_type = 'Out' THEN t.quantity ELSE 0 END) AS total_out,
//         i.current_stock
//       FROM inventory_transactions t
//       JOIN inventory_items i ON t.inventory_item_id = i.id
//       WHERE ${dateCondition}
//       AND t.admin_id = $1
//       GROUP BY DATE(t.transaction_date), i.name, i.category, i.unit, i.current_stock
//       ORDER BY DATE(t.transaction_date) ASC
//     `;

//     const result = await pool.query(query, [adminId]);

//     // ===== TOTALS =====
//     let totalIn = 0;
//     let totalOut = 0;

//     result.rows.forEach(r => {
//       totalIn += Number(r.total_in);
//       totalOut += Number(r.total_out);
//     });

//     res.json({
//       summary: {
//         total_in: totalIn,
//         total_out: totalOut,
//         net_movement: totalIn - totalOut,
//       },
//       data: result.rows,
//     });

//   } catch (err) {
//     console.error("Inventory Report Error:", err);
//     res.status(500).json({ error: "Inventory report failed" });
//   }
// });

// app.get("/api/reports/cows/block-summary", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;

//     const result = await pool.query(`
//       SELECT 
//         b.id as block_id,
//         b.block_name,
//         b.block_type,
//         b.capacity,
//         COUNT(c.id) as total_cows,
//         COUNT(CASE WHEN c.status = 'Healthy' THEN 1 END) as healthy_cows,
//         COUNT(CASE WHEN c.status = 'Sick' THEN 1 END) as sick_cows
//       FROM blocks b
//       LEFT JOIN cows c 
//         ON b.id = c.block_id 
//         AND c.is_active = true
//       WHERE b.admin_id = $1
//       GROUP BY b.id, b.block_name, b.block_type, b.capacity
//       ORDER BY b.block_name ASC
//     `, [adminId]);

//     res.json({
//       summary: {
//         total_blocks: result.rows.length,
//         total_cows: result.rows.reduce((s, r) => s + Number(r.total_cows), 0),
//       },
//       data: result.rows
//     });

//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Block report failed" });
//   }
// });
// /* ======================================
//    GET COWS BY BLOCK (Lightweight)
// ====================================== */
// app.get("/api/reports/cows/block/:blockId", async (req, res) => {
//   try {
//     const { blockId } = req.params;

//     const result = await pool.query(`
//       SELECT 
//         id,
//         tag_number,
//         breed,
//         age,
//         lactation_count,
//         status,
//         pregnancy_month,
//         expected_delivery_date
//       FROM cows
//       WHERE block_id = $1
//       AND is_active = true
//       ORDER BY tag_number ASC
//     `, [blockId]);

//     res.json({
//       success: true,
//       count: result.rows.length,
//       data: result.rows
//     });

//   } catch (err) {
//     console.error("Cow detail report error:", err);
//     res.status(500).json({ error: "Cow detail report failed" });
//   }
// });

// /* ===================================
//    VACCINATION REPORT (Day/Week/Month)
// =================================== */
// app.get("/api/reports/vaccinations", verifyToken, async (req, res) => {
//   const { filter = "month" } = req.query;
//   const adminId = req.admin_id;

//   try {
//     let dateCondition = "";
//     if (filter === "day") {
//       dateCondition = "DATE(v.scheduled_date) = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition = "v.scheduled_date >= CURRENT_DATE - INTERVAL '7 days'";
//     } else if (filter === "month") {
//       dateCondition = "v.scheduled_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     } else {
//       dateCondition = "v.scheduled_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     }

//     // 1. Detailed data (for the list)
//     const listQuery = `
//       SELECT 
//         DATE(v.scheduled_date) AS date,
//         v.vaccine_name,
//         v.disease,
//         v.status,
//         c.tag_number AS cow_tag,
//         b.block_name,
//         v.dosage,
//         v.administrator
//       FROM vaccinations v
//       LEFT JOIN cows c ON v.cow_id = c.id
//       LEFT JOIN blocks b ON v.block_id = b.id
//       WHERE ${dateCondition} AND v.admin_id = $1
//       ORDER BY DATE(v.scheduled_date) ASC
//     `;
//     console.log("Vaccination Report Query:", listQuery, [adminId]);
//     const listResult = await pool.query(listQuery, [adminId]);
//     const data = listResult.rows;

//     // 2. Daily aggregates for chart
//     const dailyQuery = `
//       SELECT 
//         DATE(v.scheduled_date) AS date,
//         COUNT(*) AS count
//       FROM vaccinations v
//       WHERE ${dateCondition} AND v.admin_id = $1
//       GROUP BY DATE(v.scheduled_date)
//       ORDER BY date ASC
//     `;
//     const dailyResult = await pool.query(dailyQuery, [adminId]);
//     const daily_data = dailyResult.rows;

//     // 3. Summary with status mapping
//     let total = data.length;
//     let completed = 0, scheduled = 0, missed = 0, overdue = 0;
//     data.forEach(r => {
//       const status = r.status;
//       if (status === "Completed" || status === "Administered") {
//         completed++;
//       } else if (status === "Scheduled") {
//         scheduled++;
//       } else if (status === "Missed") {
//         missed++;
//       } else if (status === "Overdue") {
//         overdue++;
//       }
//     });

//     res.json({
//       success: true,
//       filter,
//       summary: { total_vaccinations: total, completed, scheduled, missed, overdue },
//       data,
//       daily_data
//     });
//   } catch (err) {
//     console.error("Vaccination Report Error:", err);
//     res.status(500).json({ error: "Vaccination report failed", details: err.message });
//   }
// });

// /* ===================================
//    STAFF REPORT (Admin-wise)
// =================================== */
// app.get("/api/reports/staff", verifyToken, async (req, res) => {
//   const adminId = req.admin_id;

//   try {
//     const query = `
//       SELECT 
//         id,
//         username,
//         email,
//         role,
//         is_active,
//         created_at
//       FROM staff_users
//       WHERE admin_id = $1
//       ORDER BY created_at DESC
//     `;

//     const result = await pool.query(query, [adminId]);

//     // ===== SUMMARY =====
//     let total = result.rows.length;
//     let active = 0;
//     let inactive = 0;
//     let admins = 0;
//     let staff = 0;

//     result.rows.forEach(u => {
//       if (u.is_active) active++;
//       else inactive++;

//       if (u.role === 'admin') admins++;
//       else staff++;
//     });

//     res.json({
//       summary: {
//         total_staff: total,
//         active_staff: active,
//         inactive_staff: inactive,
//         admin_count: admins,
//         staff_count: staff
//       },
//       data: result.rows
//     });

//   } catch (err) {
//     console.error("Staff Report Error:", err);
//     res.status(500).json({ error: "Staff report failed" });
//   }
// });

// // ===================================
// // TREATMENT REPORT API
// // ===================================

// app.get("/api/reports/treatments", verifyToken, async (req, res) => {
//   const adminId = req.admin_id;
//   const { filter = "month" } = req.query;

//   try {
//     let dateCondition = "";
//     if (filter === "day") {
//       dateCondition = "t.treatment_date = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition = "t.treatment_date >= CURRENT_DATE - INTERVAL '7 days'";
//     } else if (filter === "month") {
//       dateCondition = "t.treatment_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     } else {
//       dateCondition = "t.treatment_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     }

//     const whereClause = `t.admin_id = $1 AND (${dateCondition})`;
//     const queryParams = [adminId];

//     // 1. Summary – fixed without EXTRACT
//     const summaryQuery = `
//       SELECT 
//         COUNT(*) AS total_treatments,
//         COUNT(DISTINCT t.cow_id) AS treated_cows,
//         COUNT(DISTINCT t.medication_name) AS unique_medications,
//         COUNT(CASE WHEN t.requires_followup = true THEN 1 END) AS followup_required,
//         COUNT(CASE WHEN t.next_treatment_date IS NOT NULL THEN 1 END) AS scheduled_followups,
//         COALESCE(AVG(t.next_treatment_date - t.treatment_date), 0) AS avg_treatment_span
//       FROM treatments t
//       WHERE ${whereClause}
//     `;
//     const summaryResult = await pool.query(summaryQuery, queryParams);
//     const summary = summaryResult.rows[0];

//     // 2. Daily data for chart
//     const dailyQuery = `
//       SELECT 
//         t.treatment_date::date AS date,
//         COUNT(*) AS count
//       FROM treatments t
//       WHERE ${whereClause}
//       GROUP BY t.treatment_date::date
//       ORDER BY t.treatment_date::date ASC
//     `;
//     const dailyResult = await pool.query(dailyQuery, queryParams);
//     const daily_data = dailyResult.rows;

//     // 3. List of treatments
//     const treatmentsQuery = `
//       SELECT 
//         t.id,
//         t.cow_tag,
//         t.treatment_type,
//         t.medication_name,
//         t.diagnosis,
//         t.dosage,
//         t.treatment_date,
//         t.requires_followup,
//         t.next_treatment_date,
//         t.notes
//       FROM treatments t
//       WHERE ${whereClause}
//       ORDER BY t.treatment_date DESC
//       LIMIT 100
//     `;
//     const treatmentsResult = await pool.query(treatmentsQuery, queryParams);
//     const data = treatmentsResult.rows;

//     res.json({
//       success: true,
//       filter,
//       summary,
//       daily_data,
//       data,
//       // optional extras (can be removed if not used)
//       medication_breakdown: [],
//       treatment_type_breakdown: [],
//       upcoming_followups: []
//     });
//   } catch (err) {
//     console.error("Treatment Report Error:", err);
//     res.status(500).json({ error: "Treatment report failed", details: err.message });
//   }
// });

// app.get("/api/reports/health", verifyToken, async (req, res) => {
//   const adminId = req.admin_id;
//   const { filter = "month", startDate, endDate, priority, issueType } = req.query;

//   try {
//     // Build date condition
//     let dateCondition = "";
//     let dateParams = [];
//     if (filter === "day") {
//       dateCondition = "i.created_at::date = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition = "i.created_at >= CURRENT_DATE - INTERVAL '7 days'";
//     } else if (filter === "month") {
//       dateCondition = "i.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
//     } else if (filter === "year") {
//       dateCondition = "i.created_at >= DATE_TRUNC('year', CURRENT_DATE)";
//     } else if (filter === "custom" && startDate && endDate) {
//       dateCondition = "i.created_at::date BETWEEN $1 AND $2";
//       dateParams = [startDate, endDate];
//     } else {
//       dateCondition = "i.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
//     }

//     let whereClause = `i.admin_id = $${dateParams.length + 1}`;
//     let queryParams = [...dateParams, adminId];
//     let paramIndex = dateParams.length + 2;

//     if (priority && priority !== 'All') {
//       whereClause += ` AND i.priority = $${paramIndex++}`;
//       queryParams.push(priority);
//     }
//     if (issueType && issueType !== 'All') {
//       whereClause += ` AND i.issue_type = $${paramIndex++}`;
//       queryParams.push(issueType);
//     }

//     const fullWhere = dateCondition ? `(${dateCondition}) AND ${whereClause}` : whereClause;

//     // 1. Summary
//     const summaryQuery = `
//       SELECT 
//         COUNT(*) AS total_issues,
//         COUNT(CASE WHEN i.priority = 'High' THEN 1 END) AS high_priority,
//         COUNT(CASE WHEN i.priority = 'Medium' THEN 1 END) AS medium_priority,
//         COUNT(CASE WHEN i.priority = 'Low' THEN 1 END) AS low_priority,
//         COUNT(DISTINCT i.cow_id) AS affected_cows,
//         COUNT(CASE WHEN i.resolved = true THEN 1 END) AS treated_count
//       FROM issues_reports i
//       WHERE ${fullWhere}
//     `;
//     const summaryResult = await pool.query(summaryQuery, queryParams);
//     const summary = summaryResult.rows[0];

//     // 2. Daily data for chart
//     const dailyQuery = `
//       SELECT 
//         i.created_at::date AS date,
//         COUNT(*) AS count
//       FROM issues_reports i
//       WHERE ${fullWhere}
//       GROUP BY i.created_at::date
//       ORDER BY i.created_at::date ASC
//     `;
//     const dailyResult = await pool.query(dailyQuery, queryParams);
//     const daily_data = dailyResult.rows;

//     // 3. List of issues (recent)
//     const issuesQuery = `
//       SELECT 
//         i.id,
//         i.cow_tag,
//         i.issue_type,
//         i.issue_name,
//         i.priority,
//         i.created_at,
//         i.resolved
//       FROM issues_reports i
//       WHERE ${fullWhere}
//       ORDER BY i.created_at DESC
//       LIMIT 100
//     `;
//     const issuesResult = await pool.query(issuesQuery, queryParams);
//     const data = issuesResult.rows;

//     // 4. Priority breakdown
//     const priorityQuery = `
//       SELECT 
//         i.priority,
//         COUNT(*) AS count,
//         COALESCE(AVG(EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP - i.created_at))/3600), 0) AS avg_hours_ago
//       FROM issues_reports i
//       WHERE ${fullWhere}
//       GROUP BY i.priority
//       ORDER BY 
//         CASE i.priority
//           WHEN 'High' THEN 1
//           WHEN 'Medium' THEN 2
//           WHEN 'Low' THEN 3
//           ELSE 4
//         END
//     `;
//     const priorityResult = await pool.query(priorityQuery, queryParams);
//     const priority_breakdown = priorityResult.rows;

//     // 5. Issue type breakdown
//     const typeQuery = `
//       SELECT 
//         i.issue_type,
//         COUNT(*) AS count,
//         COUNT(CASE WHEN i.priority = 'High' THEN 1 END) AS high_priority
//       FROM issues_reports i
//       WHERE ${fullWhere}
//       GROUP BY i.issue_type
//       ORDER BY count DESC
//     `;
//     const typeResult = await pool.query(typeQuery, queryParams);
//     const issue_type_breakdown = typeResult.rows;

//     // 6. Top issues
//     const topQuery = `
//       SELECT 
//         i.issue_name,
//         COUNT(*) AS occurrence_count,
//         COUNT(CASE WHEN i.priority = 'High' THEN 1 END) AS high_priority_count
//       FROM issues_reports i
//       WHERE ${fullWhere}
//       GROUP BY i.issue_name
//       ORDER BY occurrence_count DESC
//       LIMIT 10
//     `;
//     const topResult = await pool.query(topQuery, queryParams);
//     const top_issues = topResult.rows;

//     res.json({
//       success: true,
//       filter,
//       summary,
//       daily_data,
//       data,
//       priority_breakdown,
//       issue_type_breakdown,
//       top_issues
//     });
//   } catch (err) {
//     console.error("Health Issues Report Error:", err);
//     res.status(500).json({ error: "Health issues report failed", details: err.message });
//   }
// });
 
// // ADD VACCINATION ADMINISTRATION
// app.post("/api/vaccination-administration", async (req, res) => {
//   try {
//     const {
//       vaccinationId,
//       administeredBy,
//       administeredDate,
//       status,
//       dosage,
//       route,
//       hasSideEffects,
//       remarks
//     } = req.body;
 
//     const query = `
//       INSERT INTO vaccination_administrations
//       (
//         vaccination_id,
//         administered_by,
//         administered_date,
//         status,
//         dosage,
//         route,
//         has_side_effects,
//         remarks
//       )
//       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
//       RETURNING *
//     `;
 
//     const values = [
//       vaccinationId,
//       administeredBy,
//       administeredDate,
//       status,
//       dosage,
//       route,
//       hasSideEffects,
//       remarks
//     ];
 
//     const result = await pool.query(query, values);
 
//     res.status(201).json({
//       success: true,
//       message: "Administration details saved",
//       data: result.rows[0]
//     });
 
//   } catch (error) {
//     console.error("Administration API Error:", error);
//     res.status(500).json({
//       success: false,
//       message: "Failed to save administration details"
//     });
//   }
// });

// // ============================================================================
// // FCM TOKEN AND NOTIFICATION APIs (FULLY WORKING)
// // ============================================================================

// // ----------------------------------------------
// // 1. Register / Update FCM Token (with admin_id)
// // ----------------------------------------------
// app.post('/save-token', async (req, res) => {
//   try {
//     const { userId, token, adminId, deviceType } = req.body;
//     // userId = staff user ID (from staff_users)
//     // adminId = admin ID who owns this staff user

//     if (!userId || !token || !adminId) {
//       return res.status(400).json({ error: 'userId, token, and adminId are required' });
//     }

//     await pool.query(
//       `INSERT INTO user_fcm_tokens (user_id, fcm_token, admin_id, device_type)
//        VALUES ($1, $2, $3, $4)
//        ON CONFLICT (user_id, fcm_token) DO NOTHING`,
//       [userId, token, adminId, deviceType || null]
//     );

//     res.json({ success: true });
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: 'Failed to save token' });
//   }
// });

// // ----------------------------------------------
// // 2. Alternative Register Token (upsert by user_id)
// // ----------------------------------------------
// app.post("/api/fcm/register-token", async (req, res) => {
//   try {
//     const { user_id, fcm_token, admin_id, device_type } = req.body;

//     if (!user_id || !fcm_token || !admin_id) {
//       return res.status(400).json({
//         error: "user_id, fcm_token, and admin_id are required",
//       });
//     }

//     // Upsert: if same user_id + fcm_token exists, update admin_id & device_type
//     await pool.query(
//       `
//       INSERT INTO user_fcm_tokens (user_id, fcm_token, admin_id, device_type)
//       VALUES ($1, $2, $3, $4)
//       ON CONFLICT (user_id, fcm_token) 
//       DO UPDATE SET
//         admin_id = EXCLUDED.admin_id,
//         device_type = EXCLUDED.device_type,
//         created_at = NOW()
//       `,
//       [user_id, fcm_token, admin_id, device_type || null]
//     );

//     res.json({
//       success: true,
//       message: "FCM token saved or updated",
//     });
//   } catch (err) {
//     console.error("FCM TOKEN ERROR:", err);
//     res.status(500).json({
//       error: "Failed to register token",
//     });
//   }
// });

// // ----------------------------------------------
// // 3. Send Notification to a Specific User (by user_id)
// // ----------------------------------------------
// app.post('/send', async (req, res) => {
//   try {
//     const { userId, title, body, route, blockId } = req.body;

//     if (!userId || !title || !body) {
//       return res.status(400).json({ error: 'Missing required fields' });
//     }

//     const result = await pool.query(
//       'SELECT fcm_token FROM user_fcm_tokens WHERE user_id = $1',
//       [userId]
//     );

//     const tokens = result.rows.map(r => r.fcm_token);

//     if (tokens.length === 0) {
//       return res.json({ message: 'No tokens found for this user' });
//     }

//     const message = {
//       notification: { title, body },
//       data: { route: route || '', blockId: blockId || '' },
//       tokens: tokens,
//     };

//     await admin.messaging().sendEachForMulticast(message);
//     res.json({ success: true });
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: 'Failed to send notification' });
//   }
// });

// // ----------------------------------------------
// // 4. Get Notification History for a User
// // ----------------------------------------------
// app.get("/api/notifications/:userId", async (req, res) => {
//   try {
//     const { userId } = req.params;

//     const result = await pool.query(
//       `
//       SELECT *
//       FROM notification_history
//       WHERE user_id = $1
//       ORDER BY sent_at DESC
//       LIMIT 50
//       `,
//       [userId]
//     );

//     res.json(result.rows);
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Failed to fetch notifications" });
//   }
// });

// // ----------------------------------------------
// // 5. Mark a Single Notification as Read
// // ----------------------------------------------
// app.put("/api/notifications/read/:id", async (req, res) => {
//   try {
//     const { id } = req.params;

//     await pool.query(
//       `
//       UPDATE notification_history
//       SET status = 'read'
//       WHERE id = $1
//       `,
//       [id]
//     );

//     res.json({ success: true });
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Failed to update notification" });
//   }
// });

// // ----------------------------------------------
// // 6. Clear All Notifications for a User
// // ----------------------------------------------
// app.delete("/api/notifications/clear/:userId", async (req, res) => {
//   try {
//     const { userId } = req.params;

//     await pool.query(
//       `
//       DELETE FROM notification_history
//       WHERE user_id = $1
//       `,
//       [userId]
//     );

//     res.json({ success: true });
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Failed to clear notifications" });
//   }
// });

// // ----------------------------------------------
// // 7. Send Notification + Save to History (by user_id)
// // ----------------------------------------------
// app.post("/api/notifications/send", async (req, res) => {
//   try {
//     const { user_id, title, body, notification_type, data } = req.body;

//     if (!user_id || !title || !body) {
//       return res.status(400).json({ error: "Missing required fields: user_id, title, body" });
//     }

//     // Get user's FCM tokens
//     const tokensResult = await pool.query(
//       "SELECT fcm_token FROM user_fcm_tokens WHERE user_id = $1",
//       [user_id]
//     );

//     const tokens = tokensResult.rows.map(r => r.fcm_token);

//     // Send FCM if tokens exist
//     if (tokens.length > 0) {
//       await admin.messaging().sendEachForMulticast({
//         tokens: tokens,
//         notification: { title, body },
//         data: { type: notification_type || "general", ...(data || {}) }
//       });
//     }

//     // Save to notification_history
//     await pool.query(
//       `INSERT INTO notification_history 
//        (user_id, title, body, notification_type, data, status)
//        VALUES ($1, $2, $3, $4, $5, 'sent')`,
//       [user_id, title, body, notification_type || 'general', data || {}]
//     );

//     res.json({ success: true });
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Notification failed" });
//   }
// });

// // ----------------------------------------------
// // 8. (Optional) Send Notification to All Users under an Admin
// //    Useful for broadcast messages within a farm
// // ----------------------------------------------
// app.post("/api/notifications/send-to-admin-users", async (req, res) => {
//   try {
//     const { admin_id, title, body, notification_type, data } = req.body;

//     if (!admin_id || !title || !body) {
//       return res.status(400).json({ error: "Missing admin_id, title, or body" });
//     }

//     // Get all FCM tokens for this admin (both admin's own token and staff tokens)
//     const tokensResult = await pool.query(
//       "SELECT DISTINCT fcm_token FROM user_fcm_tokens WHERE admin_id = $1",
//       [admin_id]
//     );
//     const tokens = tokensResult.rows.map(r => r.fcm_token);

//     if (tokens.length === 0) {
//       return res.json({ message: "No tokens found for this admin" });
//     }

//     // Send FCM
//     await admin.messaging().sendEachForMulticast({
//       tokens: tokens,
//       notification: { title, body },
//       data: { type: notification_type || "admin_broadcast", ...(data || {}) }
//     });

//     // Optionally save to history for each user? (could be heavy; skip or implement later)
//     res.json({ success: true, message: `Sent to ${tokens.length} devices` });
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ error: "Broadcast failed" });
//   }
// });

// app.use(compression());
// // ===============================
// // SUPER ADMIN LOGIN
// // ===============================
// app.post("/api/super-admin/login", async (req, res) => {
//   try {
//     let { email, password } = req.body;

//     // Normalize email
//     email = email.trim().toLowerCase();

//     // Get super admin
//     const result = await pool.query(
//       `SELECT * FROM super_admins WHERE LOWER(email) = $1`,
//       [email]
//     );

//     if (result.rows.length === 0) {
//       return res.status(401).json({ message: "Invalid credentials" });
//     }

//     const admin = result.rows[0];

//     // ✅ Plain password comparison (NO BCRYPT)
//     if (password !== admin.password) {
//       return res.status(401).json({ message: "Invalid credentials" });
//     }

//     // Generate JWT
//     const token = jwt.sign(
//       {
//         super_admin_id: admin.id,
//         email: admin.email,
//         role: "super_admin"
//       },
//       JWT_SECRET,
//       { expiresIn: "7d" }
//     );

//     // Response
//     res.json({
//       message: "Login successful",
//       token,
//       user: {
//         id: admin.id,
//         name: admin.name,
//         email: admin.email
//       }
//     });

//   } catch (err) {
//     console.error("❌ Super admin login error:", err);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// // ===============================
// // CREATE SUPER ADMIN (BY SUPER ADMIN)
// // ===============================
// app.post("/api/super-admin/create", verifySuperAdminToken, async (req, res) => {
//   try {
//     const { name, email, password } = req.body;

//     // Validation
//     if (!name || !email || !password) {
//       return res.status(400).json({ message: "All fields are required" });
//     }

//     // Check if already exists
//     const existing = await pool.query(
//       `SELECT id FROM super_admins WHERE LOWER(email) = $1`,
//       [email.toLowerCase()]
//     );

//     if (existing.rows.length > 0) {
//       return res.status(409).json({ message: "Super admin already exists" });
//     }

//     // 🔥 Same logic as your login (plain password)
//     const result = await pool.query(`
//       INSERT INTO super_admins (name, email, password)
//       VALUES ($1, $2, $3)
//       RETURNING id, name, email
//     `, [
//       name,
//       email.toLowerCase(),
//       password
//     ]);

//     res.status(201).json({
//       message: "Super admin created successfully",
//       data: result.rows[0]
//     });

//   } catch (err) {
//     console.error("❌ Create super admin error:", err);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// // ===============================
// // GET ALL SUPER ADMINS
// // ===============================
// app.get("/api/super-admin/users", verifySuperAdminToken, async (req, res) => {
//   try {
//     const result = await pool.query(`
//       SELECT id, name, email, created_at
//       FROM super_admins
//       ORDER BY created_at DESC
//     `);

//     res.json(result.rows);

//   } catch (err) {
//     console.error("❌ Fetch users error:", err);
//     res.status(500).json({ message: "Server error" });
//   }
// });

// // ===============================
// // CREATE ADMIN (SUPER ADMIN)
// // ===============================
// app.post("/api/admins", verifySuperAdminToken, async (req, res) => {
//   try {
//     const {
//       first_name,
//       last_name,
//       username, // 🔥 NEW
//       email,
//       phone,
//       organization_name,
//       password
//     } = req.body;

//     // ✅ VALIDATION
//     if (!first_name || !email || !password || !username) {
//       return res.status(400).json({ message: "Required fields missing" });
//     }

//     // ✅ CHECK EMAIL EXISTS
//     const emailCheck = await pool.query(
//       `SELECT id FROM admins WHERE LOWER(email) = $1`,
//       [email.toLowerCase()]
//     );

//     if (emailCheck.rows.length > 0) {
//       return res.status(409).json({ message: "Email already exists" });
//     }

//     // ✅ CHECK USERNAME EXISTS (🔥 IMPORTANT)
//     const usernameCheck = await pool.query(
//       `SELECT id FROM admins WHERE LOWER(username) = $1`,
//       [username.toLowerCase()]
//     );

//     if (usernameCheck.rows.length > 0) {
//       return res.status(409).json({ message: "Username already exists" });
//     }

//     const passwordHash = await bcrypt.hash(password, 10);

//     const trialExpiry = new Date();
//     trialExpiry.setDate(trialExpiry.getDate() + 15);

//     // ✅ INSERT WITH USERNAME
//     const result = await pool.query(`
//       INSERT INTO admins 
//       (first_name, last_name, username, email, phone, organization_name, password_hash, created_by, plan_type, trial_expiry)
//       VALUES ($1, $2, $3, $4, $5, $6, $7, NULL, $8, $9)
//       RETURNING id, username, email, first_name, last_name, organization_name, plan_type, trial_expiry
//     `, [
//       first_name,
//       last_name,
//       username.toLowerCase(), // 🔥 store lowercase
//       email.toLowerCase(),
//       phone,
//       organization_name,
//       passwordHash,
//       'trial',
//       trialExpiry
//     ]);

//     res.status(201).json({
//       message: "Admin created successfully",
//       data: result.rows[0]
//     });

//   } catch (err) {
//     console.error("❌ Create admin error:", err);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// // ===============================
// // GET ALL ADMINS
// // ===============================
// app.get("/api/admins", verifySuperAdminToken, async (req, res) => {
//   try {
//     const result = await pool.query(`
//       SELECT 
//         id,
//         first_name,
//         last_name,
//         email,
//         phone,
//         organization_name,
//         is_active,
//         plan_type,
//         trial_expiry,
//         created_at
//       FROM admins
//       ORDER BY created_at DESC
//     `);

//     res.json(result.rows);
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// // ===============================
// // ✏️ UPDATE ADMIN
// // ===============================
// app.put("/api/admins/:id", verifySuperAdminToken, async (req, res) => {
//   try {
//     const { id } = req.params;

//     const {
//       first_name,
//       last_name,
//       username, // 🔥 NEW
//       email,
//       phone,
//       organization_name
//     } = req.body;

//     const result = await pool.query(
//       `UPDATE admins
//        SET first_name=$1,
//            last_name=$2,
//            username=$3,
//            email=$4,
//            phone=$5,
//            organization_name=$6
//        WHERE id=$7
//        RETURNING *`,
//       [
//         first_name,
//         last_name,
//         username.toLowerCase(), // 🔥 normalize
//         email,
//         phone,
//         organization_name,
//         id
//       ]
//     );

//     res.json({
//       message: "Admin updated successfully",
//       data: result.rows[0]
//     });

//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// // ===============================
// // 🔥 COMMON LOGIN (USERNAME + PASSWORD) WITH TRIAL CHECK
// // ===============================
// app.post("/api/login", async (req, res) => {
//   try {
//     let { username, password } = req.body;

//     if (!username || !password) {
//       return res.status(400).json({ message: "Username and password required" });
//     }

//     username = username.trim().toLowerCase();

//     console.log("🔍 Login attempt:", username);

//     // 1️⃣ CHECK ADMIN (by username or email)
//     let adminResult = await pool.query(
//       `SELECT * FROM admins WHERE LOWER(username) = $1 AND is_active = true`,
//       [username]
//     );
//     if (adminResult.rows.length === 0) {
//       adminResult = await pool.query(
//         `SELECT * FROM admins WHERE LOWER(email) = $1 AND is_active = true`,
//         [username]
//       );
//     }

//     if (adminResult.rows.length > 0) {
//       const admin = adminResult.rows[0];
//       const isMatch = await bcrypt.compare(password, admin.password_hash);
//       if (!isMatch) return res.status(401).json({ message: "Invalid credentials" });

//       let isTrialExpired = false;
//       if (admin.plan_type === "trial" && admin.trial_expiry) {
//         if (new Date() > new Date(admin.trial_expiry)) isTrialExpired = true;
//       }

//       const token = jwt.sign(
//         { userId: admin.id, role: "admin", admin_id: admin.id },
//         JWT_SECRET,
//         { expiresIn: JWT_EXPIRES_IN }
//       );

//       return res.json({
//         message: "Admin login successful",
//         token,
//         user: {
//           id: admin.id,
//           username: admin.username || admin.email,
//           role: "admin",
//           admin_id: admin.id,
//           plan_type: admin.plan_type,
//           trial_expiry: admin.trial_expiry,
//           is_trial_expired: isTrialExpired
//         }
//       });
//     }

//     // 2️⃣ CHECK STAFF (by username or email)
//     let staffResult = await pool.query(
//       `SELECT * FROM staff_users WHERE LOWER(username) = $1 AND is_active = true`,
//       [username]
//     );
//     if (staffResult.rows.length === 0) {
//       staffResult = await pool.query(
//         `SELECT * FROM staff_users WHERE LOWER(email) = $1 AND is_active = true`,
//         [username]
//       );
//     }

//     if (staffResult.rows.length > 0) {
//       const user = staffResult.rows[0];
//       const isMatch = await bcrypt.compare(password, user.password_hash);
//       if (!isMatch) return res.status(401).json({ message: "Invalid credentials" });

//       const adminData = await pool.query(
//         `SELECT plan_type, trial_expiry FROM admins WHERE id = $1`,
//         [user.admin_id]
//       );
//       const admin = adminData.rows[0];

//       let isTrialExpired = false;
//       if (admin.plan_type === "trial" && admin.trial_expiry) {
//         if (new Date() > new Date(admin.trial_expiry)) isTrialExpired = true;
//       }

//       const token = jwt.sign(
//         { userId: user.id, role: user.role, admin_id: user.admin_id },
//         JWT_SECRET,
//         { expiresIn: JWT_EXPIRES_IN }
//       );

//       return res.json({
//         message: "Login successful",
//         token,
//         user: {
//           id: user.id,
//           username: user.username || user.email,
//           role: user.role,
//           admin_id: user.admin_id,
//           plan_type: admin.plan_type,
//           trial_expiry: admin.trial_expiry,
//           is_trial_expired: isTrialExpired
//         }
//       });
//     }

//     return res.status(401).json({ message: "Invalid credentials" });

//   } catch (error) {
//     console.error("❌ Login error:", error);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// //====================
// // 🗑 DELETE ADMIN
// // ===============================
// app.delete("/api/admins/:id", verifySuperAdminToken, async (req, res) => {
//   try {
//     const { id } = req.params;

//     await pool.query(
//       `DELETE FROM admins WHERE id = $1`,
//       [id]
//     );

//     res.json({ message: "Admin deleted successfully" });

//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ message: "Server error" });
//   }
// });

// // ===============================
// // TOGGLE ADMIN STATUS (BLOCK/UNBLOCK)
// // ===============================
// app.patch("/api/admins/:id/toggle-status", verifySuperAdminToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const result = await pool.query(
//       `UPDATE admins SET is_active = NOT is_active WHERE id = $1 RETURNING id, is_active`,
//       [id]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ message: "Admin not found" });
//     }
//     res.json({ message: "Status updated", data: result.rows[0] });
//   } catch (err) {
//     console.error(err);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// // ===============================
// // GET SUPER ADMIN PROFILE
// // ===============================
// app.get("/api/super-admin/profile", verifySuperAdminToken, async (req, res) => {
//   try {
//     console.log("Looking for super admin with ID:", req.superAdminId);
//     let result = await pool.query(
//       `SELECT id, name, email, created_at FROM super_admins WHERE id = $1::uuid`,
//       [req.superAdminId]
//     );
//     if (result.rows.length === 0) {
//       // Fallback: decode email from token
//       const authHeader = req.headers['authorization'];
//       const token = authHeader.split(' ')[1];
//       const decoded = jwt.verify(token, JWT_SECRET);
//       if (decoded.email) {
//         console.log("Fallback: searching by email", decoded.email);
//         result = await pool.query(
//           `SELECT id, name, email, created_at FROM super_admins WHERE email = $1`,
//           [decoded.email]
//         );
//       }
//     }
//     if (result.rows.length === 0) {
//       return res.status(404).json({ message: "Super admin not found" });
//     }
//     res.json(result.rows[0]);
//   } catch (err) {
//     console.error("❌ Profile error:", err);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// // ===============================
// // CHANGE SUPER ADMIN PASSWORD
// // ===============================
// app.post("/api/super-admin/change-password", verifySuperAdminToken, async (req, res) => {
//   try {
//     const { currentPassword, newPassword } = req.body;
//     if (!currentPassword || !newPassword) {
//       return res.status(400).json({ message: "Current password and new password required" });
//     }
//     if (newPassword.length < 6) {
//       return res.status(400).json({ message: "New password must be at least 6 characters" });
//     }

//     // Get current super admin
//     const result = await pool.query(
//       `SELECT password_hash FROM super_admins WHERE id = $1`,
//       [req.superAdminId]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ message: "User not found" });
//     }

//     const isValid = await bcrypt.compare(currentPassword, result.rows[0].password_hash);
//     if (!isValid) {
//       return res.status(401).json({ message: "Current password is incorrect" });
//     }

//     const newHash = await bcrypt.hash(newPassword, 10);
//     await pool.query(
//       `UPDATE super_admins SET password_hash = $1 WHERE id = $2`,
//       [newHash, req.superAdminId]
//     );

//     res.json({ message: "Password changed successfully" });
//   } catch (err) {
//     console.error("❌ Change password error:", err);
//     res.status(500).json({ message: "Server error" });
//   }
// });
// // ============================================================================
// // GET USER PROFILE (self or admin)
// // ============================================================================
// app.get("/api/users/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;
//   const loggedInUserId = req.user.userId;
//   const loggedInRole = req.user.role;

//   if (loggedInUserId !== id && loggedInRole !== 'admin') {
//     return res.status(403).json({
//       success: false,
//       message: "Access denied – you can only view your own profile"
//     });
//   }

//   try {
//     // Check admins table
//     let admin = await pool.query(
//       `SELECT id, first_name, last_name, email FROM public.admins WHERE id = $1`,
//       [id]
//     );
//     if (admin.rows.length > 0) {
//       const user = admin.rows[0];
//       return res.json({
//         success: true,
//         data: {
//           id: user.id,
//           name: `${user.first_name} ${user.last_name || ''}`.trim(),
//           email: user.email,
//           role: 'admin'
//         }
//       });
//     }

//     // Check staff_users table
//     let staff = await pool.query(
//       `SELECT id, username, email, role FROM public.staff_users WHERE id = $1`,
//       [id]
//     );
//     if (staff.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "User not found" });
//     }
//     const user = staff.rows[0];
//     res.json({
//       success: true,
//       data: {
//         id: user.id,
//         name: user.username,
//         email: user.email,
//         role: user.role
//       }
//     });
//   } catch (err) {
//     console.error("GET user error:", err);
//     res.status(500).json({ success: false, message: "Server error" });
//   }
// });

// // ============================================================================
// // UPDATE USER PROFILE (admin only)
// // ============================================================================
// app.put("/api/users/:id", verifyToken, async (req, res) => {
//   const { id } = req.params;
//   const { username, email } = req.body;
//   const loggedInRole = req.user.role;

//   if (loggedInRole !== 'admin') {
//     return res.status(403).json({
//       success: false,
//       message: "Only admin users can update profiles"
//     });
//   }

//   try {
//     // Check if user is admin
//     let isAdmin = await pool.query(`SELECT id FROM public.admins WHERE id = $1`, [id]);
//     if (isAdmin.rows.length > 0) {
//       // Update admin (first_name = username, keep last_name)
//       const result = await pool.query(
//         `UPDATE public.admins SET first_name = $1, email = $2 WHERE id = $3 RETURNING id, first_name, last_name, email`,
//         [username, email, id]
//       );
//       const updated = result.rows[0];
//       return res.json({
//         success: true,
//         data: {
//           id: updated.id,
//           name: `${updated.first_name} ${updated.last_name || ''}`.trim(),
//           email: updated.email,
//           role: 'admin'
//         }
//       });
//     }

//     // Update staff user
//     const staffResult = await pool.query(
//       `UPDATE public.staff_users SET username = $1, email = $2, updated_at = CURRENT_TIMESTAMP
//        WHERE id = $3 RETURNING id, username, email, role`,
//       [username, email, id]
//     );
//     if (staffResult.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "User not found" });
//     }
//     const updated = staffResult.rows[0];
//     res.json({
//       success: true,
//       data: {
//         id: updated.id,
//         name: updated.username,
//         email: updated.email,
//         role: updated.role
//       }
//     });
//   } catch (err) {
//     console.error("PUT user error:", err);
//     if (err.code === '23505') {
//       return res.status(400).json({ success: false, message: "Email or username already exists" });
//     }
//     res.status(500).json({ success: false, message: "Server error" });
//   }
// });
// // ============================================================================
// // CHANGE PASSWORD (unified for admins and staff)
// // ============================================================================
// app.put("/api/users/:id/change-password", verifyToken, async (req, res) => {
//   const { id } = req.params;
//   const { currentPassword, newPassword } = req.body;
//   const loggedInUserId = req.user.userId; // from verifyToken

//   // Security: user can only change their own password
//   if (loggedInUserId !== id) {
//     return res.status(403).json({
//       success: false,
//       message: "You can only change your own password"
//     });
//   }

//   // Validate new password length (same as login requirement)
//   if (!newPassword || newPassword.length < 6) {
//     return res.status(400).json({
//       success: false,
//       message: "New password must be at least 6 characters"
//     });
//   }

//   try {
//     let storedHash = null;
//     let tableName = '';
//     let userId = null;

//     // 1️⃣ Check admins table
//     const adminRes = await pool.query(
//       `SELECT id, password_hash FROM admins WHERE id = $1`,
//       [id]
//     );
//     if (adminRes.rows.length > 0) {
//       storedHash = adminRes.rows[0].password_hash;
//       tableName = 'admins';
//       userId = adminRes.rows[0].id;
//     } else {
//       // 2️⃣ Check staff_users table
//       const staffRes = await pool.query(
//         `SELECT id, password_hash FROM staff_users WHERE id = $1`,
//         [id]
//       );
//       if (staffRes.rows.length > 0) {
//         storedHash = staffRes.rows[0].password_hash;
//         tableName = 'staff_users';
//         userId = staffRes.rows[0].id;
//       }
//     }

//     if (!storedHash) {
//       return res.status(404).json({
//         success: false,
//         message: "User not found"
//       });
//     }

//     // 3️⃣ Verify current password (same bcrypt.compare as login)
//     const isValid = await bcrypt.compare(currentPassword, storedHash);
//     if (!isValid) {
//       return res.status(400).json({
//         success: false,
//         message: "Current password is incorrect"
//       });
//     }

//     // 4️⃣ Hash new password with same salt rounds (10, same as login)
//     const saltRounds = 10;
//     const newHashed = await bcrypt.hash(newPassword, saltRounds);

//     // 5️⃣ Update password in the correct table
//     if (tableName === 'admins') {
//       await pool.query(
//         `UPDATE admins SET password_hash = $1 WHERE id = $2`,
//         [newHashed, userId]
//       );
//     } else {
//       await pool.query(
//         `UPDATE staff_users SET password_hash = $1, updated_at = CURRENT_TIMESTAMP WHERE id = $2`,
//         [newHashed, userId]
//       );
//     }

//     res.json({
//       success: true,
//       message: "Password changed successfully"
//     });
//   } catch (err) {
//     console.error("❌ Change password error:", err);
//     res.status(500).json({
//       success: false,
//       message: "Server error. Please try again."
//     });
//   }
// });
// // ============================================================================
// // FARM SETTINGS (per admin, admin only for updates)
// // ============================================================================

// // GET /api/farm-settings
// app.get("/api/farm-settings", verifyToken, async (req, res) => {
//   const adminId = req.user.admin_id;
//   try {
//     let result = await pool.query(`SELECT * FROM farm_settings WHERE admin_id = $1`, [adminId]);
//     if (result.rows.length === 0) {
//       result = await pool.query(
//         `INSERT INTO farm_settings (farm_name, location, contact, website, email, admin_id)
//          VALUES ('CFMS', 'VIP Road, Siripuram, Vishakapatnam', '+919866323418',
//                  'https://www.impacgo.com', 'impacgodeveloper@gmail.com', $1)
//          RETURNING *`,
//         [adminId]
//       );
//     }
//     res.json(result.rows[0]);
//   } catch (error) {
//     res.status(500).json({ success: false, message: "Server error" });
//   }
// });

// // PUT /api/farm-settings
// app.put("/api/farm-settings", verifyToken, async (req, res) => {
//   const adminId = req.user.admin_id;
//   const { farm_name, location, contact, website, email } = req.body;
//   try {
//     const result = await pool.query(
//       `UPDATE farm_settings
//        SET farm_name = $1, location = $2, contact = $3, website = $4, email = $5,
//            updated_at = CURRENT_TIMESTAMP
//        WHERE admin_id = $6
//        RETURNING *`,
//       [farm_name, location, contact, website, email, adminId]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Settings not found" });
//     }
//     res.json(result.rows[0]);
//   } catch (error) {
//     res.status(500).json({ success: false, message: "Server error" });
//   }
// });
// // ===== Platform Settings (Super Admin only) =====
// app.get("/api/settings/platform", verifySuperAdminToken, async (req, res) => {
//   try {
//     const result = await pool.query(
//       "SELECT trial_days, currency, timezone FROM platform_settings LIMIT 1"
//     );
//     if (result.rows.length === 0) {
//       return res.json({ trial_days: 15, currency: "INR", timezone: "IST" });
//     }
//     res.json(result.rows[0]);
//   } catch (err) {
//     console.error("Error fetching platform settings:", err);
//     res.status(500).json({ error: "Failed to fetch platform settings" });
//   }
// });

// app.put("/api/settings/platform", verifySuperAdminToken, async (req, res) => {
//   const { trial_days, currency, timezone } = req.body;

//   // Validate inputs
//   if (
//     trial_days === undefined ||
//     !currency ||
//     !timezone ||
//     typeof trial_days !== "number" ||
//     trial_days < 1
//   ) {
//     return res.status(400).json({ error: "Invalid settings data" });
//   }

//   // Ensure currency is exactly 3 characters
//   if (currency.length !== 3) {
//     return res.status(400).json({ error: "Currency must be a 3-letter code" });
//   }

//   try {
//     await pool.query(
//       `UPDATE platform_settings 
//        SET trial_days = $1, currency = $2, timezone = $3, updated_at = CURRENT_TIMESTAMP
//        WHERE id = (SELECT id FROM platform_settings LIMIT 1)`,
//       [trial_days, currency, timezone]
//     );
//     res.json({ success: true, message: "Settings updated" });
//   } catch (err) {
//     console.error("Error updating platform settings:", err);
//     res.status(500).json({ error: "Failed to update settings" });
//   }
// });
// app.post("/api/issues", verifyToken, async (req, res) => {
//   try {
//     const {
//       cowTag,
//       issueType,
//       description,
//       priority,
//       reportedBy,
//     } = req.body;
//     const adminId = req.user.admin_id; // from verifyToken

//     // Validate required fields
//     if (!cowTag || !description) {
//       return res.status(400).json({
//         success: false,
//         message: "Cow tag and description are required"
//       });
//     }

//     // Verify cow exists under this admin
//     const cowCheck = await pool.query(
//       `SELECT id FROM cows WHERE tag_number = $1 AND admin_id = $2`,
//       [cowTag, adminId]
//     );
//     if (cowCheck.rows.length === 0) {
//       return res.status(404).json({
//         success: false,
//         message: "Cow not found"
//       });
//     }

//     const result = await pool.query(
//       `INSERT INTO issues_reports 
//        (cow_tag, issue_type, description, priority, reported_by, admin_id, created_at, resolved)
//        VALUES ($1, $2, $3, $4, $5, $6, NOW(), false)
//        RETURNING *`,
//       [
//         cowTag,
//         issueType || "general",
//         description,
//         priority || "medium",
//         reportedBy || null,
//         adminId
//       ]
//     );

//     res.status(201).json({
//       success: true,
//       message: "Issue reported successfully",
//       data: result.rows[0]
//     });
//   } catch (err) {
//     console.error("Error creating issue:", err);
//     res.status(500).json({
//       success: false,
//       message: "Failed to report issue"
//     });
//   }
// });
// app.put("/api/cows/:cowId", verifyToken, async (req, res) => {
//   const client = await pool.connect();
//   try {
//     const { cowId } = req.params;
//     const data = req.body;
//     const adminId = req.admin_id;

//     // 1. Verify ownership
//     const cowCheck = await client.query(
//       "SELECT id FROM cows WHERE id = $1 AND admin_id = $2 AND is_active = true",
//       [cowId, adminId]
//     );
//     if (cowCheck.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Cow not found or access denied." });
//     }

//     // 2. Build dynamic UPDATE query (only provided fields)
//     const allowedFields = [
//       "serial_number", "tag_number", "breed", "age", "lactation_count", "status",
//       "block_id", "purchase_date", "purchase_area", "seller_name", "seller_contact",
//       "pregnancy_month", "delivery_date", "expected_delivery_date",
//       "insurance_purchase_date", "insurance_expiry_date", "claim_value", "premium_value",
//       "notes", "birth_date", "parent_cow_id", "has_calf", "is_active"
//     ];
//     const updates = [];
//     const values = [];
//     let idx = 1;

//     for (const field of allowedFields) {
//       if (data[field] !== undefined) {
//         updates.push(`${field} = $${idx++}`);
//         values.push(data[field]);
//       }
//     }
//     if (updates.length === 0) {
//       return res.status(400).json({ success: false, message: "No fields to update." });
//     }
//     values.push(cowId);                  // for WHERE clause
//     values.push(new Date().toISOString()); // updated_at
//     const query = `
//       UPDATE cows
//       SET ${updates.join(", ")}, updated_at = $${idx+1}
//       WHERE id = $${idx}
//       RETURNING *
//     `;

//     const result = await client.query(query, [...values, cowId, new Date().toISOString()]);
//     await client.query("COMMIT");

//     res.json({ success: true, data: result.rows[0] });
//   } catch (error) {
//     await client.query("ROLLBACK");
//     console.error("Update cow error:", error);
//     if (error.code === "23505") {
//       return res.status(409).json({ success: false, message: "Tag number already exists." });
//     }
//     res.status(500).json({ success: false, message: error.message });
//   } finally {
//     client.release();
//   }
// });
// /* =====================================
//    ANIMAL REPORT (Cows + Calves Summary)
// ===================================== */
// app.get("/api/reports/animals", verifyToken, async (req, res) => {
//   const adminId = req.admin_id;
//   const { filter = "month" } = req.query;
 
//   try {
//     let dateCondition = "";
//     if (filter === "day") {
//       dateCondition = "c.created_at::date = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition = "c.created_at >= CURRENT_DATE - INTERVAL '7 days'";
//     } else if (filter === "month") {
//       dateCondition = "c.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
//     } else {
//       dateCondition = "c.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
//     }
 
//     // 1. Cow summary by status
//     const summaryQuery = `
//       SELECT
//         COUNT(*) FILTER (WHERE c.is_active = true) AS total_cows,
//         COUNT(*) FILTER (WHERE c.status = 'Lactating' AND c.is_active = true) AS lactating,
//         COUNT(*) FILTER (WHERE c.status = 'Pregnant' AND c.is_active = true) AS pregnant,
//         COUNT(*) FILTER (WHERE c.status = 'Dry' AND c.is_active = true) AS dry,
//         COUNT(*) FILTER (WHERE c.status = 'Sick' AND c.is_active = true) AS sick,
//         COUNT(*) FILTER (WHERE c.status = 'Open' AND c.is_active = true) AS open_status,
//         COUNT(*) FILTER (WHERE c.has_calf = true AND c.is_active = true) AS with_calf
//       FROM cows c
//       WHERE c.admin_id = $1
//     `;
//     const summaryResult = await pool.query(summaryQuery, [adminId]);
//     const summary = summaryResult.rows[0];
 
//     // 2. Calf summary
//     const calfQuery = `
//       SELECT
//         COUNT(*) FILTER (WHERE ca.is_active = true) AS total_calves,
//         COUNT(*) FILTER (WHERE ca.gender = 'Male' AND ca.is_active = true) AS male_calves,
//         COUNT(*) FILTER (WHERE ca.gender = 'Female' AND ca.is_active = true) AS female_calves
//       FROM calves ca
//       WHERE ca.admin_id = $1
//     `;
//     const calfResult = await pool.query(calfQuery, [adminId]);
//     const calfSummary = calfResult.rows[0];
 
//     // 3. Block-wise distribution
//     const blockQuery = `
//       SELECT
//         b.block_name,
//         b.block_type,
//         COUNT(c.id) FILTER (WHERE c.is_active = true) AS cow_count,
//         COUNT(c.id) FILTER (WHERE c.status = 'Lactating' AND c.is_active = true) AS lactating,
//         COUNT(c.id) FILTER (WHERE c.status = 'Sick' AND c.is_active = true) AS sick
//       FROM blocks b
//       LEFT JOIN cows c ON b.id = c.block_id
//       WHERE b.admin_id = $1
//       GROUP BY b.id, b.block_name, b.block_type
//       ORDER BY cow_count DESC
//     `;
//     const blockResult = await pool.query(blockQuery, [adminId]);
 
//     // 4. Recently added animals (filtered by date)
//     const recentQuery = `
//       SELECT
//         c.tag_number,
//         c.breed,
//         c.status,
//         c.age,
//         b.block_name,
//         c.created_at
//       FROM cows c
//       LEFT JOIN blocks b ON c.block_id = b.id
//       WHERE c.admin_id = $1
//         AND ${dateCondition.replace('c.created_at', 'c.created_at')}
//         AND c.is_active = true
//       ORDER BY c.created_at DESC
//       LIMIT 50
//     `;
//     const recentResult = await pool.query(recentQuery, [adminId]);
 
//     // 5. Daily trend for chart
//     const trendQuery = `
//       SELECT
//         c.created_at::date AS date,
//         COUNT(*) AS count
//       FROM cows c
//       WHERE c.admin_id = $1
//         AND ${dateCondition}
//         AND c.is_active = true
//       GROUP BY c.created_at::date
//       ORDER BY date ASC
//     `;
//     const trendResult = await pool.query(trendQuery, [adminId]);
 
//     // 6. Insurance expiring soon (next 30 days)
//     const insuranceQuery = `
//       SELECT
//         c.tag_number,
//         c.breed,
//         c.insurance_expiry_date,
//         b.block_name
//       FROM cows c
//       LEFT JOIN blocks b ON c.block_id = b.id
//       WHERE c.admin_id = $1
//         AND c.insurance_expiry_date IS NOT NULL
//         AND c.insurance_expiry_date BETWEEN CURRENT_DATE AND CURRENT_DATE + INTERVAL '30 days'
//         AND c.is_active = true
//       ORDER BY c.insurance_expiry_date ASC
//     `;
//     const insuranceResult = await pool.query(insuranceQuery, [adminId]);
 
//     res.json({
//       success: true,
//       filter,
//       summary: {
//         ...summary,
//         ...calfSummary,
//         total_animals: Number(summary.total_cows) + Number(calfSummary.total_calves),
//       },
//       block_data: blockResult.rows,
//       recent_additions: recentResult.rows,
//       daily_data: trendResult.rows,
//       insurance_expiring: insuranceResult.rows,
//     });
//   } catch (err) {
//     console.error("Animal Report Error:", err);
//     res.status(500).json({ error: "Animal report failed", details: err.message });
//   }
// });
// /* =====================================
//    FEED REPORT (Consumption Summary)
// ===================================== */
// app.get("/api/reports/feed", verifyToken, async (req, res) => {
//   const adminId = req.admin_id || req.user?.admin_id;
//   const { filter = "month" } = req.query;
 
//   try {
//     let dateCondition = "";
//     if (filter === "day") {
//       dateCondition = "entry_date = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition = "entry_date >= CURRENT_DATE - INTERVAL '7 days'";
//     } else if (filter === "month") {
//       dateCondition = "entry_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     } else {
//       dateCondition = "entry_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     }
 
//     // 1. Summary: Total static feed
//     const summaryQuery = `
//       SELECT 
//         COALESCE(SUM(
//           morning_dry_grass + evening_dry_grass + 
//           morning_green_grass + evening_green_grass + 
//           morning_maize + evening_maize + 
//           morning_mineral + evening_mineral + 
//           morning_protein + evening_protein
//         ), 0) as total_static_feed
//       FROM feed_consumption_entries
//       WHERE admin_id = $1 AND ${dateCondition}
//     `;
//     const summaryResult = await pool.query(summaryQuery, [adminId]);
//     const summary = summaryResult.rows[0];
 
//     // Dynamic feed total
//     const dynamicQuery = `
//       SELECT COALESCE(SUM(fie.morning_quantity + fie.evening_quantity), 0) as total_dynamic_feed
//       FROM feed_item_entries fie
//       JOIN feed_consumption_entries fce ON fce.id = fie.feed_entry_id
//       WHERE fce.admin_id = $1 AND fce.${dateCondition.replace("entry_date", "entry_date")}
//     `;
//     const dynamicResult = await pool.query(dynamicQuery, [adminId]);
//     summary.total_dynamic_feed = dynamicResult.rows[0].total_dynamic_feed;
//     // Calculate total feed
//     summary.total_feed = parseFloat(summary.total_static_feed) + parseFloat(summary.total_dynamic_feed);
 
//     // 2. Trend data (by day)
//     const trendQuery = `
//       SELECT 
//         entry_date as date,
//         COALESCE(SUM(
//           morning_dry_grass + evening_dry_grass + 
//           morning_green_grass + evening_green_grass + 
//           morning_maize + evening_maize + 
//           morning_mineral + evening_mineral + 
//           morning_protein + evening_protein
//         ), 0) as static_qty
//       FROM feed_consumption_entries
//       WHERE admin_id = $1 AND ${dateCondition}
//       GROUP BY entry_date
//       ORDER BY entry_date ASC
//     `;
//     const trendResult = await pool.query(trendQuery, [adminId]);
//     const dailyData = trendResult.rows;
 
//     // Add dynamic feed to trend
//     for (let day of dailyData) {
//       const dynDayQuery = `
//         SELECT COALESCE(SUM(fie.morning_quantity + fie.evening_quantity), 0) as dyn_qty
//         FROM feed_item_entries fie
//         JOIN feed_consumption_entries fce ON fce.id = fie.feed_entry_id
//         WHERE fce.admin_id = $1 AND fce.entry_date = $2
//       `;
//       const dynDayResult = await pool.query(dynDayQuery, [adminId, day.date]);
//       day.dynamic_qty = dynDayResult.rows[0].dyn_qty;
//       day.total_qty = parseFloat(day.static_qty) + parseFloat(day.dynamic_qty);
//     }
 
//     // 3. Item breakdown (Top feed items consumed)
//     const breakdownQuery = `
//       SELECT 
//         ii.name as item_name,
//         COALESCE(SUM(fie.morning_quantity + fie.evening_quantity), 0) as quantity,
//         ii.unit
//       FROM feed_item_entries fie
//       JOIN feed_consumption_entries fce ON fce.id = fie.feed_entry_id
//       JOIN inventory_items ii ON ii.id = fie.inventory_item_id
//       WHERE fce.admin_id = $1 AND fce.${dateCondition.replace("entry_date", "entry_date")}
//       GROUP BY ii.id, ii.name, ii.unit
//       ORDER BY quantity DESC
//     `;
//     const breakdownResult = await pool.query(breakdownQuery, [adminId]);
 
//     res.json({
//       summary,
//       daily_data: dailyData,
//       breakdown: breakdownResult.rows
//     });
 
//   } catch (err) {
//     console.error("Feed Report API Error:", err);
//     res.status(500).json({ error: "Failed to generate feed report" });
//   }
// });
// // ----------------------------------------------------------------------------
// // POST /api/calf-treatments — Create a treatment record for a calf
// // ----------------------------------------------------------------------------
// app.post("/api/calf-treatments", verifyToken, async (req, res) => {
//   const client = await pool.connect();
//   try {
//     const {
//       calfTag,
//       treatmentType,
//       medicationName,
//       diagnosis,
//       dosage,
//       route,
//       frequency,
//       duration,
//       treatmentDate,
//       treatmentTime,
//       requiresFollowup,
//       nextTreatmentDate,
//       followupInstructions,
//       notes,
//     } = req.body;
//     const adminId = req.admin_id;
 
//     if (!calfTag || !medicationName || !diagnosis || !treatmentDate) {
//       return res.status(400).json({
//         success: false,
//         message: "calfTag, medicationName, diagnosis and treatmentDate are required",
//       });
//     }
 
//     const calf = await resolveCalfByTag(calfTag, adminId);
//     if (!calf) {
//       return res.status(404).json({ success: false, message: "Calf not found" });
//     }
 
//     await client.query("BEGIN");
 
//     const treatmentResult = await client.query(
//       `INSERT INTO treatments (
//          calf_tag, calf_id, treatment_type, medication_name, diagnosis, dosage,
//          administration_route, frequency, duration, treatment_date, treatment_time,
//          requires_followup, next_treatment_date, followup_instructions, notes, admin_id
//        ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16)
//        RETURNING *`,
//       [
//         calfTag, calf.id, treatmentType, medicationName, diagnosis, dosage,
//         route, frequency, duration, treatmentDate, treatmentTime || null,
//         requiresFollowup || false, nextTreatmentDate || null,
//         followupInstructions || null, notes || null, adminId,
//       ]
//     );
//     const newTreatment = treatmentResult.rows[0];
 
//     // Auto-create administration detail record (mirrors cow flow)
//     await client.query(
//       `INSERT INTO treatment_administration_details (
//          treatment_id, administration_date, administration_time,
//          administration_route, frequency, duration, notes, admin_id
//        ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
//       [
//         newTreatment.id, treatmentDate, treatmentTime || null,
//         route, frequency, duration, notes || null, adminId,
//       ]
//     );
 
//     await client.query("COMMIT");
 
//     res.status(201).json({
//       success: true,
//       message: "Calf treatment record created",
//       data: newTreatment,
//     });
//   } catch (err) {
//     await client.query("ROLLBACK");
//     console.error("❌ Calf treatment creation error:", err);
//     res.status(500).json({ success: false, message: "Failed to create calf treatment" });
//   } finally {
//     client.release();
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/calf-treatments — All calf treatments for this admin
// // ----------------------------------------------------------------------------
// app.get("/api/calf-treatments", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `SELECT t.id, t.calf_tag, t.treatment_type, t.medication_name, t.diagnosis,
//               t.treatment_date, t.next_treatment_date, t.requires_followup,
//               t.dosage, t.administration_route, t.notes,
//               c.tag_number as calf_tag_ref, c.breed
//        FROM treatments t
//        JOIN calves c ON t.calf_id = c.id
//        WHERE t.admin_id = $1 AND t.calf_id IS NOT NULL
//          AND c.is_active = true
//          AND COALESCE(t.is_active, true) = true
//        ORDER BY t.treatment_date DESC`,
//       [adminId]
//     );
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Error fetching calf treatments:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/calf-treatments/calf/:calfTag — Treatment history for one calf
// // ----------------------------------------------------------------------------
// app.get("/api/calf-treatments/calf/:calfTag", verifyToken, async (req, res) => {
//   try {
//     const { calfTag } = req.params;
//     const adminId = req.admin_id;
 
//     const result = await pool.query(
//       `SELECT t.id, t.treatment_type, t.treatment_date, t.medication_name,
//               t.diagnosis, t.dosage, t.administration_route, t.notes,
//               t.requires_followup, t.next_treatment_date, t.followup_instructions
//        FROM treatments t
//        JOIN calves c ON t.calf_id = c.id
//        WHERE t.calf_tag = $1 AND t.admin_id = $2 AND c.is_active = true
//          AND COALESCE(t.is_active, true) = true
//        ORDER BY t.treatment_date DESC`,
//       [calfTag, adminId]
//     );
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Calf treatments fetch error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // PATCH /api/calf-treatments/:id — Partial update (followup, notes)
// // ----------------------------------------------------------------------------
// app.patch("/api/calf-treatments/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const { requiresFollowup, nextTreatmentDate, followupInstructions, notes } = req.body;
 
//     const updates = [];
//     const values = [];
//     let idx = 1;
 
//     if (requiresFollowup !== undefined) {
//       updates.push(`requires_followup = $${idx++}`); values.push(requiresFollowup);
//     }
//     if (nextTreatmentDate !== undefined) {
//       updates.push(`next_treatment_date = $${idx++}`); values.push(nextTreatmentDate);
//     }
//     if (followupInstructions !== undefined) {
//       updates.push(`followup_instructions = $${idx++}`); values.push(followupInstructions);
//     }
//     if (notes !== undefined) {
//       updates.push(`notes = $${idx++}`); values.push(notes);
//     }
 
//     if (updates.length === 0) {
//       return res.status(400).json({ success: false, message: "No fields to update" });
//     }
 
//     values.push(id, adminId);
//     const result = await pool.query(
//       `UPDATE treatments
//        SET ${updates.join(", ")}, updated_at = NOW()
//        WHERE id = $${idx} AND admin_id = $${idx + 1} AND calf_id IS NOT NULL
//        RETURNING *`,
//       values
//     );
 
//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Calf treatment not found" });
//     }
//     res.json({ success: true, message: "Updated", data: result.rows[0] });
//   } catch (err) {
//     console.error("Error updating calf treatment:", err);
//     res.status(500).json({ success: false, message: "Failed to update", error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // DELETE /api/calf-treatments/:id — soft delete (is_active=false)
// // ----------------------------------------------------------------------------
// app.delete("/api/calf-treatments/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
 
//     const result = await pool.query(
//       `UPDATE treatments
//        SET is_active = false, updated_at = NOW()
//        WHERE id = $1 AND admin_id = $2 AND calf_id IS NOT NULL
//        RETURNING id`,
//       [id, adminId]
//     );
//     if (result.rowCount === 0) {
//       return res.status(404).json({ success: false, message: "Calf treatment not found" });
//     }
//     res.json({ success: true, message: "Calf treatment deleted" });
//   } catch (err) {
//     console.error("Error deleting calf treatment:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/calf-treatments/followups — Pending followups for calves
// // ----------------------------------------------------------------------------
// app.get("/api/calf-treatments/followups", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `SELECT t.*, c.tag_number, c.breed
//        FROM treatments t
//        JOIN calves c ON t.calf_id = c.id
//        WHERE t.admin_id = $1
//          AND t.calf_id IS NOT NULL
//          AND t.requires_followup = true
//          AND t.next_treatment_date IS NOT NULL
//          AND c.is_active = true
//          AND COALESCE(t.is_active, true) = true
//        ORDER BY t.next_treatment_date ASC`,
//       [adminId]
//     );
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Calf followups error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
 
// // ============================================================================
// // ============================================================================
// //                         CALF VACCINATIONS
// // ============================================================================
// // ============================================================================
 
// // ----------------------------------------------------------------------------
// // POST /api/calf-vaccinations — Create a vaccination for a calf
// // ----------------------------------------------------------------------------
// app.post("/api/calf-vaccinations", verifyToken, async (req, res) => {

//   try {

//     const {

//       vaccineName, disease, vaccineType, manufacturer, batchNumber,

//       dosage, route, administrator,

//       scheduledDate, administeredDate, nextDueDate, status,

//       calfTag, calves, blocks, calf_id, // Added calf_id from body

//       boosterRequired, hasSideEffects, remarks,

//     } = req.body;
 
//     // FIX: Match your middleware's adminId location

//     const adminId = req.user.admin_id; 

//     if (!vaccineName || !disease || !vaccineType || !scheduledDate) {

//       return res.status(400).json({

//         success: false,

//         message: "vaccineName, disease, vaccineType and scheduledDate are required",

//       });

//     }

//     let finalCalfId = calf_id || null; // Start with ID from frontend if provided

//     let blockId = null;

//     // 1. Resolve Calf ID if not already provided

//     if (!finalCalfId) {

//         if (calfTag) {

//           const calfResult = await pool.query(

//             "SELECT id FROM calves WHERE tag_number = $1 AND admin_id = $2 LIMIT 1",

//             [calfTag, adminId]

//           );

//           if (calfResult.rows.length > 0) finalCalfId = calfResult.rows[0].id;

//         }

//         if (!finalCalfId && Array.isArray(calves) && calves.length > 0) {

//           finalCalfId = calves[0].calf_id || calves[0].id;

//         }

//     }

//     // 2. Resolve Block ID

//     if (Array.isArray(blocks) && blocks.length > 0) {

//       const r = await pool.query(

//         `SELECT id FROM blocks WHERE block_name = $1 AND admin_id = $2 LIMIT 1`,

//         [String(blocks[0]).trim(), adminId]

//       );

//       if (r.rows.length > 0) blockId = r.rows[0].id;

//     }

//     // 3. Perform INSERT (Removed 'cows' and 'calves' columns)

//     const result = await pool.query(

//       `INSERT INTO vaccinations (

//          vaccine_name, disease, vaccine_type, animal_category, manufacturer,

//          batch_number, dosage, route, administrator,

//          scheduled_date, administered_date, next_due_date, status,

//          blocks, calf_id, block_id,

//          booster_required, has_side_effects, remarks, admin_id

//        ) VALUES (

//          $1, $2, $3, $4, $5, $6, $7, $8, $9, $10,

//          $11, $12, $13, $14, $15, $16,

//          $17, $18, $19, $20

//        ) RETURNING *`,

//       [

//         vaccineName, disease, vaccineType, "Calf",

//         manufacturer || null, batchNumber || null, dosage || null, route || null,

//         administrator || null,

//         scheduledDate, administeredDate || null, nextDueDate || null,

//         status || "Scheduled",

//         blocks || [], finalCalfId, blockId,

//         boosterRequired || false, hasSideEffects || false,

//         remarks || null, adminId,

//       ]

//     );

//     res.status(201).json({

//       success: true,

//       message: "Calf vaccination created successfully",

//       data: result.rows[0],

//     });

//   } catch (err) {

//     console.error("Calf vaccination insert error:", err);

//     res.status(500).json({ success: false, message: err.message });

//   }

// });

 
 
 
// // ----------------------------------------------------------------------------
// // GET /api/calf-vaccinations — All calf vaccinations
// // ----------------------------------------------------------------------------
// app.get("/api/calf-vaccinations", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const { status } = req.query;
 
//     let query = `
//       SELECT v.*, c.tag_number as calf_tag_ref, c.breed
//       FROM vaccinations v
//       LEFT JOIN calves c ON v.calf_id = c.id
//       WHERE v.admin_id = $1
//         AND v.is_active = true
//         AND (v.calf_id IS NOT NULL OR v.animal_category = 'Calf')
//     `;
//     const values = [adminId];
//     if (status) { query += ` AND v.status = $2`; values.push(status); }
//     query += ` ORDER BY v.scheduled_date DESC`;
 
//     const result = await pool.query(query, values);
//     res.json({ success: true, count: result.rows.length, data: result.rows });
//   } catch (err) {
//     console.error("Calf vaccinations fetch error:", err);
//     res.status(500).json({ success: false, message: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/calf-vaccinations/calf/:calfTag — One calf's vaccination history
// // ----------------------------------------------------------------------------
// app.get("/api/calf-vaccinations/calf/:calfTag", verifyToken, async (req, res) => {
//   try {
//     const { calfTag } = req.params;
//     const adminId = req.admin_id;
 
//     const calf = await resolveCalfByTag(calfTag, adminId);
//     if (!calf) return res.status(404).json({ success: false, message: "Calf not found" });
 
//     const result = await pool.query(
//       `SELECT v.*
//        FROM vaccinations v
//        WHERE v.admin_id = $1 AND v.calf_id = $2 AND v.is_active = true
//        ORDER BY v.scheduled_date DESC`,
//       [adminId, calf.id]
//     );
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Calf vaccination history error:", err);
//     res.status(500).json({ success: false, message: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // PUT /api/calf-vaccinations/:id — Update
// // ----------------------------------------------------------------------------
// app.put("/api/calf-vaccinations/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const {
//       vaccineName, disease, vaccineType, manufacturer, batchNumber,
//       dosage, route, administrator,
//       scheduledDate, administeredDate, nextDueDate, status,
//       blocks, calves, boosterRequired, hasSideEffects, remarks,
//     } = req.body;
 
//     const result = await pool.query(
//       `UPDATE vaccinations SET
//          vaccine_name=$1, disease=$2, vaccine_type=$3, manufacturer=$4,
//          batch_number=$5, dosage=$6, route=$7, administrator=$8,
//          scheduled_date=$9, administered_date=$10, next_due_date=$11, status=$12,
//          blocks=$13, calves=$14, booster_required=$15, has_side_effects=$16,
//          remarks=$17, updated_at = CURRENT_TIMESTAMP
//        WHERE id=$18 AND admin_id=$19 AND calf_id IS NOT NULL
//        RETURNING *`,
//       [
//         vaccineName, disease, vaccineType, manufacturer,
//         batchNumber, dosage, route, administrator,
//         scheduledDate, administeredDate, nextDueDate, status,
//         blocks || [], JSON.stringify(calves || []),
//         boosterRequired, hasSideEffects, remarks, id, adminId,
//       ]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Calf vaccination not found" });
//     }
//     res.json({ success: true, message: "Updated", data: result.rows[0] });
//   } catch (err) {
//     console.error("Calf vaccination update error:", err);
//     res.status(500).json({ success: false, message: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // PATCH /api/calf-vaccinations/:id/status — Quick status change
// // ----------------------------------------------------------------------------
// app.patch("/api/calf-vaccinations/:id/status", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const { status, administeredDate } = req.body;
 
//     const result = await pool.query(
//       `UPDATE vaccinations SET
//          status = $1, administered_date = $2, updated_at = CURRENT_TIMESTAMP
//        WHERE id = $3 AND admin_id = $4 AND calf_id IS NOT NULL
//        RETURNING *`,
//       [status, administeredDate || null, id, adminId]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Calf vaccination not found" });
//     }
//     res.json({ success: true, message: "Status updated", data: result.rows[0] });
//   } catch (err) {
//     console.error("Calf vaccination status error:", err);
//     res.status(500).json({ success: false, message: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // DELETE /api/calf-vaccinations/:id — Soft delete
// // ----------------------------------------------------------------------------
// app.delete("/api/calf-vaccinations/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `UPDATE vaccinations SET is_active = false, updated_at = CURRENT_TIMESTAMP
//        WHERE id = $1 AND admin_id = $2 AND calf_id IS NOT NULL
//        RETURNING id`,
//       [id, adminId]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Calf vaccination not found" });
//     }
//     res.json({ success: true, message: "Calf vaccination deleted" });
//   } catch (err) {
//     console.error("Calf vaccination delete error:", err);
//     res.status(500).json({ success: false, message: err.message });
//   }
// });
 
 
// // ============================================================================
// // ============================================================================
// //                       CALF HEALTH ISSUES
// // ============================================================================
// // ============================================================================
 
// // ----------------------------------------------------------------------------
// // POST /api/calf-healthissue — Report a health issue for a calf
// // ----------------------------------------------------------------------------
// app.post("/api/calf-healthissue", verifyToken, async (req, res) => {
//   try {
//     const {
//       calfTag, issueType, issueName, notes, treatmentGiven,
//       priority, immediateAction, description,
//     } = req.body;
//     const adminId = req.user.admin_id; // ← fixed: was req.admin_id

//     if (!calfTag || !issueType || !issueName || !priority || !description) {
//       return res.status(400).json({ success: false, message: "Missing required fields" });
//     }

//     const calf = await resolveCalfByTag(calfTag, adminId);
//     if (!calf) {
//       return res.status(404).json({ success: false, message: "Calf not found" });
//     }

//     const result = await pool.query(
//       `INSERT INTO issues_reports (
//          calf_tag, calf_id, issue_type, issue_name, notes, treatment_given,
//          priority, immediate_action_required, description,
//          admin_id, is_active, created_at
//        ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10, true, NOW())
//        RETURNING *`,
//       // ↑ added is_active and created_at, removed resolved
//       [
//         calfTag, calf.id, issueType, issueName,
//         notes || null, treatmentGiven || null,
//         priority, immediateAction || false, description, adminId,
//       ]
//     );

//     res.status(201).json({
//       success: true,
//       message: "Calf health issue reported",
//       data: result.rows[0],
//     });
//   } catch (err) {
//     console.error("Calf health issue error:", err);
//     res.status(500).json({ success: false, message: "Server error" });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/calf-healthissues — All calf health issues
// // ----------------------------------------------------------------------------
// app.get("/api/calf-healthissues", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `SELECT i.*, c.tag_number as calf_tag_ref, c.breed
//        FROM issues_reports i
//        JOIN calves c ON i.calf_id = c.id
//        WHERE i.admin_id = $1
//          AND i.calf_id IS NOT NULL
//          AND c.is_active = true
//          AND COALESCE(i.is_active, true) = true
//        ORDER BY i.created_at DESC`,
//       [adminId]
//     );
//     res.json({ success: true, count: result.rows.length, data: result.rows });
//   } catch (err) {
//     console.error("Fetch calf issues error:", err);
//     res.status(500).json({ success: false, message: "Failed to fetch issues" });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/calf-healthissues/calf/:calfTag — Issues for one calf
// // ----------------------------------------------------------------------------
// app.get("/api/calf-healthissues/calf/:calfTag", verifyToken, async (req, res) => {
//   try {
//     const { calfTag } = req.params;
//     const adminId = req.admin_id;
 
//     const result = await pool.query(
//       `SELECT id, issue_type, issue_name, notes, treatment_given, priority,
//               immediate_action_required, description, created_at, resolved,
//               resolved_date, resolution
//        FROM issues_reports
//        WHERE calf_tag = $1 AND admin_id = $2
//          AND COALESCE(is_active, true) = true
//        ORDER BY created_at DESC`,
//       [calfTag, adminId]
//     );
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Calf issue history error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // PATCH /api/calf-healthissue/:id — Update/resolve a calf issue
// // ----------------------------------------------------------------------------
// app.patch("/api/calf-healthissue/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const {
//       treatment_given, notes, resolved, resolution,
//       resolvedBy,
//     } = req.body;
 
//     const result = await pool.query(
//       `UPDATE issues_reports SET
//          treatment_given = COALESCE($1, treatment_given),
//          notes = COALESCE($2, notes),
//          resolved = COALESCE($3, resolved),
//          resolution = COALESCE($4, resolution),
//          resolved_by = COALESCE($5, resolved_by),
//          resolved_date = CASE WHEN $3 = true THEN NOW() ELSE resolved_date END
//        WHERE id = $6 AND admin_id = $7 AND calf_id IS NOT NULL
//        RETURNING *`,
//       [treatment_given, notes, resolved, resolution, resolvedBy, id, adminId]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Issue not found" });
//     }
//     res.json({ success: true, message: "Issue updated", data: result.rows[0] });
//   } catch (err) {
//     console.error("Calf issue update error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // DELETE /api/calf-healthissue/:id — Soft delete
// // ----------------------------------------------------------------------------
// app.delete("/api/calf-healthissue/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `UPDATE issues_reports SET is_active = false
//        WHERE id = $1 AND admin_id = $2 AND calf_id IS NOT NULL
//        RETURNING id`,
//       [id, adminId]
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Issue not found" });
//     }
//     res.json({ success: true, message: "Issue deleted" });
//   } catch (err) {
//     console.error("Calf issue delete error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
 
// // ============================================================================
// // ============================================================================
// //                    CALF INVENTORY (link a calf to a stock txn)
// // ============================================================================
// // ============================================================================
 
// // ----------------------------------------------------------------------------
// // POST /api/inventory/:id/calf-transaction — Out/In txn linked to a calf
// // ----------------------------------------------------------------------------
// app.post("/api/inventory/:id/calf-transaction", verifyToken, async (req, res) => {
//   const client = await pool.connect();
//   try {
//     const adminId = req.admin_id;
//     const { id } = req.params;
//     const { transaction_type, quantity, reason, calf_id } = req.body;
 
//     if (!transaction_type || !quantity || !reason) {
//       return res.status(400).json({ error: "Missing required fields" });
//     }
 
//     await client.query("BEGIN");
 
//     // Verify calf belongs to this admin (if provided)
//     if (calf_id) {
//       const r = await client.query(
//         `SELECT id FROM calves WHERE id = $1 AND admin_id = $2 AND is_active = true`,
//         [calf_id, adminId]
//       );
//       if (r.rows.length === 0) {
//         throw new Error("Calf not found or does not belong to this admin");
//       }
//     }
 
//     const itemRes = await client.query(
//       `SELECT current_stock FROM inventory_items WHERE id = $1 AND admin_id = $2`,
//       [id, adminId]
//     );
//     if (itemRes.rows.length === 0) throw new Error("Item not found");
 
//     const currentStock = parseFloat(itemRes.rows[0].current_stock);
//     const qty = parseFloat(quantity);
//     const newStock = transaction_type === "In" ? currentStock + qty : currentStock - qty;
//     if (newStock < 0) throw new Error("Insufficient stock");
 
//     await client.query(
//       `INSERT INTO inventory_transactions
//        (inventory_item_id, transaction_type, quantity, reason, admin_id, calf_id)
//        VALUES ($1,$2,$3,$4,$5,$6)`,
//       [id, transaction_type, qty, reason, adminId, calf_id || null]
//     );
 
//     await client.query(
//       `UPDATE inventory_items
//        SET current_stock = $1, last_updated = CURRENT_TIMESTAMP
//        WHERE id = $2 AND admin_id = $3`,
//       [newStock, id, adminId]
//     );
 
//     await client.query("COMMIT");
//     res.json({ success: true, newStock });
//   } catch (err) {
//     await client.query("ROLLBACK");
//     console.error("Calf inventory txn error:", err);
//     res.status(400).json({ error: err.message });
//   } finally {
//     client.release();
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/calves/:calfId/inventory-history — All txns linked to a calf
// // ----------------------------------------------------------------------------
// app.get("/api/calves/:calfId/inventory-history", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const { calfId } = req.params;
 
//     const result = await pool.query(
//       `SELECT t.id, t.transaction_type, t.quantity, t.reason, t.transaction_date,
//               i.name as item_name, i.category, i.unit
//        FROM inventory_transactions t
//        JOIN inventory_items i ON t.inventory_item_id = i.id
//        WHERE t.calf_id = $1 AND t.admin_id = $2
//        ORDER BY t.transaction_date DESC`,
//       [calfId, adminId]
//     );
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Calf inventory history error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
 
// // ============================================================================
// // ============================================================================
// //                    CALF FEED CONSUMPTION
// // ============================================================================
// // ============================================================================
 
// // ----------------------------------------------------------------------------
// // POST /api/calf-feed — Record feed for a single calf or all calves in a block
// // ----------------------------------------------------------------------------
// app.post("/api/calf-feed", verifyToken, async (req, res) => {
//   const client = await pool.connect();
//   try {
//     const {
//       blockId, calfId, sameFeedForAll, date,
//       dynamicFeeds = [],
//       morning_dry_grass, evening_dry_grass,
//       morning_green_grass, evening_green_grass,
//       morning_maize, evening_maize,
//       morning_mineral, evening_mineral,
//       morning_protein, evening_protein,
//     } = req.body;
//     const adminId = req.admin_id;
 
//     await client.query("BEGIN");
 
//     // Resolve calf list
//     let calfIds = [];
//     if (sameFeedForAll) {
//       if (!blockId) throw new Error("blockId required");
//       const r = await client.query(
//         `SELECT id FROM calves WHERE block_id = $1 AND admin_id = $2 AND is_active = true`,
//         [blockId, adminId]
//       );
//       calfIds = r.rows.map(x => x.id);
//       if (calfIds.length === 0) throw new Error("No calves found in block");
//     } else {
//       if (!calfId) throw new Error("calfId required");
//       const r = await client.query(
//         `SELECT id FROM calves WHERE id = $1 AND admin_id = $2 AND is_active = true`,
//         [calfId, adminId]
//       );
//       if (r.rowCount === 0) throw new Error("Calf not found");
//       calfIds = [calfId];
//     }
 
//     const calfCount = calfIds.length;
 
//     // Insert main feed entry (re-uses feed_consumption_entries; cow_id stays null
//     // for calf-only entries, the link is on feed_item_entries.calf_id)
//     const feedEntryRes = await client.query(
//       `INSERT INTO feed_consumption_entries (
//          block_id, cow_id, same_feed_for_all, entry_date,
//          morning_dry_grass, evening_dry_grass,
//          morning_green_grass, evening_green_grass,
//          morning_maize, evening_maize,
//          morning_mineral, evening_mineral,
//          morning_protein, evening_protein,
//          admin_id
//        ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)
//        RETURNING id`,
//       [
//         blockId, null, sameFeedForAll, date,
//         morning_dry_grass || 0, evening_dry_grass || 0,
//         morning_green_grass || 0, evening_green_grass || 0,
//         morning_maize || 0, evening_maize || 0,
//         morning_mineral || 0, evening_mineral || 0,
//         morning_protein || 0, evening_protein || 0,
//         adminId,
//       ]
//     );
//     const feedEntryId = feedEntryRes.rows[0].id;
 
//     // Inventory feeds
//     if (Array.isArray(dynamicFeeds) && dynamicFeeds.length > 0) {
//       for (const item of dynamicFeeds) {
//         const morning = Number(item.morning || 0);
//         const evening = Number(item.evening || 0);
//         if (morning <= 0 && evening <= 0) continue;
 
//         const perCalf = morning + evening;
//         const totalDeduction = perCalf * calfCount;
 
//         // Deduct from stock
//         await client.query(
//           `UPDATE inventory_items
//            SET current_stock = current_stock - $1, last_updated = NOW()
//            WHERE id = $2 AND admin_id = $3`,
//           [totalDeduction, item.inventoryItemId, adminId]
//         );
 
//         // Inventory txn (no cow/calf — it's an aggregate)
//         await client.query(
//           `INSERT INTO inventory_transactions
//            (inventory_item_id, transaction_type, quantity, reason, admin_id)
//            VALUES ($1, 'Out', $2, 'Calf Feed Consumption', $3)`,
//           [item.inventoryItemId, totalDeduction, adminId]
//         );
 
//         // Per-calf feed item entries
//         for (const cId of calfIds) {
//           await client.query(
//             `INSERT INTO feed_item_entries
//              (feed_entry_id, inventory_item_id, morning_quantity, evening_quantity,
//               admin_id, calf_id)
//              VALUES ($1,$2,$3,$4,$5,$6)`,
//             [feedEntryId, item.inventoryItemId, morning, evening, adminId, cId]
//           );
//         }
//       }
//     }
 
//     await client.query("COMMIT");
//     res.status(201).json({ success: true, calvesAffected: calfCount });
//   } catch (err) {
//     await client.query("ROLLBACK");
//     console.error("Calf feed error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   } finally {
//     client.release();
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/calves/:calfId/feed — Feed history for one calf
// // ----------------------------------------------------------------------------
// app.get("/api/calves/:calfId/feed", verifyToken, async (req, res) => {
//   try {
//     const { calfId } = req.params;
//     const adminId = req.admin_id;
 
//     const result = await pool.query(
//       `SELECT fce.id, fce.entry_date,
//               COALESCE(
//                 json_agg(
//                   json_build_object(
//                     'id', fie.id,
//                     'feed_name', ii.name,
//                     'morning_quantity', COALESCE(fie.morning_quantity, 0),
//                     'evening_quantity', COALESCE(fie.evening_quantity, 0),
//                     'unit', COALESCE(ii.unit, 'kg')
//                   )
//                 ) FILTER (WHERE fie.id IS NOT NULL),
//                 '[]'::json
//               ) as items
//        FROM feed_consumption_entries fce
//        LEFT JOIN feed_item_entries fie ON fie.feed_entry_id = fce.id
//        LEFT JOIN inventory_items ii ON ii.id = fie.inventory_item_id
//        WHERE fie.calf_id = $1 AND fce.admin_id = $2
//        GROUP BY fce.id, fce.entry_date
//        ORDER BY fce.entry_date DESC`,
//       [calfId, adminId]
//     );
//     res.json({ success: true, data: result.rows });
//   } catch (err) {
//     console.error("Calf feed history error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
 
// // ============================================================================
// // ============================================================================
// //                  CALF REPORTS (mirrors cow reports)
// // ============================================================================
// // ============================================================================
 
// // ----------------------------------------------------------------------------
// // GET /api/reports/calves/treatments?filter=day|week|month
// // ----------------------------------------------------------------------------
// app.get("/api/reports/calves/treatments", verifyToken, async (req, res) => {
//   const adminId = req.admin_id;
//   const { filter = "month" } = req.query;
 
//   try {
//     let dateCondition;
//     if (filter === "day") {
//       dateCondition = "t.treatment_date = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition = "t.treatment_date >= CURRENT_DATE - INTERVAL '7 days'";
//     } else {
//       dateCondition = "t.treatment_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     }
 
//     const whereClause = `t.admin_id = $1 AND t.calf_id IS NOT NULL
//                          AND COALESCE(t.is_active, true) = true
//                          AND (${dateCondition})`;
 
//     const summary = await pool.query(
//       `SELECT
//          COUNT(*) AS total_treatments,
//          COUNT(DISTINCT t.calf_id) AS treated_calves,
//          COUNT(DISTINCT t.medication_name) AS unique_medications,
//          COUNT(CASE WHEN t.requires_followup = true THEN 1 END) AS followup_required
//        FROM treatments t
//        WHERE ${whereClause}`,
//       [adminId]
//     );
 
//     const daily = await pool.query(
//       `SELECT t.treatment_date::date AS date, COUNT(*) AS count
//        FROM treatments t
//        WHERE ${whereClause}
//        GROUP BY t.treatment_date::date
//        ORDER BY t.treatment_date::date ASC`,
//       [adminId]
//     );
 
//     const data = await pool.query(
//       `SELECT t.id, t.calf_tag, t.treatment_type, t.medication_name,
//               t.diagnosis, t.dosage, t.treatment_date,
//               t.requires_followup, t.next_treatment_date, t.notes
//        FROM treatments t
//        WHERE ${whereClause}
//        ORDER BY t.treatment_date DESC
//        LIMIT 100`,
//       [adminId]
//     );
 
//     res.json({
//       success: true,
//       filter,
//       summary: summary.rows[0],
//       daily_data: daily.rows,
//       data: data.rows,
//     });
//   } catch (err) {
//     console.error("Calf treatment report error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/reports/calves/vaccinations?filter=...
// // ----------------------------------------------------------------------------
// app.get("/api/reports/calves/vaccinations", verifyToken, async (req, res) => {
//   const adminId = req.admin_id;
//   const { filter = "month" } = req.query;
 
//   try {
//     let dateCondition;
//     if (filter === "day") {
//       dateCondition = "DATE(v.scheduled_date) = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition = "v.scheduled_date >= CURRENT_DATE - INTERVAL '7 days'";
//     } else {
//       dateCondition = "v.scheduled_date >= DATE_TRUNC('month', CURRENT_DATE)";
//     }
 
//     const whereClause = `v.admin_id = $1 AND v.is_active = true
//                          AND (v.calf_id IS NOT NULL OR v.animal_category = 'Calf')
//                          AND (${dateCondition})`;
 
//     const list = await pool.query(
//       `SELECT DATE(v.scheduled_date) AS date, v.vaccine_name, v.disease,
//               v.status, c.tag_number AS calf_tag, b.block_name,
//               v.dosage, v.administrator
//        FROM vaccinations v
//        LEFT JOIN calves c ON v.calf_id = c.id
//        LEFT JOIN blocks b ON v.block_id = b.id
//        WHERE ${whereClause}
//        ORDER BY DATE(v.scheduled_date) ASC`,
//       [adminId]
//     );
 
//     const daily = await pool.query(
//       `SELECT DATE(v.scheduled_date) AS date, COUNT(*) AS count
//        FROM vaccinations v
//        WHERE ${whereClause}
//        GROUP BY DATE(v.scheduled_date) ORDER BY date ASC`,
//       [adminId]
//     );
 
//     let total = list.rows.length;
//     let completed = 0, scheduled = 0, missed = 0, overdue = 0;
//     list.rows.forEach(r => {
//       const s = r.status;
//       if (s === "Completed" || s === "Administered") completed++;
//       else if (s === "Scheduled") scheduled++;
//       else if (s === "Missed") missed++;
//       else if (s === "Overdue") overdue++;
//     });
 
//     res.json({
//       success: true,
//       filter,
//       summary: { total_vaccinations: total, completed, scheduled, missed, overdue },
//       data: list.rows,
//       daily_data: daily.rows,
//     });
//   } catch (err) {
//     console.error("Calf vaccination report error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/reports/calves/health?filter=...
// // ----------------------------------------------------------------------------
// app.get("/api/reports/calves/health", verifyToken, async (req, res) => {
//   const adminId = req.admin_id;
//   const { filter = "month", priority, issueType } = req.query;
 
//   try {
//     let dateCondition;
//     if (filter === "day") {
//       dateCondition = "i.created_at::date = CURRENT_DATE";
//     } else if (filter === "week") {
//       dateCondition = "i.created_at >= CURRENT_DATE - INTERVAL '7 days'";
//     } else if (filter === "year") {
//       dateCondition = "i.created_at >= DATE_TRUNC('year', CURRENT_DATE)";
//     } else {
//       dateCondition = "i.created_at >= DATE_TRUNC('month', CURRENT_DATE)";
//     }
 
//     let where = `i.admin_id = $1 AND i.calf_id IS NOT NULL
//                  AND COALESCE(i.is_active, true) = true
//                  AND (${dateCondition})`;
//     const params = [adminId];
//     let idx = 2;
//     if (priority && priority !== "All") { where += ` AND i.priority = $${idx++}`; params.push(priority); }
//     if (issueType && issueType !== "All") { where += ` AND i.issue_type = $${idx++}`; params.push(issueType); }
 
//     const summary = await pool.query(
//       `SELECT
//          COUNT(*) AS total_issues,
//          COUNT(CASE WHEN i.priority = 'High' THEN 1 END) AS high_priority,
//          COUNT(CASE WHEN i.priority = 'Medium' THEN 1 END) AS medium_priority,
//          COUNT(CASE WHEN i.priority = 'Low' THEN 1 END) AS low_priority,
//          COUNT(DISTINCT i.calf_id) AS affected_calves,
//          COUNT(CASE WHEN i.resolved = true THEN 1 END) AS resolved_count
//        FROM issues_reports i WHERE ${where}`,
//       params
//     );
 
//     const data = await pool.query(
//       `SELECT i.id, i.calf_tag, i.issue_type, i.issue_name, i.priority,
//               i.created_at, i.resolved
//        FROM issues_reports i WHERE ${where}
//        ORDER BY i.created_at DESC LIMIT 100`,
//       params
//     );
 
//     const daily = await pool.query(
//       `SELECT i.created_at::date AS date, COUNT(*) AS count
//        FROM issues_reports i WHERE ${where}
//        GROUP BY i.created_at::date ORDER BY i.created_at::date ASC`,
//       params
//     );
 
//     res.json({
//       success: true,
//       filter,
//       summary: summary.rows[0],
//       daily_data: daily.rows,
//       data: data.rows,
//     });
//   } catch (err) {
//     console.error("Calf health report error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // GET /api/reports/calves/count — Dashboard widget
// // ----------------------------------------------------------------------------
// app.get("/api/reports/calves/count", verifyToken, async (req, res) => {
//   try {
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `SELECT
//          COUNT(*) AS total_calves,
//          COUNT(CASE WHEN gender = 'Male' THEN 1 END) AS male_count,
//          COUNT(CASE WHEN gender = 'Female' THEN 1 END) AS female_count
//        FROM calves
//        WHERE admin_id = $1 AND is_active = true`,
//       [adminId]
//     );
//     res.json({ success: true, ...result.rows[0] });
//   } catch (err) {
//     console.error("Calf count error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
 
// // ============================================================================
// // ============================================================================
// //                    CALF — UPDATE & DELETE (CRUD completeness)
// // ============================================================================
// // ============================================================================
 
// // ----------------------------------------------------------------------------
// // PUT /api/calves/:id — Update calf
// // ----------------------------------------------------------------------------
// app.put("/api/calves/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const data = req.body;
 
//     const allowed = [
//       "tag_number", "serial_number", "breed", "birth_date", "gender",
//       "parent_cow_id", "block_id", "notes", "is_active",
//     ];
//     const updates = [];
//     const values = [];
//     let idx = 1;
//     for (const f of allowed) {
//       if (data[f] !== undefined) { updates.push(`${f} = $${idx++}`); values.push(data[f]); }
//     }
//     if (updates.length === 0) {
//       return res.status(400).json({ success: false, message: "No fields to update" });
//     }
//     values.push(id, adminId);
 
//     const result = await pool.query(
//       `UPDATE calves
//        SET ${updates.join(", ")}, updated_at = CURRENT_TIMESTAMP
//        WHERE id = $${idx} AND admin_id = $${idx + 1}
//        RETURNING *`,
//       values
//     );
//     if (result.rows.length === 0) {
//       return res.status(404).json({ success: false, message: "Calf not found" });
//     }
//     res.json({ success: true, message: "Calf updated", data: result.rows[0] });
//   } catch (err) {
//     console.error("Calf update error:", err);
//     if (err.code === "23505") {
//       return res.status(409).json({ success: false, message: "Tag number already exists" });
//     }
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
 
// // ----------------------------------------------------------------------------
// // DELETE /api/calves/:id — Soft delete
// // ----------------------------------------------------------------------------
// app.delete("/api/calves/:id", verifyToken, async (req, res) => {
//   try {
//     const { id } = req.params;
//     const adminId = req.admin_id;
//     const result = await pool.query(
//       `UPDATE calves SET is_active = false, updated_at = NOW()
//        WHERE id = $1 AND admin_id = $2 RETURNING id`,
//       [id, adminId]
//     );
//     if (result.rowCount === 0) {
//       return res.status(404).json({ success: false, message: "Calf not found" });
//     }
//     res.json({ success: true, message: "Calf deleted" });
//   } catch (err) {
//     console.error("Calf delete error:", err);
//     res.status(500).json({ success: false, error: err.message });
//   }
// });
// app.get("/api/blocks/summary", verifyToken, async (req, res) => {
//   try {

//     // Total active blocks
//     const blocksResult = await pool.query(
//       `
//       SELECT COUNT(*) AS total_blocks
//       FROM blocks
//       WHERE is_active = true
//       AND admin_id = $1
//       `,
//       [req.admin_id]
//     );

//     // Total cows
//     const cowsResult = await pool.query(
//       `
//       SELECT COUNT(*) AS total_cows
//       FROM cows
//       WHERE is_active = true
//       AND admin_id = $1
//       `,
//       [req.admin_id]
//     );

//     // Total calves
//     const calvesResult = await pool.query(
//       `
//       SELECT COUNT(*) AS total_calves
//       FROM calves
//       WHERE is_active = true
//       AND admin_id = $1
//       `,
//       [req.admin_id]
//     );

//     const totalBlocks =
//         parseInt(blocksResult.rows[0].total_blocks);

//     const totalCows =
//         parseInt(cowsResult.rows[0].total_cows);

//     const totalCalves =
//         parseInt(calvesResult.rows[0].total_calves);

//     res.json({
//       totalBlocks,
//       totalCows,
//       totalCalves,
//       totalAnimals: totalCows + totalCalves,
//     });

//   } catch (err) {

//     console.error(
//       "Block summary error:",
//       err.message,
//     );

//     res.status(500).json({
//       message: "Failed to fetch summary",
//     });
//   }
// });

//    // ================================================================
//   //  1. COW FULL PROFILE (uses VIEW)
//   // ================================================================
//   app.get('/api/cows/:id/full-profile', verifyToken, async (req, res) => {
//     try {
//       const { id } = req.params;
//       const adminId = req.user.admin_id;
//       const result = await pool.query(
//         `SELECT * FROM cow_full_profile WHERE id = $1 AND admin_id = $2 AND is_active = true`,
//         [id, adminId]
//       );
//       if (result.rows.length === 0) {
//         return res.status(404).json({ success: false, message: 'Cow not found' });
//       }
//       res.json({ success: true, data: result.rows[0] });
//     } catch (err) {
//       console.error('Full profile error:', err);
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });

//   // ================================================================
//   //  2. LINEAGE (2-gen pedigree)
//   // ================================================================
//   app.get('/api/cows/:id/lineage', verifyToken, async (req, res) => {
//     try {
//       const { id } = req.params;
//       const adminId = req.user.admin_id;
//       const cow = await pool.query(
//         `SELECT tag_number, dam_tag, sire_tag, maternal_grandsire FROM cows WHERE id = $1 AND admin_id = $2`,
//         [id, adminId]
//       );
//       if (cow.rows.length === 0) {
//         return res.status(404).json({ success: false, message: 'Cow not found' });
//       }
//       const c = cow.rows[0];
//       let damInfo = null;
//       if (c.dam_tag) {
//         const dam = await pool.query(
//           `SELECT id, tag_number, breed, dam_tag, sire_tag FROM cows WHERE tag_number = $1 AND admin_id = $2`,
//           [c.dam_tag, adminId]
//         );
//         if (dam.rows.length > 0) damInfo = dam.rows[0];
//       }
//       res.json({
//         success: true,
//         data: {
//           self: c.tag_number,
//           dam_tag: c.dam_tag,
//           sire_tag: c.sire_tag,
//           maternal_grandsire: c.maternal_grandsire,
//           dam_info: damInfo
//         }
//       });
//     } catch (err) {
//       console.error('Lineage error:', err);
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });

//   // ================================================================
//   //  3. HERD GROUPS
//   // ================================================================
//   app.get('/api/herd/groups', verifyToken, async (req, res) => {
//     try {
//       const adminId = req.user.admin_id;
//       const result = await pool.query(
//         `SELECT * FROM herd_groups WHERE admin_id = $1 AND is_active = true ORDER BY name`,
//         [adminId]
//       );
//       res.json({ success: true, data: result.rows });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });
 
//   app.get('/api/herd/groups/counts', verifyToken, async (req, res) => {
//     try {
//       const adminId = req.user.admin_id;
//       const result = await pool.query(`
//         SELECT
//           COUNT(*) FILTER (WHERE status = 'Lactating' AND is_active = true) AS milking,
//           COUNT(*) FILTER (WHERE status = 'Dry' AND is_active = true) AS dry,
//           COUNT(*) FILTER (WHERE status = 'Pregnant' AND is_active = true) AS pregnant,
//           COUNT(*) FILTER (WHERE lactation_count = 0 AND status != 'Calf' AND is_active = true) AS heifers,
//           COUNT(*) FILTER (WHERE status = 'Sick' AND is_active = true) AS sick,
//           COUNT(*) FILTER (WHERE status = 'Open' AND is_active = true) AS open
//         FROM cows WHERE admin_id = $1
//       `, [adminId]);
//       const calves = await pool.query(
//         `SELECT COUNT(*) AS total FROM calves WHERE admin_id = $1 AND is_active = true`,
//         [adminId]
//       );
//       res.json({
//         success: true,
//         data: {
//           ...result.rows[0],
//           calves: parseInt(calves.rows[0].total)
//         }
//       });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });

//   app.get('/api/herd/groups/:groupType/cows', verifyToken, async (req, res) => {
//     try {
//       const adminId = req.user.admin_id;
//       const { groupType } = req.params;
//       let condition;
//       switch (groupType) {
//         case 'milking': condition = "status = 'Lactating'"; break;
//         case 'dry': condition = "status = 'Dry'"; break;
//         case 'pregnant': condition = "status = 'Pregnant'"; break;
//         case 'heifers': condition = "lactation_count = 0 AND status != 'Calf'"; break;
//         case 'sick': condition = "status = 'Sick'"; break;
//         case 'open': condition = "status = 'Open'"; break;
//         default: return res.status(400).json({ success: false, message: 'Invalid group type' });
//       }
//       const result = await pool.query(
//         `SELECT * FROM cow_full_profile WHERE admin_id = $1 AND is_active = true AND ${condition} ORDER BY tag_number`,
//         [adminId]
//       );
//       res.json({ success: true, data: result.rows });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });

//     // ================================================================
//   //  4. HERD EVENTS (lifecycle timeline)
//   // ================================================================
//   app.get('/api/herd-events/cow/:cowId', verifyToken, async (req, res) => {
//     try {
//       const { cowId } = req.params;
//       const adminId = req.user.admin_id;
//       const limit = Math.min(parseInt(req.query.limit) || 50, 200);
//       const result = await pool.query(
//         `SELECT * FROM herd_events WHERE cow_id = $1 AND admin_id = $2 ORDER BY event_date DESC LIMIT $3`,
//         [cowId, adminId, limit]
//       );
//       res.json({ success: true, data: result.rows });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });
 
//   app.get('/api/herd-events/calf/:calfId', verifyToken, async (req, res) => {
//     try {
//       const { calfId } = req.params;
//       const adminId = req.user.admin_id;
//       const result = await pool.query(
//         `SELECT * FROM herd_events WHERE calf_id = $1 AND admin_id = $2 ORDER BY event_date DESC`,
//         [calfId, adminId]
//       );
//       res.json({ success: true, data: result.rows });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });
//   // ================================================================
//   //  5. REPRODUCTION — heat, service, pregnancy check
//   // ================================================================
 
//   // Log heat detection
//   app.post('/api/reproduction/heat', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, heat_date, heat_intensity, heat_signs, notes } = req.body;
//       if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });
 
//       await client.query('BEGIN');
//       const rr = await client.query(
//         `INSERT INTO reproduction_records (admin_id, cow_id, record_type, event_date, heat_intensity, heat_signs, notes)
//          VALUES ($1, $2, 'heat', $3, $4, $5, $6) RETURNING *`,
//         [adminId, cow_id, heat_date || new Date(), heat_intensity || null, heat_signs || null, notes || null]
//       );
//       await client.query(
//         `UPDATE cows SET last_heat_date = $1, updated_at = NOW() WHERE id = $2 AND admin_id = $3`,
//         [heat_date || new Date(), cow_id, adminId]
//       );
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload)
//          VALUES ($1, $2, 'heat_detected', $3, $4)`,
//         [adminId, cow_id, heat_date || new Date(), JSON.stringify({ heat_intensity, heat_signs })]
//       );
//       await client.query('COMMIT');
//       res.status(201).json({ success: true, data: rr.rows[0] });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       console.error('Heat detection error:', err);
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   // Log AI / natural service
//   app.post('/api/reproduction/service', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, service_type, service_date, bull_code, semen_batch, technician, service_number, straw_cost, notes } = req.body;
//       if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });
//       const recordType = service_type === 'natural' ? 'natural_service' : 'ai_service';
 
//       await client.query('BEGIN');
//       const rr = await client.query(
//         `INSERT INTO reproduction_records (admin_id, cow_id, record_type, event_date, bull_code, semen_batch, technician, service_number, straw_cost, notes)
//          VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING *`,
//         [adminId, cow_id, recordType, service_date || new Date(), bull_code||null, semen_batch||null, technician||null, service_number||null, straw_cost||null, notes||null]
//       );
//       await client.query(
//         `UPDATE cows SET last_service_date = $1, last_service_bull = $2,
//          service_count = COALESCE(service_count,0) + 1, updated_at = NOW()
//          WHERE id = $3 AND admin_id = $4`,
//         [service_date || new Date(), bull_code, cow_id, adminId]
//       );
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload)
//          VALUES ($1,$2,$3,$4,$5)`,
//         [adminId, cow_id, recordType, service_date || new Date(),
//          JSON.stringify({ bull_code, semen_batch, technician, service_number })]
//       );
//       await client.query('COMMIT');
//       res.status(201).json({ success: true, data: rr.rows[0] });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   // Pregnancy check
//   app.post('/api/reproduction/pregnancy-check', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, check_date, result: pregResult, method, preg_days, expected_calving_date, notes } = req.body;
//       if (!cow_id || !pregResult) return res.status(400).json({ success: false, message: 'cow_id and result required' });
//       const isPositive = pregResult.toLowerCase() === 'positive';
 
//       await client.query('BEGIN');
//       const rr = await client.query(
//         `INSERT INTO reproduction_records (admin_id, cow_id, record_type, event_date, preg_method, preg_result, preg_days, notes)
//          VALUES ($1,$2,'pregnancy_check',$3,$4,$5,$6,$7) RETURNING *`,
//         [adminId, cow_id, check_date || new Date(), method||null, pregResult, preg_days||null, notes||null]
//       );
 
//       if (isPositive) {
//         const eta = expected_calving_date || null;
//         await client.query(
//           `UPDATE cows SET status = 'Pregnant', pregnancy_confirmed = TRUE, pregnancy_check_date = $1,
//            expected_delivery_date = $2, updated_at = NOW()
//            WHERE id = $3 AND admin_id = $4`,
//           [check_date || new Date(), eta, cow_id, adminId]
//         );
//       } else {
//         await client.query(
//           `UPDATE cows SET status = 'Open', pregnancy_confirmed = FALSE, pregnancy_check_date = $1, updated_at = NOW()
//            WHERE id = $2 AND admin_id = $3`,
//           [check_date || new Date(), cow_id, adminId]
//         );
//       }
 
//       const eventType = isPositive ? 'pregnancy_check_positive' : 'pregnancy_check_negative';
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload)
//          VALUES ($1,$2,$3,$4,$5)`,
//         [adminId, cow_id, eventType, check_date || new Date(), JSON.stringify({ method, preg_days, result: pregResult })]
//       );
//       await client.query('COMMIT');
//       res.status(201).json({ success: true, data: rr.rows[0] });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   // Reproduction history for one cow
//   app.get('/api/reproduction/cow/:cowId', verifyToken, async (req, res) => {
//     try {
//       const { cowId } = req.params;
//       const adminId = req.user.admin_id;
//       const result = await pool.query(
//         `SELECT * FROM reproduction_records WHERE cow_id = $1 AND admin_id = $2 ORDER BY event_date DESC`,
//         [cowId, adminId]
//       );
//       res.json({ success: true, data: result.rows });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });
 
//   // Reproduction KPIs
//   app.get('/api/reproduction/kpis', verifyToken, async (req, res) => {
//     try {
//       const adminId = req.user.admin_id;
//       const result = await pool.query(`
//         WITH services AS (
//           SELECT cow_id, COUNT(*) AS svc_count,
//                  COUNT(*) FILTER (WHERE record_type = 'ai_service') AS ai_count
//           FROM reproduction_records WHERE admin_id = $1 AND record_type IN ('ai_service','natural_service')
//           GROUP BY cow_id
//         ),
//         preg_checks AS (
//           SELECT COUNT(*) AS total_checks,
//                  COUNT(*) FILTER (WHERE preg_result = 'positive') AS positive_checks
//           FROM reproduction_records WHERE admin_id = $1 AND record_type = 'pregnancy_check'
//         ),
//         calvings AS (
//           SELECT cow_id, MAX(event_date) AS last_calving
//           FROM reproduction_records WHERE admin_id = $1 AND record_type = 'calving'
//           GROUP BY cow_id
//         ),
//         open_cows AS (
//           SELECT c.id, c.delivery_date
//           FROM cows c WHERE c.admin_id = $1 AND c.is_active = true AND c.pregnancy_confirmed = FALSE
//             AND c.delivery_date IS NOT NULL
//         )
//         SELECT
//           (SELECT CASE WHEN total_checks > 0 THEN ROUND(positive_checks::numeric / total_checks * 100, 1) ELSE 0 END FROM preg_checks) AS conception_rate,
//           (SELECT COALESCE(ROUND(AVG(CURRENT_DATE - delivery_date)), 0) FROM open_cows) AS avg_days_open,
//           (SELECT COALESCE(ROUND(AVG(svc_count)::numeric, 1), 0) FROM services) AS avg_services_per_conception,
//           (SELECT COUNT(*) FROM cows WHERE admin_id = $1 AND is_active = true AND last_heat_date >= CURRENT_DATE - INTERVAL '21 days') AS heats_last_21d
//       `, [adminId]);
//       res.json({ success: true, data: result.rows[0] });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });
//   // ================================================================
//   //  6. LIFECYCLE — calving, dry-off, cull, sell
//   // ================================================================
 
//   // Calving (transactional)
//   app.post('/api/herd/calving', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, calving_date, calving_ease, calf_data, notes } = req.body;
//       if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });
//       const cDate = calving_date || new Date().toISOString().split('T')[0];
 
//       await client.query('BEGIN');
 
//       // Update cow
//       await client.query(
//         `UPDATE cows SET status = 'Lactating', lactation_count = COALESCE(lactation_count,0) + 1,
//          delivery_date = $1, pregnancy_confirmed = FALSE, pregnancy_month = NULL,
//          expected_delivery_date = NULL, service_count = 0, has_calf = $2, updated_at = NOW()
//          WHERE id = $3 AND admin_id = $4`,
//         [cDate, !!calf_data, cow_id, adminId]
//       );
 
//       let calfId = null;
//       if (calf_data && calf_data.tag_number && calf_data.birth_date) {
//         const calfRes = await client.query(
//           `INSERT INTO calves (tag_number, serial_number, breed, birth_date, gender, parent_cow_id,
//            block_id, birth_weight_kg, sire_tag, admin_id)
//            VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) RETURNING id`,
//           [calf_data.tag_number, calf_data.serial_number||null, calf_data.breed||null,
//            calf_data.birth_date, calf_data.gender||null, cow_id,
//            calf_data.block_id||null, calf_data.birth_weight_kg||null, calf_data.sire_tag||null, adminId]
//         );
//         calfId = calfRes.rows[0].id;
//       }
 
//       // Reproduction record
//       await client.query(
//         `INSERT INTO reproduction_records (admin_id, cow_id, record_type, event_date, calving_ease, calf_id, calf_sex, calf_alive, notes)
//          VALUES ($1,$2,'calving',$3,$4,$5,$6,$7,$8)`,
//         [adminId, cow_id, cDate, calving_ease||null, calfId,
//          calf_data?.gender||null, calf_data ? true : null, notes||null]
//       );
 
//       // Herd event
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload, notes)
//          VALUES ($1,$2,'calving',$3,$4,$5)`,
//         [adminId, cow_id, cDate, JSON.stringify({ calving_ease, calf_id: calfId }), notes||null]
//       );
 
//       await client.query('COMMIT');
//       res.status(201).json({ success: true, data: { cow_id, calf_id: calfId }, message: 'Calving recorded' });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       console.error('Calving error:', err);
//       if (err.code === '23505') return res.status(409).json({ success: false, message: 'Calf tag already exists' });
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   // Dry-off
//   app.post('/api/herd/dry-off', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, dry_off_date, notes } = req.body;
//       if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });
 
//       await client.query('BEGIN');
//       await client.query(
//         `UPDATE cows SET status = 'Dry', updated_at = NOW() WHERE id = $1 AND admin_id = $2`,
//         [cow_id, adminId]
//       );
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, notes)
//          VALUES ($1,$2,'dry_off',$3,$4)`,
//         [adminId, cow_id, dry_off_date || new Date(), notes||null]
//       );
//       await client.query('COMMIT');
//       res.json({ success: true, message: 'Dry-off recorded' });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   // Cull
//   app.post('/api/herd/cull', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, reason, cull_date, notes } = req.body;
//       if (!cow_id || !reason) return res.status(400).json({ success: false, message: 'cow_id and reason required' });
 
//       await client.query('BEGIN');
//       await client.query(
//         `UPDATE cows SET is_active = false, exit_date = $1, exit_reason = $2, updated_at = NOW()
//          WHERE id = $3 AND admin_id = $4`,
//         [cull_date || new Date(), reason, cow_id, adminId]
//       );
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload, notes)
//          VALUES ($1,$2,'culling',$3,$4,$5)`,
//         [adminId, cow_id, cull_date || new Date(), JSON.stringify({ reason }), notes||null]
//       );
//       await client.query('COMMIT');
//       res.json({ success: true, message: 'Culling recorded' });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   // Sell
//   app.post('/api/herd/sell', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, buyer, price, sale_date, notes } = req.body;
//       if (!cow_id) return res.status(400).json({ success: false, message: 'cow_id required' });
 
//       await client.query('BEGIN');
//       await client.query(
//         `UPDATE cows SET is_active = false, exit_date = $1, exit_reason = 'sale',
//          exit_buyer = $2, exit_price = $3, updated_at = NOW()
//          WHERE id = $4 AND admin_id = $5`,
//         [sale_date || new Date(), buyer||null, price||null, cow_id, adminId]
//       );
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload, notes)
//          VALUES ($1,$2,'sale',$3,$4,$5)`,
//         [adminId, cow_id, sale_date || new Date(), JSON.stringify({ buyer, price }), notes||null]
//       );
//       await client.query('COMMIT');
//       res.json({ success: true, message: 'Sale recorded' });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
//   // ================================================================
//   //  7. BCS / WEIGHT
//   // ================================================================
//   app.post('/api/bcs', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, bcs_score, lameness_score, hygiene_score, score_date, scorer_name, notes } = req.body;
//       if (!cow_id || bcs_score == null) return res.status(400).json({ success: false, message: 'cow_id and bcs_score required' });
 
//       await client.query('BEGIN');
//       const r = await client.query(
//         `INSERT INTO bcs_records (admin_id, cow_id, score_date, bcs_score, lameness_score, hygiene_score, scorer_name, notes)
//          VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
//         [adminId, cow_id, score_date || new Date(), bcs_score, lameness_score||null, hygiene_score||null, scorer_name||null, notes||null]
//       );
//       await client.query(
//         `UPDATE cows SET current_bcs = $1, last_bcs_date = $2, updated_at = NOW() WHERE id = $3 AND admin_id = $4`,
//         [bcs_score, score_date || new Date(), cow_id, adminId]
//       );
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, event_type, event_date, payload)
//          VALUES ($1,$2,'bcs_scored',$3,$4)`,
//         [adminId, cow_id, score_date || new Date(), JSON.stringify({ bcs_score, lameness_score, hygiene_score })]
//       );
//       await client.query('COMMIT');
//       res.status(201).json({ success: true, data: r.rows[0] });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   app.get('/api/bcs/cow/:cowId', verifyToken, async (req, res) => {
//     try {
//       const r = await pool.query(
//         `SELECT * FROM bcs_records WHERE cow_id = $1 AND admin_id = $2 ORDER BY score_date DESC`,
//         [req.params.cowId, req.user.admin_id]
//       );
//       res.json({ success: true, data: r.rows });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });
 
//   app.post('/api/weight', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, calf_id, weight_kg, weigh_date, data_source, notes } = req.body;
//       if (!weight_kg) return res.status(400).json({ success: false, message: 'weight_kg required' });
//       if (!cow_id && !calf_id) return res.status(400).json({ success: false, message: 'cow_id or calf_id required' });
 
//       await client.query('BEGIN');
//       const r = await client.query(
//         `INSERT INTO weight_records (admin_id, cow_id, calf_id, weigh_date, weight_kg, data_source, notes)
//          VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
//         [adminId, cow_id||null, calf_id||null, weigh_date || new Date(), weight_kg, data_source||'manual', notes||null]
//       );
//       if (cow_id) {
//         await client.query(
//           `UPDATE cows SET current_weight_kg = $1, last_weigh_date = $2, updated_at = NOW() WHERE id = $3 AND admin_id = $4`,
//           [weight_kg, weigh_date || new Date(), cow_id, adminId]
//         );
//       }
//       if (calf_id) {
//         await client.query(
//           `UPDATE calves SET current_weight_kg = $1, last_weigh_date = $2, updated_at = NOW() WHERE id = $3 AND admin_id = $4`,
//           [weight_kg, weigh_date || new Date(), calf_id, adminId]
//         );
//       }
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, calf_id, event_type, event_date, payload)
//          VALUES ($1,$2,$3,'weight_recorded',$4,$5)`,
//         [adminId, cow_id||null, calf_id||null, weigh_date || new Date(), JSON.stringify({ weight_kg, data_source })]
//       );
//       await client.query('COMMIT');
//       res.status(201).json({ success: true, data: r.rows[0] });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });

//   // ================================================================
//   //  8. CALF — colostrum, weaning
//   // ================================================================
//   app.post('/api/calves/:id/colostrum', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { id } = req.params;
//       const { volume_l, colostrum_date, notes } = req.body;
 
//       await client.query('BEGIN');
//       await client.query(
//         `UPDATE calves SET colostrum_given = TRUE, colostrum_date = $1, colostrum_volume_l = $2, updated_at = NOW()
//          WHERE id = $3 AND admin_id = $4`,
//         [colostrum_date || new Date(), volume_l||null, id, adminId]
//       );
//       await client.query(
//         `INSERT INTO herd_events (admin_id, calf_id, event_type, event_date, payload, notes)
//          VALUES ($1,$2,'colostrum_given',$3,$4,$5)`,
//         [adminId, id, colostrum_date || new Date(), JSON.stringify({ volume_l }), notes||null]
//       );
//       await client.query('COMMIT');
//       res.json({ success: true, message: 'Colostrum recorded' });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   app.post('/api/calves/:id/wean', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { id } = req.params;
//       const { weaning_date, weaning_weight_kg, notes } = req.body;
 
//       await client.query('BEGIN');
//       await client.query(
//         `UPDATE calves SET weaned = TRUE, weaning_date = $1, weaning_weight_kg = $2, updated_at = NOW()
//          WHERE id = $3 AND admin_id = $4`,
//         [weaning_date || new Date(), weaning_weight_kg||null, id, adminId]
//       );
//       await client.query(
//         `INSERT INTO herd_events (admin_id, calf_id, event_type, event_date, payload, notes)
//          VALUES ($1,$2,'weaning',$3,$4,$5)`,
//         [adminId, id, weaning_date || new Date(), JSON.stringify({ weaning_weight_kg }), notes||null]
//       );
//       await client.query('COMMIT');
//       res.json({ success: true, message: 'Weaning recorded' });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
// // ================================================================
//   //  9. MOVEMENTS
//   // ================================================================
//   app.post('/api/movements', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { cow_id, calf_id, to_paddock, to_shed, to_block_id, latitude, longitude, data_source, reason } = req.body;
//       if (!cow_id && !calf_id) return res.status(400).json({ success: false, message: 'cow_id or calf_id required' });
 
//       // Get current location for "from" fields
//       let fromPaddock = null, fromShed = null, fromBlockId = null;
//       if (cow_id) {
//         const c = await client.query(`SELECT current_paddock, current_shed, block_id FROM cows WHERE id = $1`, [cow_id]);
//         if (c.rows.length > 0) { fromPaddock = c.rows[0].current_paddock; fromShed = c.rows[0].current_shed; fromBlockId = c.rows[0].block_id; }
//       }
 
//       await client.query('BEGIN');
//       const r = await client.query(
//         `INSERT INTO animal_movements (admin_id, cow_id, calf_id, movement_date, from_paddock, from_shed, from_block_id,
//          to_paddock, to_shed, to_block_id, latitude, longitude, data_source, reason)
//          VALUES ($1,$2,$3,NOW(),$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING *`,
//         [adminId, cow_id||null, calf_id||null, fromPaddock, fromShed, fromBlockId,
//          to_paddock||null, to_shed||null, to_block_id||null, latitude||null, longitude||null,
//          data_source||'manual', reason||null]
//       );
 
//       if (cow_id) {
//         const updates = ['current_paddock = $1', 'current_shed = $2', 'updated_at = NOW()'];
//         const vals = [to_paddock, to_shed];
//         let idx = 3;
//         if (to_block_id) { updates.push(`block_id = $${idx++}`); vals.push(to_block_id); }
//         if (latitude) { updates.push(`last_latitude = $${idx++}`); vals.push(latitude); }
//         if (longitude) { updates.push(`last_longitude = $${idx++}`); vals.push(longitude); }
//         updates.push(`last_location_update = NOW()`);
//         vals.push(cow_id, adminId);
//         await client.query(
//           `UPDATE cows SET ${updates.join(', ')} WHERE id = $${idx++} AND admin_id = $${idx}`, vals
//         );
//       }
//       if (calf_id) {
//         await client.query(
//           `UPDATE calves SET current_paddock = $1, current_shed = $2, block_id = COALESCE($3, block_id), updated_at = NOW()
//            WHERE id = $4 AND admin_id = $5`,
//           [to_paddock, to_shed, to_block_id||null, calf_id, adminId]
//         );
//       }
 
//       await client.query(
//         `INSERT INTO herd_events (admin_id, cow_id, calf_id, event_type, event_date, payload)
//          VALUES ($1,$2,$3,'movement',NOW(),$4)`,
//         [adminId, cow_id||null, calf_id||null, JSON.stringify({ from: fromPaddock, to: to_paddock, data_source })]
//       );
//       await client.query('COMMIT');
//       res.status(201).json({ success: true, data: r.rows[0] });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });
 
//   app.get('/api/movements/cow/:cowId', verifyToken, async (req, res) => {
//     try {
//       const r = await pool.query(
//         `SELECT * FROM animal_movements WHERE cow_id = $1 AND admin_id = $2 ORDER BY movement_date DESC`,
//         [req.params.cowId, req.user.admin_id]
//       );
//       res.json({ success: true, data: r.rows });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });

//   // ================================================================
//   //  10. PADDOCKS
//   // ================================================================
//   app.get('/api/paddocks', verifyToken, async (req, res) => {
//     try {
//       const r = await pool.query(
//         `SELECT * FROM paddocks WHERE admin_id = $1 AND is_active = true ORDER BY name`,
//         [req.user.admin_id]
//       );
//       res.json({ success: true, data: r.rows });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });
 
//   app.post('/api/paddocks', verifyToken, async (req, res) => {
//     try {
//       const adminId = req.user.admin_id;
//       const { name, paddock_type, capacity, area_acres } = req.body;
//       if (!name) return res.status(400).json({ success: false, message: 'name required' });
//       const r = await pool.query(
//         `INSERT INTO paddocks (admin_id, name, paddock_type, capacity, area_acres) VALUES ($1,$2,$3,$4,$5) RETURNING *`,
//         [adminId, name, paddock_type||'paddock', capacity||null, area_acres||null]
//       );
//       res.status(201).json({ success: true, data: r.rows[0] });
//     } catch (err) {
//       res.status(500).json({ success: false, message: err.message });
//     }
//   });
 
//   // Batch move group to block
//   app.post('/api/herd/groups/move-batch', verifyToken, async (req, res) => {
//     const client = await pool.connect();
//     try {
//       const adminId = req.user.admin_id;
//       const { group_type, target_block_id, target_paddock } = req.body;
//       if (!group_type) return res.status(400).json({ success: false, message: 'group_type required' });
 
//       let condition;
//       switch (group_type) {
//         case 'milking': condition = "status = 'Lactating'"; break;
//         case 'dry': condition = "status = 'Dry'"; break;
//         case 'pregnant': condition = "status = 'Pregnant'"; break;
//         case 'sick': condition = "status = 'Sick'"; break;
//         default: return res.status(400).json({ success: false, message: 'Invalid group' });
//       }
 
//       await client.query('BEGIN');
//       const updates = [];
//       const vals = [adminId];
//       let idx = 2;
//       if (target_block_id) { updates.push(`block_id = $${idx++}`); vals.push(target_block_id); }
//       if (target_paddock) { updates.push(`current_paddock = $${idx++}`); vals.push(target_paddock); }
//       if (updates.length === 0) {
//         return res.status(400).json({ success: false, message: 'target_block_id or target_paddock required' });
//       }
//       updates.push('updated_at = NOW()');
 
//       const r = await client.query(
//         `UPDATE cows SET ${updates.join(', ')} WHERE admin_id = $1 AND is_active = true AND ${condition} RETURNING id`,
//         vals
//       );
//       await client.query('COMMIT');
//       res.json({ success: true, message: `Moved ${r.rowCount} cows`, count: r.rowCount });
//     } catch (err) {
//       await client.query('ROLLBACK');
//       res.status(500).json({ success: false, message: err.message });
//     } finally {
//       client.release();
//     }
//   });

// // Start server
// app.listen(3000, "0.0.0.0", () => {
//   console.log(`Server is running on port 3000`);
// });-- Table: public.blocks

// -- DROP TABLE IF EXISTS public.blocks;

// CREATE TABLE IF NOT EXISTS public.blocks
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     block_name character varying(100) COLLATE pg_catalog."default" NOT NULL,
//     description text COLLATE pg_catalog."default",
//     is_active boolean DEFAULT true,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     block_type character varying(50) COLLATE pg_catalog."default" DEFAULT 'General'::character varying,
//     capacity integer DEFAULT 50,
//     initial_status character varying(20) COLLATE pg_catalog."default" DEFAULT 'available'::character varying,
//     admin_id uuid NOT NULL,
//     CONSTRAINT blocks_pkey PRIMARY KEY (id),
//     CONSTRAINT blocks_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.blocks
//     OWNER to postgres;
// -- Index: idx_blocks_admin_id

// -- DROP INDEX IF EXISTS public.idx_blocks_admin_id;

// CREATE INDEX IF NOT EXISTS idx_blocks_admin_id
//     ON public.blocks USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default; and -- Table: public.calves

// -- DROP TABLE IF EXISTS public.calves;

// CREATE TABLE IF NOT EXISTS public.calves
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     tag_number character varying(50) COLLATE pg_catalog."default" NOT NULL,
//     serial_number character varying(100) COLLATE pg_catalog."default",
//     breed character varying(100) COLLATE pg_catalog."default",
//     birth_date date NOT NULL,
//     gender character varying(10) COLLATE pg_catalog."default",
//     parent_cow_id uuid,
//     block_id uuid,
//     is_active boolean DEFAULT true,
//     notes text COLLATE pg_catalog."default",
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     CONSTRAINT calves_pkey PRIMARY KEY (id),
//     CONSTRAINT calves_tag_number_key UNIQUE (tag_number),
//     CONSTRAINT fk_admin FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT fk_block FOREIGN KEY (block_id)
//         REFERENCES public.blocks (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE SET NULL,
//     CONSTRAINT fk_parent_cow FOREIGN KEY (parent_cow_id)
//         REFERENCES public.cows (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT calves_gender_check CHECK (gender::text = ANY (ARRAY['Male'::character varying, 'Female'::character varying]::text[]))
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.calves
//     OWNER to postgres;

// -- Trigger: trg_calf_insert

// -- DROP TRIGGER IF EXISTS trg_calf_insert ON public.calves;

// CREATE OR REPLACE TRIGGER trg_calf_insert
//     AFTER INSERT
//     ON public.calves
//     FOR EACH ROW
//     EXECUTE FUNCTION public.sync_cow_has_calf();

// -- Trigger: trg_calf_update

// -- DROP TRIGGER IF EXISTS trg_calf_update ON public.calves;

// CREATE OR REPLACE TRIGGER trg_calf_update
//     AFTER UPDATE 
//     ON public.calves
//     FOR EACH ROW
//     EXECUTE FUNCTION public.sync_cow_has_calf_on_update(); and -- Table: public.cows

// -- DROP TABLE IF EXISTS public.cows;

// CREATE TABLE IF NOT EXISTS public.cows
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     serial_number character varying(100) COLLATE pg_catalog."default",
//     tag_number character varying(50) COLLATE pg_catalog."default" NOT NULL,
//     breed character varying(100) COLLATE pg_catalog."default",
//     age integer,
//     lactation_count integer,
//     status character varying(20) COLLATE pg_catalog."default",
//     block_id uuid,
//     purchase_date date,
//     purchase_area character varying(150) COLLATE pg_catalog."default",
//     seller_name character varying(150) COLLATE pg_catalog."default",
//     seller_contact character varying(20) COLLATE pg_catalog."default",
//     pregnancy_month character varying(20) COLLATE pg_catalog."default",
//     delivery_date date,
//     expected_delivery_date date,
//     has_calf boolean DEFAULT false,
//     insurance_purchase_date date,
//     insurance_expiry_date date,
//     claim_value numeric(10,2),
//     premium_value numeric(10,2),
//     notes text COLLATE pg_catalog."default",
//     is_active boolean DEFAULT true,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     CONSTRAINT cows_pkey PRIMARY KEY (id),
//     CONSTRAINT cows_tag_number_key UNIQUE (tag_number),
//     CONSTRAINT cows_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT cows_block_id_fkey FOREIGN KEY (block_id)
//         REFERENCES public.blocks (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE SET NULL,
//     CONSTRAINT cows_status_check CHECK (status::text = ANY (ARRAY['Lactating'::character varying::text, 'Pregnant'::character varying::text, 'Dry'::character varying::text, 'Calf'::character varying::text, 'Sick'::character varying::text, 'Open'::character varying::text]))
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.cows
//     OWNER to postgres;
// -- Index: idx_cows_active_created

// -- DROP INDEX IF EXISTS public.idx_cows_active_created;

// CREATE INDEX IF NOT EXISTS idx_cows_active_created
//     ON public.cows USING btree
//     (is_active ASC NULLS LAST, created_at DESC NULLS FIRST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_cows_admin_id

// -- DROP INDEX IF EXISTS public.idx_cows_admin_id;

// CREATE INDEX IF NOT EXISTS idx_cows_admin_id
//     ON public.cows USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_cows_block_id

// -- DROP INDEX IF EXISTS public.idx_cows_block_id;

// CREATE INDEX IF NOT EXISTS idx_cows_block_id
//     ON public.cows USING btree
//     (block_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_cows_status

// -- DROP INDEX IF EXISTS public.idx_cows_status;

// CREATE INDEX IF NOT EXISTS idx_cows_status
//     ON public.cows USING btree
//     (status COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;

// -- Trigger: trg_deactivate_issues_on_cow_inactive

// -- DROP TRIGGER IF EXISTS trg_deactivate_issues_on_cow_inactive ON public.cows;

// CREATE OR REPLACE TRIGGER trg_deactivate_issues_on_cow_inactive
//     AFTER UPDATE OF is_active
//     ON public.cows
//     FOR EACH ROW
//     WHEN (old.is_active = true AND new.is_active = false)
//     EXECUTE FUNCTION public.deactivate_issues_when_cow_inactive();

// -- Trigger: trg_deactivate_treatments

// -- DROP TRIGGER IF EXISTS trg_deactivate_treatments ON public.cows;

// CREATE OR REPLACE TRIGGER trg_deactivate_treatments
//     AFTER UPDATE OF is_active
//     ON public.cows
//     FOR EACH ROW
//     WHEN (old.is_active IS DISTINCT FROM new.is_active)
//     EXECUTE FUNCTION public.deactivate_treatments_when_cow_inactive();

// -- Trigger: trg_deactivate_vaccinations_on_cow_inactive

// -- DROP TRIGGER IF EXISTS trg_deactivate_vaccinations_on_cow_inactive ON public.cows;

// CREATE OR REPLACE TRIGGER trg_deactivate_vaccinations_on_cow_inactive
//     AFTER UPDATE OF is_active
//     ON public.cows
//     FOR EACH ROW
//     WHEN (old.is_active = true AND new.is_active = false)
//     EXECUTE FUNCTION public.deactivate_vaccinations_when_cow_inactive(); and -- Table: public.farm_settings

// -- DROP TABLE IF EXISTS public.farm_settings;

// CREATE TABLE IF NOT EXISTS public.farm_settings
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     farm_name character varying(150) COLLATE pg_catalog."default" NOT NULL DEFAULT 'DFMS'::character varying,
//     location character varying(250) COLLATE pg_catalog."default" NOT NULL DEFAULT 'VIP Road, Siripuram, Vishakapatnam'::character varying,
//     contact character varying(20) COLLATE pg_catalog."default" NOT NULL DEFAULT '+919866323418'::character varying,
//     updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     website character varying(200) COLLATE pg_catalog."default" DEFAULT 'https://www.impacgo.com'::character varying,
//     email character varying(150) COLLATE pg_catalog."default" DEFAULT 'impacgodeveloper@gmail.com'::character varying,
//     admin_id uuid NOT NULL,
//     CONSTRAINT farm_settings_pkey PRIMARY KEY (id),
//     CONSTRAINT unique_admin_settings UNIQUE (admin_id),
//     CONSTRAINT farm_settings_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.farm_settings
//     OWNER to postgres;
// -- Index: idx_farm_settings_admin_id

// -- DROP INDEX IF EXISTS public.idx_farm_settings_admin_id;

// CREATE INDEX IF NOT EXISTS idx_farm_settings_admin_id
//     ON public.farm_settings USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default; and -- Table: public.feed_consumption_entries

// -- DROP TABLE IF EXISTS public.feed_consumption_entries;

// CREATE TABLE IF NOT EXISTS public.feed_consumption_entries
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     block_id uuid NOT NULL,
//     cow_id uuid,
//     same_feed_for_all boolean DEFAULT false,
//     entry_date date NOT NULL,
//     morning_concentrate numeric(6,2) DEFAULT 0,
//     evening_concentrate numeric(6,2) DEFAULT 0,
//     morning_dry_grass numeric(6,2) DEFAULT 0,
//     evening_dry_grass numeric(6,2) DEFAULT 0,
//     morning_green_grass numeric(6,2) DEFAULT 0,
//     evening_green_grass numeric(6,2) DEFAULT 0,
//     morning_rm numeric(6,2),
//     evening_rm numeric(6,2),
//     morning_maize numeric(6,2),
//     evening_maize numeric(6,2),
//     morning_protein numeric(6,2),
//     evening_protein numeric(6,2),
//     morning_oil_cakes numeric(6,2),
//     evening_oil_cakes numeric(6,2),
//     morning_mineral numeric(6,2),
//     evening_mineral numeric(6,2),
//     morning_salts numeric(6,2),
//     evening_salts numeric(6,2),
//     calcium numeric(6,2),
//     magnesium numeric(6,2),
//     jaggery numeric(6,2),
//     mustard_oil numeric(6,2),
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     calf_id uuid,
//     CONSTRAINT feed_consumption_entries_pkey PRIMARY KEY (id),
//     CONSTRAINT feed_consumption_entries_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION,
//     CONSTRAINT feed_consumption_entries_block_id_fkey FOREIGN KEY (block_id)
//         REFERENCES public.blocks (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT feed_consumption_entries_calf_id_fkey FOREIGN KEY (calf_id)
//         REFERENCES public.calves (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT feed_consumption_entries_cow_id_fkey FOREIGN KEY (cow_id)
//         REFERENCES public.cows (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.feed_consumption_entries
//     OWNER to postgres;
// -- Index: idx_feed_admin_id

// -- DROP INDEX IF EXISTS public.idx_feed_admin_id;

// CREATE INDEX IF NOT EXISTS idx_feed_admin_id
//     ON public.feed_consumption_entries USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_feed_block_id

// -- DROP INDEX IF EXISTS public.idx_feed_block_id;

// CREATE INDEX IF NOT EXISTS idx_feed_block_id
//     ON public.feed_consumption_entries USING btree
//     (block_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_feed_calf_id

// -- DROP INDEX IF EXISTS public.idx_feed_calf_id;

// CREATE INDEX IF NOT EXISTS idx_feed_calf_id
//     ON public.feed_consumption_entries USING btree
//     (calf_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_feed_cow_id

// -- DROP INDEX IF EXISTS public.idx_feed_cow_id;

// CREATE INDEX IF NOT EXISTS idx_feed_cow_id
//     ON public.feed_consumption_entries USING btree
//     (cow_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_feed_entry_date

// -- DROP INDEX IF EXISTS public.idx_feed_entry_date;

// CREATE INDEX IF NOT EXISTS idx_feed_entry_date
//     ON public.feed_consumption_entries USING btree
//     (entry_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default; and -- Table: public.feed_item_entries

// -- DROP TABLE IF EXISTS public.feed_item_entries;

// CREATE TABLE IF NOT EXISTS public.feed_item_entries
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     feed_entry_id uuid NOT NULL,
//     inventory_item_id uuid NOT NULL,
//     morning_quantity numeric(10,2) DEFAULT 0,
//     evening_quantity numeric(10,2) DEFAULT 0,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     cow_id uuid,
//     calf_id uuid,
//     CONSTRAINT feed_item_entries_pkey PRIMARY KEY (id),
//     CONSTRAINT feed_item_entries_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION,
//     CONSTRAINT feed_item_entries_feed_entry_id_fkey FOREIGN KEY (feed_entry_id)
//         REFERENCES public.feed_consumption_entries (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT feed_item_entries_inventory_item_id_fkey FOREIGN KEY (inventory_item_id)
//         REFERENCES public.inventory_items (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT fk_feed_item_entries_calf FOREIGN KEY (calf_id)
//         REFERENCES public.calves (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT fk_feed_item_entries_cow FOREIGN KEY (cow_id)
//         REFERENCES public.cows (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT feed_item_animal_check CHECK (NOT (cow_id IS NOT NULL AND calf_id IS NOT NULL))
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.feed_item_entries
//     OWNER to postgres;
// -- Index: idx_feed_item_admin_id

// -- DROP INDEX IF EXISTS public.idx_feed_item_admin_id;

// CREATE INDEX IF NOT EXISTS idx_feed_item_admin_id
//     ON public.feed_item_entries USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_feed_item_entries_calf_id

// -- DROP INDEX IF EXISTS public.idx_feed_item_entries_calf_id;

// CREATE INDEX IF NOT EXISTS idx_feed_item_entries_calf_id
//     ON public.feed_item_entries USING btree
//     (calf_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_feed_item_entries_cow_id

// -- DROP INDEX IF EXISTS public.idx_feed_item_entries_cow_id;

// CREATE INDEX IF NOT EXISTS idx_feed_item_entries_cow_id
//     ON public.feed_item_entries USING btree
//     (cow_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default; and -- Table: public.inventory_items

// -- DROP TABLE IF EXISTS public.inventory_items;

// CREATE TABLE IF NOT EXISTS public.inventory_items
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     name character varying(150) COLLATE pg_catalog."default" NOT NULL,
//     category character varying(50) COLLATE pg_catalog."default" NOT NULL,
//     opening_balance numeric(10,2) NOT NULL,
//     current_stock numeric(10,2) NOT NULL,
//     min_threshold numeric(10,2) NOT NULL,
//     unit character varying(20) COLLATE pg_catalog."default" NOT NULL,
//     last_updated timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     CONSTRAINT inventory_items_pkey PRIMARY KEY (id),
//     CONSTRAINT inventory_items_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.inventory_items
//     OWNER to postgres;
// -- Index: idx_inventory_admin_id

// -- DROP INDEX IF EXISTS public.idx_inventory_admin_id;

// CREATE INDEX IF NOT EXISTS idx_inventory_admin_id
//     ON public.inventory_items USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_inventory_category

// -- DROP INDEX IF EXISTS public.idx_inventory_category;

// CREATE INDEX IF NOT EXISTS idx_inventory_category
//     ON public.inventory_items USING btree
//     (category COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_inventory_low_stock

// -- DROP INDEX IF EXISTS public.idx_inventory_low_stock;

// CREATE INDEX IF NOT EXISTS idx_inventory_low_stock
//     ON public.inventory_items USING btree
//     (current_stock ASC NULLS LAST, min_threshold ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_inventory_name_admin

// -- DROP INDEX IF EXISTS public.idx_inventory_name_admin;

// CREATE UNIQUE INDEX IF NOT EXISTS idx_inventory_name_admin
//     ON public.inventory_items USING btree
//     (admin_id ASC NULLS LAST, lower(name::text) COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default; and -- Table: public.inventory_transactions

// -- DROP TABLE IF EXISTS public.inventory_transactions;

// CREATE TABLE IF NOT EXISTS public.inventory_transactions
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     inventory_item_id uuid NOT NULL,
//     transaction_type character varying(10) COLLATE pg_catalog."default" NOT NULL,
//     quantity numeric(10,2) NOT NULL,
//     reason text COLLATE pg_catalog."default" NOT NULL,
//     transaction_date timestamp without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     cow_id uuid,
//     calf_id uuid,
//     CONSTRAINT inventory_transactions_pkey PRIMARY KEY (id),
//     CONSTRAINT fk_inventory_tx_calf FOREIGN KEY (calf_id)
//         REFERENCES public.calves (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE SET NULL,
//     CONSTRAINT fk_inventory_tx_cow FOREIGN KEY (cow_id)
//         REFERENCES public.cows (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE SET NULL,
//     CONSTRAINT inventory_transactions_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION,
//     CONSTRAINT inventory_transactions_inventory_item_id_fkey FOREIGN KEY (inventory_item_id)
//         REFERENCES public.inventory_items (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT inventory_transactions_transaction_type_check CHECK (transaction_type::text = ANY (ARRAY['In'::character varying::text, 'Out'::character varying::text])),
//     CONSTRAINT inventory_tx_animal_check CHECK (NOT (cow_id IS NOT NULL AND calf_id IS NOT NULL))
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.inventory_transactions
//     OWNER to postgres;
// -- Index: idx_inventory_transactions_item

// -- DROP INDEX IF EXISTS public.idx_inventory_transactions_item;

// CREATE INDEX IF NOT EXISTS idx_inventory_transactions_item
//     ON public.inventory_transactions USING btree
//     (inventory_item_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_inventory_tx_admin_id

// -- DROP INDEX IF EXISTS public.idx_inventory_tx_admin_id;

// CREATE INDEX IF NOT EXISTS idx_inventory_tx_admin_id
//     ON public.inventory_transactions USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_inventory_tx_calf_id

// -- DROP INDEX IF EXISTS public.idx_inventory_tx_calf_id;

// CREATE INDEX IF NOT EXISTS idx_inventory_tx_calf_id
//     ON public.inventory_transactions USING btree
//     (calf_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_inventory_tx_cow_id

// -- DROP INDEX IF EXISTS public.idx_inventory_tx_cow_id;

// CREATE INDEX IF NOT EXISTS idx_inventory_tx_cow_id
//     ON public.inventory_transactions USING btree
//     (cow_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default; and -- Table: public.issues_reports

// -- DROP TABLE IF EXISTS public.issues_reports;

// CREATE TABLE IF NOT EXISTS public.issues_reports
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     cow_tag character varying(50) COLLATE pg_catalog."default",
//     issue_type character varying(100) COLLATE pg_catalog."default" NOT NULL,
//     issue_name character varying(200) COLLATE pg_catalog."default" NOT NULL,
//     notes text COLLATE pg_catalog."default",
//     treatment_given text COLLATE pg_catalog."default",
//     priority character varying(50) COLLATE pg_catalog."default" NOT NULL,
//     immediate_action_required boolean DEFAULT false,
//     description text COLLATE pg_catalog."default" NOT NULL,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     cow_id uuid,
//     is_active boolean DEFAULT true,
//     calf_id uuid,
//     calf_tag character varying(50) COLLATE pg_catalog."default",
//     CONSTRAINT issues_reports_pkey PRIMARY KEY (id),
//     CONSTRAINT fk_issues_calf FOREIGN KEY (calf_id)
//         REFERENCES public.calves (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT fk_issues_cow FOREIGN KEY (cow_id)
//         REFERENCES public.cows (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT issues_reports_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION,
//     CONSTRAINT issues_reports_priority_check CHECK (priority::text = ANY (ARRAY['Low'::character varying::text, 'Medium'::character varying::text, 'High'::character varying::text, 'Critical'::character varying::text])),
//     CONSTRAINT issues_reports_animal_check CHECK (cow_id IS NOT NULL AND calf_id IS NULL OR cow_id IS NULL AND calf_id IS NOT NULL)
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.issues_reports
//     OWNER to postgres;
// -- Index: idx_issue_priority

// -- DROP INDEX IF EXISTS public.idx_issue_priority;

// CREATE INDEX IF NOT EXISTS idx_issue_priority
//     ON public.issues_reports USING btree
//     (priority COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_issues_admin_id

// -- DROP INDEX IF EXISTS public.idx_issues_admin_id;

// CREATE INDEX IF NOT EXISTS idx_issues_admin_id
//     ON public.issues_reports USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_issues_calf_id

// -- DROP INDEX IF EXISTS public.idx_issues_calf_id;

// CREATE INDEX IF NOT EXISTS idx_issues_calf_id
//     ON public.issues_reports USING btree
//     (calf_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_issues_calf_tag

// -- DROP INDEX IF EXISTS public.idx_issues_calf_tag;

// CREATE INDEX IF NOT EXISTS idx_issues_calf_tag
//     ON public.issues_reports USING btree
//     (calf_tag COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_issues_cow_id

// -- DROP INDEX IF EXISTS public.idx_issues_cow_id;

// CREATE INDEX IF NOT EXISTS idx_issues_cow_id
//     ON public.issues_reports USING btree
//     (cow_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_issues_created_at

// -- DROP INDEX IF EXISTS public.idx_issues_created_at;

// CREATE INDEX IF NOT EXISTS idx_issues_created_at
//     ON public.issues_reports USING btree
//     (created_at ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_issues_is_active

// -- DROP INDEX IF EXISTS public.idx_issues_is_active;

// CREATE INDEX IF NOT EXISTS idx_issues_is_active
//     ON public.issues_reports USING btree
//     (is_active ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default; and -- Table: public.milk_production_entries

// -- DROP TABLE IF EXISTS public.milk_production_entries;

// CREATE TABLE IF NOT EXISTS public.milk_production_entries
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     cow_id uuid,
//     entry_date date NOT NULL,
//     morning_milk numeric(6,2) DEFAULT 0,
//     evening_milk numeric(6,2) DEFAULT 0,
//     total_milk numeric(6,2) GENERATED ALWAYS AS ((morning_milk + evening_milk)) STORED,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     CONSTRAINT milk_production_entries_pkey PRIMARY KEY (id),
//     CONSTRAINT milk_production_entries_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION,
//     CONSTRAINT milk_production_entries_cow_id_fkey FOREIGN KEY (cow_id)
//         REFERENCES public.cows (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.milk_production_entries
//     OWNER to postgres;
// -- Index: idx_milk_admin_id

// -- DROP INDEX IF EXISTS public.idx_milk_admin_id;

// CREATE INDEX IF NOT EXISTS idx_milk_admin_id
//     ON public.milk_production_entries USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_milk_cow_id

// -- DROP INDEX IF EXISTS public.idx_milk_cow_id;

// CREATE INDEX IF NOT EXISTS idx_milk_cow_id
//     ON public.milk_production_entries USING btree
//     (cow_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_milk_date

// -- DROP INDEX IF EXISTS public.idx_milk_date;

// CREATE INDEX IF NOT EXISTS idx_milk_date
//     ON public.milk_production_entries USING btree
//     (entry_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_milk_entry_date

// -- DROP INDEX IF EXISTS public.idx_milk_entry_date;

// CREATE INDEX IF NOT EXISTS idx_milk_entry_date
//     ON public.milk_production_entries USING btree
//     (entry_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: unique_cow_milk_per_day

// -- DROP INDEX IF EXISTS public.unique_cow_milk_per_day;

// CREATE UNIQUE INDEX IF NOT EXISTS unique_cow_milk_per_day
//     ON public.milk_production_entries USING btree
//     (admin_id ASC NULLS LAST, cow_id ASC NULLS LAST, entry_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default
//     WHERE cow_id IS NOT NULL; and -- Table: public.platform_settings

// -- DROP TABLE IF EXISTS public.platform_settings;

// CREATE TABLE IF NOT EXISTS public.platform_settings
// (
//     id integer NOT NULL DEFAULT nextval('platform_settings_id_seq'::regclass),
//     trial_days integer NOT NULL DEFAULT 15,
//     currency character varying(3) COLLATE pg_catalog."default" NOT NULL DEFAULT 'INR'::character varying,
//     timezone character varying(50) COLLATE pg_catalog."default" NOT NULL DEFAULT 'IST'::character varying,
//     updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     CONSTRAINT platform_settings_pkey PRIMARY KEY (id)
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.platform_settings
//     OWNER to postgres; and -- Table: public.staff_users

// -- DROP TABLE IF EXISTS public.staff_users;

// CREATE TABLE IF NOT EXISTS public.staff_users
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     email character varying(150) COLLATE pg_catalog."default" NOT NULL,
//     username character varying(100) COLLATE pg_catalog."default" NOT NULL,
//     password_hash text COLLATE pg_catalog."default" NOT NULL,
//     role character varying(50) COLLATE pg_catalog."default" DEFAULT 'staff'::character varying,
//     is_active boolean DEFAULT true,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid,
//     CONSTRAINT staff_users_pkey PRIMARY KEY (id),
//     CONSTRAINT unique_email_per_admin UNIQUE (email, admin_id),
//     CONSTRAINT unique_username_per_admin UNIQUE (username, admin_id),
//     CONSTRAINT staff_users_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT chk_role CHECK (role::text = ANY (ARRAY['staff'::character varying::text, 'admin'::character varying::text]))
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.staff_users
//     OWNER to postgres;
// -- Index: idx_staff_admin_id

// -- DROP INDEX IF EXISTS public.idx_staff_admin_id;

// CREATE INDEX IF NOT EXISTS idx_staff_admin_id
//     ON public.staff_users USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_staff_email

// -- DROP INDEX IF EXISTS public.idx_staff_email;

// CREATE INDEX IF NOT EXISTS idx_staff_email
//     ON public.staff_users USING btree
//     (email COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_staff_username

// -- DROP INDEX IF EXISTS public.idx_staff_username;

// CREATE INDEX IF NOT EXISTS idx_staff_username
//     ON public.staff_users USING btree
//     (username COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;

// -- Trigger: set_timestamp

// -- DROP TRIGGER IF EXISTS set_timestamp ON public.staff_users;

// CREATE OR REPLACE TRIGGER set_timestamp
//     BEFORE UPDATE 
//     ON public.staff_users
//     FOR EACH ROW
//     EXECUTE FUNCTION public.update_timestamp(); and -- Table: public.super_admins

// -- DROP TABLE IF EXISTS public.super_admins;

// CREATE TABLE IF NOT EXISTS public.super_admins
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     name character varying(150) COLLATE pg_catalog."default" NOT NULL,
//     email character varying(150) COLLATE pg_catalog."default" NOT NULL,
//     password text COLLATE pg_catalog."default" NOT NULL,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     CONSTRAINT super_admins_pkey PRIMARY KEY (id),
//     CONSTRAINT super_admins_email_key UNIQUE (email)
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.super_admins
//     OWNER to postgres; and -- Table: public.treatment_administration_details

// -- DROP TABLE IF EXISTS public.treatment_administration_details;

// CREATE TABLE IF NOT EXISTS public.treatment_administration_details
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     treatment_id uuid NOT NULL,
//     administration_date date NOT NULL,
//     administration_time time without time zone,
//     administration_route character varying(100) COLLATE pg_catalog."default",
//     frequency character varying(100) COLLATE pg_catalog."default",
//     duration character varying(50) COLLATE pg_catalog."default",
//     notes text COLLATE pg_catalog."default",
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     is_active boolean DEFAULT true,
//     CONSTRAINT treatment_administration_details_pkey PRIMARY KEY (id),
//     CONSTRAINT fk_treatment_admin FOREIGN KEY (treatment_id)
//         REFERENCES public.treatments (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT treatment_administration_details_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.treatment_administration_details
//     OWNER to postgres;
// -- Index: idx_treatment_admin_details_admin

// -- DROP INDEX IF EXISTS public.idx_treatment_admin_details_admin;

// CREATE INDEX IF NOT EXISTS idx_treatment_admin_details_admin
//     ON public.treatment_administration_details USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default; and -- Table: public.treatments

// -- DROP TABLE IF EXISTS public.treatments;

// CREATE TABLE IF NOT EXISTS public.treatments
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     cow_tag character varying(50) COLLATE pg_catalog."default",
//     treatment_type character varying(100) COLLATE pg_catalog."default" NOT NULL,
//     medication_name character varying(150) COLLATE pg_catalog."default" NOT NULL,
//     diagnosis text COLLATE pg_catalog."default" NOT NULL,
//     dosage character varying(50) COLLATE pg_catalog."default",
//     administration_route character varying(100) COLLATE pg_catalog."default",
//     frequency character varying(100) COLLATE pg_catalog."default",
//     duration character varying(50) COLLATE pg_catalog."default",
//     treatment_date date NOT NULL,
//     treatment_time time without time zone,
//     requires_followup boolean DEFAULT false,
//     next_treatment_date date,
//     followup_instructions text COLLATE pg_catalog."default",
//     notes text COLLATE pg_catalog."default",
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     cow_id uuid,
//     updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     is_active boolean DEFAULT true,
//     calf_id uuid,
//     calf_tag character varying(50) COLLATE pg_catalog."default",
//     CONSTRAINT add_treatments_pkey PRIMARY KEY (id),
//     CONSTRAINT fk_treatments_calf FOREIGN KEY (calf_id)
//         REFERENCES public.calves (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT fk_treatments_cow FOREIGN KEY (cow_id)
//         REFERENCES public.cows (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT treatments_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION,
//     CONSTRAINT treatments_animal_check CHECK (cow_id IS NOT NULL AND calf_id IS NULL OR cow_id IS NULL AND calf_id IS NOT NULL)
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.treatments
//     OWNER to postgres;
// -- Index: idx_treatment_cow_tag

// -- DROP INDEX IF EXISTS public.idx_treatment_cow_tag;

// CREATE INDEX IF NOT EXISTS idx_treatment_cow_tag
//     ON public.treatments USING btree
//     (cow_tag COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_treatment_date

// -- DROP INDEX IF EXISTS public.idx_treatment_date;

// CREATE INDEX IF NOT EXISTS idx_treatment_date
//     ON public.treatments USING btree
//     (treatment_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_treatment_next_date

// -- DROP INDEX IF EXISTS public.idx_treatment_next_date;

// CREATE INDEX IF NOT EXISTS idx_treatment_next_date
//     ON public.treatments USING btree
//     (next_treatment_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_treatments_admin_id

// -- DROP INDEX IF EXISTS public.idx_treatments_admin_id;

// CREATE INDEX IF NOT EXISTS idx_treatments_admin_id
//     ON public.treatments USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_treatments_calf_id

// -- DROP INDEX IF EXISTS public.idx_treatments_calf_id;

// CREATE INDEX IF NOT EXISTS idx_treatments_calf_id
//     ON public.treatments USING btree
//     (calf_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_treatments_calf_tag

// -- DROP INDEX IF EXISTS public.idx_treatments_calf_tag;

// CREATE INDEX IF NOT EXISTS idx_treatments_calf_tag
//     ON public.treatments USING btree
//     (calf_tag COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_treatments_cow_id

// -- DROP INDEX IF EXISTS public.idx_treatments_cow_id;

// CREATE INDEX IF NOT EXISTS idx_treatments_cow_id
//     ON public.treatments USING btree
//     (cow_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_treatments_treatment_date

// -- DROP INDEX IF EXISTS public.idx_treatments_treatment_date;

// CREATE INDEX IF NOT EXISTS idx_treatments_treatment_date
//     ON public.treatments USING btree
//     (treatment_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;

// -- Trigger: trg_sync_treatment_admin_is_active

// -- DROP TRIGGER IF EXISTS trg_sync_treatment_admin_is_active ON public.treatments;

// CREATE OR REPLACE TRIGGER trg_sync_treatment_admin_is_active
//     AFTER UPDATE OF is_active
//     ON public.treatments
//     FOR EACH ROW
//     WHEN (old.is_active IS DISTINCT FROM new.is_active)
//     EXECUTE FUNCTION public.sync_treatment_admin_is_active(); and -- Table: public.vaccinations

// -- DROP TABLE IF EXISTS public.vaccinations;

// CREATE TABLE IF NOT EXISTS public.vaccinations
// (
//     id uuid NOT NULL DEFAULT gen_random_uuid(),
//     vaccine_name character varying(150) COLLATE pg_catalog."default" NOT NULL,
//     disease character varying(150) COLLATE pg_catalog."default" NOT NULL,
//     vaccine_type character varying(100) COLLATE pg_catalog."default" NOT NULL,
//     animal_category character varying(100) COLLATE pg_catalog."default" NOT NULL,
//     manufacturer character varying(150) COLLATE pg_catalog."default",
//     batch_number character varying(100) COLLATE pg_catalog."default",
//     dosage character varying(50) COLLATE pg_catalog."default",
//     route character varying(100) COLLATE pg_catalog."default",
//     administrator character varying(100) COLLATE pg_catalog."default",
//     scheduled_date date NOT NULL,
//     administered_date date,
//     next_due_date date,
//     status character varying(50) COLLATE pg_catalog."default" DEFAULT 'Scheduled'::character varying,
//     blocks text[] COLLATE pg_catalog."default",
//     cow_id uuid,
//     block_id uuid,
//     booster_required boolean DEFAULT false,
//     has_side_effects boolean DEFAULT false,
//     remarks text COLLATE pg_catalog."default",
//     is_active boolean DEFAULT true,
//     created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
//     admin_id uuid NOT NULL,
//     calf_id uuid,
//     CONSTRAINT vaccinations_pkey PRIMARY KEY (id),
//     CONSTRAINT fk_vaccination_block FOREIGN KEY (block_id)
//         REFERENCES public.blocks (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE SET NULL,
//     CONSTRAINT fk_vaccination_calf FOREIGN KEY (calf_id)
//         REFERENCES public.calves (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT fk_vaccination_cow FOREIGN KEY (cow_id)
//         REFERENCES public.cows (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE CASCADE,
//     CONSTRAINT fk_vaccinations_calf FOREIGN KEY (calf_id)
//         REFERENCES public.calves (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE SET NULL,
//     CONSTRAINT vaccinations_admin_id_fkey FOREIGN KEY (admin_id)
//         REFERENCES public.admins (id) MATCH SIMPLE
//         ON UPDATE NO ACTION
//         ON DELETE NO ACTION,
//     CONSTRAINT vaccinations_status_check CHECK (status::text = ANY (ARRAY['Scheduled'::character varying, 'Administered'::character varying, 'Missed'::character varying, 'Cancelled'::character varying, 'Completed'::character varying, 'Overdue'::character varying]::text[]))
// )

// TABLESPACE pg_default;

// ALTER TABLE IF EXISTS public.vaccinations
//     OWNER to postgres;
// -- Index: idx_vaccination_admin_id

// -- DROP INDEX IF EXISTS public.idx_vaccination_admin_id;

// CREATE INDEX IF NOT EXISTS idx_vaccination_admin_id
//     ON public.vaccinations USING btree
//     (admin_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_vaccination_next_due

// -- DROP INDEX IF EXISTS public.idx_vaccination_next_due;

// CREATE INDEX IF NOT EXISTS idx_vaccination_next_due
//     ON public.vaccinations USING btree
//     (next_due_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_vaccination_schedule

// -- DROP INDEX IF EXISTS public.idx_vaccination_schedule;

// CREATE INDEX IF NOT EXISTS idx_vaccination_schedule
//     ON public.vaccinations USING btree
//     (scheduled_date ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_vaccination_status

// -- DROP INDEX IF EXISTS public.idx_vaccination_status;

// CREATE INDEX IF NOT EXISTS idx_vaccination_status
//     ON public.vaccinations USING btree
//     (status COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_vaccinations_block_id

// -- DROP INDEX IF EXISTS public.idx_vaccinations_block_id;

// CREATE INDEX IF NOT EXISTS idx_vaccinations_block_id
//     ON public.vaccinations USING btree
//     (block_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_vaccinations_calf_id

// -- DROP INDEX IF EXISTS public.idx_vaccinations_calf_id;

// CREATE INDEX IF NOT EXISTS idx_vaccinations_calf_id
//     ON public.vaccinations USING btree
//     (calf_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_vaccinations_cow_id

// -- DROP INDEX IF EXISTS public.idx_vaccinations_cow_id;

// CREATE INDEX IF NOT EXISTS idx_vaccinations_cow_id
//     ON public.vaccinations USING btree
//     (cow_id ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;
// -- Index: idx_vaccinations_scheduled_status

// -- DROP INDEX IF EXISTS public.idx_vaccinations_scheduled_status;

// CREATE INDEX IF NOT EXISTS idx_vaccinations_scheduled_status
//     ON public.vaccinations USING btree
//     (scheduled_date ASC NULLS LAST, status COLLATE pg_catalog."default" ASC NULLS LAST)
//     WITH (fillfactor=100, deduplicate_items=True)
//     TABLESPACE pg_default;

// -- Trigger: trg_update_vaccinations_updated_at

// -- DROP TRIGGER IF EXISTS trg_update_vaccinations_updated_at ON public.vaccinations;

// CREATE OR REPLACE TRIGGER trg_update_vaccinations_updated_at
//     BEFORE UPDATE 
//     ON public.vaccinations
//     FOR EACH ROW
//     EXECUTE FUNCTION public.update_vaccinations_updated_at(); this is all my scems on my project in the location tracting we dont have any device for test so give me just like a static where i have device then ill tell you then update the codes-- ============================================================================
// -- DAIRYPRO HERD MANAGEMENT V2 — PRODUCTION MIGRATION
// -- ============================================================================
// -- Run: psql -d your_db -f 001_herd_management.sql
// --
// -- SAFE: All operations are ALTER TABLE ADD COLUMN IF NOT EXISTS or
// --        CREATE TABLE IF NOT EXISTS. Re-runnable without data loss.
// --
// -- Industry standards implemented:
// --   ICAR (International Committee for Animal Recording)
// --   DHIA (Dairy Herd Improvement Association)
// --   DairyComp 305 field conventions
// --   Sprecher lameness scale (1-5)
// --   Cook hygiene scale (1-4)
// --   BCS scale 1.0-5.0 (quarter-point increments)
// -- ============================================================================

// BEGIN;

// -- ============================================================================
// -- 1. EXTEND cows TABLE — new columns for Slide 4 features
// -- ============================================================================

// -- Lineage
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS dam_tag VARCHAR(50);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS sire_tag VARCHAR(50);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS maternal_grandsire VARCHAR(50);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS breed_composition JSONB DEFAULT '{}';

// -- Identification (multi-ID per ICAR)
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS eid_tag VARCHAR(50);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS national_id VARCHAR(50);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS birth_date DATE;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS color_markings TEXT;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS photo_url TEXT;

// -- Body Condition & Weight
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS current_bcs NUMERIC(2,1) CHECK (current_bcs IS NULL OR (current_bcs >= 1.0 AND current_bcs <= 5.0));
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS last_bcs_date DATE;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS current_weight_kg NUMERIC(6,1);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS last_weigh_date DATE;

// -- Reproduction state (denormalized for fast queries)
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS last_heat_date DATE;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS last_service_date DATE;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS last_service_bull VARCHAR(100);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS service_count INT DEFAULT 0;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS pregnancy_confirmed BOOLEAN DEFAULT FALSE;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS pregnancy_check_date DATE;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS voluntary_wait_days INT DEFAULT 50;

// -- Location tracking (STATIC until GPS devices added)
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS current_paddock VARCHAR(100);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS current_shed VARCHAR(100);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS last_latitude NUMERIC(10,7);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS last_longitude NUMERIC(10,7);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS last_location_update TIMESTAMPTZ;

// -- Herd grouping
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS herd_group VARCHAR(30) DEFAULT 'milking';

// -- Exit tracking (culling, sale, death)
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS exit_date DATE;
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS exit_reason VARCHAR(50);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS exit_buyer VARCHAR(150);
// ALTER TABLE cows ADD COLUMN IF NOT EXISTS exit_price NUMERIC(10,2);

// -- ============================================================================
// -- 2. EXTEND calves TABLE — calf management fields
// -- ============================================================================

// ALTER TABLE calves ADD COLUMN IF NOT EXISTS sire_tag VARCHAR(50);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS eid_tag VARCHAR(50);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS national_id VARCHAR(50);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS birth_weight_kg NUMERIC(5,1);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS current_weight_kg NUMERIC(5,1);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS last_weigh_date DATE;
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS colostrum_given BOOLEAN DEFAULT FALSE;
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS colostrum_date TIMESTAMPTZ;
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS colostrum_volume_l NUMERIC(4,1);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS weaned BOOLEAN DEFAULT FALSE;
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS weaning_date DATE;
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS weaning_weight_kg NUMERIC(5,1);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS current_paddock VARCHAR(100);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS current_shed VARCHAR(100);
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS exit_date DATE;
// ALTER TABLE calves ADD COLUMN IF NOT EXISTS exit_reason VARCHAR(50);

// -- ============================================================================
// -- 3. HERD EVENTS — immutable audit log (compliance & traceability)
// -- ============================================================================
// -- Every action on any animal is logged here permanently.
// -- DairyPro Slide 4: "Lifecycle Event Tracking"
// -- DairyPro Slide 9: "Animal Movement Records" + "One-Click Audit Export"

// CREATE TABLE IF NOT EXISTS herd_events (
//     id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
//     admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
//     cow_id UUID REFERENCES cows(id) ON DELETE SET NULL,
//     calf_id UUID REFERENCES calves(id) ON DELETE SET NULL,
//     event_type VARCHAR(40) NOT NULL CHECK (event_type IN (
//         'birth', 'calving', 'dry_off', 'culling', 'sale', 'death',
//         'heat_detected', 'ai_service', 'natural_service',
//         'pregnancy_check_positive', 'pregnancy_check_negative', 'abortion',
//         'bcs_scored', 'lameness_scored', 'weight_recorded',
//         'movement', 'colostrum_given', 'weaning',
//         'group_change', 'status_change', 'tag_change',
//         'photo_added', 'note_added'
//     )),
//     event_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
//     payload JSONB DEFAULT '{}',
//     recorded_by_id UUID,
//     recorded_by_role VARCHAR(20),
//     recorded_by_name VARCHAR(150),
//     notes TEXT,
//     created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
//     CONSTRAINT herd_events_animal_check CHECK (
//         (cow_id IS NOT NULL AND calf_id IS NULL) OR
//         (cow_id IS NULL AND calf_id IS NOT NULL)
//     )
// );

// CREATE INDEX IF NOT EXISTS idx_herd_events_admin ON herd_events(admin_id);
// CREATE INDEX IF NOT EXISTS idx_herd_events_cow ON herd_events(cow_id);
// CREATE INDEX IF NOT EXISTS idx_herd_events_calf ON herd_events(calf_id);
// CREATE INDEX IF NOT EXISTS idx_herd_events_type ON herd_events(event_type);
// CREATE INDEX IF NOT EXISTS idx_herd_events_date ON herd_events(event_date DESC);

// -- ============================================================================
// -- 4. REPRODUCTION RECORDS — detailed breeding data
// -- ============================================================================
// -- DairyPro Slide 4: "Reproduction Management — Heat detection, AI scheduling,
// -- pregnancy confirmations, expected calving dates"

// CREATE TABLE IF NOT EXISTS reproduction_records (
//     id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
//     admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
//     cow_id UUID NOT NULL REFERENCES cows(id) ON DELETE CASCADE,
//     record_type VARCHAR(20) NOT NULL CHECK (record_type IN (
//         'heat', 'ai_service', 'natural_service',
//         'pregnancy_check', 'abortion', 'calving'
//     )),
//     event_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

//     -- Heat fields
//     heat_intensity SMALLINT CHECK (heat_intensity IS NULL OR (heat_intensity >= 1 AND heat_intensity <= 3)),
//     heat_signs TEXT[],

//     -- Service fields
//     service_number INT,
//     bull_code VARCHAR(100),
//     semen_batch VARCHAR(100),
//     technician VARCHAR(150),
//     straw_cost NUMERIC(8,2),

//     -- Pregnancy check fields
//     preg_method VARCHAR(30),
//     preg_result VARCHAR(20),
//     preg_days INT,

//     -- Calving fields
//     calving_ease SMALLINT CHECK (calving_ease IS NULL OR (calving_ease >= 1 AND calving_ease <= 5)),
//     calf_id UUID REFERENCES calves(id) ON DELETE SET NULL,
//     calf_sex VARCHAR(10),
//     calf_alive BOOLEAN,

//     notes TEXT,
//     created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
// );

// CREATE INDEX IF NOT EXISTS idx_repro_admin ON reproduction_records(admin_id);
// CREATE INDEX IF NOT EXISTS idx_repro_cow ON reproduction_records(cow_id);
// CREATE INDEX IF NOT EXISTS idx_repro_type ON reproduction_records(record_type);
// CREATE INDEX IF NOT EXISTS idx_repro_date ON reproduction_records(event_date DESC);

// -- ============================================================================
// -- 5. BCS RECORDS — body condition scoring history
// -- ============================================================================
// -- DairyPro Slide 4: "Body condition scoring"
// -- DairyPro Slide 6: "Lameness & BCS Scoring"

// CREATE TABLE IF NOT EXISTS bcs_records (
//     id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
//     admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
//     cow_id UUID NOT NULL REFERENCES cows(id) ON DELETE CASCADE,
//     score_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
//     bcs_score NUMERIC(2,1) NOT NULL CHECK (bcs_score >= 1.0 AND bcs_score <= 5.0),
//     lameness_score SMALLINT CHECK (lameness_score IS NULL OR (lameness_score >= 1 AND lameness_score <= 5)),
//     hygiene_score SMALLINT CHECK (hygiene_score IS NULL OR (hygiene_score >= 1 AND hygiene_score <= 4)),
//     scorer_id UUID,
//     scorer_name VARCHAR(150),
//     notes TEXT,
//     created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
// );

// CREATE INDEX IF NOT EXISTS idx_bcs_admin ON bcs_records(admin_id);
// CREATE INDEX IF NOT EXISTS idx_bcs_cow ON bcs_records(cow_id);
// CREATE INDEX IF NOT EXISTS idx_bcs_date ON bcs_records(score_date DESC);

// -- ============================================================================
// -- 6. WEIGHT RECORDS — growth tracking for cows & calves
// -- ============================================================================

// CREATE TABLE IF NOT EXISTS weight_records (
//     id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
//     admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
//     cow_id UUID REFERENCES cows(id) ON DELETE CASCADE,
//     calf_id UUID REFERENCES calves(id) ON DELETE CASCADE,
//     weigh_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
//     weight_kg NUMERIC(6,1) NOT NULL,
//     data_source VARCHAR(20) DEFAULT 'manual',
//     notes TEXT,
//     created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
//     CONSTRAINT weight_animal_check CHECK (
//         (cow_id IS NOT NULL AND calf_id IS NULL) OR
//         (cow_id IS NULL AND calf_id IS NOT NULL)
//     )
// );

// CREATE INDEX IF NOT EXISTS idx_weight_admin ON weight_records(admin_id);
// CREATE INDEX IF NOT EXISTS idx_weight_cow ON weight_records(cow_id);
// CREATE INDEX IF NOT EXISTS idx_weight_calf ON weight_records(calf_id);
// CREATE INDEX IF NOT EXISTS idx_weight_date ON weight_records(weigh_date DESC);

// -- ============================================================================
// -- 7. ANIMAL MOVEMENTS — location tracking & traceability
// -- ============================================================================
// -- DairyPro Slide 4: "Movement & Location Log"
// -- DairyPro Slide 9: "Animal Movement Records"

// CREATE TABLE IF NOT EXISTS animal_movements (
//     id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
//     admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
//     cow_id UUID REFERENCES cows(id) ON DELETE CASCADE,
//     calf_id UUID REFERENCES calves(id) ON DELETE CASCADE,
//     movement_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
//     from_paddock VARCHAR(100),
//     from_shed VARCHAR(100),
//     from_block_id UUID REFERENCES blocks(id) ON DELETE SET NULL,
//     to_paddock VARCHAR(100),
//     to_shed VARCHAR(100),
//     to_block_id UUID REFERENCES blocks(id) ON DELETE SET NULL,
//     latitude NUMERIC(10,7),
//     longitude NUMERIC(10,7),
//     data_source VARCHAR(20) DEFAULT 'manual' CHECK (data_source IN (
//         'manual', 'gps_collar', 'rfid_gate', 'bluetooth', 'parlour'
//     )),
//     reason TEXT,
//     created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
//     CONSTRAINT movement_animal_check CHECK (
//         (cow_id IS NOT NULL AND calf_id IS NULL) OR
//         (cow_id IS NULL AND calf_id IS NOT NULL)
//     )
// );

// CREATE INDEX IF NOT EXISTS idx_movement_admin ON animal_movements(admin_id);
// CREATE INDEX IF NOT EXISTS idx_movement_cow ON animal_movements(cow_id);
// CREATE INDEX IF NOT EXISTS idx_movement_calf ON animal_movements(calf_id);
// CREATE INDEX IF NOT EXISTS idx_movement_date ON animal_movements(movement_date DESC);

// -- ============================================================================
// -- 8. PADDOCKS — physical location definitions
// -- ============================================================================

// CREATE TABLE IF NOT EXISTS paddocks (
//     id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
//     admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
//     name VARCHAR(100) NOT NULL,
//     paddock_type VARCHAR(30) DEFAULT 'paddock' CHECK (paddock_type IN (
//         'paddock', 'shed', 'pen', 'milking_parlour', 'isolation', 'treatment_pen', 'calf_pen'
//     )),
//     capacity INT,
//     area_acres NUMERIC(8,2),
//     boundary_geojson JSONB,
//     is_active BOOLEAN DEFAULT TRUE,
//     created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
// );

// CREATE INDEX IF NOT EXISTS idx_paddocks_admin ON paddocks(admin_id);

// -- ============================================================================
// -- 9. HERD GROUPS — management group definitions
// -- ============================================================================

// CREATE TABLE IF NOT EXISTS herd_groups (
//     id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
//     admin_id UUID NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
//     name VARCHAR(50) NOT NULL,
//     description TEXT,
//     auto_assign_rule JSONB,
//     is_active BOOLEAN DEFAULT TRUE,
//     created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
// );

// CREATE INDEX IF NOT EXISTS idx_herd_groups_admin ON herd_groups(admin_id);

// -- ============================================================================
// -- 10. COW FULL PROFILE VIEW — computed fields in SQL
// -- ============================================================================
// -- Computes DIM, days_open, days_to_calving, parity, age in one query.

// CREATE OR REPLACE VIEW cow_full_profile AS
// SELECT
//     c.*,
//     b.block_name,
//     -- Days in Milk (DIM) — from last calving to now
//     CASE
//         WHEN c.status = 'Lactating' AND c.delivery_date IS NOT NULL
//         THEN CURRENT_DATE - c.delivery_date
//         ELSE NULL
//     END AS days_in_milk,
//     -- Days Open — from last calving to now (if not pregnant)
//     CASE
//         WHEN c.delivery_date IS NOT NULL AND c.pregnancy_confirmed = FALSE
//         THEN CURRENT_DATE - c.delivery_date
//         ELSE NULL
//     END AS days_open,
//     -- Days to Calving
//     CASE
//         WHEN c.expected_delivery_date IS NOT NULL AND c.pregnancy_confirmed = TRUE
//         THEN c.expected_delivery_date - CURRENT_DATE
//         ELSE NULL
//     END AS days_to_calving,
//     -- Parity = lactation_count
//     COALESCE(c.lactation_count, 0) AS parity,
//     -- Age in months (if birth_date available)
//     CASE
//         WHEN c.birth_date IS NOT NULL
//         THEN EXTRACT(YEAR FROM age(CURRENT_DATE, c.birth_date)) * 12 +
//              EXTRACT(MONTH FROM age(CURRENT_DATE, c.birth_date))
//         ELSE NULL
//     END AS age_months
// FROM cows c
// LEFT JOIN blocks b ON c.block_id = b.id;

// -- ============================================================================
// -- 11. TRIGGER — auto-log status changes to herd_events
// -- ============================================================================

// CREATE OR REPLACE FUNCTION log_cow_status_change()
// RETURNS TRIGGER AS $$
// BEGIN
//     IF OLD.status IS DISTINCT FROM NEW.status THEN
//         INSERT INTO herd_events (admin_id, cow_id, event_type, payload)
//         VALUES (
//             NEW.admin_id,
//             NEW.id,
//             'status_change',
//             jsonb_build_object(
//                 'old_status', OLD.status,
//                 'new_status', NEW.status
//             )
//         );
//     END IF;
//     IF OLD.herd_group IS DISTINCT FROM NEW.herd_group THEN
//         INSERT INTO herd_events (admin_id, cow_id, event_type, payload)
//         VALUES (
//             NEW.admin_id,
//             NEW.id,
//             'group_change',
//             jsonb_build_object(
//                 'old_group', OLD.herd_group,
//                 'new_group', NEW.herd_group
//             )
//         );
//     END IF;
//     RETURN NEW;
// END;
// $$ LANGUAGE plpgsql;

// DROP TRIGGER IF EXISTS trg_cow_status_change ON cows;
// CREATE TRIGGER trg_cow_status_change
//     AFTER UPDATE OF status, herd_group ON cows
//     FOR EACH ROW
//     EXECUTE FUNCTION log_cow_status_change();

// -- ============================================================================
// -- 12. SEED DEFAULT GROUPS & PADDOCKS for existing admins
// -- ============================================================================

// INSERT INTO herd_groups (admin_id, name, description, auto_assign_rule)
// SELECT a.id, g.name, g.description, g.rule::jsonb
// FROM admins a
// CROSS JOIN (VALUES
//     ('Milking', 'Lactating cows in active production', '{"status": "Lactating"}'),
//     ('Dry', 'Cows in dry period before calving', '{"status": "Dry"}'),
//     ('Pregnant', 'Confirmed pregnant animals', '{"status": "Pregnant"}'),
//     ('Heifers', 'Never-calved female animals', '{"lactation_count": 0}'),
//     ('Treatment Pen', 'Animals under active treatment', '{"has_active_treatment": true}')
// ) AS g(name, description, rule)
// WHERE NOT EXISTS (
//     SELECT 1 FROM herd_groups hg WHERE hg.admin_id = a.id AND hg.name = g.name
// );

// INSERT INTO paddocks (admin_id, name, paddock_type, capacity)
// SELECT a.id, p.name, p.ptype, p.cap
// FROM admins a
// CROSS JOIN (VALUES
//     ('Paddock A', 'paddock', 50),
//     ('Paddock B', 'paddock', 50),
//     ('Milking Parlour', 'milking_parlour', 20),
//     ('Dry Shed', 'shed', 30),
//     ('Calf Pen 1', 'calf_pen', 20),
//     ('Isolation', 'isolation', 5),
//     ('Treatment Pen', 'treatment_pen', 10)
// ) AS p(name, ptype, cap)
// WHERE NOT EXISTS (
//     SELECT 1 FROM paddocks pd WHERE pd.admin_id = a.id AND pd.name = p.name
// );

// COMMIT;

// -- ============================================================================
// -- DOWN MIGRATION (if you need to rollback — run manually, NOT in the above tx)
// -- ============================================================================
// -- DROP VIEW IF EXISTS cow_full_profile;
// -- DROP TRIGGER IF EXISTS trg_cow_status_change ON cows;
// -- DROP FUNCTION IF EXISTS log_cow_status_change;
// -- DROP TABLE IF EXISTS animal_movements;
// -- DROP TABLE IF EXISTS weight_records;
// -- DROP TABLE IF EXISTS bcs_records;
// -- DROP TABLE IF EXISTS reproduction_records;
// -- DROP TABLE IF EXISTS herd_events;
// -- DROP TABLE IF EXISTS paddocks;
// -- DROP TABLE IF EXISTS herd_groups;
// -- Then ALTER TABLE cows DROP COLUMN for each new column... this is my backend APIs and tables so based on that give me a fully working code without missing anything
