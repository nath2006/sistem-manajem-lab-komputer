# Daftar tugas belajar dan implementasi mobile

Semua checklist dimulai **belum selesai**. Pengguna mengerjakan; pendamping memberi petunjuk, membahas error, dan me-review hasil. Tuntaskan satu tahap sebelum menambah dependensi atau fitur. Detail ruang lingkup: [PRD](PRD.md), [skema](schema.md), dan [aturan kerja](AGENTS.md).

## M0 — Perangkat dan layar pertama

- [ ] Dari root repo, cek `flutter --version`, `flutter doctor -v`, dan `flutter devices`. Siapkan satu emulator atau ponsel Android yang terdeteksi. Jika startup lock muncul lagi, bereskan proses Flutter yang sedang berjalan sebelum membuat proyek; jangan menganggap Flutter siap hanya karena ada di PATH.
- [ ] Buat `mobile/lab_mobile` dengan `flutter create --empty --platforms=android mobile/lab_mobile` dari root. Lalu jalankan `flutter run` dari folder proyek. Pakai repo yang sama, tanpa `git init` baru. Pastikan hanya folder aplikasi baru yang berubah, bukan backend/web karena setup.
- [ ] Latihan `lib/main.dart`: tampilkan `Manajemen Lab Komputer` dan tombol `Masuk`; saat ditekan, tampilkan `SnackBar` berisi `Login belum terhubung`. Pelajari pohon widget, `Scaffold`, callback, dan hot reload. **Bukti:** layar terbuka di Android, tombol merespons, dan pengguna bisa menunjukkan letak perubahannya.

## M1 — Identitas dan paritas desain web

- [ ] Baca referensi CSS/JS di [skema token](schema.md#token-desain). Dari layar pertama, pindahkan warna ke satu pemetaan tema Dart. Port nilai dan derivasi web, termasuk pasangan primary/foreground, permukaan netral, serta state interaksi satu tone. Jangan mulai dengan palet Material yang berbeda.
- [ ] Uji hasil Dart terhadap contoh aktual web untuk fallback, kuning terang, hampir putih, hitam, biru, hijau, merah dan input invalid. Bandingkan layar dengan web pada data yang sama; cek teks, logo, hierarki, jarak, border/radius dan kontrol utama. **Bukti:** tes paritas warna, tampilan aktual pada Android, dan catatan perbedaan yang memang perlu untuk ukuran layar.
- [ ] Ambil branding dari `GET /api/settings/public`, mulai dengan mock, lalu lakukan pembacaan di backend review jika tersedia. Berlatih `async/await`, JSON dan state UI. Cek respons valid/invalid, logo relatif/rusak, perubahan warna saat dimuat ulang dan fallback tanpa menghalangi tombol Masuk. Hormati `no-store`.

## M2 — Login dan navigasi peran (P0)

- [ ] Buat form username/password, validasi input kosong, loading dan tombol submit yang tidak bisa dikirim ganda. Gunakan mock untuk latihan parsing respons dan penolakan login.
- [ ] Hubungkan sesi aman, navigasi kelima role, 401 sesi masuk ulang, 403 akses ditolak, dan keluar lokal saat server tidak merespons. Jangan mengandalkan refresh sebelum diverifikasi. **Bukti:** login salah tidak membuka layar privat, beberapa akun tidak saling melihat data, dan credential tidak muncul di log.

## M3 — Jadwal mingguan Guru: baca dahulu (P0)

- [ ] Hubungkan pilih lab dan rentang tanggal ke jadwal; gunakan fixture `data: []` dan error selain hasil normal. Pelajari state loading/kosong/error, pemformatan tanggal, dan filter.
- [ ] Padankan jadwal web: satu tabel Senin–Jumat, Waktu dan Jam Pelajaran Ke di awal, header terlihat, gulir mendatar di area tabel saja, dan jeda tidak tampak tersedia. **Bukti:** Guru bisa berpindah minggu dan lab; tampilan diuji pada layar sempit tanpa overflow halaman.

## M4 — Pengajuan beberapa slot (P0)

- [ ] Buat draft beberapa baris, validasi input, tampilkan ringkasan dan minta konfirmasi. Kirim hanya lewat bulk jika deployment terverifikasi; jangan menggantinya diam-diam dengan banyak POST satuan.
- [ ] Pertahankan input saat ditolak atau timeout; tampilkan baris bermasalah dan baca status server. Sukses membuat pengajuan tidak berarti disetujui. **Bukti:** mock mencakup 201, bentrok dengan indeks baris, endpoint tidak tersedia, dan hasil tidak pasti. Uji tulis nyata hanya pada database review dengan izin.

## M5 — Tiket Teknisi dan QR publik (P0)

- [ ] Buat daftar/detail tiket, lalu tombol **Ambil dan mulai** untuk tiket yang memenuhi syarat. Uji assign/start dengan versi terbaru, 403/409, dan kasus assign sukses tetapi start gagal; jangan mengulang assign otomatis. Pisahkan pengujian kedua langkah.
- [ ] Tambahkan pindai QR setelah alur tanpa kamera berjalan. Validasi bentuk dan asal scan sebelum lookup publik. Uji QR valid, izin kamera ditolak, QR rusak/tidak ditemukan, skema server belum siap, dan jaringan putus. Jangan membuka URL arbitrer atau menyimpan hasil `no-store`. Tidak ada unggah foto.
- [ ] Catat bahwa pembuatan perangkat dan penerbitan QR oleh Teknisi terblokir oleh izin yang ada; jangan menambah aksi tanpa otorisasi server.

## M6 — Offline, penerimaan P0, lalu fitur manajemen

- [ ] Tambahkan hanya cache baca yang diizinkan dan draft per akun. Uji cold start, data usang, perpindahan akun, logout, login ulang setelah token kedaluwarsa, serta jaringan pulih tanpa pengiriman mutasi otomatis.
- [ ] Jalankan `flutter analyze`, `flutter test`, dan smoke test Android dari `mobile/lab_mobile/`; simpan bukti visual dengan warna terang/gelap dan uji lima role di backend target memakai akun dan lingkungan yang diizinkan. Pisahkan hasil mock dari verifikasi deployment.
- [ ] Setelah P0 terbukti, pilih fitur P1 dari PRD untuk Admin, Kepala Lab, dan Koordinator Lab. Verifikasi role/scope per operasi; pekerjaan kompleks tetap bisa melalui web. Catat keterbatasan yang belum terbukti, terutama refresh, bulk dan skema QR pada deployment.

**Pola review per tahap:** tujuan → perintah → lokasi file → kode yang ditulis pengguna → penjelasan → cara mengecek hasil. Catat perintah, hasil aktual, dan blocker. Checklist hanya dicentang setelah buktinya ada.
