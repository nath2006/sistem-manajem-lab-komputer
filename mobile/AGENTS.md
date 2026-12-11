# Panduan kerja aplikasi mobile

Berlaku untuk `mobile/`, termasuk proyek Flutter yang direncanakan di `mobile/lab_mobile/`. Repo tetap satu: `frontend/` untuk web, `backend/` untuk API, dan `mobile/` untuk klien Android. Jangan membuat Git repository bersarang.

## Cara mendampingi pengerjaan

- Pengguna ingin menulis aplikasi sendiri. Default: berikan satu langkah dan satu latihan yang bisa langsung dijalankan, jelaskan konsep serta hasil yang diharapkan, lalu review kode atau output pengguna. Jangan membuat scaffold, memasang paket, atau mengerjakan fitur atas nama pengguna kecuali diminta eksplisit.
- Mulai dari [daftar tugas](task.md), gunakan [skema mobile](schema.md) untuk kontrak, baca [PRD](PRD.md), [peta API](README.md), dan [panduan implementasi](SKILL.md) untuk konteks. Referensi lama adalah rencana, bukan bukti runtime. Jika dokumen berbeda, kode backend menentukan kontrak dan izin, kode web menentukan token dan tampilan, dan ketidakcocokan deployment harus dicatat.
- Flutter + Dart + Material 3, Android dulu. Material 3 menyediakan komponen dan perilaku platform, **bukan** palet alternatif. Mulai dengan widget serta state lokal; tambah dependensi hanya saat ada kebutuhan nyata. Gunakan teks antarmuka Bahasa Indonesia.

## Desain: aplikasi yang sama, perangkat yang berbeda

- Pakai token web yang sama secara semantik **dan nilainya**. Saat implementasi, pusatkan pemetaan Dart mengikuti [skema token](schema.md#token-desain), bukan literal warna di screen atau `ColorScheme.fromSeed()` sebagai pengganti palet web. Nama `maroon` di web adalah alias dinamis `primary_color`, bukan warna tetap. Pisahkan warna pengaturan asli, warna permukaan turunan, teks di atasnya, dan warna status.
- Cocokkan dengan layar web yang setara: judul ringkas, permukaan netral, border halus, radius tertahan, ikon sederhana, kartu ringkasan solid dan header tabel sesuai token web pada konteks dashboard. Jangan menambah hero, gradien, atau warna baru tanpa pembanding web. Pertahankan posisi dan keterlihatan kontrol penting; sesuaikan navigasi dengan Android tanpa menyalin sidebar desktop mentah.
- Gunakan efek hover/pressed/focus satu keluarga warna; disabled dan fokus tetap jelas. Status memakai label/ikon dan token semantik, bukan warna brand untuk semua hal. Pertahankan jadwal sebagai tabel Senin–Jumat dengan header dan gulir horizontal lokal, bukan kartu per baris. Pakai state loading, kosong, error, dan offline yang konsisten.
- Periksa visual side-by-side pada Android dan web dengan data serta warna sekolah yang sama. Pemetaan nilai token diuji terpisah dari kemiripan tampilan; screenshot saja tidak membuktikan paritas token.

## Batas integrasi dan verifikasi

- Jangan mengubah API, frontend, database, file konfigurasi privat, migrasi, atau seed dalam pekerjaan mobile. Mulai dengan mock yang mengikuti kontrak nyata. Uji mutasi hanya dengan izin dan database review terpisah. Server memutuskan hak akses, bukan UI.
- Jangan menyimpan kredensial di repo, log, atau cache biasa; jangan login baru saat offline. Hormati `Cache-Control: no-store`; jangan mengirim atau mencoba ulang mutasi otomatis setelah timeout. Tidak ada unggah foto. Catat blocker izin dan deployment, jangan mengakalinya.
- Setelah proyek tersedia, jalankan `flutter analyze`, `flutter test`, dan smoke test Android untuk fitur yang dikerjakan. Catat bukti nyata, cek role dan status gagal, dan tandai tugas selesai hanya setelah kriterianya terbukti. Jangan menyatakan scaffold, SDK, atau integrasi sudah siap hanya karena dokumennya ada atau executable terdeteksi.
