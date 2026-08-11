/**
 * Transforms all verifyToken route handlers in server.js to use
 * getClientDb(req.schema_name) instead of the shared pool.
 *
 * Reference pattern (already done for POST /api/blocks):
 *   let client;
 *   try {
 *     client = await getClientDb(req.schema_name);
 *     ... client.query(...) ...
 *   } catch (err) { ... }
 *   finally { if (client) client.release(); }
 *
 * Rules:
 *  - Only touch routes that have verifyToken (not verifySuperAdminToken, not unauthenticated)
 *  - Skip routes that already contain getClientDb (already converted)
 *  - Skip runMilkMigrations (migration function uses pool on purpose)
 *  - Replace pool.query( → client.query( inside each converted handler
 *  - Replace const adminId = req.user.admin_id → const adminId = req.admin_id
 *    and   const admin_id = req.user.admin_id → const admin_id = req.admin_id
 */

const fs = require('fs');
const path = require('path');

const FILE = path.join(__dirname, 'server.js');
const BACKUP = path.join(__dirname, 'server.js.backup');

// ── Read ──────────────────────────────────────────────────────────────────────
const original = fs.readFileSync(FILE, 'utf8');
fs.writeFileSync(BACKUP, original, 'utf8');
console.log('✅ Backup written to server.js.backup');

const lines = original.split('\n');
const out   = [];

// ── State machine ─────────────────────────────────────────────────────────────
let inVerifyRoute    = false;  // inside a verifyToken route handler
let alreadyConverted = false;  // route already has getClientDb → skip
let depth            = 0;      // brace depth inside the handler callback
let tryDepth         = -1;     // brace depth at the try { line
let tryInserted      = false;  // have we inserted getClientDb after try {
let letClientInserted= false;  // have we inserted let client;
let catchFound       = false;  // found the catch block
let catchDepth       = -1;
let finallyInserted  = false;
let handlerStartLine = -1;
let insideMigration  = false;

// Count open/close braces in a line (ignoring strings & comments roughly)
function countBraces(line) {
  let open = 0, close = 0;
  let inStr = false, strChar = '', i = 0;
  while (i < line.length) {
    const c = line[i];
    if (inStr) {
      if (c === '\\') { i += 2; continue; }
      if (c === strChar) inStr = false;
    } else {
      if (c === '"' || c === "'" || c === '`') { inStr = true; strChar = c; }
      else if (c === '/' && line[i+1] === '/') break; // line comment
      else if (c === '{') open++;
      else if (c === '}') close++;
    }
    i++;
  }
  return { open, close };
}

for (let i = 0; i < lines.length; i++) {
  const line = lines[i];
  const trimmed = line.trimEnd();

  // ── Track migration function ──────────────────────────────────────────────
  if (trimmed.includes('async function runMilkMigrations')) insideMigration = true;
  if (insideMigration) {
    out.push(trimmed);
    // End of migration: the closing } at column 0 after the function
    if (trimmed === '}' && !inVerifyRoute) insideMigration = false;
    continue;
  }

  // ── Detect start of a verifyToken route ──────────────────────────────────
  const isRouteStart = /^app\.(get|post|put|patch|delete)\(/.test(line.trim());
  if (isRouteStart && trimmed.includes('verifyToken') && !trimmed.includes('verifySuperAdminToken')) {
    inVerifyRoute     = true;
    alreadyConverted  = false;
    depth             = 0;
    tryDepth          = -1;
    tryInserted       = false;
    letClientInserted = false;
    catchFound        = false;
    catchDepth        = -1;
    finallyInserted   = false;
    handlerStartLine  = i;
  }

  if (!inVerifyRoute) {
    out.push(trimmed);
    continue;
  }

  // ── Inside a verifyToken route ────────────────────────────────────────────

  // Check if already uses getClientDb → skip conversion for this entire route
  if (trimmed.includes('getClientDb')) alreadyConverted = true;

  // Skip lines that declare a client via pool.connect() — we replace with getClientDb
  if (!alreadyConverted && /^\s*const client\s*=\s*await\s*(pool|directPool)\.connect\(\)/.test(trimmed)) {
    // Don't emit this line — getClientDb call will be inserted after try {
    const { open: o2, close: c2 } = countBraces(trimmed);
    depth += o2 - c2;
    continue;
  }

  // Track brace depth
  const { open, close } = countBraces(trimmed);
  depth += open - close;

  // Detect existing `} finally {` — mark as handled so we don't add a duplicate
  if (!alreadyConverted && /^\s*\}\s*finally\s*\{/.test(trimmed)) {
    finallyInserted = true;
    // Replace bare client.release() in the existing finally with guarded version
    out.push(trimmed);
    // Check next lines for client.release() and add guard if missing
    let j = i + 1;
    while (j < lines.length && !/^\s*\}/.test(lines[j].trim())) {
      const nl = lines[j].trim();
      if (/^\s*client\.release\(\)/.test(lines[j]) && !nl.includes('if (client)')) {
        const ind = lines[j].match(/^(\s*)/)[1];
        out.push(ind + 'if (client) client.release();');
      } else {
        out.push(lines[j].trimEnd());
      }
      j++;
    }
    if (j < lines.length) out.push(lines[j].trimEnd()); // closing }
    i = j; // advance past the finally block
    if (depth <= 0 && inVerifyRoute) inVerifyRoute = false;
    continue;
  }

  // Detect `try {`
  if (!alreadyConverted && tryDepth === -1 && /^\s*try\s*\{/.test(trimmed)) {
    tryDepth = depth - open + close; // depth BEFORE this line's opens

    // Insert `let client;` before the try line (if not already there)
    if (!letClientInserted) {
      const indent = trimmed.match(/^(\s*)/)[1];
      // Check if previous non-empty line already has `let client`
      const prev = out.slice(-5).join('\n');
      if (!prev.includes('let client')) {
        out.push(indent + 'let client;');
      }
      letClientInserted = true;
    }
    out.push(trimmed);

    // Insert `client = await getClientDb(req.schema_name);` as next line
    if (!tryInserted) {
      const indent = (trimmed.match(/^(\s*)try/) || ['',''])[1] + '  ';
      // peek: if next line already has getClientDb, don't insert
      const nextLine = (lines[i + 1] || '').trim();
      if (!nextLine.includes('getClientDb')) {
        out.push(indent + 'client = await getClientDb(req.schema_name);');
      }
      tryInserted = true;
    }
    continue;
  }

  // Detect `} catch` to know where to insert finally
  if (!alreadyConverted && catchDepth === -1 && /^\s*\}\s*catch\s*\(/.test(trimmed)) {
    catchFound = true;
    catchDepth = depth;
  }

  // After the catch block ends (depth returns to catchDepth level after closing }),
  // insert finally block
  if (!alreadyConverted && catchFound && !finallyInserted) {
    // We're looking for the closing `}` of the catch block
    if (/^\s*\}\s*$/.test(trimmed) && depth === (tryDepth !== -1 ? tryDepth : 0)) {
      out.push(trimmed);
      const indent = trimmed.match(/^(\s*)/)[1];
      out.push(indent + 'finally {');
      out.push(indent + '  if (client) client.release();');
      out.push(indent + '}');
      finallyInserted = true;

      // End of route handler (depth back to 0)
      if (depth <= 0) {
        inVerifyRoute = false;
      }
      continue;
    }
  }

  // Replace pool.query( → client.query( (only inside converted routes)
  let outputLine = trimmed;
  if (!alreadyConverted) {
    // Fix req.user.admin_id anywhere in the route (including before try block)
    outputLine = outputLine.replace(/req\.user\.admin_id/g, 'req.admin_id');
    if (tryInserted) {
      outputLine = outputLine.replace(/\bpool\.query\(/g, 'client.query(');
    }
  }

  // End of route: depth back to 0
  if (depth <= 0 && inVerifyRoute) {
    inVerifyRoute = false;
  }

  out.push(outputLine);
}

// ── Write ──────────────────────────────────────────────────────────────────────
const result = out.join('\n');
fs.writeFileSync(FILE, result, 'utf8');
console.log(`✅ Transformation complete. Lines: ${lines.length} → ${out.length}`);
console.log('   Backup is at server.js.backup — run: node server.js to test');
