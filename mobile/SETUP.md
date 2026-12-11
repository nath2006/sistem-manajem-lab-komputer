# Setup aplikasi mobile Android

Aplikasi Flutter ada di `mobile/lab_mobile/` dalam repository yang sama dengan web dan backend. Panduan ini untuk **menjalankan proyek yang sudah ada**; jangan jalankan `flutter create` atau `git init` lagi. Perintah di bawah memakai PowerShell di Windows.

## 1. Siapkan laptop

- Pasang [Git](https://git-scm.com/downloads), [Flutter stable](https://docs.flutter.dev/install), dan [Android Studio](https://developer.android.com/studio). Versi yang dipakai saat verifikasi: **Flutter 3.44.0 / Dart 3.12.0**. Lihat batas versi di [pubspec.yaml](lab_mobile/pubspec.yaml). Flutter SDK sudah menyertakan Dart.
- Di Android Studio, buka **SDK Manager**. Pasang Android SDK, Android SDK Platform-Tools, Android SDK Command-line Tools, dan Android Emulator. Ikuti [setup Android Flutter](https://docs.flutter.dev/platform-integration/android/setup) jika toolchain belum siap.
- Buka **Device Manager**, buat perangkat virtual Android (contoh: image Android 15/API 35), lalu hidupkan sampai layar utama Android terlihat. Pastikan virtualisasi aktif jika emulator gagal dimulai.
- Tambahkan `bin` dari Flutter SDK ke `PATH`, lalu buka terminal baru. Jalankan:

```powershell
flutter --version
flutter doctor --android-licenses
flutter doctor -v
flutter devices
```

Yang perlu siap untuk proyek ini adalah **Flutter, Android toolchain, dan satu perangkat Android**. Desktop Windows dan browser tidak diperlukan. Catat ID emulator yang muncul, misalnya `emulator-5554`.

## 2. Clone dan pasang dependensi

Untuk laptop baru, dari folder induk tempat kamu menyimpan proyek:

```powershell
git clone https://github.com/nath2006/sistem-manajem-lab-komputer.git
cd .\sistem-manajem-lab-komputer
cd .\mobile\lab_mobile
flutter pub get
```

Kalau repo sudah ada, mulai dari root repo dan jalankan dua perintah terakhir. Untuk membuka proyek di Android Studio, pilih folder `mobile/lab_mobile/`, bukan folder `mobile/`. Folder Flutter yang benar berisi `pubspec.yaml`, `lib/`, dan `android/`.

## 3. Jalankan dengan backend lokal

**Terminal backend**, dari root repo: nyalakan layanan MySQL di Laragon dan pastikan konfigurasi backend menunjuk database yang benar. Kalau backend sudah dikonfigurasi, cukup jalankan:

```powershell
npm --prefix backend start
```

Jika laptop baru belum punya instalasi backend atau database, ikuti [Development lokal](../README.md#development-lokal) terlebih dahulu. Jangan menjalankan migrasi, import, atau seed terhadap database yang sudah ada hanya untuk menjalankan mobile. Gunakan akun dan database review untuk uji login atau perubahan data.

Periksa port yang benar di terminal backend. Contoh ini memakai `5500`; sesuaikan ke `5000` atau port lain jika berbeda. Dari PC, cek endpoint publik tanpa login:

```powershell
Invoke-RestMethod 'http://127.0.0.1:5500/api/settings/public' | Select-Object -ExpandProperty data
```

**Terminal Flutter**, dari `mobile/lab_mobile/`:

```powershell
flutter devices
flutter run -d emulator-5554 --dart-define="API_ORIGIN=http://10.0.2.2:5500"
```

Ganti ID dengan hasil `flutter devices`. `10.0.2.2` adalah alamat PC yang menjalankan emulator Android; `localhost` di emulator menunjuk ke emulator sendiri. HTTP ke `10.0.2.2` hanya didukung pada build debug. Jangan menambahkan `@url:`, backtick, atau `/api` ke nilai origin. Setelah aplikasi berjalan, `r` melakukan hot reload, `R` hot restart, dan `q` menghentikan sesi `flutter run`.

**Cek hasil:** layar Masuk menampilkan nama dan warna sekolah dari backend. Warna disegarkan saat kembali aktif dan setiap 30 detik selama aplikasi di foreground. Jika backend tidak tersedia, layar menggunakan branding bawaan pada cold start atau mempertahankan warna terakhir selama proses masih hidup.

## 4. Jalankan di HP atau gunakan API hosting

Backend yang dipakai HP fisik harus punya origin **HTTPS** yang dapat dijangkau dari HP, dengan TLS yang dipercaya. Laragon di laptop tidak diperlukan jika API dan database sudah berjalan di server. Untuk debug di HP, aktifkan **USB debugging**, sambungkan HP, setujui koneksi di HP, lalu pilih ID-nya dari `flutter devices`:

```powershell
flutter run -d ID_HP --dart-define="API_ORIGIN=https://api.sekolah.example"
```

Ganti `ID_HP` dan domain contoh. Isi `API_ORIGIN` hanya dengan skema, domain, dan port jika diperlukan, **tanpa `/api` atau subpath**. Server perlu menyediakan `/api/...` dari root origin. Jika label QR diterbitkan oleh website dengan alamat berbeda, tambahkan `--dart-define="QR_PUBLIC_ORIGIN=https://lab.sekolah.example"`. Base QR boleh mencakup subpath deployment tetapi tidak menyertakan `/verifikasi-aset/` atau ID. Pengaturan ini harus sesuai alamat yang benar-benar tercetak pada label.

Untuk membuat APK uji dengan API hosting, dari folder Flutter:

```powershell
flutter build apk --release --dart-define="API_ORIGIN=https://api.sekolah.example"
```

Hasilnya `build/app/outputs/flutter-apk/app-release.apk`. **Ini belum paket siap Play Store**: proyek masih memakai application ID `com.example.lab_mobile` dan kunci debug untuk build release. Atur ID dan signing produksi sebelum distribusi. `--dart-define` ditetapkan saat build; perubahan domain memerlukan build ulang. Jangan memasukkan token atau rahasia lewat `--dart-define`.

## 5. Tes dan troubleshooting

Dari `mobile/lab_mobile/`:

```powershell
flutter analyze
flutter test --dart-define="API_ORIGIN=http://10.0.2.2:5500" --dart-define="QR_PUBLIC_ORIGIN=https://school.example" ../../test/mobile
```

Tes memakai fixture atau mock; domain QR contoh mengaktifkan skenario pemindaian terkonfigurasi. Tes tidak memerlukan akun produksi.

| Gejala | Yang harus dicek |
| --- | --- |
| `No pubspec.yaml file found` | Jika posisi terminal di `mobile/`, jalankan `cd .\lab_mobile`. |
| Emulator tidak muncul | Hidupkan dari Device Manager, tunggu boot, lalu ulangi `flutter devices`. |
| Nama sekolah masih `Sekolah Anda` | Cek endpoint publik dari PC, cocokkan port dan `API_ORIGIN`, lalu jalankan ulang `flutter run` dengan argumen yang benar. |
| Muncul error toolchain atau SDK | Jalankan `flutter doctor -v`; selesaikan lisensi dan paket SDK yang diminta. Build pertama dapat mengunduh komponen Android/Gradle. |
| QR kamera menolak label yang sah | Cocokkan `QR_PUBLIC_ORIGIN` dengan alamat pada label dan periksa izin kamera. Masukkan UUID secara manual bila perlu. |

Lihat [gambaran aplikasi dan peta API](README.md) untuk struktur kode dan batas tiap peran.
