import test from 'node:test';
import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
const path = new URL('../../backend/migrate.js', import.meta.url);
test('migration runner exists and requires explicit target before configuration access', async () => {
  assert.ok(existsSync(path), 'consolidated migration runner is missing');
  const { parseArgs } = await import(path);
  assert.throws(() => parseArgs([]), /database/);
  assert.deepEqual(parseArgs(['--database', 'approved_db']), { database: 'approved_db' });
  for (const args of [['--database',''], ['--database','x','--force'], ['--database','x','--database','y']]) assert.throws(() => parseArgs(args));
});
test('runner guards target, journals pending DDL and resumes verified statements', async () => {
  const r = await import(path);
  assert.equal(typeof r.runMigrations, 'function');
  const calls = []; let applied = false; let journal;
  const db = { async query(sql, params) {
    calls.push(sql);
    if (sql.startsWith('SELECT DATABASE')) return [[{ database: 'approved_db', version: '8.0.40' }]];
    if (sql.includes('GET_LOCK')) return [[{ acquired: 1 }]];
    if (sql.startsWith('SELECT id, checksum')) return [journal ? [journal] : []];
    if (sql.startsWith('INSERT INTO _app')) journal = { id: params[0], checksum: params[1], status: 'running' };
    if (sql.startsWith('UPDATE _app')) journal.status = 'applied';
    if (sql === 'DDL') applied = true;
    return [[]];
  }};
  const plan = [{ id:'fixture',checksum:'abc',statements:['DDL'] }];
  await assert.rejects(r.runMigrations(db,'wrong_db',plan,async()=>applied), /target/i);
  assert.equal(calls.some(s=>s.startsWith('CREATE')), false);
  await r.runMigrations(db,'approved_db',plan,async()=>applied,()=>{});
  assert.equal(journal.status, 'applied');
  await r.runMigrations(db,'approved_db',plan,async()=>applied,()=>{});
  assert.equal(calls.filter(s=>s==='DDL').length, 1);
  journal.status = 'running'; applied = true;
  await r.runMigrations(db,'approved_db',plan,async()=>applied,()=>{});
  assert.equal(journal.status, 'applied');
  journal.checksum = 'changed';
  await assert.rejects(r.runMigrations(db,'approved_db',plan,async()=>applied,()=>{}), /checksum/i);
});
test('failed DDL stays running; retry cannot mark incompatible schema complete', async () => {
  const { runMigrations } = await import(path);
  let journal; let released = 0;
  const db = { async query(sql, params) {
    if (sql.startsWith('SELECT DATABASE')) return [[{database:'approved_db',version:'8.0.40'}]];
    if (sql.includes('GET_LOCK')) return [[{acquired:1}]];
    if (sql.includes('RELEASE_LOCK')) { released++; return [[]]; }
    if (sql.startsWith('SELECT id, checksum')) return [journal ? [journal] : []];
    if (sql.startsWith('INSERT INTO _app')) journal = {id:params[0],checksum:params[1],status:'running'};
    if (sql === 'DDL') throw Object.assign(new Error('private SQL data'), {code:'ER_DUP_ENTRY'});
    if (sql.startsWith('UPDATE')) assert.fail('must not mark failed migration applied');
    return [[]];
  }};
  const plan = [{id:'fixture',checksum:'abc',statements:['DDL']}];
  await assert.rejects(runMigrations(db,'approved_db',plan,async()=>false,()=>{}), error => /ER_DUP_ENTRY/.test(error.message) && !/private SQL/.test(error.message));
  assert.equal(journal.status,'running');
  await assert.rejects(runMigrations(db,'approved_db',plan,async()=>{throw new Error('incompatible column');},()=>{}), /incompatible column/);
  assert.equal(released,2);
});
test('seed verification requires every default key without overwriting custom values', async () => {
  const { statementState } = await import(path);
  assert.equal(await statementState({query:async()=>[[{id:1}]]}, 'INSERT IGNORE INTO school_settings (id) VALUES (1)'), true);
  assert.equal(await statementState({query:async()=>[[]]}, 'INSERT IGNORE INTO school_settings (id) VALUES (1)'), false);
  assert.equal(await statementState({query:async()=>[[{priority:"P1"}]]}, 'INSERT IGNORE INTO ticket_sla_policies (priority) VALUES (\'P1\')'), false);
});
test('column validation rejects incompatible metadata and permits only reviewed lab nullability relaxation', async () => {
  const r = await import(path);
  assert.equal(typeof r.columnMatches, 'function');
  const c = { COLUMN_TYPE: 'int', IS_NULLABLE: 'NO', COLUMN_DEFAULT: null, EXTRA: '' };
  assert.equal(r.columnMatches(c, 'INTEGER NOT NULL'), true);
  assert.equal(r.columnMatches(c, 'INT NULL'), false);
  assert.equal(r.columnMatches({...c, COLUMN_TYPE:'int unsigned'}, 'INT NOT NULL'), false);
  assert.equal(r.columnMatches({...c, COLUMN_TYPE:'json', IS_NULLABLE:'YES'}, 'JSON NULL DEFAULT NULL'), true);
});
test('baseline adoption rejects partially existing schemas before application DDL', async () => {
  const {runMigrations} = await import(path);
  const calls=[];
  const db={async query(sql){calls.push(sql); if(sql.startsWith('SELECT DATABASE'))return [[{database:'approved_db',version:'8.0.40'}]];if(sql.includes('GET_LOCK'))return [[{acquired:1}]];if(sql.startsWith('SELECT TABLE_NAME'))return [[{TABLE_NAME:'user'}]];return [[]];}};
  await assert.rejects(runMigrations(db,'approved_db',[{id:'baseline',checksum:'abc',statements:['DDL']}],async()=>false,()=>{}), /baseline incomplete/);
  assert.equal(calls.includes('DDL'),false);
});
test('metadata checks catch wrong QR index and missing table columns', async () => {
  const {statementState,loadPlan} = await import(path);
  await assert.rejects(statementState({query:async()=>[[{COLUMN_NAME:'other',NON_UNIQUE:0,SUB_PART:null}]]}, 'ALTER TABLE perangkat ADD UNIQUE INDEX uq_perangkat_qr_public_id (qr_public_id)'), /Incompatible/);
  const sql=loadPlan()[0].statements[0];
  await assert.rejects(statementState({query:async()=>[[{COLUMN_NAME:'unrelated'}]]},sql),/Incompatible/);
});
test('all reviewed SQL is classified offline; weekly migration is included', async () => {
  const {loadPlan,statementState} = await import(path);
  const plan=loadPlan();
  assert.equal(plan.length,7);
  assert.equal(plan.at(-1).id,'20261130_weekly_schedule');
  for (const migration of plan) for (const sql of migration.statements) {
    const db={async query(query){
      if (query.includes('information_schema.COLUMNS') && /^ALTER TABLE perangkat MODIFY/.test(sql)) return [[{COLUMN_NAME:'lab_id',COLUMN_TYPE:'int',IS_NULLABLE:'NO',COLUMN_DEFAULT:null,EXTRA:''}]];
      if (query.includes('information_schema.COLUMNS') && /^ALTER/.test(sql)) return [[{COLUMN_NAME:'existing_id'}]];
      return [[]];
    }};
    assert.equal(await statementState(db,sql),false,`${migration.id}: ${sql}`);
  }
});
test('column defaults and enum labels are case-sensitive; generated columns are rejected', async () => {
  const {columnMatches} = await import(path);
  const c={COLUMN_TYPE:"enum('Baik','Rusak')",IS_NULLABLE:'NO',COLUMN_DEFAULT:'baik',EXTRA:''};
  assert.equal(columnMatches(c,"ENUM('Baik','Rusak') NOT NULL DEFAULT 'Baik'"),false);
  assert.equal(columnMatches({...c,COLUMN_DEFAULT:'Baik',EXTRA:'STORED GENERATED'},"ENUM('Baik','Rusak') NOT NULL DEFAULT 'Baik'"),false);
});
test('named-lock conflict cannot create journal or run DDL', async () => {
  const {runMigrations}=await import(path); const calls=[];
  const db={async query(sql){calls.push(sql);return [[sql.startsWith('SELECT DATABASE')?{database:'approved_db',version:'8.0.40'}:{acquired:0}]];}};
  await assert.rejects(runMigrations(db,'approved_db',[]),/lock/);
  assert.equal(calls.some(sql=>sql.startsWith('CREATE')),false);
});
test('reviewed plan includes production DDL without executing review guards', async () => {
  const runner = await import(path);
  assert.equal(typeof runner.loadPlan, 'function');
  const plan = runner.loadPlan();
  assert.ok(plan.length >= 6);
  assert.ok(plan.flatMap(m => m.statements).some(s => s.includes('qr_public_id')));
  assert.ok(plan.flatMap(m => m.statements).every(s => !/^(SET|PREPARE|EXECUTE|DROP|DELETE|TRUNCATE)/i.test(s)));
  assert.ok(plan.every(m => /^[a-f0-9]{64}$/.test(m.checksum)));
});
