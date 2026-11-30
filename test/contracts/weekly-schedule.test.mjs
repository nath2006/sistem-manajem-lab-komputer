import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
const spec = JSON.parse(readFileSync(new URL('../../openapi.json', import.meta.url), 'utf8'));
test('weekly schedule contract covers null, weekdays, JSON multipart and all settings responses', () => {
  const weekly = spec.components.schemas.WeeklySchedule;
  assert.ok(weekly, 'weekly timetable schema missing');
  assert.equal(weekly.nullable, true);
  assert.equal(weekly.additionalProperties, false);
  assert.deepEqual(weekly.required, ['Senin','Selasa','Rabu','Kamis','Jumat']);
  for (const day of weekly.required) assert.equal(weekly.properties[day].items.$ref, '#/components/schemas/ScheduleInterval');
  const interval = spec.components.schemas.ScheduleInterval;
  assert.deepEqual(interval.properties.type.enum, ['lesson','break']);
  assert.equal(interval.additionalProperties, false);
  assert.deepEqual(interval.required, ['type','start','end']);
  assert.equal(new RegExp(interval.properties.start.pattern).test('24:00'), false);
  const put = spec.paths['/api/settings'].put;
  assert.equal(put.requestBody.content['application/json'].schema.properties.weekly_schedule.$ref, '#/components/schemas/WeeklySchedule');
  assert.equal(put.requestBody.content['multipart/form-data'].schema.properties.weekly_schedule.type, 'string');
  assert.match(put.description, /omission preserves/i);
  for (const op of [put, spec.paths['/api/settings'].get, spec.paths['/api/settings/public'].get]) {
    assert.equal(op.responses['200'].content['application/json'].schema.properties.data.properties.weekly_schedule.$ref, '#/components/schemas/WeeklySchedule');
  }
});
