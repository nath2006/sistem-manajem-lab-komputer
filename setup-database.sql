-- INSTALASI BARU SAJA - MySQL 8, struktur terbaru + seed, bukan dump data.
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

-- BEGIN PLAN baseline
CREATE TABLE `jadwal_lab` (
    `jadwal_id` INTEGER NOT NULL AUTO_INCREMENT,
    `lab_id` INTEGER NOT NULL,
    `guru_id` INTEGER NOT NULL,
    `tanggal` DATE NOT NULL,
    `jam_mulai` TIME(0) NOT NULL,
    `jam_selesai` TIME(0) NOT NULL,
    `kelas` VARCHAR(50) NOT NULL,
    `mata_pelajaran` VARCHAR(100) NOT NULL,
    `kegiatan` VARCHAR(255) NULL,
    `status` ENUM('Terisi', 'Selesai', 'Dibatalkan', 'Berlangsung') NULL DEFAULT 'Terisi',
    `pengajuan_id_asal` INTEGER NULL,

    INDEX `fk_jadwal_guru`(`guru_id`),
    INDEX `fk_jadwal_pengajuan_asal`(`pengajuan_id_asal`),
    UNIQUE INDEX `no_schedule_overlap`(`lab_id`, `tanggal`, `jam_mulai`),
    PRIMARY KEY (`jadwal_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `laboratorium` (
    `lab_id` INTEGER NOT NULL AUTO_INCREMENT,
    `nama_lab` VARCHAR(100) NOT NULL,
    `lokasi` VARCHAR(100) NOT NULL,
    `kapasitas` INTEGER NOT NULL,
    `kepala_lab_id` INTEGER NULL,
    `deskripsi` TEXT NULL,
    `status` ENUM('Tersedia', 'Tidak Tersedia', 'Pemeliharaan') NOT NULL DEFAULT 'Tersedia',
    `jam_buka` TIME(0) NOT NULL DEFAULT '07:00:00',
    `jam_tutup` TIME(0) NOT NULL DEFAULT '16:00:00',
    `foto_lab` VARCHAR(255) NULL,

    INDEX `fk_lab_kepala`(`kepala_lab_id`),
    PRIMARY KEY (`lab_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `laporan` (
    `laporan_id` INTEGER NOT NULL AUTO_INCREMENT,
    `jenis_laporan` ENUM('Pemeriksaan', 'Pengecekan', 'Perbaikan', 'Penggunaan Lab', 'Inventaris Perangkat') NOT NULL,
    `periode_mulai` DATE NULL,
    `periode_selesai` DATE NULL,
    `deskripsi_laporan` TEXT NULL,
    `file_path` VARCHAR(255) NULL,
    `tanggal_dibuat` DATETIME(0) NOT NULL DEFAULT (now()),
    `dibuat_oleh` INTEGER NOT NULL,

    INDEX `fk_laporan_user`(`dibuat_oleh`),
    PRIMARY KEY (`laporan_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `pemeriksaan` (
    `pemeriksaan_id` INTEGER NOT NULL AUTO_INCREMENT,
    `user_id` INTEGER NOT NULL,
    `perangkat_id` INTEGER NOT NULL,
    `tanggal_pemeriksaan` DATETIME(0) NOT NULL DEFAULT (now()),
    `hasil_pemeriksaan` ENUM('Baik', 'Bermasalah') NOT NULL,
    `catatan` TEXT NULL,

    INDEX `fk_pemeriksaan_perangkat`(`perangkat_id`),
    INDEX `fk_pemeriksaan_user`(`user_id`),
    PRIMARY KEY (`pemeriksaan_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `pengajuan_lab` (
    `pengajuan_id` INTEGER NOT NULL AUTO_INCREMENT,
    `lab_id` INTEGER NOT NULL,
    `guru_id` INTEGER NOT NULL,
    `tanggal_pengajuan` DATETIME(0) NOT NULL DEFAULT (now()),
    `tanggal_pakai` DATE NOT NULL,
    `jam_mulai` TIME(0) NOT NULL,
    `jam_selesai` TIME(0) NOT NULL,
    `kelas` VARCHAR(50) NOT NULL,
    `mata_pelajaran` VARCHAR(100) NOT NULL,
    `kegiatan` VARCHAR(255) NOT NULL,
    `status` ENUM('Menunggu', 'Disetujui', 'Ditolak', 'Dibatalkan') NOT NULL DEFAULT 'Menunggu',
    `alasan_penolakan` TEXT NULL,
    `disetujui_oleh` INTEGER NULL,
    `waktu_persetujuan` DATETIME(0) NULL,

    INDEX `fk_pengajuan_disetujui`(`disetujui_oleh`),
    INDEX `fk_pengajuan_guru`(`guru_id`),
    UNIQUE INDEX `prevent_overlapping_requests`(`lab_id`, `tanggal_pakai`, `jam_mulai`),
    PRIMARY KEY (`pengajuan_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `pengecekan` (
    `pengecekan_id` INTEGER NOT NULL AUTO_INCREMENT,
    `user_id` INTEGER NOT NULL,
    `perangkat_id` INTEGER NOT NULL,
    `pemeriksaan_id` INTEGER NULL,
    `tanggal_pengecekan` DATETIME(0) NOT NULL DEFAULT (now()),
    `ditemukan_kerusakan` TEXT NOT NULL,
    `status_pengecekan` ENUM('Baru', 'Sudah Ditangani', 'Menunggu Perbaikan') NOT NULL DEFAULT 'Baru',

    INDEX `fk_pengecekan_pemeriksaan`(`pemeriksaan_id`),
    INDEX `fk_pengecekan_perangkat`(`perangkat_id`),
    INDEX `fk_pengecekan_user`(`user_id`),
    PRIMARY KEY (`pengecekan_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `pengumuman` (
    `id` INTEGER NOT NULL AUTO_INCREMENT,
    `judul` VARCHAR(255) NOT NULL,
    `content` TEXT NOT NULL,
    `file_path` VARCHAR(255) NULL,
    `created_at` TIMESTAMP(0) NULL DEFAULT (now()),
    `updated_at` TIMESTAMP(0) NULL DEFAULT CURRENT_TIMESTAMP(0),
    `created_by` INTEGER NOT NULL,
    `is_active` BOOLEAN NULL DEFAULT true,

    INDEX `fk_pengumuman_user`(`created_by`),
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `perangkat` (
    `perangkat_id` INTEGER NOT NULL AUTO_INCREMENT,
    `nama_perangkat` VARCHAR(100) NOT NULL,
    `spesifikasi` TEXT NULL,
    `status` ENUM('Baik', 'Rusak', 'Perlu Perbaikan', 'Dalam Perbaikan') NOT NULL DEFAULT 'Baik',
    `lab_id` INTEGER NOT NULL,
    `foto_perangkat` VARCHAR(255) NULL,
    `nomor_inventaris` VARCHAR(50) NULL,

    UNIQUE INDEX `nomor_inventaris`(`nomor_inventaris`),
    INDEX `fk_perangkat_lab`(`lab_id`),
    PRIMARY KEY (`perangkat_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `perbaikan` (
    `perbaikan_id` INTEGER NOT NULL AUTO_INCREMENT,
    `pengecekan_id` INTEGER NULL,
    `user_id` INTEGER NOT NULL,
    `perangkat_id_snapshot` INTEGER NULL,
    `tanggal_perbaikan` DATE NOT NULL,
    `tindakan` TEXT NOT NULL,
    `hasil_perbaikan` ENUM('Berhasil', 'Gagal', 'Perlu Penggantian Komponen') NOT NULL,
    `catatan_tambahan` TEXT NULL,
    `tanggal_selesai_perbaikan` DATE NULL,

    INDEX `fk_perbaikan_pengecekan`(`pengecekan_id`),
    INDEX `fk_perbaikan_perangkat_snapshot`(`perangkat_id_snapshot`),
    INDEX `fk_perbaikan_user`(`user_id`),
    PRIMARY KEY (`perbaikan_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE `user` (
    `user_id` INTEGER NOT NULL AUTO_INCREMENT,
    `username` VARCHAR(50) NOT NULL,
    `password` VARCHAR(255) NOT NULL,
    `nama_lengkap` VARCHAR(100) NOT NULL,
    `email` VARCHAR(100) NOT NULL,
    `role` ENUM('Guru', 'Kepala Lab', 'Koordinator Lab', 'Teknisi', 'Admin') NOT NULL,
    `is_online` BOOLEAN NOT NULL DEFAULT false,

    UNIQUE INDEX `username`(`username`),
    UNIQUE INDEX `email`(`email`),
    PRIMARY KEY (`user_id`)
) ENGINE=InnoDB DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

ALTER TABLE `jadwal_lab` ADD CONSTRAINT `fk_jadwal_guru` FOREIGN KEY (`guru_id`) REFERENCES `user`(`user_id`) ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE `jadwal_lab` ADD CONSTRAINT `fk_jadwal_lab` FOREIGN KEY (`lab_id`) REFERENCES `laboratorium`(`lab_id`) ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE `jadwal_lab` ADD CONSTRAINT `fk_jadwal_pengajuan_asal` FOREIGN KEY (`pengajuan_id_asal`) REFERENCES `pengajuan_lab`(`pengajuan_id`) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE `laboratorium` ADD CONSTRAINT `fk_lab_kepala` FOREIGN KEY (`kepala_lab_id`) REFERENCES `user`(`user_id`) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE `laporan` ADD CONSTRAINT `fk_laporan_user` FOREIGN KEY (`dibuat_oleh`) REFERENCES `user`(`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE `pemeriksaan` ADD CONSTRAINT `fk_pemeriksaan_perangkat` FOREIGN KEY (`perangkat_id`) REFERENCES `perangkat`(`perangkat_id`) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE `pemeriksaan` ADD CONSTRAINT `fk_pemeriksaan_user` FOREIGN KEY (`user_id`) REFERENCES `user`(`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE `pengajuan_lab` ADD CONSTRAINT `fk_pengajuan_disetujui` FOREIGN KEY (`disetujui_oleh`) REFERENCES `user`(`user_id`) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE `pengajuan_lab` ADD CONSTRAINT `fk_pengajuan_guru` FOREIGN KEY (`guru_id`) REFERENCES `user`(`user_id`) ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE `pengajuan_lab` ADD CONSTRAINT `fk_pengajuan_lab` FOREIGN KEY (`lab_id`) REFERENCES `laboratorium`(`lab_id`) ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE `pengecekan` ADD CONSTRAINT `fk_pengecekan_pemeriksaan` FOREIGN KEY (`pemeriksaan_id`) REFERENCES `pemeriksaan`(`pemeriksaan_id`) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE `pengecekan` ADD CONSTRAINT `fk_pengecekan_perangkat` FOREIGN KEY (`perangkat_id`) REFERENCES `perangkat`(`perangkat_id`) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE `pengecekan` ADD CONSTRAINT `fk_pengecekan_user` FOREIGN KEY (`user_id`) REFERENCES `user`(`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE `pengumuman` ADD CONSTRAINT `fk_pengumuman_user` FOREIGN KEY (`created_by`) REFERENCES `user`(`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE `perangkat` ADD CONSTRAINT `fk_perangkat_lab` FOREIGN KEY (`lab_id`) REFERENCES `laboratorium`(`lab_id`) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE `perbaikan` ADD CONSTRAINT `fk_perbaikan_pengecekan` FOREIGN KEY (`pengecekan_id`) REFERENCES `pengecekan`(`pengecekan_id`) ON DELETE SET NULL ON UPDATE CASCADE;

ALTER TABLE `perbaikan` ADD CONSTRAINT `fk_perbaikan_perangkat_snapshot` FOREIGN KEY (`perangkat_id_snapshot`) REFERENCES `perangkat`(`perangkat_id`) ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE `perbaikan` ADD CONSTRAINT `fk_perbaikan_user` FOREIGN KEY (`user_id`) REFERENCES `user`(`user_id`) ON DELETE RESTRICT ON UPDATE CASCADE;
-- END PLAN baseline

-- BEGIN PLAN 20261102_school_settings_activity_logs
CREATE TABLE school_settings (
  id TINYINT UNSIGNED NOT NULL PRIMARY KEY,
  school_name VARCHAR(150) NOT NULL DEFAULT 'Sekolah Anda',
  logo_url VARCHAR(2048) NOT NULL DEFAULT '',
  primary_color CHAR(7) NOT NULL DEFAULT '#800000',
  schedule_start CHAR(5) NOT NULL DEFAULT '07:00',
  schedule_end CHAR(5) NOT NULL DEFAULT '17:00',
  lesson_duration SMALLINT UNSIGNED NOT NULL DEFAULT 60,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO school_settings (id) VALUES (1);

CREATE TABLE activity_logs (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NULL,
  username VARCHAR(100) NULL,
  role VARCHAR(50) NULL,
  method VARCHAR(10) NOT NULL,
  path VARCHAR(255) NOT NULL,
  action VARCHAR(20) NOT NULL,
  status_code SMALLINT UNSIGNED NOT NULL,
  duration_ms INT UNSIGNED NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_activity_user_created (user_id, created_at),
  INDEX idx_activity_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- END PLAN 20261102_school_settings_activity_logs

-- BEGIN PLAN 20261103_service_tickets
CREATE TABLE ticket_sla_policies (
 priority VARCHAR(2) PRIMARY KEY,
 response_minutes BIGINT UNSIGNED NOT NULL,
 resolution_minutes BIGINT UNSIGNED NOT NULL
) ENGINE=InnoDB;

INSERT INTO ticket_sla_policies (priority,response_minutes,resolution_minutes) VALUES
 ('P1',15,240),('P2',60,480),('P3',240,1440),('P4',480,4320);

CREATE TABLE service_tickets (
 ticket_id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
 title VARCHAR(200) NOT NULL,
 description TEXT NOT NULL,
 type ENUM('incident','service_request') NOT NULL,
 category ENUM('hardware','software','network','account','other') NOT NULL,
 impact ENUM('high','medium','low') NOT NULL,
 urgency ENUM('high','medium','low') NOT NULL,
 priority ENUM('P1','P2','P3','P4') NOT NULL,
 status ENUM('new','assigned','in_progress','pending','resolved','closed','cancelled') NOT NULL DEFAULT 'new',
 reporter_id INT NOT NULL,
 assignee_id INT NULL,
 perangkat_id INT NULL,
 pengecekan_id INT NULL,
 version INT UNSIGNED NOT NULL DEFAULT 1,
 response_minutes BIGINT UNSIGNED NOT NULL,
 resolution_minutes BIGINT UNSIGNED NOT NULL,
 created_at DATETIME(3) NOT NULL,
 updated_at DATETIME(3) NOT NULL,
 first_response_at DATETIME(3) NULL,
 response_due_at DATETIME(3) NOT NULL,
 resolution_due_at DATETIME(3) NOT NULL,
 resolved_at DATETIME(3) NULL,
 closed_at DATETIME(3) NULL,
 cancelled_at DATETIME(3) NULL,
 escalated_at DATETIME(3) NULL,
 resolution TEXT NULL,
 root_cause TEXT NULL,
 response_breached BOOLEAN NOT NULL DEFAULT FALSE,
 resolution_breached BOOLEAN NOT NULL DEFAULT FALSE,
 UNIQUE KEY uq_ticket_pengecekan (pengecekan_id),
 KEY idx_ticket_reporter (reporter_id),
 KEY idx_ticket_assignee (assignee_id),
 KEY idx_ticket_status_priority (status,priority),
 KEY idx_ticket_device (perangkat_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE ticket_events (
 event_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 ticket_id INT NOT NULL,
 action VARCHAR(32) NOT NULL,
 from_status VARCHAR(20) NULL,
 to_status VARCHAR(20) NULL,
 note TEXT NOT NULL,
 actor_id INT NOT NULL,
 created_at DATETIME(3) NOT NULL,
 KEY idx_ticket_event (ticket_id,event_id),
 CONSTRAINT fk_ticket_event_ticket FOREIGN KEY (ticket_id) REFERENCES service_tickets(ticket_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE ticket_policy_events (
 event_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
 actor_id INT NOT NULL,
 note TEXT NOT NULL,
 policies_json JSON NOT NULL,
 created_at DATETIME(3) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
-- END PLAN 20261103_service_tickets

-- BEGIN PLAN 20261114_school_assets
ALTER TABLE perangkat MODIFY COLUMN lab_id INT NULL;

ALTER TABLE perangkat ADD COLUMN penggunaan ENUM('Pembelajaran','Operasional') NOT NULL DEFAULT 'Pembelajaran';

ALTER TABLE perangkat ADD COLUMN kategori ENUM('Komputer','Laptop','Monitor','Printer','Perangkat Jaringan','Proyektor','Lainnya') NOT NULL DEFAULT 'Lainnya';

ALTER TABLE perangkat ADD COLUMN lokasi VARCHAR(150) NULL;

ALTER TABLE perangkat ADD COLUMN tahun_pengadaan SMALLINT NULL;

ALTER TABLE perangkat ADD COLUMN sumber_dana VARCHAR(150) NULL;

ALTER TABLE perangkat ADD COLUMN harga_beli DECIMAL(15,2) NULL;
-- END PLAN 20261114_school_assets

-- BEGIN PLAN 20261115_asset_qr
ALTER TABLE perangkat ADD COLUMN qr_public_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL;

ALTER TABLE perangkat ADD UNIQUE INDEX uq_perangkat_qr_public_id (qr_public_id);
-- END PLAN 20261115_asset_qr

-- BEGIN PLAN 20261116_onboarding
ALTER TABLE user ADD COLUMN onboarding_seen_at DATETIME NULL DEFAULT NULL;
-- END PLAN 20261116_onboarding

-- BEGIN PLAN 20261130_weekly_schedule
ALTER TABLE school_settings ADD COLUMN weekly_schedule JSON NULL DEFAULT NULL;
-- END PLAN 20261130_weekly_schedule

CREATE TABLE _app_schema_migrations (id VARCHAR(100) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY, checksum CHAR(64) NOT NULL, status ENUM('running','applied') NOT NULL, applied_at DATETIME NULL) ENGINE=InnoDB;
START TRANSACTION;
INSERT INTO `user` (username,password,nama_lengkap,email,role,is_online,onboarding_seen_at)
VALUES ('admin','$2b$12$Bz02obI/sV6JMnqHCkbCEOxOEic0w8XWbMSgq9EIp5rTWSvYx8QQ6','Administrator','admin@example.invalid','Admin',FALSE,NULL);
INSERT INTO _app_schema_migrations (id,checksum,status,applied_at) VALUES
('baseline','0455c68dde4d8083469cc12ca25c957d8898c7bb93596586029e77d9aedbc369','applied',UTC_TIMESTAMP()),
('20261102_school_settings_activity_logs','3687ba3b22c7fb0cc51506fd97cc6305d177521a7a163cbce626253336a171e5','applied',UTC_TIMESTAMP()),
('20261103_service_tickets','b4dd0bf5b70fd386e69c4b9f3dbd289521d1258e42e13ddb33240279849cb426','applied',UTC_TIMESTAMP()),
('20261114_school_assets','b0365f3bed3f16a4d7fda37d74f925c0da03138761327009ef77e74eccf5a444','applied',UTC_TIMESTAMP()),
('20261115_asset_qr','27d5938add58fafd135a64425bb6823c0119a0bd8aacb46c8a50f80ca284bb4c','applied',UTC_TIMESTAMP()),
('20261116_onboarding','aad85dff092d7b017cd03c815c8a9944372b310273a58d9f2cef07193680281d','applied',UTC_TIMESTAMP()),
('20261130_weekly_schedule','c583c8f48b6801e59670f950e752ca6a38658c1249a3f656868b16394b882636','applied',UTC_TIMESTAMP());
COMMIT;
DO RELEASE_LOCK(migration_lock);
SET acquired = 0;
SELECT 'Instalasi selesai. Ganti password admin sebelum akses internet.' AS hasil;
END$$
CALL simlab_fresh_install_v20261202()$$
DELIMITER ;
