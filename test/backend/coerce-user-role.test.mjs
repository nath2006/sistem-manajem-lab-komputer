import test from 'node:test';
import assert from 'node:assert/strict';
import { copyFile, mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import coerceUserRole from '../../backend/utils/coerceUserRole.js';

function checkRoles(coerce) {
  assert.equal(coerce('Kepala Lab'), 'Kepala_Lab');
  assert.equal(coerce('koordinator lab'), 'Koordinator_Lab');
  assert.equal(coerce('Admin'), 'Admin');
  assert.equal(coerce(null), undefined);
  assert.throws(() => coerce('invalid'), { status: 400 });
}

test('coerces roles using the actual generated Prisma client', () => {
  checkRoles(coerceUserRole);
});

test('loads when CommonJS Prisma client has no detectable named $Enums export', async () => {
  const dir = await mkdtemp(join(tmpdir(), 'prisma-role-'));
  try {
    const clientDir = join(dir, 'node_modules', '@prisma', 'client');
    await mkdir(clientDir, { recursive: true });
    await writeFile(join(clientDir, 'index.js'), `module.exports = { $Enums: { user_role: {
      Guru: 'Guru', Kepala_Lab: 'Kepala_Lab', Koordinator_Lab: 'Koordinator_Lab',
      Teknisi: 'Teknisi', Admin: 'Admin'
    } }, Prisma: {} };`);
    const copy = join(dir, 'coerceUserRole.mjs');
    await copyFile(new URL('../../backend/utils/coerceUserRole.js', import.meta.url), copy);
    const client = await import(pathToFileURL(join(clientDir, 'index.js')).href);
    assert.equal(Object.hasOwn(client, '$Enums'), false);
    const { default: coerce } = await import(pathToFileURL(copy).href);
    checkRoles(coerce);
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
});
