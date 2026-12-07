# Rencana aplikasi mobile

Dokumen onboarding untuk **aplikasi Flutter/Dart yang direncanakan**, bukan aplikasi yang sudah dibuat atau dapat dijalankan. Belum ada scaffold, perintah setup, atau alamat server mobile yang ditetapkan. Gunakan backend yang ada tanpa mengubah backend; tentukan alamat API yang dapat dijangkau perangkat bersama pengelola instalasi. Jangan menyimpan kredensial atau secret dalam repository.

## Acuan dan cakupan

Mulai dari [README utama](../README.md) untuk alur kerja, lima peran, serta petunjuk backend yang sudah ada. Periksa [pemasangan route](../backend/index.js), route terkait, dan controller/service sebelum mengimplementasikan layar: backend adalah sumber kebenaran izin dan kontrak, bukan tampilan web atau dokumen ini. Hindari membaca atau menyalin file konfigurasi privat.

Rencanakan navigasi sesuai peran, dengan otorisasi tetap diperiksa server:

- **Admin:** pengelolaan akun, lab, aset, jadwal, pengaturan, serta penugasan tiket.
- **Koordinator Lab:** lab dan pengumuman, serta penugasan tiket; aset hanya dilihat.
- **Kepala Lab:** perangkat dan pengajuan pada lab yang berwenang.
- **Teknisi:** pemeriksaan, perbaikan, dan antrean tiket. Membuat perangkat **terblokir**: API hanya mengizinkan Admin dan Kepala Lab ([route perangkat](../backend/router/deviceRoutes.js)).
- **Guru:** jadwal mingguan, pengajuan pemakaian lab dan statusnya, serta tiket sendiri.

Semua peran dapat memakai fitur sesuai izin aktual API; sembunyikan tindakan yang tidak berwenang tetapi tetap tangani respons penolakan server. Tidak ada fitur pengambilan atau pengunggahan foto dalam rencana mobile ini.

## API yang sudah ada

Path berikut relatif terhadap alamat backend yang disepakati; detail payload, validasi, dan batas peran harus dicek di sumber terkait.

| Kebutuhan | Endpoint | Sumber |
| --- | --- | --- |
| Autentikasi | `POST /api/auth/login`, `/api/auth/refresh-token`, `/api/auth/logout` | [authRoutes](../backend/router/authRoutes.js), [middleware](../backend/middleware/authMiddleware.js) |
| Identitas sekolah | `GET /api/settings/public` tanpa login | [settingsRoutes](../backend/router/settingsRoutes.js), [settingsService](../backend/services/settingsService.js) |
| Jadwal mingguan | `GET /api/jadwal-lab?start_date=YYYY-MM-DD&end_date=YYYY-MM-DD` dengan login | [index.js](../backend/index.js), [controller](../backend/controllers/jadwalLabController.js) |
| Pengajuan lab | `POST /api/pengajuan/create`, `POST /api/pengajuan/create-bulk`, `GET /api/pengajuan/status`; bulk masih perlu diverifikasi pada server tujuan | [pengajuanLabRoutes](../backend/router/pengajuanLabRoutes.js) |
| Inventaris | `GET /api/perangkat`, `GET /api/assets`; pembuatan perangkat `POST /api/perangkat/create` terbatas | [deviceRoutes](../backend/router/deviceRoutes.js), [assetRoutes](../backend/router/assetRoutes.js) |
| Tiket | `GET`/`POST /api/tickets`, `GET /api/tickets/:id`, `POST /api/tickets/:id/actions` | [ticketRoutes](../backend/router/ticketRoutes.js), [ticketService](../backend/services/ticketService.js) |
| Pemeriksaan dan perbaikan | `GET /api/pengecekan`, `GET /api/perbaikan` dan operasi tulis sesuai izin | [pengecekanRoutes](../backend/router/pengecekanRoutes.js), [perbaikanRoutes](../backend/router/perbaikanRoutes.js) |

Untuk teknisi mengambil lalu mulai mengerjakan tiket yang belum ditugaskan, rencanakan **dua** `POST /api/tickets/:id/actions`: `assign` ke diri sendiri dengan versi tiket saat ini, lalu `start` dengan versi terbaru setelah respons atau baca ulang. `start` mensyaratkan status `assigned`. Bila klaim berhasil tetapi start gagal, tampilkan hasil parsial, baca ulang tiket dan jangan mengulang klaim secara membabi buta; tangani konflik versi atau perubahan status dari server.

## Tampilan dan ketahanan jaringan

- Rencanakan Material Design yang selaras dengan web. `GET /api/settings/public` menyediakan antara lain `school_name`, `logo_url`, dan `primary_color` (`#RRGGBB`); ini **bukan** seluruh tema web. Turunkan warna Material yang mudah dibaca dari warna utama, gunakan fallback lokal bila pengaturan atau logo gagal dimuat, dan periksa kontras serta aksesibilitas. URL logo relatif perlu diselesaikan terhadap origin backend; tidak semua logo pasti tersedia offline.
- Rencanakan cache **baca** yang diberi penanda waktu dan status kedaluwarsa; refresh otomatis saat layar aktif kembali atau koneksi pulih, tanpa menganggap data lama sebagai data server terkini. Tampilkan loading, offline, dan kesalahan.
- Simpan perubahan offline hanya sebagai **draft lokal** yang jelas belum terkirim, terikat akun dan terlindungi di perangkat; jangan menyimpan password/token dalam draft. Jangan otomatis mengirim ulang mutasi, terutama setelah timeout yang hasilnya tidak pasti. Saat online, pengguna meninjau dan mengirim secara eksplisit; pertahankan draft saat gagal, baca ulang keadaan server, dan tangani konflik sebelum mencoba lagi. Hapus draft hanya setelah keberhasilan terkonfirmasi; jelaskan kebijakan draft saat logout atau berganti akun.

Alternatif paling ringan: gunakan aplikasi web yang sudah ada sampai kebutuhan mobile dan kontrak integrasinya disepakati.
