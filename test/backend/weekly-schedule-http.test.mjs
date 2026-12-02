import test from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import { createSettingsRouter } from '../../backend/router/settingsRoutes.js';
import { DEFAULT_SETTINGS } from '../../backend/services/settingsService.js';

// Real HTTP/parser/controller/service boundary; injected storage, never a real DB.
test('weekly schedule HTTP JSON/multipart roundtrip, validation and Admin boundary', async () => {
  let stored = { ...DEFAULT_SETTINGS }, writes = 0;
  const db = { query: async (sql, args) => {
    if (sql.startsWith('SELECT')) return [[{ ...stored }]];
    writes++;
    stored = Object.fromEntries(Object.keys(DEFAULT_SETTINGS).map((key, i) => [key, args[i]]));
    return [{}];
  } };
  const app = express(); app.use(express.json());
  app.use('/settings', createSettingsRouter({ db, authenticate: (req, res, next) => {
    if (!req.headers.role) return res.sendStatus(401);
    req.user = { role: req.headers.role }; next();
  } }));
  const server = app.listen(0, '127.0.0.1');
  await new Promise(resolve => server.once('listening', resolve));
  const url = `http://127.0.0.1:${server.address().port}/settings`;
  const weekly = { Senin: [{ type:'lesson', start:'07:00', end:'07:45', lesson_number:1 }, { type:'break', start:'07:45', end:'08:00' }], Selasa:[], Rabu:[], Kamis:[], Jumat:[] };
  async function save(value, multipart = false, role = 'Admin') {
    const data = { ...DEFAULT_SETTINGS, weekly_schedule: value };
    const headers = role ? { role } : {};
    let body;
    if (multipart) { body = new FormData(); for (const [key, item] of Object.entries(data)) if (item !== undefined) body.append(key, key === 'weekly_schedule' ? JSON.stringify(item) : String(item)); }
    else { headers['Content-Type'] = 'application/json'; body = JSON.stringify(data); }
    return fetch(url, { method:'PUT', headers, body });
  }
  try {
    for (const multipart of [false, true]) {
      const response = await save(weekly, multipart);
      assert.equal(response.status, 200);
      assert.deepEqual((await response.json()).data.weekly_schedule, weekly);
      assert.deepEqual((await (await fetch(url + '/public')).json()).data.weekly_schedule, weekly);
      assert.equal((await save(undefined, multipart)).status, 200);
      assert.deepEqual((await (await fetch(url + '/public')).json()).data.weekly_schedule, weekly);
      const before = writes;
      for (const invalid of [{}, {...weekly, Senin:[{...weekly.Senin[0], lesson_number:'1'}]}, {...weekly, Senin:[{...weekly.Senin[1], lesson_number:2}]}, {...weekly, Senin:[weekly.Senin[0], {...weekly.Senin[0],start:'08:00',end:'09:00'}]}]) assert.equal((await save(invalid, multipart)).status, 400);
      assert.equal((await save(weekly, multipart, 'Guru')).status, 403);
      assert.equal((await save(weekly, multipart, '')).status, 401);
      assert.equal(writes, before);
      assert.equal((await save(null, multipart)).status, 200);
      assert.equal((await (await fetch(url + '/public')).json()).data.weekly_schedule, null);
    }
    const body = new FormData(); body.append('weekly_schedule', '{');
    const before = writes;
    assert.equal((await fetch(url, {method:'PUT',headers:{role:'Admin'},body})).status,400);
    assert.equal(writes,before);
  } finally { server.closeAllConnections(); await new Promise(resolve => server.close(resolve)); }
});
