import { pathToFileURL, fileURLToPath } from 'node:url';
import { readFileSync, readdirSync } from 'node:fs';
import { createHash } from 'node:crypto';

const backend = new URL('./', import.meta.url);
const read = path => readFileSync(new URL(path, backend), 'utf8').replace(/\r\n/g, '\n');
const splitSQL = text => text.replace(/^--.*$/gm, '').split(';').map(s => s.trim()).filter(Boolean);

export function loadPlan() {
  // ponytail: reviewed allowlist, not a general SQL interpreter. Review new migrations explicitly.
  const sources = [
    ['baseline', 'prisma/migrations/20250817184415_init/migration.sql'],
    ['20261102_school_settings_activity_logs', 'migrations/20261102_school_settings_activity_logs.sql'],
    ['20261103_service_tickets', 'migrations/20261103_service_tickets.sql'],
  ];
  const plans = sources.map(([id, file]) => ({ id, source: read(file), statements: splitSQL(read(file)) }));
  const add = (id, statements) => plans.push({ id, source: read(`migrations/${id}.sql`), statements });
  add('20261114_school_assets', [
    'ALTER TABLE perangkat MODIFY COLUMN lab_id INT NULL',
    "ALTER TABLE perangkat ADD COLUMN penggunaan ENUM('Pembelajaran','Operasional') NOT NULL DEFAULT 'Pembelajaran'",
    "ALTER TABLE perangkat ADD COLUMN kategori ENUM('Komputer','Laptop','Monitor','Printer','Perangkat Jaringan','Proyektor','Lainnya') NOT NULL DEFAULT 'Lainnya'",
    ...[['lokasi','VARCHAR(150)'], ['tahun_pengadaan','SMALLINT'], ['sumber_dana','VARCHAR(150)'], ['harga_beli','DECIMAL(15,2)']].map(([name,type]) => `ALTER TABLE perangkat ADD COLUMN ${name} ${type} NULL`),
  ]);
  add('20261115_asset_qr', [
    'ALTER TABLE perangkat ADD COLUMN qr_public_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL',
    'ALTER TABLE perangkat ADD UNIQUE INDEX uq_perangkat_qr_public_id (qr_public_id)',
  ]);
  add('20261116_onboarding', ['ALTER TABLE user ADD COLUMN onboarding_seen_at DATETIME NULL DEFAULT NULL']);
  const known = new Set([...sources.slice(1).map(([,f]) => f.slice(11)), '20261114_school_assets.sql', '20261115_asset_qr.sql', '20261116_onboarding.sql', '20261116_onboarding_instructions.sql']);
  for (const file of readdirSync(new URL('migrations/', backend)).sort()) {
    if (!file.endsWith('.sql') || known.has(file)) continue;
    const source = read(`migrations/${file}`);
    // Only this coordinated additive migration is supported; never execute arbitrary new SQL.
    if (file !== '20261130_weekly_schedule.sql') throw new Error(`Unreviewed migration: ${file}`);
    add(file.slice(0,-4), ['ALTER TABLE school_settings ADD COLUMN weekly_schedule JSON NULL DEFAULT NULL']);
    if (splitSQL(source).join(';') !== 'ALTER TABLE school_settings ADD COLUMN weekly_schedule JSON NULL') throw new Error(`Unreviewed weekly migration content: ${file}`);
  }
  return plans.map(m => ({ ...m, checksum: createHash('sha256').update(m.source + '\n' + JSON.stringify(m.statements)).digest('hex') }));
}

const normalizeType = value => value.split(/('(?:[^']|'')*')/).map((part, i) => i % 2 ? part : part.toLowerCase()).join('').replace(/integer/g, 'int').replace(/boolean/g, 'tinyint(1)').replace(/\b(int|bigint|smallint|tinyint)\(\d+\)/g, '$1').replace(/\(0\)/g, '').replace(/,\s*/g, ',');
export function columnMatches(c, definition) {
  const type = definition.match(/^(?:ENUM\([^)]*\)|\w+(?:\([^)]*\))?)(?: UNSIGNED)?/i)?.[0];
  const defaultToken = definition.match(/DEFAULT\s+('(?:[^']|'')*'|\([^)]*\)\)|[^\s,]+)/i)?.[1];
  const normalizeDefault = value => value == null || /^null$/i.test(value) ? null : String(value).replace(/^'|'$/g, '').replace(/^true$/i, '1').replace(/^false$/i, '0').replace(/\(0\)/g, '').replace(/^\(now\(\)\)$/i, 'current_timestamp').replace(/^current_timestamp(?:\(\))?$/i, 'current_timestamp');
  return !/VIRTUAL GENERATED|STORED GENERATED/i.test(c.EXTRA || '')
    && normalizeType(c.COLUMN_TYPE) === normalizeType(type || '')
    && c.IS_NULLABLE === (/NOT NULL|PRIMARY KEY/i.test(definition) ? 'NO' : 'YES')
    && normalizeDefault(c.COLUMN_DEFAULT) === normalizeDefault(defaultToken)
    && /auto_increment/i.test(c.EXTRA || '') === /AUTO_INCREMENT/i.test(definition)
    && /on update current_timestamp/i.test(c.EXTRA || '') === /ON UPDATE CURRENT_TIMESTAMP/i.test(definition)
    && (!/ascii_bin/i.test(definition) || c.COLLATION_NAME === 'ascii_bin');
}

const incompatible = target => new Error(`Incompatible/partial schema: ${target}. Stop; inspect SHOW CREATE TABLE and repair with reviewed SQL after backup, then rerun. No migration marked complete.`);
async function columns(db, table) {
  const [rows] = await db.query('SELECT * FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=?', [table]);
  return rows;
}
async function indexPresent(db, table, name, fields, unique) {
  const [rows] = await db.query('SELECT * FROM information_schema.STATISTICS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=? AND INDEX_NAME=? ORDER BY SEQ_IN_INDEX', [table, name]);
  if (!rows.length) return false;
  if (rows.map(r => r.COLUMN_NAME).join(',') !== fields.replace(/[`\s]/g, '') || rows.some(r => Number(r.NON_UNIQUE) !== (unique ? 0 : 1) || r.SUB_PART != null)) throw incompatible(`${table}.${name}`);
  return true;
}

export async function statementState(db, sql) {
  let m = sql.match(/^CREATE TABLE(?: IF NOT EXISTS)? `?(\w+)`?\s*\(([\s\S]*)\)\s*(?:ENGINE|DEFAULT)/i);
  if (m) {
    const [, table, body] = m;
    const existing = await columns(db, table);
    if (!existing.length) return false;
    for (const line of body.split('\n').map(l => l.trim().replace(/,$/, '')).filter(Boolean)) {
      const col = line.match(/^`?(\w+)`?\s+((?:INTEGER|INT|BIGINT|TINYINT|SMALLINT|VARCHAR|CHAR|TEXT|ENUM|DATE|DATETIME|TIME|TIMESTAMP|BOOLEAN|JSON|DECIMAL)\b.*)/i);
      if (col) {
        const actual = existing.find(c => c.COLUMN_NAME === col[1]);
        // Baseline allows the one explicitly supported subsequent relaxation.
        const definition = table === 'perangkat' && col[1] === 'lab_id' && actual?.IS_NULLABLE === 'YES' ? col[2].replace('NOT NULL', 'NULL') : col[2];
        if (!actual || !columnMatches(actual, definition)) throw incompatible(`${table}.${col[1]}`);
        if (/PRIMARY KEY/i.test(definition) && !(await indexPresent(db, table, 'PRIMARY', col[1], true))) throw incompatible(`${table}.PRIMARY`);
        continue;
      }
      const idx = line.match(/^(?:(UNIQUE)\s+)?(?:INDEX|KEY)\s+`?(\w+)`?\s*\(([^)]+)\)/i);
      const pk = line.match(/^PRIMARY KEY\s*\(([^)]+)\)/i);
      if (idx && !(await indexPresent(db, table, idx[2], idx[3], Boolean(idx[1])))) throw incompatible(`${table}.${idx[2]}`);
      else if (pk && !(await indexPresent(db, table, 'PRIMARY', pk[1], true))) throw incompatible(`${table}.PRIMARY`);
      else if (/^CONSTRAINT/i.test(line) && !(await statementState(db, `ALTER TABLE ${table} ADD ${line}`))) throw incompatible(`${table}.foreign key`);
      else if (!idx && !pk && !/^CONSTRAINT/i.test(line)) throw new Error(`Unsupported table declaration: ${table}`);
    }
    const [tables] = await db.query('SELECT ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=?', [table]);
    if (tables[0]?.ENGINE !== 'InnoDB') throw incompatible(`${table}.ENGINE`);
    return true;
  }
  m = sql.match(/^ALTER TABLE `?(\w+)`? (ADD|MODIFY) COLUMN `?(\w+)`? (.*)$/i);
  if (m) {
    const [,table,action,name,definition] = m;
    const existing = await columns(db, table);
    if (!existing.length) throw incompatible(`${table} missing`);
    const c = existing.find(row => row.COLUMN_NAME === name);
    if (!c && action === 'ADD') return false;
    if (c && columnMatches(c, definition)) return true;
    if (action === 'MODIFY' && table === 'perangkat' && name === 'lab_id' && c && columnMatches(c, 'INT NOT NULL')) return false;
    throw incompatible(`${table}.${name}`);
  }
  m = sql.match(/^ALTER TABLE `?(\w+)`? ADD UNIQUE INDEX (\w+)\s*\(([^)]+)\)$/i);
  if (m) return indexPresent(db, m[1], m[2], m[3], true);
  m = sql.match(/^ALTER TABLE `?(\w+)`? ADD CONSTRAINT `?(\w+)`? FOREIGN KEY\s*\(`?(\w+)`?\) REFERENCES `?(\w+)`?\s*\(`?(\w+)`?\)(?: ON DELETE (CASCADE|RESTRICT|SET NULL) ON UPDATE (CASCADE|RESTRICT))?$/i);
  if (m) {
    const [,table,name,column,refTable,refColumn,del='RESTRICT',upd='RESTRICT'] = m;
    const [rows] = await db.query('SELECT k.COLUMN_NAME,k.REFERENCED_TABLE_NAME,k.REFERENCED_COLUMN_NAME,r.DELETE_RULE,r.UPDATE_RULE FROM information_schema.KEY_COLUMN_USAGE k JOIN information_schema.REFERENTIAL_CONSTRAINTS r ON r.CONSTRAINT_SCHEMA=k.CONSTRAINT_SCHEMA AND r.CONSTRAINT_NAME=k.CONSTRAINT_NAME AND r.TABLE_NAME=k.TABLE_NAME WHERE k.CONSTRAINT_SCHEMA=DATABASE() AND k.TABLE_NAME=? AND k.CONSTRAINT_NAME=?', [table,name]);
    if (!rows.length) return false;
    const r = rows[0];
    if (rows.length !== 1 || r.COLUMN_NAME !== column || r.REFERENCED_TABLE_NAME !== refTable || r.REFERENCED_COLUMN_NAME !== refColumn || r.DELETE_RULE !== del || r.UPDATE_RULE !== upd) throw incompatible(`${table}.${name}`);
    return true;
  }
  if (/^INSERT IGNORE INTO school_settings /i.test(sql)) {
    const [rows] = await db.query('SELECT id FROM school_settings WHERE id=1');
    return rows.length === 1;
  }
  if (/^INSERT IGNORE INTO ticket_sla_policies /i.test(sql)) {
    const [rows] = await db.query("SELECT priority FROM ticket_sla_policies WHERE priority IN ('P1','P2','P3','P4')");
    return new Set(rows.map(r => r.priority)).size === 4;
  }
  throw new Error('Unsupported SQL in reviewed plan');
}

export function parseArgs(args) {
  if (args.length !== 2 || args[0] !== '--database' || !/^[A-Za-z0-9_]{1,64}$/.test(args[1])) {
    throw new Error('Usage: npm run db:migrate -- --database <approved_configured_database>');
  }
  return { database: args[1] };
}

export async function runMigrations(db, database, plan = loadPlan(), state = statementState, log = console.log) {
  const [[target]] = await db.query('SELECT DATABASE() AS database, VERSION() AS version');
  if (target.database !== database) throw new Error('Database target mismatch; no writes performed.');
  if (!/^8\./.test(target.version)) throw new Error('Supported target: MySQL 8 only.');
  const lock = `simlab:migrate:${createHash('sha256').update(database).digest('hex').slice(0,40)}`;
  const [[result]] = await db.query('SELECT GET_LOCK(?, 0) AS acquired', [lock]);
  if (Number(result.acquired) !== 1) throw new Error('Another migration runner holds the database lock.');
  try {
    await db.query("CREATE TABLE IF NOT EXISTS _app_schema_migrations (id VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, checksum CHAR(64) NOT NULL, status ENUM('running','applied') NOT NULL, applied_at DATETIME NULL) ENGINE=InnoDB");
    const [history] = await db.query('SELECT id, checksum, status FROM _app_schema_migrations');
    for (const row of history) {
      if (!plan.some(m => m.id === row.id && m.checksum === row.checksum)) throw new Error(`Migration checksum/history mismatch: ${row.id}. Restore reviewed source; do not delete journal entries.`);
    }
    const baseline = plan.find(m => m.id === 'baseline');
    if (baseline && !history.some(m => m.id === 'baseline')) {
      const [tables] = await db.query("SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME NOT IN ('_app_schema_migrations','_prisma_migrations')");
      if (tables.length) {
        for (const sql of baseline.statements) {
          if (!(await state(db, sql))) throw incompatible('existing baseline incomplete; baseline is only created on an empty database');
        }
      }
    }
    for (const migration of plan) {
      const previous = history.find(m => m.id === migration.id);
      try {
        if (!previous) await db.query("INSERT INTO _app_schema_migrations (id,checksum,status) VALUES (?,?,'running')", [migration.id,migration.checksum]);
        for (const sql of migration.statements) {
          const present = await state(db, sql);
          if (previous?.status === 'applied') {
            if (!present) throw incompatible(migration.id);
            continue;
          }
          if (!present) {
            await db.query(sql);
            if (!(await state(db, sql))) throw incompatible(migration.id);
          }
        }
        if (previous?.status !== 'applied') {
          await db.query("UPDATE _app_schema_migrations SET status='applied', applied_at=UTC_TIMESTAMP() WHERE id=? AND checksum=?", [migration.id,migration.checksum]);
          const [verified] = await db.query('SELECT id, checksum, status FROM _app_schema_migrations WHERE id=?', [migration.id]);
          if (verified[0]?.status !== 'applied' || verified[0]?.checksum !== migration.checksum) throw new Error('Journal readback failed');
        }
        log(`${migration.id}: ${previous?.status === 'applied' ? 'verified/skipped' : 'applied/verified'}`);
      } catch (error) {
        // Never print driver SQL/messages: they can contain private values.
        throw new Error(`${migration.id}: ${error.code || error.message}. MySQL DDL auto-commits; completed statements remain. Back up, inspect schema/journal, resolve incompatibility, rerun the same command. Never reset/drop or manually mark applied.`);
      }
    }
  } finally { await db.query('SELECT RELEASE_LOCK(?)', [lock]); }
}

async function main() {
  const { database } = parseArgs(process.argv.slice(2)); // No config access without explicit consent.
  const plan = loadPlan();
  const { default: dotenv } = await import('dotenv');
  dotenv.config({ path: fileURLToPath(new URL('.env', backend)), quiet: true });
  if (process.env.DB_NAME !== database) throw new Error('--database must exactly match configured DB_NAME; this command never switches targets.');
  if (process.env.DATABASE_URL) {
    let url;
    try { url = new URL(process.env.DATABASE_URL); } catch { throw new Error('Invalid DATABASE_URL configuration'); }
    if (decodeURIComponent(url.pathname.slice(1)) !== database || url.hostname !== process.env.DB_HOST || (url.port || '3306') !== (process.env.DB_PORT || '3306')) throw new Error('DB_* and Prisma DATABASE_URL targets differ. Resolve configuration before migration.');
  }
  const { default: mysql } = await import('mysql2/promise');
  const db = await mysql.createConnection({ host:process.env.DB_HOST, port:process.env.DB_PORT || 3306, user:process.env.DB_USER, password:process.env.DB_PASSWORD, database, multipleStatements:false });
  try { await runMigrations(db, database, plan); } finally { await db.end(); }
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch(error => { console.error(error.code ? `Migration failed (${error.code}); inspect connection/privileges without exposing credentials.` : error.message); process.exitCode = 1; });
}
