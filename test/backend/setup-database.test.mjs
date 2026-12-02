// Offline only: node test/backend/setup-database.test.mjs
// Rebuild intentionally: node test/backend/setup-database.test.mjs --write
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { createRequire } from 'node:module';
import { loadPlan } from '../../backend/migrate.js';
const require = createRequire(new URL('../../backend/package.json', import.meta.url));
const bcrypt = require('bcrypt');
const target = new URL('../../setup-databse.sql', import.meta.url);
const legacyTarget = new URL('../../setup-database.sql', import.meta.url);
const plan = loadPlan();
// Only reviewed fresh-install adaptations: fail on existing tables/seed conflicts;
// pin the baseline engine rather than inheriting a server's default engine.
const fresh = sql => sql.replace(/^CREATE TABLE IF NOT EXISTS /, 'CREATE TABLE ')
  .replace(/^INSERT IGNORE INTO /, 'INSERT INTO ')
  .replace(/\) DEFAULT CHARACTER SET /, ') ENGINE=InnoDB DEFAULT CHARACTER SET ');
const blocks = plan.map(m => `-- BEGIN PLAN ${m.id}\n${m.statements.map(s => fresh(s) + ';').join('\n\n')}\n-- END PLAN ${m.id}`).join('\n\n');
const journal = "CREATE TABLE _app_schema_migrations (id VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, checksum CHAR(64) NOT NULL, status ENUM('running','applied') NOT NULL, applied_at DATETIME NULL) ENGINE=InnoDB;";
const history = plan.map(m => `('${m.id}','${m.checksum}','applied',UTC_TIMESTAMP())`).join(',\n');
function render(hash) {
  return `-- INSTALASI BARU SAJA - MySQL 8, struktur terbaru + seed, bukan dump data.
-- Buat/pilih database KOSONG sendiri (disarankan utf8mb4_unicode_ci).
-- Canonical: setup-databse.sql; setup-database.sql adalah salinan kompatibilitas identik.
-- Dari root repositori: mysql --default-character-set=utf8mb4 -u USER_DB -p DATABASE < setup-databse.sql
-- USER_DB adalah akun MySQL milik operator, bukan akun aplikasi di bawah.
-- GUI: pilih database kosong dan jalankan SELURUH file sebagai script dengan DELIMITER.
-- Tidak membuat/mengganti database. Jangan jalankan potongan isi procedure secara terpisah.
-- Akun bootstrap Admin: lihat readme-baca-credential.md lokal (bukan kredensial MySQL).
-- WAJIB ganti password admin sebelum server dibuka ke internet; email admin@example.invalid
-- adalah placeholder, ganti melalui pengelolaan pengguna. Tidak ada data pribadi disalin.
-- Perlu hak CREATE ROUTINE, EXECUTE, CREATE, ALTER, INDEX, REFERENCES, INSERT, SELECT.
-- Hentikan semua penulis aplikasi selama instalasi. Named lock juga dipakai backend/migrate.js.
-- Guard menolak SETIAP tabel/view yang sudah ada, termasuk schema parsial/journal.
-- Satu CALL melindungi seluruh DDL/DML: SIGNAL menghentikan isi meski GUI lanjut saat error.
-- Procedure helper sengaja tetap ada; tidak ada DROP/reset/overwrite objek atau password.
-- CREATE PROCEDURE hanya menambah helper sebelum guard; tabel/data tidak disentuh jika ditolak.
-- DDL MySQL auto-commit, BUKAN instalasi transaksional: kegagalan dapat meninggalkan schema parsial.
-- Jangan ulangi untuk memperbaiki schema parsial; inspeksi/backup dan lakukan perbaikan terulas.
-- Seed admin + journal ditransaksikan setelah semua DDL sukses. Tidak ada backfill QR.
-- Journal memakai checksum loadPlan() backend/migrate.js, bukan journal Prisma.
-- Setelah import, pemeriksaan/adopsi runtime (konfigurasi target harus cocok):
-- cd backend && npm run db:migrate -- --database DATABASE
-- Runner memverifikasi metadata/checksum/default rows; jangan gunakan prisma migrate deploy
-- untuk baseline ini tanpa prosedur baseline Prisma terpisah yang ditinjau operator.
-- ponytail: snapshot plan saat ini; jalankan tes offline ulang setelah migrasi berubah.

DELIMITER $$
CREATE PROCEDURE simlab_fresh_install_v20261202()
SQL SECURITY INVOKER
BEGIN
  DECLARE migration_lock VARCHAR(64);
  DECLARE acquired INT DEFAULT 0;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    IF acquired = 1 THEN
      DO RELEASE_LOCK(migration_lock);
    END IF;
    RESIGNAL;
  END;
  IF DATABASE() IS NULL OR DATABASE() IN ('mysql','sys','information_schema','performance_schema') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Pilih database aplikasi kosong; tidak ada tabel/data diubah';
  END IF;
  IF VERSION() NOT REGEXP '^8[.]' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Hanya MySQL 8 yang didukung';
  END IF;
  SET migration_lock = CONCAT('simlab:migrate:', LEFT(SHA2(DATABASE(),256),40));
  SELECT GET_LOCK(migration_lock,0) INTO acquired;
  IF acquired IS NULL OR acquired <> 1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Migrasi lain sedang berjalan; instalasi dibatalkan';
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE()) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Database tidak kosong; tidak ada tabel/data diubah';
  END IF;

${blocks}

${journal}
START TRANSACTION;
INSERT INTO \`user\` (username,password,nama_lengkap,email,role,is_online,onboarding_seen_at)
VALUES ('admin','${hash}','Administrator','admin@example.invalid','Admin',FALSE,NULL);
INSERT INTO _app_schema_migrations (id,checksum,status,applied_at) VALUES
${history};
COMMIT;
DO RELEASE_LOCK(migration_lock);
SET acquired = 0;
SELECT 'Instalasi selesai. Ganti password admin sebelum akses internet.' AS hasil;
END$$
CALL simlab_fresh_install_v20261202()$$
DELIMITER ;
`;
}
assert.ok(process.argv.slice(2).every(arg => arg === '--write'), 'Only --write is supported');
if (process.argv.includes('--write')) {
  const hash = await bcrypt.hash('admin', 12);
  assert.equal(await bcrypt.compare('admin', hash), true);
  writeFileSync(target, render(hash));
  writeFileSync(legacyTarget, render(hash));
}
assert.ok(existsSync(target), 'setup-databse.sql fresh-install artifact must exist');
const sql = readFileSync(target, 'utf8').replace(/\r\n/g, '\n');
assert.equal(readFileSync(legacyTarget, 'utf8').replace(/\r\n/g, '\n'), sql, 'Legacy compatibility copy must not drift');
const hashes = sql.match(/\$2[aby]\$12\$[./A-Za-z0-9]{53}/g) || [];
assert.equal(hashes.length, 1, 'Exactly one bcrypt cost-12 seed');
assert.equal(await bcrypt.compare('admin', hashes[0]), true);
assert.equal(await bcrypt.compare('not-admin', hashes[0]), false);
assert.equal(bcrypt.getRounds(hashes[0]), 12);
assert.ok(sql === render(hashes[0]), 'Artifact must match reviewed plan, guard, journal and seed exactly');
assert.doesNotMatch(sql, /CREATE TABLE IF NOT EXISTS|INSERT IGNORE|DROP\s+(?:TABLE|DATABASE|PROCEDURE)|ON DUPLICATE|REPLACE INTO|UPDATE\s+`?user/i);
assert.equal((sql.match(/INSERT INTO `user`/g) || []).length, 1);
assert.ok(sql.indexOf('IF EXISTS (SELECT 1 FROM information_schema.TABLES') < sql.indexOf('CREATE TABLE'));
assert.equal((sql.match(/^CALL /gm) || []).length, 1);
assert.ok(sql.trim().endsWith('CALL simlab_fresh_install_v20261202()$$\nDELIMITER ;'));
const tables = [...sql.matchAll(/CREATE TABLE `?(\w+)`?/g)].map(m => m[1]);
assert.equal(new Set(tables).size, tables.length);
const prisma = readFileSync(new URL('../../backend/prisma/schema.prisma', import.meta.url), 'utf8');
for (const [, model] of prisma.matchAll(/^model (\w+) /gm)) assert.ok(tables.includes(model), `Prisma model ${model}`);
assert.match(sql, /ADD COLUMN weekly_schedule JSON NULL DEFAULT NULL/);
assert.match(sql, /ADD COLUMN onboarding_seen_at DATETIME NULL DEFAULT NULL/);
assert.match(sql, /ADD UNIQUE INDEX uq_perangkat_qr_public_id \(qr_public_id\)/);
assert.match(sql, /CHAR\(36\) CHARACTER SET ascii COLLATE ascii_bin NULL/);
assert.doesNotMatch(sql, /UUID\(|FOREIGN_KEY_CHECKS/);
console.log(`PASS offline: ${tables.length} tables, ${plan.length} migration checksums, ${plan.reduce((n,m) => n+m.statements.length,0)} source statements, one Admin seed; bcrypt cost12 compare=true. No database connection.`);
