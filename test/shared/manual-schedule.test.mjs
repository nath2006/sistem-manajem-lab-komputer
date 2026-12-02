import test from 'node:test';
import assert from 'node:assert/strict';
import {validateWeeklySchedule, buildScheduleGrid} from '../../shared/schedule.mjs';
const weekly = () => ({Senin:[{type:'lesson',start:'12:45',end:'13:25',lesson_number:7},{type:'break',start:'13:25',end:'14:00'}],Selasa:[],Rabu:[],Kamis:[],Jumat:[]});
test('manual lesson numbers validate without duration assumptions',()=>{
 assert.equal(validateWeeklySchedule(weekly()),'');
 for(const number of [0,-1,1.5,'7',null]) {const value=weekly();value.Senin[0].lesson_number=number;assert.notEqual(validateWeeklySchedule(value),'');}
 const value=weekly();value.Senin[1].lesson_number=8;assert.notEqual(validateWeeklySchedule(value),'');
});
test('grid labels actual start-end and never fabricates manual numbers',()=>{
 const {rows}=buildScheduleGrid([],'2026-11-30',{weekly_schedule:weekly()});
 assert.equal(rows[0].time,'12:45 - 13:25');assert.equal(rows[0].lessonNumber,'7');assert.equal(rows[1].lessonNumber,'');assert.equal(rows[1].isBreak,true);
 const value=weekly();delete value.Senin[0].lesson_number;assert.equal(buildScheduleGrid([],'2026-11-30',{weekly_schedule:value}).rows[0].lessonNumber,'-');
});
