# Skema aplikasi mobile

Ini rancangan folder, pemetaan token web, dan kontrak klien Flutter; **bukan skema database baru**. Database tetap milik backend; [skema Prisma](../backend/prisma/schema.prisma) hanya referensi bila perlu menelusuri model server. Semua nama Dart di bawah adalah usulan, bukan kelas yang sudah tersedia. Kontrak diperiksa dari kode repositori, belum dari server target.

## Struktur yang direncanakan

Di `mobile/lab_mobile/`: mulai dari `lib/main.dart` dan `test/`. Saat kode tumbuh, pindahkan pemetaan tema ke `lib/theme/`, transport/parsing umum ke `lib/api/`, dan layar beserta model spesifiknya ke `lib/features/` (`branding`, `auth`, `schedule`, `tickets`, `asset_qr` sesuai kebutuhan). Jangan membuat direktori atau abstraksi kosong demi struktur. Pisahkan pengenal origin API dan origin aset bila instalasi berbeda; bentuk URL sehingga `/api` hanya muncul sekali. Gunakan HTTPS di produksi. `localhost` pada ponsel bukan alamat backend di PC.

## Token desain

Sumber kanonis: [SettingsContext.jsx](../frontend/src/Context/SettingsContext.jsx) dan [index.css](../frontend/src/index.css) untuk alias brand global; [dashboardTheme.js](../frontend/src/utils/dashboardTheme.js) untuk nilai, derivasi dan semantik dashboard; [dashboardTheme.css](../frontend/src/Components/dashboardTheme.css) untuk penggunaan di komponen. Material 3 menerima hasil pemetaan ini. Jangan memindahkan CSS/React ke runtime Dart atau memakai warna Material bawaan untuk mengganti token web.

| Token web | Nama Dart usulan | Nilai dan penggunaan |
| --- | --- | --- |
| `--color-maroon`, `--dashboard-brand` | `brand` | `primary_color` valid `#RRGGBB`, dengan fallback `#800000`. Simpan nilai asli terpisah dari derivasi. |
| `--dashboard-primary`, `--dashboard-on-primary` | `primary`, `onPrimary` | Port `brandSurface` dan pemilihan foreground web. Isi solid untuk kartu metrik dan header panel yang bermerek, bukan warna mentah. Kontras terhadap putih minimal 6:1, termasuk ketika kuning terang diturunkan menjadi emas hangat. |
| `--dashboard-accent` | `accent` | Turunan web; untuk teks/ikon merek pada permukaan terang, border/fokus sesuai komponen. |
| `--dashboard-soft`, `--dashboard-soft-strong` | `soft`, `softStrong` | Campur primary dengan putih masing-masing 92% dan 85%, untuk latar ringan sesuai konteks. Untuk hover/pressed, ambil varian satu tone dari token screen yang sama, bukan palet warna baru. |
| `--dashboard-surface`, `--dashboard-canvas` | `surface`, `canvas` | `#ffffff`, `#f8fafc`; panel dan latar aplikasi. |
| `--dashboard-text`, `--dashboard-muted` | `text`, `muted` | `#172033`, `#475569`; isi dan teks sekunder. |
| `--dashboard-border`, `--dashboard-track` | `border`, `track` | `#cbd5e1`, `#e2e8f0`; pembatas dan track. |
| `--dashboard-info/success/warning/danger`¹ | `info`, `success`, `warning`, `danger` | Derivasi semantik web, bukan warna primary untuk semua status. Bila dipakai sebagai permukaan gunakan pasangan `--dashboard-on-*` terkait. |
| `--dashboard-chart-*`, `--dashboard-fill-*` | `chartColors`, `conditionFills` | Jika grafik masuk cakupan, port array dan pemetaan kondisi dari web; jangan mengubah pigment mengikuti brand. |

¹ Notasi ringkas untuk empat token terpisah: `--dashboard-info`, `--dashboard-success`, `--dashboard-warning`, `--dashboard-danger`.

Port hanya token yang dipakai, dengan warna sRGB dan pembulatan kanal yang sama. Buat fixture referensi dari `dashboardTokens()` web; perubahan sumber web harus diikuti pembaruan port dan pengujian Dart, bukan mengganti snapshot diam-diam. Contoh berikut dihitung dari implementasi web:

| Input | `primary` | `onPrimary` | `soft` |
| --- | --- | --- | --- |
| `#800000` | `#6e1212` | `#ffffff` | `#f3ecec` |
| `#FFFF00` | `#7c5d14` | `#ffffff` | `#f5f2ec` |
| `#FAFAFA` | `#636363` | `#ffffff` | `#f3f3f3` |
| `#000000` | `#000000` | `#ffffff` | `#ebebeb` |
| `#2563EB` | `#1f50bd` | `#ffffff` | `#edf1fa` |
| `#16A34A` | `#127135` | `#ffffff` | `#ecf4ef` |
| `#FF0000` | `#bd1f1f` | `#ffffff` | `#faeded` |
| invalid | `#6e1212` | `#ffffff` | `#f3ecec` |

Pakai [layar login web](../frontend/src/pages/authentication/authLoginCover.jsx), [panel tabel dashboard](../frontend/src/Components/DashboardTablePanel.jsx), dan [layar jadwal](../frontend/src/features/LihatJadwalLab/JadwalLab.jsx) sebagai pembanding hierarki, tipografi, jarak, radius, dan perilaku. Contoh di CSS dashboard: kartu memakai padding `1rem`, radius `.5rem`, border `1px`; padankan skala ini dalam logical pixel Flutter, lalu cek hasil di perangkat. Jadwal mempertahankan Waktu dan Jam Pelajaran Ke di depan; waktu istirahat tidak diberi nomor dan tidak ditampilkan sebagai slot tersedia.

## Kontrak data dan API

| Model klien usulan | Kontrak yang dipakai | Sumber kebenaran |
| --- | --- | --- |
| `SchoolSettings` | `GET /api/settings/public` tanpa token; envelope `{data: …}`, gunakan `school_name`, `logo_url`, `primary_color`. Jangan anggap ini endpoint seluruh token. Jadwal operasional mengikuti pengaturan server, bukan angka yang ditanam dalam UI. | [Router](../backend/router/settingsRoutes.js), [controller](../backend/controllers/settingsController.js), [service](../backend/services/settingsService.js) |
| `Session` | `POST /api/auth/login` dengan `username`, `password`; ambil `token`, `userId`, `username`, `fullName`, `role` dari root respons, bukan `data`. Gunakan `Authorization: Bearer <token>` pada endpoint terlindungi. `POST /api/auth/logout` untuk keluar server; tetap bersihkan sesi lokal jika konfirmasi gagal. Refresh melalui cookie belum terbukti di deployment: default masuk ulang pada 401 sesi. | [Router](../backend/router/authRoutes.js), [controller](../backend/controllers/authController.js), [middleware](../backend/middleware/authMiddleware.js) |
| `WeeklySchedule` | `GET /api/jadwal-lab` dengan `start_date`, `end_date` (`YYYY-MM-DD`), dan `lab_id` wajib untuk Guru/Admin. Respons memuat `success`, `message`, `data`; daftar kosong dengan HTTP 200 bukan error. | [Mount](../backend/index.js), [controller](../backend/controllers/jadwalLabController.js) |
| `BookingDraft` | `POST /api/pengajuan/create-bulk` dengan `{jadwal: […]}`. Item: `lab_id`, `tanggal_pakai`, `jam_mulai`, `jam_selesai`, `kelas`, `mata_pelajaran`, `kegiatan`. `201` memuat `message` dan `count`, bukan ID tiap baris. Bentrok pada implementasi bulk ini dapat berupa `400` dengan `error` dan `index` berbasis nol. Gunakan `GET /api/pengajuan/status` untuk status. Verifikasi deployment bulk sebelum integrasi nyata. | [Router](../backend/router/pengajuanLabRoutes.js), [controller](../backend/controllers/pengajuanController.js) |
| `Ticket` | `GET /api/tickets` dan `/api/tickets/:id`. Ambil dan mulai: dua `POST /api/tickets/:id/actions`. Kirim `action: assign`, `version` saat ini, `assignee_id` akun Teknisi; baru `action: start` dengan `version` terbaru ketika berstatus `assigned`. Sukses penuh berstatus `in_progress`; jika langkah kedua gagal, pertahankan hasil parsial dan baca ulang. | [Router](../backend/router/ticketRoutes.js), [service](../backend/services/ticketService.js) |
| `PublicAsset` | `GET /api/asset-qr/:publicId` publik; ID UUID v4 dan respons `{data: …}`. Jangan membuka URL pindai arbitrer, akses endpoint `/private`, atau cache respons publik/privat bertanda `no-store`. `503` dengan `QR_SCHEMA_REQUIRED` adalah blocker lingkungan, bukan instruksi migrasi bagi klien. | [Router QR](../backend/router/assetQrRoutes.js) |

Nama role mengikuti server: `Admin`, `Kepala Lab`, `Koordinator Lab`, `Teknisi`, `Guru`. Hak server tetap menentukan daftar, detail dan tindakan. Teknisi tidak boleh membuat perangkat melalui [route perangkat](../backend/router/deviceRoutes.js).

## Sesi, branding, dan data lokal

- Simpan token hanya pada penyimpanan aman OS jika persistensi diperlukan; jangan simpan kata sandi. Pisahkan cache/draft berdasarkan akun dan deployment. Keluar eksplisit membersihkan sesi dan data lokal setelah konfirmasi bila ada draft; kedaluwarsa sesi tidak membuang draft akun yang sama. Akun lain tidak boleh melihatnya.
- `logo_url` adalah nilai kanonis, bukan URL tampilan. Bentuk URL tampilan relatif terhadap origin aset/backend seperti [resolver web](../frontend/src/utils/resolveLogoUrl.js) untuk `/uploads/branding/`; tolak skema tidak aman. Default nama mengikuti web: `Sekolah Anda`. Gunakan logo bawaan jika hilang/rusak. Hormati `no-store` juga pada pengaturan publik: gunakan tema valid terakhir di memori selama aplikasi berjalan; setelah cold start tanpa jaringan gunakan bawaan. Jangan menyimpan respons branding yang dilarang hanya untuk memenuhi fallback offline di PRD; penyimpanan lintas restart perlu keputusan tersendiri.
- Cache baca hanya jika diizinkan, sertakan waktu sinkronisasi, label usang, dan isolasi akun. Draft adalah input lokal yang belum dikirim, bukan antrean otomatis. Setelah timeout operasi tulis, tampilkan hasil belum pasti, baca ulang data server dan minta tinjauan sebelum mencoba lagi; jangan mengasumsikan sukses/gagal atau memicu pengiriman ulang otomatis.
