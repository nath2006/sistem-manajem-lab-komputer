import test from 'node:test';
import assert from 'node:assert/strict';
import * as schedule from '../../shared/schedule.mjs';
const weekly = () => Object.fromEntries(schedule.DAYS.map(day => [day, day === 'Senin' ? [{type:'lesson',start:'10:30',end:'11:15'},{type:'break',start:'11:15',end:'12:00'},{type:'lesson',start:'12:00',end:'12:40'}] : []]));
test('weekly intervals accept configured 10:30, reject breaks and closed days', () => {
 const settings = {weekly_schedule:weekly()};
 assert.equal(schedule.validateScheduleTime('10:30','11:15',settings,'2026-11-30'),'');
 assert.ok(schedule.validateScheduleTime('10:30','12:40',settings,'2026-11-30'));
 assert.ok(schedule.validateScheduleTime('10:30','11:15',settings,'2026-12-01'));
 assert.ok(schedule.validateScheduleTime('10:30','11:15',settings,'2026-02-30'));
 assert.ok(schedule.validateScheduleTime('10:35','11:15',settings,'2026-11-30'));
});
test('configuration rejects overlapping intervals, invalid shapes and times', () => {
 assert.equal(schedule.validateWeeklySchedule(weekly()),'');
 for (const value of [{}, [], {...weekly(),Sabtu:[]}, {...weekly(),Senin:[{type:'lesson',start:'14:00',end:'14:40'},{type:'break',start:'14:00',end:'14:05'}]}, {...weekly(),Senin:[{type:'lesson',start:'24:00',end:'25:00'}]}]) assert.ok(schedule.validateWeeklySchedule(value));
 assert.equal(schedule.validateWeeklySchedule(null),'');
});
test('grid marks breaks unavailable and preserves historical records outside new hours', () => {
 const {grid,slots} = schedule.buildScheduleGrid([{jadwal_id:1,tanggal:'2026-11-30',jam_mulai:'06:00',jam_selesai:'06:30'}],'2026-11-30',{weekly_schedule:weekly()});
 assert.equal(grid.Senin['11:15'].isBreak,true);
 assert.equal(grid.Selasa['10:30'].isUnavailable,true);
 assert.equal(grid.Senin['06:00'].jadwal_id,1);
 assert.ok(slots.includes('06:30'));
});
