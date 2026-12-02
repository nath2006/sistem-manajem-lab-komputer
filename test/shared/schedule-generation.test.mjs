import test from 'node:test';
import assert from 'node:assert/strict';
import * as schedule from '../../shared/schedule.mjs';
const empty = () => Object.fromEntries(schedule.DAYS.map(day => [day, []]));
test('duplicate manual numbers are rejected per day while legacy and breaks remain valid', () => {
 const value=empty(); value.Senin=[{type:'lesson',start:'07:00',end:'07:30',lesson_number:1},{type:'lesson',start:'07:30',end:'08:00',lesson_number:1}];
 assert.match(schedule.validateWeeklySchedule(value),/Senin.*nomor.*1.*duplikat/i);
 delete value.Senin[1].lesson_number; assert.equal(schedule.validateWeeklySchedule(value),'');
});
test('shared numbers ignore closed days and mismatches use per-day period information', () => {
 const value=empty(); value.Senin=[{type:'lesson',start:'07:00',end:'08:00',lesson_number:1}]; value.Selasa=structuredClone(value.Senin);
 let result=schedule.buildScheduleGrid([],'2026-11-30',{weekly_schedule:value}); assert.equal(result.rows[0].lessonNumber,'1');
 value.Selasa=[{type:'lesson',start:'07:00',end:'07:30',lesson_number:2},{type:'lesson',start:'07:30',end:'08:00',lesson_number:3}];
 result=schedule.buildScheduleGrid([],'2026-11-30',{weekly_schedule:value}); assert.equal(result.rows[0].lessonNumber,'-'); assert.equal(result.rows[1].lessonNumber,'-');
 assert.equal(result.rows[0].dayPeriods.Senin,'JP 1 · 07:00–08:00'); assert.equal(result.rows[1].dayPeriods.Senin,'');
});
test('malformed generation blocks and breaks return errors without throwing or changing the draft', () => {
 const value=empty(), before=JSON.stringify(value);
 const options={days:['Senin'],start:'07:00',end:'08:00',duration:30};
 for(const blocks of [[null],[null,null],[false],[1],['bad'],[[]],[{}]]) {
  const result=schedule.generateScheduleDraft(value,{...options,blocks});
  assert.ok(result.error); assert.equal(result.value,undefined);
 }
 const result=schedule.generateScheduleDraft(value,{...options,blocks:[{start:'07:00',end:'08:00',duration:30}],breaks:[null]});
 assert.ok(result.error); assert.equal(JSON.stringify(value),before);
});
test('time blocks allow morning 45 and afternoon 40 without residual cutting', () => {
 const value=empty(); const result=schedule.generateScheduleDraft(value,{days:['Senin'],start:'07:00',end:'10:30',duration:45,breaks:[],blocks:[{start:'07:00',end:'08:30',duration:45},{start:'08:30',end:'10:30',duration:40}]});
 assert.equal(result.error,''); assert.deepEqual(result.value.Senin.map(x=>x.end),['07:45','08:30','09:10','09:50','10:30']);
});
test('automatic draft uses exact periods and preserves unselected days without mutation', () => {
 const value=empty(); const before=JSON.stringify(value);
 assert.equal(typeof schedule.generateScheduleDraft,'function');
 const result=schedule.generateScheduleDraft(value,{days:['Senin','Jumat'],start:'07:00',end:'09:15',duration:30,breaks:[{start:'08:00',end:'08:15'}]});
 assert.equal(result.error,''); assert.equal(result.value.Senin.length,5); assert.deepEqual(result.value.Senin.map(x=>x.lesson_number),[1,2,undefined,3,4]); assert.deepEqual(result.value.Selasa,[]); assert.equal(JSON.stringify(value),before); assert.notEqual(result.value.Senin[0],result.value.Jumat[0]);
 const rejected=schedule.generateScheduleDraft(value,{days:['Senin'],start:'07:00',end:'08:10',duration:30,breaks:[]});
 assert.match(rejected.error,/durasi|sesuaikan/i); assert.equal(rejected.value,undefined); assert.equal(JSON.stringify(value),before);
});
