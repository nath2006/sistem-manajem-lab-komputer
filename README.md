# Sistem Manajemen IT dan Penggunaan Lab

Sistem Manajemen IT dan Penggunaan Lab adalah aplikasi web untuk mengurus laboratorium komputer dan aset IT sekolah. Guru mengajukan pemakaian lab, pengelola mencatat perangkat dan memeriksa kondisinya, sedangkan teknisi menangani laporan masalah dan mencatat perbaikan.

Tujuannya agar sekolah bisa mengetahui perangkat yang tersedia, kondisi barang, jadwal penggunaan lab, dan siapa yang menangani masalah. Catatan inventaris, pengajuan jadwal, serta riwayat penanganan dapat dilihat dalam satu aplikasi, dengan akses yang dibedakan untuk lima peran pengguna.

Aplikasi memakai React 19 dan Vite di frontend, Express 5 di backend, serta MySQL untuk menyimpan data.

Klien Android memakai backend yang sama. Lihat [panduan setup mobile Flutter](mobile/SETUP.md).

[Fitur dan peran](#fitur-dan-lima-peran) · [Cara kerja](#cara-kerja) · [Menjalankan lokal](#development-lokal) · [Production server](#production-server) · [Pengujian](#struktur-dan-pengujian) · [API](#dokumentasi-api) · [Diagram](#diagram-sistem) · [Keamanan](#keamanan-dan-batas-operasional)

## Fitur dan lima peran

Fitur yang tersedia mengikuti peran pengguna, bukan berarti semua akun bisa mengubah semua data.

- **Inventaris dan kondisi perangkat.** Catat perangkat pembelajaran di lab dan aset Operasional sekolah, seperti printer, proyektor, serta perangkat jaringan. Dashboard merangkum aset, kondisi perangkat, dan perkembangan tiket.
- **Penambahan banyak unit.** Admin dapat menambahkan beberapa aset Operasional sekaligus. Setiap unit tetap memiliki nomor inventaris dan riwayat perbaikan sendiri.
- **Label QR.** Terbitkan QR sesuai kewenangan, buka informasi aset dari hasil pindai, lalu cetak ulang label dengan nama dan logo sekolah tanpa mengganti identitas aset.
- **Laporan inventaris.** Admin dan Teknisi dapat mengekspor daftar aset sekolah atau perangkat lab ke Excel dan PDF sesuai filter dan pencarian.
- **Pemeriksaan, perbaikan, dan Bantuan.** Catat temuan serta hasil perbaikan. Pengguna dapat melaporkan masalah melalui tiket dan mengikuti penanganannya lewat status serta komentar.
- **Pemakaian lab.** Guru mengajukan jadwal, pengelola meninjaunya, dan Guru melihat hasil pengajuan. Sistem memeriksa bentrok waktu sebelum persetujuan.
- **Informasi sekolah.** Bagikan pengumuman dan lampiran, sesuaikan nama, logo, warna sekolah, serta jam pelajaran melalui akun yang berwenang.
- **Status pengguna.** Lihat status Online dan Offline yang diperbarui otomatis tanpa memuat ulang daftar.

Panduan awal menjelaskan menu yang tersedia bagi setiap pengguna. Panduan otomatis muncul sekali per akun dan statusnya disimpan di database. Untuk mengulangnya, pilih **Panduan awal** dari menu profil.

| Peran | Tanggung jawab dan batas |
| --- | --- |
| **Admin** | Mengelola akun, lab, aset, pengumuman, jadwal, pengaturan, log aktivitas, penugasan tiket, dan kebijakan SLA. |
| **Koordinator Lab** | Mengelola lab dan pengumuman serta mengatur penanggung jawab tiket sekolah. Dapat melihat aset tetapi tidak mengubahnya. |
| **Kepala Lab** | Mengelola perangkat Pembelajaran dan QR pada lab yang dipimpin serta meninjau pengajuan jadwal. Dapat melihat tiket sendiri dan tiket terkait aset labnya. |
| **Teknisi** | Memeriksa perangkat, mencatat perbaikan, dan melihat antrean tiket. Dapat mengambil tiket yang belum ditugaskan dan mengerjakan tiket miliknya. |
| **Guru** | Melihat jadwal, mengajukan pemakaian lab, memeriksa hasil pengajuan, serta membuat dan mengikuti tiket sendiri. |

Semua pengguna yang sudah login dapat melihat inventaris dan data pengadaan serta mencetak label QR yang sudah diterbitkan. Koordinator, Teknisi, dan Guru tidak dapat mengubah aset. Pengunjung tanpa login hanya dapat membaca informasi QR dan pengumuman publik.

## Cara kerja

Alur sehari-harinya terbagi menjadi tiga bagian:

1. **Mencatat barang.** Admin menyiapkan data lab dan aset. Kepala Lab mengelola perangkat Pembelajaran di lab yang dipimpinnya. Setelah QR diterbitkan, pengguna yang login dapat mencetak labelnya.
2. **Menangani masalah.** Pengguna membuat tiket Bantuan. Pengelola mengatur penugasan, teknisi mencatat penanganan, lalu hasilnya diverifikasi sesuai izin. Pemeriksaan perangkat dan catatan perbaikan tetap disimpan terpisah dari tiket.
3. **Menggunakan lab.** Guru mengajukan tanggal dan slot pelajaran. Admin atau Kepala Lab yang berwenang meninjau pengajuan; jadwal yang disetujui tampil pada jadwal lab.

Rincian berikut menjelaskan batas dan perilaku yang perlu diketahui sebelum memakai fitur tersebut.

### Inventaris dan label QR

Perangkat untuk pembelajaran dikelola melalui **Kelola Data Perangkat** dan terhubung dengan labnya. Menu **Aset IT Sekolah** digunakan untuk perangkat Operasional. Tahun pengadaan, sumber dana, dan harga beli boleh dikosongkan jika belum diketahui.

Saat Admin menambah aset Operasional, isi **Jumlah unit** untuk memasukkan sampai 100 unit dalam satu proses. Jika jumlahnya lebih dari satu, isi awalan nomor inventaris. Contohnya awalan `MOUSE` untuk tiga unit menghasilkan `MOUSE-001`, `MOUSE-002`, dan `MOUSE-003`. Gunakan awalan lain bila nomor tersebut sudah terpakai. Harga beli yang diisi berlaku **per unit**, bukan total seluruh barang.

Setiap unit tetap mempunyai catatan, kondisi, dan riwayat sendiri. QR juga diterbitkan terpisah melalui tindakan penerbitan yang sudah tersedia. Jumlah hanya mempersingkat pengisian formulir dan tidak menggabungkan aset lama. Jika satu nomor inventaris bentrok atau penyimpanan gagal, seluruh penambahan pada proses tersebut dibatalkan agar tidak ada hasil setengah tersimpan.

Label QR mengikuti nama instansi dan logo pada **Pengaturan Sistem**, disertai nama **Sistem Manajemen IT dan Penggunaan Lab**. Logo diletakkan di luar kode agar QR tetap mudah dipindai. Jika logo belum diatur, label menggunakan teks tanpa logo; jika logo yang sudah diatur gagal dimuat, perbaiki sumber logo lalu coba cetak kembali. Mencetak ulang tidak mengubah identitas aset.

### Ekspor inventaris

Pada daftar aset sekolah dan perangkat lab, **Admin dan Teknisi** dapat membuka **Ekspor** lalu memilih **Excel (.xlsx)** atau **PDF (.pdf)**. Hak ekspor diperiksa kembali oleh server, bukan hanya dengan menyembunyikan tombol. Kepala Lab, Koordinator Lab, dan Guru tidak memiliki hak ekspor. Kepala Lab tetap dapat mengelola perangkat lab sesuai kewenangannya.

Berkas berisi seluruh hasil filter dan pencarian, bukan hanya halaman tabel yang sedang terbuka. Satu proses ekspor dibatasi 5.000 unit; gunakan filter untuk membagi laporan yang lebih besar. Data pengadaan yang belum diketahui ditampilkan sebagai `-`, sedangkan harga beli tetap dicatat per unit. Jika pilihan data berubah sebelum ekspor selesai, muat ulang daftar dan coba kembali.

### Status Online dan Offline

Status **Online** berarti setidaknya satu koneksi aplikasi pengguna masih aktif. Menutup satu tab tidak membuat pengguna Offline jika tab lain masih terhubung. Status berubah ketika koneksi terakhir ditutup; koneksi yang putus mendadak diperiksa melalui heartbeat dan batas waktu sekitar satu menit. Saat sambungan status belum tersedia, tampilan tidak menganggap semua pengguna Offline. Status ini dikelola otomatis dan tidak dapat diubah dari formulir edit pengguna.

Presence berjalan pada satu proses backend dan tidak mengubah skema database. Jika aplikasi dijalankan pada beberapa instance backend, diperlukan penyimpanan presence bersama agar status antarmesin tetap konsisten. Contoh systemd di panduan ini menjalankan satu instance.

### Masalah perangkat dan jadwal lab

Saat perangkat bermasalah, pengelola dapat mencatat temuan dan teknisi menambahkan hasil perbaikan. Tiket di menu Bantuan membantu pengguna mengikuti penanganan masalah. Aset boleh dikaitkan ke tiket, tetapi tidak wajib.

Untuk pemakaian lab, Guru mengajukan waktu yang diinginkan. Admin atau Kepala Lab meninjau pengajuan dan sistem memeriksa bentrok jadwal sebelum menyetujuinya.

## Development lokal

Urutannya: tentukan apakah instalasi baru atau sudah ada, pasang dependensi, periksa konfigurasi, siapkan database sesuai kondisi instalasi, lalu jalankan backend dan frontend di dua terminal. Jangan langsung menjalankan contoh inisialisasi database pada instalasi yang sudah dipakai.

Panduan ini untuk mengubah dan mencoba kode, bukan menjalankan layanan publik. Gunakan **Node.js >=24**, npm, dan **MySQL 8**. Perintah shell memakai Bash: Windows dapat memakai Git Bash atau WSL. Pasang MySQL Server beserta kliennya terlebih dahulu, aktifkan layanan, dan pastikan `node --version`, `npm --version`, serta `mysql --version` berhasil. Pada Git Bash, tambahkan folder `bin` instalasi MySQL ke PATH; pada WSL, gunakan alamat server MySQL yang benar untuk lingkungan tersebut.

### 1. Pilih instalasi yang sesuai

- **Instalasi sudah ada:** pertahankan database aktif, `backend/.env`, dan konfigurasi frontend. **Lewati seluruh langkah CREATE, import baseline, dan pembuatan Admin.** Jangan mengganti target ke contoh database di bawah. Jika ada kekurangan skema, pengelola harus meninjau metadata, backup, dan perubahan yang diperlukan pada target yang sudah disetujui.
- **Instalasi baru:** gunakan database baru yang kosong dan terpisah, misalnya `itlab_dev_baru`. Ikuti [inisialisasi database baru](#inisialisasi-database-baru) sebelum menjalankan backend. Jangan menjalankan seeder review.

### 2. Pasang dependensi dan konfigurasi

Dari folder utama source yang sudah tersedia, yaitu folder yang berisi `README.md`, `package.json`, `backend/`, dan `frontend/`:

```sh
npm ci
npm --prefix backend ci
npm --prefix frontend ci
# Hanya untuk instalasi BARU; jangan menimpa .env yang sudah ada
cp -n backend/.env.example backend/.env
```

Edit `backend/.env` secara lokal. Template `.env.example` tidak berisi kredensial nyata. Untuk instalasi baru, isi:

```dotenv
DB_HOST=127.0.0.1
DB_PORT=3306
DB_USER=itlab_dev_app
DB_PASSWORD=<SANDI_KUAT_UNIK_DATABASE_DEV>
DB_NAME=itlab_dev_baru
DATABASE_URL="mysql://itlab_dev_app:<SANDI_URL_ENCODED>@127.0.0.1:3306/itlab_dev_baru"
PORT=5000
NODE_ENV=development
JWT_SECRET=<RAHASIA_ACAK_PERTAMA>
JWT_REFRESH_SECRET=<RAHASIA_ACAK_KEDUA>
```

`DB_*` untuk mysql2 dan `DATABASE_URL` untuk Prisma harus menunjuk host, akun, dan database **yang sama**. Sandi pada `DB_PASSWORD` adalah nilai asli; hanya sandi di URL yang di-percent-encode. Jangan menyalin placeholder secara harfiah atau memasukkan konfigurasi privat ke Git.

Hanya pada instalasi **baru**, buat dua secret berbeda dengan perintah berikut, lalu simpan hasilnya pada dua variabel JWT. Jangan mengganti secret instalasi berjalan pada setiap deploy karena sesi yang ada akan terputus.

```sh
node -e 'const c=require("node:crypto"); console.log(c.randomBytes(48).toString("hex")); console.log(c.randomBytes(48).toString("hex"))'
```

Buat atau sesuaikan `frontend/.env.local` tanpa menimpa konfigurasi yang masih dipakai:

```dotenv
VITE_BASE_URL=/api
VITE_DEV_PROXY_TARGET=http://127.0.0.1:5000
VITE_ASSET_BASE_URL=http://localhost:5000
```

Vite meneruskan `/api` dan `/uploads` ke backend, sehingga browser tetap memakai origin frontend. Untuk label QR yang dipindai HP, atur `VITE_QR_PUBLIC_ORIGIN=http://<IP-LAN-KOMPUTER>:5174` dan pastikan alamat itu dapat dijangkau. `localhost` hanya untuk preview lokal yang dipilih secara eksplisit, bukan label yang ditempel pada aset.

### 3. Generate client dan jalankan

Setelah database siap, jalankan dari root:

```sh
(cd backend && npx --no-install prisma generate)
```

Perintah tersebut memakai Prisma **6 dari lockfile**, bukan memasang Prisma terbaru. `prisma generate` hanya menghasilkan client; **tidak membuat tabel**. Jangan memakai `db push` atau `migrate dev` sebagai pengganti prosedur skema production.

Buka dua terminal dari root (jangan membuat proses kedua jika layanan sudah berjalan):

```sh
# Terminal 1
cd backend
npm start
```

```sh
# Terminal 2
cd frontend
npm run dev
```

Buka `http://localhost:5174` setelah kedua terminal menampilkan bahwa layanan sudah berjalan. Biarkan kedua terminal terbuka; gunakan `Ctrl+C` pada masing-masing terminal untuk menghentikan layanan development. Backend memakai `PORT=5000`. Untuk akses HP satu jaringan, buka `http://<IP-LAN-KOMPUTER>:5174`, bukan localhost HP. Izinkan akses LAN seperlunya; jangan membuka MySQL ke internet. Lanjutkan [smoke check](#pemeriksaan-setelah-menjalankan).

## Production server

Bagian ini adalah **contoh deployment Ubuntu 24.04, Nginx, systemd, MySQL 8, dan Node.js >=24 yang dipasang secara global**. OS server sebenarnya belum ditentukan; sesuaikan perintah bila berbeda. Semua perintah administrasi di sini untuk operator yang berwenang, bukan pekerjaan otomatis saat mengedit README.

### 1. Siapkan server dan jalur aplikasi

Pastikan DNS domain sekolah menunjuk ke server. Contoh lokasi source adalah `/srv/itlab`; sediakan rilis source yang sudah ditinjau di sana dengan pemilik operator yang menjalankan build. Jangan menyalin `.env` atau dump privat ke repository.

```sh
sudo apt update
sudo apt install mysql-server mysql-client nginx curl ca-certificates
sudo systemctl enable --now mysql nginx
```

Jika Node.js yang sesuai belum tersedia, contoh berikut memakai distribusi NodeSource untuk Node 24. Unduh dan periksa skrip pemasang sebelum menjalankannya sebagai administrator. Langkah ini memasang paket sistem dan hanya untuk operator server:

```sh
curl -fsSL https://deb.nodesource.com/setup_24.x -o "$HOME/nodesource_setup.sh"
less "$HOME/nodesource_setup.sh"
sudo bash "$HOME/nodesource_setup.sh"
sudo apt install nodejs
node --version
npm --version
mysql --version
command -v node
```

Verifikasi MySQL versi 8. Buat user layanan non-root khusus, misalnya `itlab`, tanpa login interaktif. Berikan akses baca source dan tulis hanya ke direktori yang diperlukan, terutama `/srv/itlab/backend/uploads`; jangan gunakan `chmod 777`. Operator/build user dapat memiliki hak berbeda dari user runtime.

Contoh pembuatan user layanan bila belum ada:

```sh
id itlab >/dev/null 2>&1 || sudo useradd --system --user-group --create-home --home-dir /var/lib/itlab --shell /usr/sbin/nologin itlab
sudo install -d -o itlab -g itlab -m 0750 /srv/itlab/backend/uploads
```

Pastikan user `itlab` dapat membaca source backend dan dependensinya. Nginx juga harus bisa melewati direktori induk dan membaca `frontend/dist`; folder publik umumnya memakai mode `755` dan berkasnya `644`. Jangan menerapkan izin publik tersebut ke `.env` atau seluruh direktori backend.

### 2. Siapkan database dan konfigurasi production

- **Server sudah terpasang:** pertahankan target database dan `.env` yang digunakan proses aktif. Jangan menjalankan baseline atau membuat akun awal lagi.
- **Pindah dari instalasi lama:** operator memulihkan backup tepercaya ke target yang telah disetujui, memverifikasi hasil restore dan metadata, lalu hanya menerapkan perubahan skema yang masih diperlukan. Jangan mengimpor baseline di atas hasil restore atau memakai dump arsip repository.
- **Benar-benar baru:** gunakan contoh target `itlab_prod_baru` dan akun `itlab_prod_app`, berbeda dari development. Ikuti [inisialisasi database baru](#inisialisasi-database-baru), termasuk skema fitur dan Admin awal.

Untuk instalasi baru saja, salin `backend/.env.example` ke `backend/.env` tanpa menimpa file lama. Isi dengan bentuk konfigurasi development di atas, tetapi gunakan akun/target production, `NODE_ENV=production`, `PORT=5000`, dan dua secret production baru. Lindungi file dengan pemilik operator/build user, grup `itlab`, dan mode `640`; operator tetap bisa menjalankan generate Prisma, sedangkan user layanan mendapat akses baca. Jangan mencetak isinya ke log. Akun runtime hanya mendapat `SELECT, INSERT, UPDATE, DELETE`; jalankan DDL memakai sesi administrator MySQL terpisah, bukan kredensial aplikasi.

Setelah file konfigurasi selesai dibuat, contoh pengaturan izinnya:

```sh
sudo chown "$(id -un):itlab" /srv/itlab/backend/.env
sudo chmod 640 /srv/itlab/backend/.env
```

### 3. Build frontend untuk domain sebenarnya

Sebelum build, buat atau sesuaikan `frontend/.env.production`:

```dotenv
VITE_BASE_URL=/api
VITE_ASSET_BASE_URL=https://itlab.sekolah.example
VITE_QR_PUBLIC_ORIGIN=https://itlab.sekolah.example
```

**Ganti domain contoh dengan domain HTTPS sekolah yang sebenarnya sebelum build.** Periksa juga `.env.local` dan environment build agar tidak menimpa nilai production. Variabel `VITE_*` masuk ke berkas browser dan tidak boleh berisi secret. Jalankan sebagai operator/build user dari `/srv/itlab`:

```sh
npm ci
npm --prefix backend ci
npm --prefix frontend ci
(cd backend && npx --no-install prisma generate)
npm --prefix frontend run build
```

Hasil statis ada di `frontend/dist`. Production **tidak** memakai `vite dev` atau `vite preview`.

### 4. Jalankan backend dengan systemd

Gunakan hasil absolut `command -v node` dari instalasi global. Contoh `/usr/bin/node` di bawah harus diganti jika hasilnya berbeda; jangan mengasumsikan path NVM milik user lain. Buat `/etc/systemd/system/itlab.service`:

```ini
[Unit]
Description=Sistem Manajemen IT dan Penggunaan Lab
After=network.target mysql.service

[Service]
Type=simple
User=itlab
Group=itlab
WorkingDirectory=/srv/itlab/backend
EnvironmentFile=/srv/itlab/backend/.env
ExecStart=/usr/bin/node /srv/itlab/backend/index.js
Restart=on-failure
UMask=0027

[Install]
WantedBy=multi-user.target
```

Setelah skema dan konfigurasi diverifikasi:

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now itlab
sudo systemctl status itlab --no-pager
```

Backend saat ini bind ke **`0.0.0.0`**, bukan hanya localhost. Firewall host dan firewall penyedia server harus memblokir akses internet ke **5000 dan 3306**. Izinkan 80/443 serta **port SSH yang benar-benar digunakan** sebelum mengaktifkan firewall agar tidak terkunci keluar. Nginx tetap mengakses backend melalui loopback.

### 5. Nginx dan HTTPS

Buat site `/etc/nginx/sites-available/itlab` untuk domain sebenarnya. Contoh blok HTTP awal berikut dipakai untuk penerbitan sertifikat, bukan untuk login production:

```nginx
server {
    listen 80;
    server_name itlab.sekolah.example;
    root /srv/itlab/frontend/dist;
    index index.html;
    client_max_body_size 20m;

    location /api {
        proxy_pass http://127.0.0.1:5000;
        proxy_http_version 1.1;
        proxy_buffering off;
        proxy_read_timeout 75s;
        proxy_set_header Connection "";
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    location /uploads {
        proxy_pass http://127.0.0.1:5000;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    location / {
        try_files $uri $uri/ /index.html;
    }
}
```

Untuk site baru, buat tautan berikut satu kali. Jika tautan sudah ada, lewati perintah tersebut. Jangan membuat konfigurasi ganda untuk domain yang sudah dikelola site lain:

```sh
sudo ln -s /etc/nginx/sites-available/itlab /etc/nginx/sites-enabled/itlab
```

Periksa konfigurasi sebelum memuat ulang Nginx:

```sh
sudo nginx -t
sudo systemctl reload nginx
sudo apt install certbot python3-certbot-nginx
sudo certbot --nginx -d itlab.sekolah.example
sudo certbot renew --dry-run
```

Ganti domain pada konfigurasi **dan** perintah Certbot. DNS serta port 80/443 harus dapat dijangkau untuk validasi sertifikat. Aktifkan redirect HTTP ke HTTPS dan pastikan HTTPS berfungsi **sebelum login**; cookie refresh production menggunakan atribut Secure. `proxy_pass` sengaja **tanpa trailing slash** agar `/api` dan `/uploads` tetap diteruskan utuh. Batas Nginx 20 MiB memberi ruang multipart untuk batas upload backend 10 MiB; logo tetap dibatasi 2 MiB. SPA fallback memungkinkan tautan halaman React dibuka langsung.

**Catatan sesi login:** kode saat ini belum memiliki alur refresh token yang konsisten antara frontend dan backend. HTTPS tidak memperbaiki masalah tersebut. Access token berlaku satu jam dan pengguna mungkin perlu login kembali setelah kedaluwarsa. Uji perilaku sesi sebelum penggunaan production dan rencanakan perbaikan refresh sebagai perubahan kode terpisah.

### 6. Backup dan pembaruan

Sebelum upgrade, operator membuat backup MySQL dengan akun backup yang disetujui (misalnya `mysqldump --single-transaction --routines --triggers -u <AKUN_BACKUP> -p <DATABASE_TERVERIFIKASI> > <LOKASI_BACKUP_DI_LUAR_REPO>.sql`) dan menyalin `backend/uploads` serta konfigurasi privat ke penyimpanan terlindungi di luar Git. Gunakan snapshot/maintenance yang sesuai agar database dan upload konsisten. Uji restore secara terpisah sebelum mengandalkan backup.

Pasang source rilis yang ditinjau tanpa menghapus `.env` atau upload. Jalankan kembali `npm ci` pada root/backend/frontend, generate Prisma client, dan build frontend. Tinjau perubahan terhadap metadata target, lalu jalankan [migrasi satu perintah](#migrasi-satu-perintah); jangan mengimpor ulang baseline secara manual, menjalankan DDL fresh terpisah, atau membuat ulang Admin. Setelah semua siap, operator menjalankan **satu** `sudo systemctl restart itlab`, memeriksa status/log layanan tanpa membocorkan secret, lalu melakukan smoke check. Nginx hanya perlu reload bila konfigurasinya berubah. Rollback source harus mempertimbangkan kompatibilitas skema dan backup, bukan mereset database secara otomatis.

## Inisialisasi database baru

**Khusus instalasi baru pada database kosong yang telah disetujui. Bukan prosedur upgrade atau perintah untuk database aktif.** Langkah ini dipakai development maupun production; pilih satu target yang benar. DDL MySQL auto-commit. Hentikan bila target atau struktur berbeda dari yang diharapkan.

### Alternatif import SQL lengkap untuk VPS baru

Setelah membuat database kosong dan akun runtime seperti langkah 1, import **`setup-databse.sql`** dari root dengan akun operator MySQL yang memiliki hak DDL/routine sesuai header file:

```sh
mysql --default-character-set=utf8mb4 -u USER_DB -p DATABASE < setup-databse.sql
```

File ini menyediakan seluruh skema terbaru, seed Admin, dan jurnal checksum runner aplikasi. Jika memilih import ini, **lewati langkah 2 dan 3** di bawah: jangan membuat Admin kedua. Kredensial bootstrap tersedia pada `readme-baca-credential.md` lokal, bukan di Git; ganti password dan email placeholder Admin sebelum membuka akses internet. Import hanya mendukung MySQL 8 dan menolak database yang sudah memiliki tabel/view. Kegagalan DDL dapat meninggalkan skema parsial; jangan mengulang import untuk memperbaikinya.

**Tidak perlu menjalankan Prisma migrate** setelah import; tetap jalankan `(cd backend && npx --no-install prisma generate)` untuk menghasilkan client. Verifikasi/adopsi metadata menggunakan `npm run db:migrate -- --database DATABASE` dengan konfigurasi target yang cocok. Untuk database yang sudah berisi data, buat dan uji backup lalu gunakan runner migrasi, bukan file instalasi baru ini. SQL baseline di `backend/prisma/migrations/` dan SQL fitur di `backend/migrations/` tetap diperlukan oleh `loadPlan()`; jangan dihapus.

Langkah berikut adalah alternatif instalasi melalui runner, bukan tambahan setelah import SQL lengkap.

<details>
<summary>1. Buat database kosong dan akun runtime dengan administrator MySQL</summary>

Masuk sebagai administrator MySQL (`mysql -u root -p`, atau `sudo mysql` pada Ubuntu dengan socket authentication). Contoh development:

```sql
CREATE DATABASE `itlab_dev_baru` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'itlab_dev_app'@'127.0.0.1' IDENTIFIED BY '<SANDI_KUAT_UNIK_DEV_GANTI_SEBELUM_EKSEKUSI>';
GRANT SELECT, INSERT, UPDATE, DELETE ON `itlab_dev_baru`.* TO 'itlab_dev_app'@'127.0.0.1';
```

Untuk production baru, gunakan contoh terpisah berikut, **bukan keduanya**:

```sql
CREATE DATABASE `itlab_prod_baru` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'itlab_prod_app'@'127.0.0.1' IDENTIFIED BY '<SANDI_KUAT_UNIK_PROD_GANTI_SEBELUM_EKSEKUSI>';
GRANT SELECT, INSERT, UPDATE, DELETE ON `itlab_prod_baru`.* TO 'itlab_prod_app'@'127.0.0.1';
```

Ganti setiap placeholder dengan sandi kuat unik dan lindungi riwayat sesi administrator. Sesuaikan host akun dengan koneksi lokal MySQL yang disetujui; jangan memberi akses host `%` atau menggunakan root sebagai user aplikasi. Administrator tetap dipakai untuk langkah DDL berikut.

</details>

<details>
<summary>2. Terapkan seluruh skema dengan satu perintah</summary>

Setelah dependensi backend dan konfigurasi target siap, jalankan prosedur [migrasi satu perintah](#migrasi-satu-perintah) di bawah. Database baru harus sudah dibuat dan kosong. Runner membuat baseline lalu seluruh fitur; tidak membuat database, akun Admin, clone, atau seed demo.

</details>

<details>
<summary>3. Buat Admin pertama hanya bila tabel user masih kosong</summary>

Database baru tidak memiliki akun login default. Setelah dependensi backend terpasang, buat hash bcrypt dengan cost 12 melalui Bash; sandi tidak diletakkan pada argumen CLI:

```sh
cd backend
read -rs -p 'Sandi Admin baru: ' ADMIN_PASSWORD; printf '\n'
export ADMIN_PASSWORD
node --input-type=module -e 'import bcrypt from "bcrypt"; if (!process.env.ADMIN_PASSWORD) throw new Error("Sandi kosong"); console.log(await bcrypt.hash(process.env.ADMIN_PASSWORD, 12))'
unset ADMIN_PASSWORD
cd ..
```

Salin hash yang dihasilkan ke `<HASH_BCRYPT>` dalam sesi SQL administrator, bukan sandi aslinya. Isi identitas Admin nyata dan gunakan INSERT berparameter di bawah. Pastikan `SELECT COUNT(*) FROM user;` bernilai 0 sebelum melanjutkan; jangan menimpa akun instalasi lama.

```sql
SET @admin_username = '<USERNAME_ADMIN>';
SET @admin_hash = '<HASH_BCRYPT>';
SET @admin_name = '<NAMA_ADMIN>';
SET @admin_email = '<EMAIL_ADMIN>';
PREPARE initial_admin FROM 'INSERT INTO user (username,password,nama_lengkap,email,role,is_online) VALUES (?,?,?,?,?,FALSE)';
SET @admin_role = 'Admin';
EXECUTE initial_admin USING @admin_username, @admin_hash, @admin_name, @admin_email, @admin_role;
DEALLOCATE PREPARE initial_admin;
SELECT user_id, username, role FROM user;
SET @admin_hash = NULL;
```

Hash juga sensitif; jangan commit atau memasukkannya ke tiket/log publik. Tidak perlu seed review atau akun demo. Setelah login Admin, buat akun pengguna melalui fitur aplikasi sesuai perannya.

</details>

## Migrasi satu perintah

Tidak perlu menjalankan file SQL satu per satu. Gunakan perintah di bagian ini untuk menyiapkan seluruh tabel pada database kosong atau memperbarui skema database yang sudah digunakan. Nama database harus disebutkan secara eksplisit agar tidak salah sasaran.

### Urutan update di VPS

1. Siapkan backup database dan upload, lalu pastikan backup dapat dipulihkan. Catat database yang benar-benar digunakan backend.
2. Masuk maintenance dan hentikan penulisan aplikasi. Siapkan source versi baru serta dependensinya tanpa menimpa `.env` dan folder upload.
3. Dari folder utama proyek, jalankan `npm run db:migrate -- --database NAMA_DATABASE_TERVERIFIKASI` menggunakan akun operator yang memiliki izin perubahan skema.
4. Setelah migrasi berhasil, jalankan Prisma generate dan build frontend sesuai panduan production, kemudian aktifkan backend versi baru. Jangan mengaktifkan backend baru sebelum migrasi selesai: pengaturan jadwal membutuhkan kolom `weekly_schedule`.
5. Periksa login, Pengaturan Sistem, serta pengajuan dan tampilan jadwal. Buka kembali akses pengguna setelah pemeriksaan berhasil.

Jika migrasi gagal, jangan lanjut restart ke versi baru atau menghapus jurnal migrasi. Ikuti penjelasan pemulihan di bawah. Menjalankan perintah yang sama kembali akan memeriksa langkah yang sudah berhasil, bukan mengosongkan database.

Runner runtime: `backend/migrate.js`. QR diverifikasi melalui kolom nullable `qr_public_id` dan indeks unik `uq_perangkat_qr_public_id`; tidak ada backfill identitas. Urutan sumber SQL yang ditinjau (bukan perintah SOURCE manual):

1. `backend/prisma/migrations/20250817184415_init/migration.sql`
2. `backend/migrations/20261102_school_settings_activity_logs.sql`
3. `backend/migrations/20261103_service_tickets.sql`
4. `backend/migrations/20261114_school_assets.sql`
5. `backend/migrations/20261115_asset_qr.sql`
6. `backend/migrations/20261116_onboarding.sql`
7. `backend/migrations/20261130_weekly_schedule.sql`

Dari root proyek (atau `npm --prefix backend run db:migrate -- --database NAMA_DATABASE_TERVERIFIKASI`):

```sh
npm run db:migrate -- --database NAMA_DATABASE_TERVERIFIKASI
```

Ganti placeholder dengan **nama persis database konfigurasi yang sudah disetujui**, bukan contoh target baru untuk instalasi lama. Perintah ini menyatakan persetujuan operator untuk DDL pada target itu. Sebelumnya: verifikasi database proses backend yang benar-benar melayani aplikasi, backup dan uji restore, hentikan penulisan aplikasi selama maintenance, serta pasang dependensi backend. Runner membaca `backend/.env` dengan environment proses sebagai prioritas; `DB_NAME`, target `DATABASE_URL` bila ada, dan `SELECT DATABASE()` harus cocok. Runner tidak mengubah `.env`, tidak membuat/mengganti database, tidak otomatis berjalan saat startup.

Gunakan kredensial operator migrasi yang disetujui melalui environment proses sementara (`DB_USER`/`DB_PASSWORD`), bukan argumen CLI atau perubahan akun runtime. Hak yang diperlukan pada target: SELECT/INSERT/UPDATE untuk jurnal/default, CREATE/ALTER/INDEX/REFERENCES untuk DDL. Akun runtime tetap cukup CRUD. Jangan mencetak sandi/URL koneksi. Runner mendukung **MySQL 8**, bukan MariaDB.

- **Instalasi baru:** pada database kosong yang sudah dibuat, satu perintah membuat baseline Prisma dan seluruh fitur terdaftar: settings/audit, tiket, aset, QR, onboarding, serta `school_settings.weekly_schedule` JSON nullable. NULL mempertahankan fallback jadwal lama. Pembuatan database/akun runtime dan Admin pertama tetap langkah provisioning terpisah, bukan migrasi atau seed otomatis.
- **Update instalasi lama:** gunakan perintah yang sama pada database lama. Baseline yang sudah lengkap diverifikasi, tidak diimpor ulang; struktur parsial/tidak kompatibel ditolak. Kolom/indeks fitur yang sudah cocok diadopsi setelah pemeriksaan metadata; hanya langkah yang belum ada diterapkan. Settings dan kebijakan SLA default hanya di-INSERT IGNORE; data/kustomisasi lama tidak ditimpa. Tidak ada reset, DROP, TRUNCATE, backfill QR, atau reset onboarding.
- **Rerun:** jurnal `_app_schema_migrations` menyimpan checksum, status `running`/`applied`, dan waktu selesai. Migrasi selesai diverifikasi lalu dilewati. Named lock mencegah dua runner bersamaan; tidak melindungi dari DDL manual, jadi maintenance tetap diperlukan. Checksum berubah/riwayat asing menghentikan proses, bukan ditimpa.
- **Gagal/terputus:** DDL MySQL auto-commit; ini bukan transaksi all-or-nothing. Langkah yang berhasil tetap ada, migrasi belum selesai tetap `running`. Simpan backup, periksa schema/jurnal serta error code, perbaiki penyebab dengan SQL yang ditinjau, lalu ulangi perintah yang sama. Runner memeriksa setiap postcondition sebelum menandai selesai dan dapat melanjutkan langkah additive yang cocok. Kolom bertipe salah, indeks berbeda, baseline parsial tanpa jurnal, atau FK bermasalah harus diperbaiki operator; jangan menghapus jurnal atau menandai selesai secara manual.

**SQL review tetap dibatasi.** `20261114_school_assets.sql` dan `20261115_asset_qr.sql` tidak di-SOURCE dan guard allowlist review tidak dihapus. Runner memiliki rencana production eksplisit yang terbatas: melonggarkan `perangkat.lab_id` signed INT menjadi nullable, menambah kolom aset/QR serta indeks unik, dan onboarding nullable dengan verifikasi tipe/default/nullability/indeks/FK. `20261116_onboarding_instructions.sql` adalah instruksi operator, bukan migrasi executable. File SQL baru yang belum didukung ditolak, bukan dieksekusi sembarang. Jangan menjalankan helper clone review untuk upgrade production.

Jurnal ini terpisah dari `_prisma_migrations`; **jangan mencampur `prisma migrate deploy`, `db push`, reset, atau import manual baseline** tanpa rekonsiliasi riwayat oleh operator. `prisma generate` tetap aman untuk menghasilkan client dan bukan migrasi. Update memakai perintah di atas sebelum satu restart backend yang disetujui; tidak membuat Admin lagi. Alternatif lebih sederhana tetap SQL manual yang ditinjau, tetapi tidak menyediakan jurnal/rerun terpadu.

Verifikasi offline runner: `node --test test/backend/migrations.test.mjs`. Pengujian ini tidak mengakses database aktif dan bukan bukti DDL production sudah dijalankan.

## Pemeriksaan setelah menjalankan

### Mengatur pelajaran dan istirahat

Setelah migrasi dan backend terbaru aktif, login sebagai **Admin**, lalu buka **Pengaturan Sistem**. Tidak ada menu tambahan untuk jadwal mingguan.

1. Aktifkan **Atur pelajaran dan istirahat per hari**.
2. Pada hari yang ingin diatur, klik **Tambah interval**, pilih jenis **Pelajaran** atau **Istirahat (tidak tersedia)**, lalu isi **Mulai** dan **Selesai**.
3. Tambahkan satu interval untuk setiap jam pelajaran dan setiap waktu istirahat. Jumlah serta durasinya boleh berbeda antara Senin sampai Jumat.
4. Hapus baris yang tidak diperlukan, lalu simpan pengaturan. Saat pertama diaktifkan, semua hari masih kosong; isi hari operasional sebelum menyimpan karena **hari kosong berarti tidak tersedia untuk pemesanan**.

Contoh sebagian susunan pelajaran, bukan data yang otomatis dimasukkan ke database:

| Jenis | Mulai | Selesai |
| --- | --- | --- |
| Istirahat | 09:15 | 09:45 |
| Pelajaran | 09:45 | 10:30 |
| Pelajaran | 10:30 | 11:15 |
| Pelajaran | 11:15 | 12:00 |
| Istirahat | 12:00 | 12:45 |

Dengan susunan tersebut, pengajuan **10:30–11:15** valid. Pengajuan **09:45–11:15** juga mengikuti dua pelajaran yang bersebelahan, tetapi pengajuan yang melewati istirahat ditolak dan perlu dipisah. Waktu mulai/selesai harus mengikuti batas pelajaran yang sudah diatur, bukan mengambil sebagian pelajaran. Celah yang tidak diberi interval juga tidak dapat dipesan.

Interval tidak boleh bertumpuk. Jika satu pelajaran selesai pukul **14:05**, pelajaran berikutnya tidak boleh mulai pukul **14:00**. Tidak ada lagi kewajiban semua jam mengikuti kelipatan yang dihitung dari pukul 07:00 saat jadwal mingguan aktif.

Pengajuan diperiksa ulang saat disetujui, sehingga perubahan pengaturan bisa membuat pengajuan yang masih menunggu perlu disesuaikan. Jadwal yang sudah disetujui tetap ditampilkan meskipun berada di luar susunan baru. Untuk kembali ke pola seragam, nonaktifkan pilihan jadwal per hari; aplikasi kembali memakai jam operasional dan durasi pelajaran lama.

### Pemeriksaan layanan

Development:

```sh
curl -i http://127.0.0.1:5000/api/settings
curl -i http://127.0.0.1:5000/api/onboarding
curl -i http://localhost:5174/api/settings
```

Production, setelah HTTPS aktif (ganti domain):

```sh
curl -i https://itlab.sekolah.example/api/settings
curl -i https://itlab.sekolah.example/api/onboarding
```

Settings adalah endpoint publik yang mengembalikan pengaturan/default. Onboarding tanpa token diharapkan **403**, bukan halaman HTML frontend atau login sukses. Ini pemeriksaan rute, bukan endpoint health khusus atau bukti seluruh database sudah benar. Periksa login melalui browser, muat ulang tautan halaman langsung, logo/upload, dan akses sesuai peran. Uji QR dengan HP pada origin sebenarnya; tindakan yang menulis data hanya dilakukan dengan akun dan persetujuan pengujian. Jangan menganggap respons yang dicontohkan sebagai hasil pengujian production.

## Dokumentasi API

Seluruh endpoint, aturan autentikasi, parameter, contoh data, dan respons tersedia di **[openapi.json](openapi.json)**. Impor file tersebut ke aplikasi yang mendukung OpenAPI untuk membaca atau mencoba API.

Tidak ada halaman Swagger UI bawaan. Membuka file spesifikasi tidak berarti semua endpoint dapat digunakan tanpa login.

## Struktur dan pengujian

```text
README.md              Dokumentasi proyek tunggal
openapi.json           Referensi API tunggal
frontend/              UI React dan Vite
backend/               Express, router, controller, service, repository, Prisma/migrasi
shared/                Aturan/helper lintas aplikasi
test/
  run.mjs              Runner terpusat
  frontend/            Tes frontend
  backend/             Tes backend
  shared/              Tes helper bersama
  contracts/           Tes kontrak
```

Setelah dependensi terpasang, jalankan pemeriksaan dari folder utama:

```sh
npm test
npm run test:frontend
npm run test:backend
npm run test:shared
npm run test:contracts
npm run lint
npm run build
```

`npm test` menjalankan seluruh suite melalui `test/run.mjs`. Perintah lainnya berguna saat hanya ingin memeriksa satu bagian. Semua tes, fixture, dan skrip pengujian berada di folder `test/`.

Tes otomatis memeriksa perilaku kode, tetapi tidak menggantikan uji penggunaan dengan akun sebenarnya, database MySQL, kamera, atau printer fisik. Pengujian yang mengubah data membutuhkan persetujuan terpisah dan tidak termasuk langkah instalasi.

## Diagram sistem

Gunakan gambar PNG untuk membaca diagram dan berkas `.drawio` untuk menyuntingnya di diagrams.net. Tabel ini menautkan lima diagram pendamping; diagram ringkas alur pengguna tetap tersedia di bawah.

Diagram mengikuti kode dan deklarasi migrasi, bukan hasil pemeriksaan database yang sedang berjalan. ERD membedakan foreign key dengan relasi logis dan merangkum atribut non-kunci. Activity dan sequence berfokus pada penanganan tiket; class diagram memperlihatkan struktur layanan pengguna dan tiket, termasuk modul berbentuk factory, bukan menganggap semua modul sebagai class. Untuk ERD, gunakan halaman A3 agar teks tetap terbaca. PNG dan draw.io memakai susunan yang sama, tetapi posisi konektor atau font dapat sedikit berbeda saat dibuka di editor.

| Diagram | Isi | Gambar | Sumber yang dapat diedit |
| --- | --- | --- | --- |
| ERD | Struktur data dan hubungan antartabel | [PNG](docs/diagrams/01-erd.png) | [draw.io](docs/diagrams/01-erd.drawio) |
| Use case | Pengguna dan fitur sesuai kewenangannya | [PNG](docs/diagrams/02-use-case.png) | [draw.io](docs/diagrams/02-use-case.drawio) |
| Activity | Urutan kegiatan dan keputusan dalam alur aplikasi | [PNG](docs/diagrams/03-activity.png) | [draw.io](docs/diagrams/03-activity.drawio) |
| Class | Struktur komponen kode dan hubungan tanggung jawabnya | [PNG](docs/diagrams/04-class.png) | [draw.io](docs/diagrams/04-class.drawio) |
| Sequence | Urutan interaksi antarkomponen saat memproses permintaan | [PNG](docs/diagrams/05-sequence.png) | [draw.io](docs/diagrams/05-sequence.drawio) |

## Use Case Diagram

Diagram ini menunjukkan siapa yang menggunakan setiap fitur. Hak akses lebih rinci mengikuti pembagian peran di atas dan pemeriksaan pada backend.

```mermaid
flowchart LR
  A[Admin]
  K[Koordinator Lab]
  H[Kepala Lab]
  T[Teknisi]
  G[Guru]
  P[Pengunjung / pemindai QR]
  subgraph Sistem[Manajemen Lab Komputer]
    U1([Login dan dashboard sesuai peran])
    U2([Kelola akun, pengaturan dan audit])
    U3([Kelola lab dan pengumuman])
    U4([Baca inventaris dan cetak QR terbit])
    U5([Kelola aset dan terbitkan QR sesuai scope])
    U6([Periksa perangkat dan catat temuan])
    U7([Troubleshoot dan catat perbaikan])
    U8([Laporkan dan ikuti tiket sesuai scope])
    U9([Triase dan tugaskan tiket])
    U10([Tangani tiket yang ditugaskan])
    U11([Ajukan dan lihat status jadwal])
    U12([Tinjau pengajuan dan kelola jadwal])
    U13([Baca pengumuman / verifikasi QR publik])
  end
  A & K & H & T & G --> U1
  A --> U2
  A & K --> U3
  A & K & H & T & G --> U4
  A & H --> U5
  A & H --> U6
  A & T --> U7
  A & K & H & T & G --> U8
  A & K --> U9
  T --> U10
  G --> U11
  A & H --> U12
  P --> U13
```

## Activity Diagram

### Aset → QR → cetak ulang

```mermaid
flowchart TD
  S((Mulai)) --> D[Login dan buka detail aset]
  D --> Q{QR sudah terbit?}
  Q -- Tidak --> I{Admin / Kepala Lab berwenang?}
  I -- Tidak --> W[Minta pengelola menerbitkan]
  W --> E((Selesai))
  I -- Ya --> N[Terbitkan eksplisit; simpan UUID stabil]
  N --> C
  Q -- Ya --> C[Atur alamat publik dan 1–24 salinan]
  C --> V{URL valid dan dapat dijangkau?}
  V -- Tidak --> R[Perbaiki URL; localhost hanya preview eksplisit]
  R --> C
  V -- Ya --> B[Buat PDF A4 dan buka viewer]
  B --> F{Popup / pembuatan gagal?}
  F -- Ya --> X[Tampilkan error; lepaskan busy untuk retry]
  X --> C
  F -- Tidak --> L[Cetak ukuran aktual 100 persen]
  L --> U{Cetak lagi?}
  U -- Ya --> C
  U -- Tidak --> E
  L -. Pemindai membuka label .-> P[Verifikasi publik; pengadaan perlu login]
```

QR diterbitkan sekali dan tetap memakai identitas yang sama saat label dicetak ulang. Mengubah data inventaris tidak mengganti QR. Jika aset dihapus, tautan lamanya tidak lagi menemukan data. QR adalah tautan ke catatan inventaris, bukan bukti keaslian atau kepemilikan barang.

Halaman publik menampilkan identitas, spesifikasi, nomor inventaris, kondisi, kategori, penggunaan, dan lokasi aset. Foto, data pengadaan, dan identitas pengguna tidak ditampilkan di halaman publik. Data pengadaan baru diminta setelah pengguna login.

Gunakan alamat sekolah yang dapat dibuka ponsel sebelum mencetak label. Alamat dapat diatur melalui `VITE_QR_PUBLIC_ORIGIN` atau kolom alamat publik. Jangan tempel label yang mengarah ke localhost dan pertahankan domain serta jalur halaman setelah label dipasang.

PDF memakai kertas A4 dengan label 90 × 50 mm dan 10 label per halaman. Pengguna dapat memilih 1 sampai 24 salinan dalam satu proses. PDF tetap tersedia selama penampilnya terbuka dan mencetak ulang tidak mengubah data aset. Kemampuan dialog cetak dan printer fisik perlu diperiksa pada perangkat yang digunakan.

### Tiket layanan dan pengajuan jadwal

Tiket layanan dan pengajuan jadwal berjalan terpisah. Pengguna tidak perlu membuat pengajuan jadwal untuk melaporkan masalah.

```mermaid
flowchart TD
  subgraph Tiket[Pelapor, pengelola dan teknisi]
    TS((Mulai tiket)) --> CR[Pelapor membuat tiket: new]
    CR --> AS[Ditugaskan / diambil teknisi: assigned]
    AS --> IP[Mulai: in_progress]
    AS --> PE[pending dengan alasan]
    IP --> PE
    PE --> IP
    IP --> LF{Temuan impor belum ditangani?}
    LF -- Ya --> RP[Catat perbaikan berhasil di menu Perbaikan]
    RP --> RE[Resolve disertai solusi: resolved]
    LF -- Tidak --> RE
    RE --> VE{Verifikasi pelapor independen / pengelola}
    VE -- Terima --> CL[closed]
    VE -- Perlu penanganan lagi --> RO[Reopen: assigned atau new]
    CL -- Reopen beralasan --> RO
    RO --> AS
    CR -. Batal sesuai izin .-> CA[cancelled]
    CL --> TE((Selesai tiket))
    CA --> TE
  end
  subgraph Jadwal[Guru, sistem dan pengelola]
    JS((Mulai jadwal)) --> AJ[Guru pilih lab, tanggal dan slot pelajaran]
    AJ --> VA{Input dan slot valid?}
    VA -- Tidak --> AJ
    VA -- Ya --> ME[Pengajuan menunggu peninjauan]
    ME --> AP{Admin / Kepala Lab menyetujui?}
    AP -- Tidak --> RJ[Ditolak; Guru melihat status]
    AP -- Ya --> CF{Masih bebas bentrok?}
    CF -- Tidak --> RJ
    CF -- Ya --> SA[Disetujui; tampil pada jadwal]
    RJ --> JE((Selesai jadwal))
    SA --> JE
  end
```

Temuan pemeriksaan tidak otomatis menjadi tiket. Admin, Koordinator, atau Teknisi dapat mengimpornya melalui tindakan yang tersedia tanpa menggandakan temuan yang sama. Tiket hasil impor baru dapat dinyatakan selesai setelah temuan sumbernya ditangani. Menutup tiket tidak menggantikan pencatatan hasil perbaikan.

Tiket dapat ditunda dengan alasan, dilanjutkan, atau dibuka kembali sesuai izin pengguna. Riwayat tetap disimpan. Jika dua pengguna memperbarui tiket yang sama, sistem dapat meminta data dimuat ulang sebelum perubahan berikutnya disimpan.

Prioritas tiket mengikuti dampak dan urgensinya. Target respons dan penyelesaian disimpan saat tiket dibuat. Perhitungan berjalan sepanjang waktu termasuk saat tiket ditunda, dan membuka ulang tiket tidak mereset waktu awal. Contoh target respons dan penyelesaian dalam menit adalah P1 15/240, P2 60/480, P3 240/1440, dan P4 480/4320. Sekolah perlu menentukan target yang sesuai dengan layanannya.

Admin dapat mengaktifkan jadwal mingguan pada Pengaturan Sistem, lalu menambahkan pelajaran dan istirahat dengan jam mulai/selesai bebas untuk Senin–Jumat. Hari kosong ditutup; interval tidak boleh tumpang tindih. Pemesanan harus mengikuti batas pelajaran utuh yang bersebelahan tanpa melewati istirahat atau celah. Pengajuan diperiksa lagi terhadap konfigurasi terbaru ketika disetujui. Jadwal yang sudah disetujui tetap ditampilkan walaupun di luar jam konfigurasi baru. Menonaktifkan jadwal mingguan menyimpan `weekly_schedule = null` dan kembali ke jam sekolah/durasi seragam. Terapkan migrasi sebelum deploy: kolom yang belum ada bukan nilai SQL NULL. Jadwal yang bersebelahan diperbolehkan. Saat menyetujui pengajuan, sistem memeriksa bentrok sekali lagi dan menolak pengajuan jika waktunya sudah terpakai. Guru dapat melihat hasilnya melalui menu status pengajuan.

### Penyusunan jadwal pelajaran

Pada Pengaturan Sekolah, mode **Manual** menyunting satu hari; **Salin jadwal antarhari** menyalin hanya ke hari yang dipilih dengan konfirmasi penggantian. Mode **Otomatis** membuat draf di browser: pilih hari, jam buka/tutup, durasi pelajaran, dan interval istirahat. Blok waktu opsional memungkinkan durasi berbeda (misalnya pagi 45 menit, sore 40 menit); blok harus berurutan tanpa celah dari buka sampai tutup, dan setiap istirahat harus berada utuh dalam satu blok. Rentang yang tidak habis dibagi durasi ditolak tanpa memotong waktu atau mengubah sebagian draf. Penggantian hari berisi jadwal memerlukan konfirmasi; hari lain tetap utuh.

Nomor pelajaran manual adalah bilangan bulat positif aman, unik dalam satu hari; data lama boleh tanpa nomor (ditampilkan `-`). Istirahat tidak memiliki nomor. Tampilan jadwal, pratinjau, dan PDF menggunakan satu tabel Senin–Jumat dengan Waktu dan Jam Pelajaran Ke; perbedaan nomor/batas antarhari ditampilkan pada sel hari terkait. Di layar sempit, tabel digeser secara lokal dengan kedua kolom identitas tetap terlihat.

Pembuatan otomatis dan blok durasi **hanya fitur klien**, bukan endpoint baru atau properti API. Hanya interval hasil akhirnya dikirim sebagai `weekly_schedule` melalui penyimpanan Pengaturan yang sudah ada (`PUT /settings`); perubahan draf tidak disimpan sampai tombol Simpan ditekan. Validasi server menolak nomor duplikat per hari dan nomor pada istirahat. Tidak ada migrasi tambahan untuk nomor pelajaran di dalam JSON yang sudah tersedia.

## Keamanan dan batas operasional

Gunakan aplikasi di jaringan yang aksesnya dikelola sekolah. Sebelum membuka akses dari internet, periksa konfigurasi HTTPS, izin pengguna, upload, dan backup database. File upload yang disajikan sebagai berkas statis tidak otomatis menjadi privat hanya karena menu aplikasinya membutuhkan login.

- Sistem memeriksa data yang masih terkait sebelum menghapus. Riwayat pemeriksaan, temuan, perbaikan, dan tiket tidak ikut dihapus otomatis.
- Kondisi aset dapat berupa Baik, Rusak, Perlu Perbaikan, atau Dalam Perbaikan. Jika masih ada temuan aktif, selesaikan penanganannya sebelum mengganti kondisi secara manual.
- Log aktivitas hanya dapat dibuka Admin. Log membantu penelusuran, tetapi gangguan layanan dapat menyebabkan sebagian catatan tidak tersimpan. Tetapkan kebijakan penyimpanan dan backup sendiri.
- Logo sekolah mendukung gambar raster sampai 2 MiB. Validasi gambar bukan pengganti pemeriksaan malware dan SVG tidak didukung.
- Jangan menaruh sandi, token, konfigurasi privat, atau data pribadi yang tidak diperlukan pada tiket dan lampiran.

Alur Bantuan mengambil beberapa konsep dari GLPI dalam bentuk yang lebih sederhana. Penggunaan Sistem Manajemen IT dan Penggunaan Lab tidak berarti sekolah sudah memenuhi atau memperoleh sertifikasi ISO/IEC 20000-1.

## Catatan arsip dan keamanan repository

Riwayat lama repository pernah memuat konfigurasi privat dan dump data. Menghapus berkas dari versi terbaru tidak menghapus salinannya dari riwayat Git, branch arsip, atau clone yang sudah ada. Jangan menganggap seluruh riwayat aman hanya karena berkas tersebut tidak lagi terlihat pada versi sekarang.

<details>
<summary>Informasi arsip v1</summary>

Baseline pengembangan lama adalah commit `92633b3f1780857afe79c9a341f2a2a979cc8536` dan disimpan pada `archive/v1-92633b3`.

Tag `v1.0.0` mengarah ke snapshot tersanitasi `6cbd6d170f2d9e2cc9af9425d680cf4c14e125c3`. Snapshot ini mempertahankan 123 berkas source asli tanpa konfigurasi privat dan dua dump SQL yang berisi data akun. Karena ada pengecualian tersebut, snapshot arsip bukan salinan tanpa perubahan dari commit baseline dan bukan backup database.

Tag arsip tidak menghapus paparan pada riwayat sebelumnya. Catatan keamanan lama juga mencatat penggantian signing key JWT, bukan pembersihan seluruh riwayat Git. Penulisan README ini tidak melakukan rotasi kunci, reset akun, perubahan database, atau penghapusan riwayat.

</details>
