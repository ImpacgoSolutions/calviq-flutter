// Per-request tenant connection (moved out of server.js so it can be unit-tested).
//
// Routes all queries to the correct tenant schema: BEGIN + SET LOCAL search_path
// inside an explicit transaction (works with transaction-mode poolers). The
// handler receives a thin wrapper ({ query, release }); release() commits (or
// rolls back an aborted transaction) and returns the connection to the pool.
// Pass `res` to release automatically when the response finishes or the client
// disconnects.
//
// Connection lifetime (PERFORMANCE_AUDIT.md P0-1):
//  • the safety net (default 8 s) only releases a connection that has been IDLE
//    for that long (a handler that forgot release()). A connection that is still
//    working is never committed or handed back mid-request. Previously a long
//    request was committed half-way and kept running on a connection that was
//    already back in the pool, outside its farm schema.
//  • hard cap (default 120 s): the transaction is ROLLED BACK and the connection
//    destroyed (never committed).
//  • after release, query() rejects instead of reaching a pooled connection.
//  • statement_timeout / idle_in_transaction_session_timeout are set per
//    transaction, sent with BEGIN and SET LOCAL in a single round trip.

// Statements that change data or schema. Over-matching only costs an extra cache
// invalidation; under-matching could serve stale data, so the pattern is broad.
const WRITE_SQL = /\b(INSERT\s+INTO|DELETE\s+FROM|TRUNCATE|ALTER\s+TABLE|DROP\s+|CREATE\s+|MERGE\s+INTO|COPY\s+)|(?<!\bFOR\s+(NO\s+KEY\s+)?)\bUPDATE\s+["\w]/i;
const sqlText = a => (typeof a === 'string' ? a : (a && typeof a.text === 'string' ? a.text : ''));

function createGetClientDb(pool, opts = {}) {
  const statementTimeoutMs = Math.max(1000, opts.statementTimeoutMs || 30000);
  const txMaxMs = Math.max(50, opts.txMaxMs || 120000);
  const idleReleaseMs = Math.max(10, opts.idleReleaseMs || 8000);
  const log = opts.log || ((m) => console.error(m));
  // Cache invalidation hooks (utils/cache.js), both with the farm's schema:
  //  • onWriteStart  — awaited BEFORE the first write of a transaction runs. Many
  //    handlers send their response before release() commits; without this, the
  //    app's next request could be answered from the cache before the commit lands.
  //    With it, such a request reads PostgreSQL — the same as without any cache.
  //  • onCommitWrite — after the COMMIT succeeded: retires anything cached in between.
  const onWriteStart = typeof opts.onWriteStart === 'function' ? opts.onWriteStart : null;
  const onCommitWrite = typeof opts.onCommitWrite === 'function' ? opts.onCommitWrite : null;
  // Optional statement timing (utils/metrics.js): timeQuery(run, sqlText) → run()'s promise
  const timeQuery = typeof opts.timeQuery === 'function' ? opts.timeQuery : null;

  return async function getClientDb(schemaName, res) {
    if (!schemaName) throw new Error('schema_name missing. Please login again.');
    if (!/^[A-Za-z0-9_]+$/.test(String(schemaName))) throw new Error('invalid schema name');
    const client = await pool.connect();
    const startedAt = Date.now();
    let released = false, inFlight = 0, lastActivity = Date.now(), timer = null;
    let dirty = false; // this transaction has written something not yet committed
    const committed = () => {
      if (dirty && onCommitWrite) { try { onCommitWrite(schemaName); } catch (_) {} }
      dirty = false;
    };

    const finish = async (mode) => { // 'commit' | 'rollback-destroy'
      if (released) return;
      released = true;
      clearTimeout(timer);
      if (mode === 'commit') {
        let ok = false;
        try { await client.query('COMMIT'); ok = true; } catch (_) {
          try { await client.query('ROLLBACK'); } catch (_) {}
        }
        try { client.release(); } catch (_) {}
        if (ok) committed(); else dirty = false; // invalidate only after a successful commit
      } else {
        // in-flight work may still be running: do not wait for it, never commit it
        try { client.release(new Error('transaction exceeded its time limit')); } catch (_) {} // destroys the connection
      }
    };

    const check = () => {
      if (released) return;
      const now = Date.now();
      if (now - startedAt >= txMaxMs) {
        log(`⏱️  [${schemaName}] request held its DB transaction > ${txMaxMs} ms — rolled back`);
        finish('rollback-destroy');
        return;
      }
      if (inFlight === 0 && now - lastActivity >= idleReleaseMs) { finish('commit'); return; } // forgotten release()
      timer = setTimeout(check, Math.min(idleReleaseMs, Math.max(10, txMaxMs - (now - startedAt))));
    };

    const wrapper = {
      query(...args) {
        if (released) return Promise.reject(new Error('DB connection already released for this request'));
        inFlight++; lastActivity = Date.now();
        const text = sqlText(args[0]).trim();
        const verb = text.replace(/;\s*$/, '').toUpperCase();
        const firstWrite = !dirty && WRITE_SQL.test(text);
        if (firstWrite) dirty = true;
        const done = () => { inFlight--; lastActivity = Date.now(); };
        const after = () => {
          // a handler that manages its own transaction: its COMMIT / ROLLBACK ends ours
          if (verb === 'COMMIT' || verb === 'END') committed();
          else if (verb === 'ROLLBACK' || verb === 'ABORT') dirty = false;
        };
        const exec = () => {
          const p = timeQuery ? timeQuery(() => client.query(...args), text) : client.query(...args);
          if (p && typeof p.then === 'function') return p.then(r => { done(); after(); return r; }, e => { done(); throw e; });
          done();
          return p;
        };
        if (firstWrite && onWriteStart) {
          return Promise.resolve()
            .then(() => onWriteStart(schemaName))
            .catch(() => {}) // never fails the write
            .then(exec);
        }
        return exec();
      },
      release() { return finish('commit'); },
    };

    try {
      // one round trip (simple protocol, no parameters): schemaName is validated above
      await client.query(`BEGIN; SET LOCAL search_path TO "${schemaName}", public; ` +
        `SET LOCAL statement_timeout = ${statementTimeoutMs}; SET LOCAL idle_in_transaction_session_timeout = ${txMaxMs}`);
      timer = setTimeout(check, idleReleaseMs);
      if (res && typeof res.once === 'function') {
        // idempotent: a route that also calls db.release() itself is fine
        if (res.writableFinished) wrapper.release();
        else { res.once('finish', wrapper.release); res.once('close', wrapper.release); }
      }
      return wrapper;
    } catch (e) {
      released = true;
      try { await client.query('ROLLBACK'); } catch (_) {}
      try { client.release(); } catch (_) {}
      throw e;
    }
  };
}

module.exports = { createGetClientDb, WRITE_SQL };
