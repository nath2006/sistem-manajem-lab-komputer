import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const root=new URL('../../',import.meta.url);
test('schedule identity columns remain sticky and manual editor stays compact',()=>{
 const css=readFileSync(new URL('frontend/src/index.css',root),'utf8');
 const editor=readFileSync(new URL('frontend/src/features/Pengaturan/WeeklyScheduleEditor.jsx',root),'utf8');
 assert.match(css,/\.schedule-table[^{]*nth-child\(2\)[^{]*\{[^}]*position:\s*sticky/);
 assert.match(editor,/<details[^>]*>[\s\S]*Salin jadwal antarhari/);
 assert.doesNotMatch(css,/grid-template-columns: minmax\(170px, 1fr\)/);
});
