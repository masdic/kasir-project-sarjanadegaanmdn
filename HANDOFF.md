# 📋 HANDOFF PROYEK — Kasir POS Sarjana Degan Madiun

> **Dokumen Estafet Konteks (Single Handoff Reference)**  
> Dibuat: 2 Desember 2026 | Repo: `https://github.com/masdic/kasir-project-sarjanadegaanmdn`  
> Tujuan: Memudahkan lanjut kerja di laptop/VSCode atau dengan akun Antigravity berbeda tanpa kehilangan konteks.

---

## 1. Identitas & Aturan Bisnis Wajib
- **Nama Aplikasi:** Kasir POS Sarjana Degan Madiun (Flutter Offline-First + Hybrid Cloud Sync).
- **2 Cabang + 1 Owner:**
  - **Cabang 1 (`SD01` — Alun-Alun Madiun):** PIN Kasir `1234`
  - **Cabang 2 (`SD02` — Pasar Besar):** PIN Kasir `5678`
  - **Owner (Mas Dicky):** PIN Master `8888`
- **Formula Bisnis Resmi:**
  - `1 Butir Kelapa = 3 Cup Es`
  - `Setoran Fisik Kasir = Modal Awal (Rp 100.000) + Omzet Tunai - Pengeluaran Lapak`
  - `QRIS` tidak masuk kas fisik (langsung ke rekening Owner)
  - `Laba Kotor = Total Omzet - Total HPP (costPrice)`
  - `Laba Bersih = Laba Kotor - Biaya Lapak`

---

## 2. Arsitektur & Lingkungan Build
- **Frontend & Logic:** Flutter / Dart (`lib/`)
- **Database Lokal:** SQLite (`sqflite` + `sqflite_common_ffi` untuk desktop) di [`lib/database/database_helper.dart`](lib/database/database_helper.dart)
- **Cloud Sync (Hybrid Offline-First):** [`lib/services/supabase_sync_service.dart`](lib/services/supabase_sync_service.dart) + [`supabase_schema.sql`](supabase_schema.sql)
  - Supabase Project URL: `https://rprvvlfjxvgtnzsduvei.supabase.co`
  - *Catatan Keamanan:* Publishable/Anon key tidak disimpan mentah di repo; dikirim lewat `--dart-define=SUPABASE_ANON_KEY=...` saat build atau diisi di menu **Pengaturan Cloud** di Ruang Owner.
- **Native Android Sound:** [`android/app/src/main/kotlin/com/example/kasir_pos/MainActivity.kt`](android/app/src/main/kotlin/com/example/kasir_pos/MainActivity.kt)
- **Target Tablet:** Advan Sketsa 3 (`android-arm64`, Android 13 / API 33, Device ID: `1029P002505S087792`).

---

## 3. Daftar Fitur yang Sudah Selesai
1. **Login PIN Terpisah** ([`lib/main.dart`](lib/main.dart)): Routing berbeda antara Kasir (`CashierMenuScreen`, `isOwner: false`) dan Owner (`OwnerDashboardScreen`).
2. **21 Menu Resmi + Foto Offline** (`assets/images/menu/*.jpg` + `officialMenuCatalog` di `database_helper.dart`).
3. **Layar Kasir & POS** ([`lib/screens/cashier_menu_screen.dart`](lib/screens/cashier_menu_screen.dart), [`lib/screens/cashier_pos_screen.dart`](lib/screens/cashier_pos_screen.dart)):
   - Pilih menu, tambah keranjang, bayar `TUNAI` / `QRIS`, struk digital (encoding UTF-8 bersih).
   - **Daftar Riwayat Transaksi Hari Ini** per cabang ([`lib/screens/cashier_history_sheet.dart`](lib/screens/cashier_history_sheet.dart)) — tombol biru `🧾` di kanan atas POS & kartu transaksi di bilah bawah Dashboard.
   - **Pop-up Notifikasi Kiriman Kelapa `PENDING`** otomatis muncul saat Kasir login + badge angka merah di sidebar **Distribusi Kelapa**.
4. **Tutup Kasir & Setoran** ([`lib/screens/cash_settlement_sheet.dart`](lib/screens/cash_settlement_sheet.dart)):
   - Hitung setoran fisik per cabang (`SD01` / `SD02`), catat biaya lapak per cabang, dan 1-klik salin laporan WhatsApp ke Mas Dicky.
5. **Ruang Kontrol Owner** ([`lib/screens/owner_dashboard_screen.dart`](lib/screens/owner_dashboard_screen.dart)):
   - 4 Tab: Ringkasan & Laba, Kirim Kelapa, Kelola 21 Menu/Harga/Stok, Audit Nota & Biaya.
   - Filter **Semua Cabang / Cabang 1 (`SD01`) / Cabang 2 (`SD02`)** + kartu perbandingan performa Cabang 1 vs Cabang 2.
   - Mode **Live Cloud Supabase** (gabungan Cabang 1 & 2) dengan fallback otomatis ke SQLite lokal jika offline.
6. **Stok Terpisah Per Cabang:** Tabel `BranchStocks` di SQLite memisahkan stok `SD01` vs `SD02` untuk penjualan, kiriman supplier, produksi, dan penerimaan transfer.
7. **Suara & Nada Dering:** [`lib/services/sound_service.dart`](lib/services/sound_service.dart) + Android `RingtoneManager` picker.
8. **APK Release Ringan (`arm64`):** `kasir_sarjana_degan_release.apk` (7.8 MB).

---

## 4. Tugas Berikutnya (Antrean Siap Eksekusi)
1. **Ganti Sidebar `Antrean Meja` → `Riwayat Nota` per cabang:**
   - Di [`lib/screens/cashier_menu_screen.dart`](lib/screens/cashier_menu_screen.dart), ubah `_navItems[1]` dari `Antrean Meja` menjadi `Riwayat Nota` (`Icons.receipt_long_rounded`).
   - Saat diketuk (`i == 1`), buka `CashierHistorySheet.show(context, branchName: widget.branchName)` sehingga Cabang 1 hanya melihat nota `SD01` dan Cabang 2 hanya melihat nota `SD02`, lalu kembalikan sorotan ke index `0`.
2. **Ide Pengembangan Lanjutan (Jika Diminta User):**
   - Sinkronisasi 2 arah via Supabase untuk perubahan harga Owner → tablet cabang & surat jalan `StockTransfers`.
   - Filter tanggal di Owner Dashboard (kemarin / mingguan / bulanan).
   - Tombol Void / Batal Nota di Riwayat Kasir & UI Racik Kelapa (`1 kelapa = 3 cup`).
   - Integrasi printer thermal Bluetooth.

---

## 5. Perintah Penting di Laptop Baru

### Ambil Proyek dari GitHub:
```powershell
git clone https://github.com/masdic/kasir-project-sarjanadegaanmdn.git
cd kasir-project-sarjanadegaanmdn\kasir_pos
flutter pub get
```

### Cek Kualitas Kode:
```powershell
flutter analyze lib/
```

### Build APK Release Ringan (`arm64`) dengan Supabase:
```powershell
flutter build apk --release --target-platform android-arm64 --dart-define=SUPABASE_URL=https://rprvvlfjxvgtnzsduvei.supabase.co --dart-define=SUPABASE_ANON_KEY=<ISI_PUBLISHABLE_KEY_SUPABASE>
```

---

## 6. Prompt Cepat Jika Pakai Akun Antigravity Baru di Laptop
Salin & kirim pesan ini di chat baru:
> `Baca HANDOFF.md, ANTARMUKA.md, dan ZettBOT.md. Saya lanjut mengerjakan proyek Kasir POS Sarjana Degan di laptop. Terapkan tugas nomor 1 di bagian Tugas Berikutnya (ganti Antrean Meja di sidebar jadi Riwayat Nota per cabang).`
