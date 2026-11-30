import test from 'node:test';
import assert from 'node:assert/strict';
import db from '../../backend/config/db.js';
import { createSettingsService, DEFAULT_SETTINGS } from '../../backend/services/settingsService.js';
import { createPengajuan, approvePengajuan } from '../../backend/controllers/pengajuanController.js';
const weekly = {Senin:[{type:'lesson',start:'10:30',end:'11:15'},{type:'break',start:'11:15',end:'12:00'}],Selasa:[],Rabu:[],Kamis:[],Jumat:[]};
const response = () => ({code:200,status(code){this.code=code;return this;},json(body){this.body=body;return this;}});
test('settings roundtrip JSON and omitted schedule preserves existing value', async () => {
 let row={...DEFAULT_SETTINGS,weekly_schedule:JSON.stringify(weekly)}; let values;
 const service=createSettingsService({query:async (sql,args)=>{if(sql.startsWith('SELECT'))return [[row]];values=args;return [{}];}});
 assert.deepEqual((await service.get()).weekly_schedule,weekly);
 assert.deepEqual((await service.update({...DEFAULT_SETTINGS,weekly_schedule:weekly})).weekly_schedule,weekly);
 assert.ok(values.includes(JSON.stringify(weekly)));
 const input={...DEFAULT_SETTINGS};delete input.weekly_schedule;
 assert.deepEqual((await service.update(input)).weekly_schedule,weekly);
 await assert.rejects(service.update({...DEFAULT_SETTINGS,weekly_schedule:{}}),/Senin/);
});
test('create and approval enforce weekly timetable before writes', async () => {
 const original=db.query;const writes=[];
 const request={pengajuan_id:2,status:'Menunggu',lab_id:1,guru_id:1,tanggal_pakai:'2026-11-30',jam_mulai:'10:30',jam_selesai:'11:15',kelas:'X',mata_pelajaran:'TI',kegiatan:'Praktik'};
 db.query=async sql=>{if(sql.includes('school_settings'))return [[{...DEFAULT_SETTINGS,weekly_schedule:weekly}]];if(sql.includes('SELECT * FROM pengajuan_lab'))return [[request]];if(/INSERT|UPDATE/.test(sql))writes.push(sql);return [[]];};
 try {
  let res=response();await createPengajuan({user_id:1,user:{role:'Guru'},body:request},res);assert.equal(res.code,201);
  request.jam_selesai='12:00';writes.length=0;
  res=response();await approvePengajuan({params:{id:2},user_id:1},res);assert.equal(res.code,400);assert.equal(writes.length,0);
  res=response();await createPengajuan({user_id:1,user:{role:'Guru'},body:request},res);assert.equal(res.code,400);assert.equal(writes.length,0);
 }finally{db.query=original;}
});
