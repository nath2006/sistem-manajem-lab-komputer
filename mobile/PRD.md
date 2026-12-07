# PRD Aplikasi Mobile Manajemen Lab Komputer

**Status:** usulan produk, belum diimplementasikan. **Platform:** Flutter/Dart dengan Material 3. **Batas:** klien menggunakan backend yang ada; pekerjaan ini tidak mengubah backend. Dokumen ini membedakan kebutuhan produk dari kemampuan yang telah ditemukan melalui pembacaan statis kode, bukan pengujian lingkungan produksi. File backend yang sedang berubah di working tree harus diverifikasi kembali sebelum implementasi dan rilis.

## 1. Masalah, tujuan, dan hasil

Pengguna membutuhkan akses lapangan ke informasi perangkat, tiket, dan jadwal laboratorium melalui ponsel. Teknisi harus dapat mulai menangani tiket dengan sedikit langkah; guru perlu melihat jadwal dan mengajukan beberapa jadwal; semua peran perlu memindai QR aset publik.

Tujuan rilis awal: akses berdasarkan hak server, penanganan tiket teknisi, jadwal dan pengajuan guru, pemindaian QR publik, dan akses baca terbatas saat koneksi terputus. Kesederhanaan didahulukan: tidak ada unggah foto, sinkronisasi tulis otomatis, atau perubahan backend. Alternatif lebih sederhana jika aplikasi native belum diperlukan: gunakan aplikasi web yang sudah tersedia; keputusan itu berada pada pemilik produk.

## 2. Peran dan prioritas

Lima peran memakai nama persis server: **Admin, Kepala Lab, Koordinator Lab, Teknisi, Guru**. Server adalah otoritas final; tabel ini tidak memberikan izin baru. Tindakan yang belum terverifikasi tidak ditampilkan sebagai tersedia hanya karena tercantum sebagai kebutuhan.

| Prioritas | Peran | Lingkup dan batas penerimaan |
|---|---|---|
| P0 | Semua | Login online; tampilan sesuai peran; baca QR publik; baca cache milik akun setelah sinkronisasi sebelumnya; keluar dan isolasi akun. Tidak menyiratkan semua peran punya akses ke semua halaman. |
| P0 | Teknisi | Daftar/detail tiket yang server izinkan, prioritas/status, ambil sendiri dan mulai pekerjaan; lanjutkan aksi tiket yang diizinkan server. Permintaan membuat perangkat **terblokir**, bukan fitur yang siap dirilis. |
| P0 | Guru | Lihat jadwal yang diizinkan; isi, tinjau, dan kirim beberapa pengajuan; lihat status pengajuan miliknya menurut hasil server; tiket sejauh diizinkan server. |
| P1 | Admin | Lihat dan kelola tiket sesuai izin; pengajuan menunggu dan persetujuan/penolakan; perangkat melalui operasi yang diizinkan. Pengelolaan kompleks tetap bisa melalui web. |
| P1 | Kepala Lab | Jadwal, pengajuan menunggu dan persetujuan/penolakan sesuai cakupan server; perangkat sesuai izin server; tiket hanya yang benar-benar dapat diakses. |
| P1 | Koordinator Lab | Daftar/detail dan pengelolaan tiket sesuai kebijakan server; QR publik. Pengajuan dibatasi oleh route; akses jadwal yang dipasang langsung perlu diverifikasi berdasarkan controller dan server tujuan. |

P0 adalah syarat penerimaan inti; P1 melengkapi peran manajemen setelah P0 tervalidasi. Matriks harus diperiksa dengan akun nyata untuk setiap endpoint sebelum rilis, termasuk cakupan laboratorium dan kepemilikan. `backend/router/jadwalLabRoutes.js`, `backend/index.js` (mount jadwal langsung), `backend/router/pengajuanLabRoutes.js`, `backend/router/deviceRoutes.js`, `backend/utils/ticketPolicy.js` dan `backend/services/ticketService.js` menunjukkan guard berbeda antar domain. Jangan menyamakan Kepala Lab dengan Koordinator Lab.

## 3. Persyaratan fungsional dan kriteria penerimaan

### 3.1 Identitas dan akses — P0

- Form login online memvalidasi input kosong, menampilkan proses dan kesalahan tanpa membocorkan rahasia. Kirim token akses melalui header Authorization sesuai kontrak server; simpan token hanya dalam penyimpanan aman platform, bukan log atau penyimpanan biasa. Sumber: `backend/router/authRoutes.js`, `backend/controllers/authController.js`, `backend/middleware/authMiddleware.js`.
- **Diterima bila:** login valid membuka halaman peran server; login gagal tidak membuka data terlindungi; tanpa jaringan tidak ada login baru atau sesi offline baru. Token kedaluwarsa/401 meminta login ulang dengan penjelasan dan menjaga draft lokal yang belum dikirim.
- **Keterbatasan refresh:** pembacaan statis `backend/controllers/authController.js` menunjukkan refresh membaca `req.cookies.refreshToken`, sedangkan `backend/index.js` tidak terlihat memasang cookie-parser. Jangan mengandalkan refresh atau menjanjikan sesi berkelanjutan; verifikasi end-to-end deployment sebelum implementasi. Default mobile: login ulang saat token berakhir, tanpa mengubah backend.
- Keluar segera menghapus token dan data sensitif/cache/draft akun lokal; jika permintaan logout server gagal, tetap akhiri sesi lokal dan jelaskan bahwa konfirmasi server gagal. Minta konfirmasi sebelum menghapus draft belum terkirim. Jangan mengklaim token server telah dicabut jika tidak dikonfirmasi. Login akun lain tidak pernah menampilkan cache atau draft akun sebelumnya. Tidak simpan kata sandi untuk login otomatis.
- Sembunyikan aksi yang diketahui tidak diizinkan, tetapi tetap tangani 403 sebagai keputusan server. Status peran/cakupan dapat berubah; setelah re-login dan saat server menolak, muat ulang akses dan jangan mengandalkan cache untuk otorisasi.

### 3.2 Tiket teknisi — P0

- Daftar menunjukkan prioritas yang dikembalikan server, status, ringkasan dan informasi penugasan yang tersedia; buka detail dan riwayat jika respons mengizinkan. Bedakan tiket yang dapat diambil dari yang sudah ditugaskan; jangan menjanjikan penyortiran/filter server tanpa memeriksa kontrak.
- Pada tiket yang valid, tombol tunggal **Ambil dan mulai** menyembunyikan langkah internal: kirim action `assign` untuk diri sendiri lalu, **hanya setelah assign berhasil**, kirim action `start`. Ini dua transaksi/permintaan, bukan operasi atomik; periksa respons dan status terbaru. Sumber: `backend/router/ticketRoutes.js`, `backend/services/ticketService.js`.
- **Diterima bila:** kedua langkah sukses menghasilkan tampilan status aktual `in_progress`; jika assign sukses tetapi start gagal, tampilkan bahwa tiket telah ditugaskan namun belum dimulai, berikan opsi mulai lagi secara eksplisit setelah baca ulang; jangan rollback atau melaporkan sukses penuh. Jika tiket telah diambil orang lain atau terjadi 403/409, baca ulang dan jelaskan status terbaru. Jika respons langkah mana pun tidak pasti, ikuti rekonsiliasi §4 sebelum menawarkan aksi lagi.
- Aksi berikutnya seperti pending/penyelesaian hanya tampil jika transisi dan izin server benar-benar mendukungnya; validasi catatan yang diwajibkan server, tampilkan kesalahan, dan segarkan detail setelah sukses. Jangan membuat transisi atau SLA baru di klien. Prioritas tiket server berbeda dari prioritas P0/P1 produk di dokumen ini.

### 3.3 Jadwal dan multi-pengajuan — P0

- Guru dapat melihat jadwal yang dikembalikan endpoint berizin, memilih laboratorium/tanggal yang tersedia, dan menyusun beberapa baris pengajuan. Setiap baris memiliki lab, tanggal, jam mulai/selesai, kelas, mata pelajaran dan kegiatan. Validasi isian wajib dan urutan jam sebelum kirim; pemeriksaan di klien tidak menggantikan validasi konflik server.
- Tampilkan ringkasan semua baris dan minta konfirmasi eksplisit sebelum mengirim ke `POST /api/pengajuan/create-bulk`. **Diterima bila:** respons sukses dikonfirmasi sebelum menandai terkirim; guru dapat melihat status dari server. Untuk konflik atau validasi, tampilkan pesan dan indeks baris jika diberikan, pertahankan input agar dapat diperbaiki. Tidak menganggap jadwal sudah disetujui hanya karena pengajuan diterima.
- Implementasi bulk saat ini memakai transaksi dan memeriksa benturan, tetapi komentar kode membatasi jaminan serialisasi terhadap penulis lain. Jangan menjanjikan bebas benturan lintas seluruh alur. Endpoint bulk dan pengendalinya termasuk perubahan working tree yang belum tentu telah terpasang di server; verifikasi kontrak dan deployment sebelum membangun/merilis. Bila tidak tersedia, tampilkan fitur sebagai belum tersedia, jangan diam-diam mengganti dengan banyak POST satuan. Sumber: `backend/router/pengajuanLabRoutes.js`, `backend/controllers/pengajuanController.js`.
- Admin/Kepala Lab dapat meninjau yang diizinkan server, menyetujui atau menolak dengan alasan saat diwajibkan; baca ulang setelah hasil atau konflik. Server dapat menolak karena jadwal sudah berubah; UI tidak menjanjikan ketersediaan hanya berdasarkan cache.

### 3.4 QR aset — P0

- Semua lima peran dapat menggunakan kamera untuk memindai QR dan melihat data publik yang dikembalikan server; tidak perlu menganggap akses detail privat sebagai publik. Validasi bentuk QR dan asal URL/identitas yang didukung sebelum memanggil endpoint; jangan membuka URL arbitrer secara otomatis. Sediakan penjelasan izin kamera, aksi membuka pengaturan bila ditolak, dan penanganan kode tidak valid, tidak ditemukan, atau jaringan gagal.
- `GET /api/asset-qr/:publicId` adalah jalur publik; detail `/private` memerlukan autentikasi dan tidak boleh disimpan sebagai data publik. Endpoint bergantung pada skema QR yang tersedia. Sumber: `backend/router/assetQrRoutes.js`, `backend/index.js`.
- **Diterima bila:** kelima akun dapat memindai QR valid dan melihat hanya respons publik; QR salah/404 dan izin kamera ditolak menghasilkan pesan yang dapat ditindaklanjuti; tidak ada data privat ditampilkan berdasarkan QR saja. Jika offline, hanya hasil yang sebelumnya diizinkan dan telah disimpan dapat ditampilkan dengan label cache; pemindaian baru tidak menjanjikan lookup online.

### 3.5 Perangkat — batas otorisasi

Permintaan produk agar Teknisi membuat perangkat belum dapat dipenuhi: `POST /api/perangkat/create` dibatasi `Admin` dan `Kepala Lab` oleh `backend/router/deviceRoutes.js`. **Blokir** aksi tersebut untuk Teknisi, jelaskan batasnya, dan minta keputusan pemilik produk/otoritas backend. Tidak ada bypass, kredensial peran lain, atau asumsi bahwa tombol tersembunyi mengubah izin. Pembukaan blokir memerlukan keputusan otorisasi dan perubahan server terpisah, di luar lingkup PRD ini. Admin/Kepala Lab hanya memakai operasi perangkat yang server izinkan dan teruji.

### 3.6 Identitas visual — P0

- Ambil `GET /api/settings/public`; gunakan `primary_color`, `school_name`, dan `logo_url` yang valid untuk identitas sekolah, bukan menganggap respons menyediakan seluruh tema. Turunkan skema warna Material 3 dari warna primer; pilih warna teks/permukaan yang terbaca. Sumber: `backend/router/settingsRoutes.js`, `backend/services/settingsService.js`.
- **Diterima bila:** data valid mengubah identitas tanpa merusak keterbacaan; data hilang/rusak, logo gagal dimuat, atau offline memakai identitas valid terakhir yang di-cache, dan bila belum ada memakai default bawaan yang aman dan terbaca. Perubahan logo/warna tidak boleh memblokir login atau fungsi utama. Periksa kontras komponen normal, error, disabled, dan fokus, termasuk mode terang/gelap bila ditawarkan.

## 4. Offline, draft, dan konsistensi — P0

- Offline hanya untuk baca data yang akun itu berhasil sinkronkan sebelumnya dan masih diizinkan menurut kebijakan lokal; tandai **offline**, waktu sinkronisasi terakhir, dan potensi data usang. Jika belum ada cache, tampilkan keadaan kosong yang jujur. Tidak menjamin kesegaran, ketersediaan, atau hak akses terbaru saat offline. Batasi data yang disimpan dan enkripsi/proteksi data sensitif sesuai kemampuan platform.
- Draft formulir tersimpan lokal, terisolasi per akun dan diberi label **belum dikirim**. Pengguna dapat mengedit atau menghapusnya. Koneksi pulih tidak memicu submit, assign, start, approval, ataupun retry otomatis. Setelah online, pengguna memeriksa ulang data/status lalu secara eksplisit memilih kirim. Jangan menampilkan draft sebagai data server.
- Untuk timeout/putus koneksi setelah permintaan tulis dikirim, tampilkan **hasil belum pasti**, bukan gagal pasti atau sukses. Simpan konteks minimum dan cegah pengiriman ulang buta; baca kembali daftar/detail/status server dan bandingkan identitas, waktu, isi, dan status sebelum memberi tindakan lanjutan. Untuk bulk, respons sukses berisi count, bukan jaminan identitas setiap baris: jika tidak bisa membedakan hasil dengan yakin, minta pengguna memeriksa status atau menghubungi admin; jangan mengirim ulang otomatis. Untuk assign/start, rekonsiliasi setiap langkah secara terpisah. Jangan mengklaim idempotency atau deteksi duplikat server yang belum terbukti.
- Konflik data atau hak yang berubah: server menang; jelaskan kondisi terkini, pertahankan teks draft yang aman, dan minta keputusan pengguna. Kesalahan 400/403/404/409, 5xx, timeout dan respons tak dikenal mendapat pesan berbeda yang dapat ditindaklanjuti tanpa menampilkan rahasia atau stack trace.

## 5. Kebutuhan nonfungsional

- **Keamanan:** HTTPS pada lingkungan produksi; penyimpanan aman OS untuk token, tanpa token/kata sandi di log, analitik, URL, atau laporan error. Jangan meng-cache respons privat QR yang bertanda `no-store`. Batasi dan hapus cache akun saat logout; lindungi draft sensitif. Jangan mengklaim enkripsi atau pencabutan token server tanpa pengujian.
- **Aksesibilitas:** label semantik kontrol/ikon dan status, dukungan pembaca layar, navigasi fokus logis, target sentuh memadai, teks dapat diperbesar tanpa kehilangan fungsi, serta indikator status tidak hanya warna. Uji kontras dan alur keyboard/fokus yang relevan; pesan error menunjuk field dan perbaikan.
- **Pengalaman:** indikator loading, kosong, gagal, offline, serta umpan balik setelah tindakan; cegah ketuk ganda selama permintaan berlangsung. Bahasa antarmuka Indonesia; format tanggal dan jam jelas dan konsisten dengan kontrak server.
- **Privasi:** kamera hanya untuk pemindaian; tidak ada pengambilan/unggah foto dalam cakupan. Minimalkan data lokal dan diagnostik; jangan menambahkan pelacakan pengguna tanpa persetujuan dan kebijakan privasi.

## 6. Di luar cakupan dan dependensi

Di luar cakupan: perubahan backend, pembuatan perangkat oleh Teknisi tanpa keputusan dan otorisasi baru, unggah foto, login pertama offline, sinkronisasi tulis otomatis, retry buta, fitur server atau izin baru yang belum dibuktikan, serta implementasi aplikasi dalam tugas dokumentasi ini.

Dependensi/risko sebelum implementasi: (1) validasi lima peran terhadap deployment dan data lab aktual; (2) uji refresh cookie dan rencana login ulang; (3) pastikan versi bulk endpoint tersedia dan uji konflik nyata; (4) pastikan migrasi/skema QR dan format payload QR yang diterbitkan; (5) pastikan kontrak tiket, transisi dan visibilitas per akun; (6) keputusan otorisasi pembuatan perangkat Teknisi; (7) verifikasi bentuk respons public settings, logo, dan kontrak cache. Setiap ketidakcocokan memblokir fitur terkait, bukan alasan mengubah backend dalam pekerjaan ini.

## 7. Pengukuran dan gerbang rilis

Belum ada baseline atau target numerik yang disepakati; jangan menyajikan angka rekaan. Setelah persetujuan privasi dan pemilik produk, ukur jumlah/proporsi penyelesaian login, scan QR, penyelesaian ambil-dan-mulai, pengajuan bulk yang dikonfirmasi, serta kejadian hasil tulis tidak pasti dan konflik. Tetapkan definisi penyebut, periode, sumber data, target dan penanggung jawab sebelum evaluasi; jangan kirim isi tiket, token, atau identitas sensitif ke analitik.

**Gerbang rilis:** seluruh kriteria P0 diuji dengan lima akun/peran dan lingkungan backend target; uji online/offline, kedaluwarsa sesi, dua akun, status konflik, timeout di setiap langkah assign/start dan bulk, penolakan kamera, QR invalid, serta fallback tema. Dokumentasikan hasil nyata dan versi/deployment yang diuji. P1 hanya dirilis setelah hak dan cakupan server terkait terverifikasi. Celah pembuatan perangkat Teknisi tetap tercatat sebagai terblokir; tidak menyatakan seluruh kebutuhan terpenuhi sampai ada keputusan.

## 8. Jejak bukti repositori

- `backend/index.js`: mount endpoint, middleware JSON, dan pemeriksaan statis ketiadaan pemasangan cookie-parser.
- `backend/router/authRoutes.js`, `backend/controllers/authController.js`, `backend/middleware/authMiddleware.js`: login/logout/refresh dan token.
- `backend/router/ticketRoutes.js`, `backend/services/ticketService.js`, `backend/services/ticketWorkflowService.js`, `backend/utils/ticketPolicy.js`: rute, tindakan dan peran tiket.
- `backend/router/jadwalLabRoutes.js`, `backend/router/pengajuanLabRoutes.js`, `backend/controllers/pengajuanController.js`: jadwal, bulk, status dan keputusan; beberapa file saat ini memiliki perubahan lokal.
- `backend/router/deviceRoutes.js`, `backend/router/assetQrRoutes.js`: guard perangkat dan pemisahan QR publik/privat.
- `backend/router/settingsRoutes.js`, `backend/services/settingsService.js`: pengaturan publik dan nilai identitas visual.
