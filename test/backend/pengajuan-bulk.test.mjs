import test from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
const require = createRequire(new URL('../../backend/package.json', import.meta.url));
require('dotenv').config = () => ({});
const { default: db } = await import('../../backend/config/db.js');
const controller = await import('../../backend/controllers/pengajuanController.js');
const row = {lab_id:1,tanggal_pakai:'2026-11-03',jam_mulai:'09:00',jam_selesai:'10:00',kelas:'X',mata_pelajaran:'TI',kegiatan:'Praktik'};
const response = () => ({code:200,status(n){this.code=n;return this;},json(body){this.body=body;return this;}});
test('bulk creates independent items in one transaction', async () => {
 const oldQuery=db.query, oldConnection=db.getConnection, events=[];
 db.query=async () => [[{schedule_start:'07:00',schedule_end:'17:00',lesson_duration:60}]];
 db.getConnection=async () => ({beginTransaction:async()=>events.push('begin'),commit:async()=>events.push('commit'),rollback:async()=>events.push('rollback'),release:()=>events.push('release'),query:async(sql,params)=>{if(sql.includes('INSERT')) events.push(params); return [sql.includes('FROM laboratorium') ? [{lab_id:params[0]}] : []];}});
 try {
  const res=response();
  assert.equal(typeof controller.createBulkPengajuan,'function');
  await controller.createBulkPengajuan({user_id:7,user:{role:'Guru'},body:{jadwal:[row,{...row,lab_id:2,kelas:'XI'}]}},res);
  assert.equal(res.code,201); assert.deepEqual(events.map(x=>Array.isArray(x)?x[0]:x),['begin',1,2,'commit','release']);
  assert.equal(events[2][5],'XI');
 } finally {db.query=oldQuery;db.getConnection=oldConnection;}
});

test('rejects invalid rows and internal conflicts before acquiring a connection', async () => {
 const q=db.query, c=db.getConnection;
 db.query=async()=>[[{schedule_start:'07:00',schedule_end:'17:00',lesson_duration:60}]];
 db.getConnection=async()=>{throw Error('unexpected connection');};
 try {
  for (const rows of [[], [row,{...row,tanggal_pakai:'2026-02-30'}], [row,{...row}], [row,{...row,kelas:' '}], [row,{...row,jam_mulai:'09:30'}]]) {
   const res=response(); await controller.createBulkPengajuan({user_id:7,user:{role:'Guru'},body:{jadwal:rows}},res);
   assert.equal(res.code,400);
  }
 } finally {db.query=q; db.getConnection=c;}
});

test('conflict or insert failure on second row rolls back first insert', async () => {
 const q=db.query, c=db.getConnection;
 db.query=async()=>[[{schedule_start:'07:00',schedule_end:'17:00',lesson_duration:60}]];
 try {
  for (const mode of ['pending','occupied','insert']) {
   const events=[]; let inserts=0;
   db.getConnection=async()=>({beginTransaction:async()=>events.push('begin'),commit:async()=>events.push('commit'),rollback:async()=>events.push('rollback'),release:()=>events.push('release'),query:async(sql)=>{
    if(sql.includes('FROM laboratorium')) return [[{lab_id:1}]];
    if(sql.includes('FROM pengajuan_lab') && inserts===1 && mode==='pending') return [[{pengajuan_id:1}]];
    if(sql.includes('FROM jadwal_lab') && inserts===1 && mode==='occupied') return [[{jadwal_id:1}]];
    if(sql.includes('INSERT')) {inserts++; if(inserts===2 && mode==='insert') throw Error('synthetic failure');}
    return [[]];
   }});
   const res=response(); await controller.createBulkPengajuan({user_id:7,user:{role:'Guru'},body:{jadwal:[row,{...row,jam_mulai:'10:00',jam_selesai:'11:00'}]}},res);
   assert.equal(res.code,mode==='insert'?500:400); assert.deepEqual(events,['begin','rollback','release']);
  }
 } finally {db.query=q; db.getConnection=c;}
});
