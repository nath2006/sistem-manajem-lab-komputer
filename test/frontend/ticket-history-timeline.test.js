import test from 'node:test';
import assert from 'node:assert/strict';
import { renderUI } from './helpers/renderUI.js';

test('ticket history renders distinct decorative milestone icons and preserves event details', async () => {
  const html = await renderUI(`import React from 'react'; import {renderToStaticMarkup} from 'react-dom/server'; import {TicketHistory} from './src/features/Ticketing/Ticketing.jsx'; const actions=['created','assign','start','resolve','close','unknown']; module.exports=renderToStaticMarkup(<TicketHistory events={actions.map((action,i)=>({event_id:i,action,created_at:'2026-11-01T00:00:00Z',actor_name:i?'Teknisi':'',from_status:'new',to_status:'assigned',note:'Catatan '+i}))}/>);`);
  const items = [...html.matchAll(/<li\b[^>]*>([\s\S]*?)<\/li>/g)].map(match => match[1]);
  assert.equal(items.length, 6);
  for (const [i, item] of items.entries()) {
    assert.match(item, /<svg\b[^>]*aria-hidden="true"/);
    assert.match(item, new RegExp(`Catatan ${i}`));
    assert.match(item, /new.*assigned/);
  }
  assert.match(html, /Tiket dibuat/);
  assert.match(html, /Sistem/);
  assert.match(html, /Teknisi/);
  assert.match(html, /unknown/);
  assert.equal(new Set(items.slice(0, 5).map(item => item.match(/<svg[\s\S]*?<\/svg>/)[0])).size, 5);
});
