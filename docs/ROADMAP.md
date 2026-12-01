# Roadmap — Pinisi: The Far Shore (rilis pertama)

Target: game 3–5 jam, 5 bab, rilis di Google Play sekitar **akhir Januari – awal Februari 2027**.
Asumsi kerja 10–15 jam per minggu. **[C]** = dikerjakan Claude, **[A]** = dikerjakan Andri.

## Ringkasan urutan

| Minggu | Tanggal | Fase | Hasil akhir minggu |
| --- | --- | --- | --- |
| 1 | 1–7 Des 2026 | Prototype battle | ✅ Battle bisa dimainkan, tes headless hijau |
| 2 | 8–14 Des | Fondasi battle & build Android | 🔄 Fitur selesai; tinggal build APK di HP |
| 3 | 15–21 Des | Mekanik inti | ✅ Tangkis tepat waktu, skill Tama, 6 jenis musuh |
| 4 | 22–28 Des | Sistem cerita | ✅ Dialog, alur bab, save/load, layar judul |
| 5 | 29 Des–4 Jan 2027 | Aset Higgsfield | Semua aset final masuk game |
| 6 | 5–11 Jan | Konten | 5 bab lengkap: map, dialog, bos, 2 ending, audio |
| 7 | 12–18 Jan | Balancing & closed testing | Build closed test di Play Console |
| 8 | 19–25 Jan | Polish & persiapan rilis | Store listing siap, bug kritis beres |
| 9 | 26 Jan–1 Feb | Rilis | Ajukan akses produksi, rilis |

Urutan ini sengaja dibuat begini: **sistem dulu, aset belakangan, konten setelah aset**.
Aset baru di-generate setelah ukuran tile, sprite, dan UI pasti, supaya kredit Higgsfield tidak terbuang.

---

## Minggu 1 — Prototype battle ✅

- [x] [C] Grid isometrik 9×9, rintangan, pathfinding
- [x] [C] Urutan giliran CT, Move / Attack / Skill / Standby
- [x] [C] 4 unit pemain, 3 jenis musuh, AI musuh, mode Auto
- [x] [C] Tes headless (unit test grid + simulasi AI vs AI)
- [x] [A] Mencoba gameplay — **oke**

## Minggu 2 — Fondasi battle & build Android

- [x] [C] Preview damage dan heal sebelum konfirmasi target (tap 1x pilih, tap 2x / Confirm untuk eksekusi)
- [x] [C] Undo gerakan (sebelum beraksi)
- [x] [C] Tombol percepat giliran musuh (Speed x2)
- [x] [C] Layar hasil pertempuran (menang/kalah, Retry/Continue)
- [x] [C] Map dibaca dari layout teks di data (2 map: Banda Shore, Kei Shallows dengan air)
- [x] [C] Layout menyesuaikan rasio layar HP (16:9 sampai 20:9) dan safe area/notch
- [x] [C] Tap mengenai badan unit (unit yang bertumpuk tetap mudah dipilih), unit dibuat lebih pendek
- [x] [C] UI baru yang modern dan simpel: tombol bulat/diamond dengan ikon, kartu unit, strip urutan giliran
- [x] [C] Arah visual: 2D low-poly dengan tekstur painterly (placeholder berfaset di kode)
- [ ] [A] Export preset Android dan keystore (seperti Balokita)
- [ ] [A] Install APK ke HP, cek ukuran tombol dan keterbacaan teks

**Selesai jika:** prototype berjalan lancar di HP dan nyaman dimainkan dengan jari.

## Minggu 3 — Mekanik inti

- [x] [C] **Tangkis tepat waktu (Parry):** saat unit pemain diserang, tap tepat waktu untuk mengurangi damage (Good = ½ damage); tap sempurna membalas serangan (Perfect = 0 damage + counter)
- [x] [C] Pengaturan tingkat kesulitan timing (Easy / Normal) untuk aksesibilitas
- [x] [C] Skill Tama dari kru: Kindled Mend (Maren), Steadfast (Kael), Tide Pin (Oren); unit bisa punya banyak skill (daftar skill di HUD)
- [x] [C] Sistem status (pinned, guard) + tipe skill baru: drain (menyerap HP)
- [x] [C] 6 jenis musuh: Drowned, Brine Spitter, Barnacle Hulk, Fog Wraith, Tide Siren (heal), Lantern Eater (drain). Pola bos → minggu 6
- [x] [C] AI lebih cerdas: fokus ke target lemah, mengincar healer pemain, musuh healer menyembuhkan sekutu
- [ ] [A] Tes rasa parry di HP: terlalu mudah atau sulit?

**Selesai jika:** pertempuran terasa tegang dan parry terasa memuaskan.

## Minggu 4 — Sistem cerita

- [x] [C] Sistem dialog: portrait, nama, teks bertahap, skip (ekspresi disimpan untuk portrait final)
- [x] [C] Format naskah dialog di `scripts/data/story_data.gd` (draf prolog + bab 1)
- [x] [C] Cutscene sederhana: fade dan perubahan latar (gerak karakter → bersama aset final)
- [x] [C] Peta laut sebagai pemilih bab, dengan bab yang terbuka bertahap
- [x] [C] Peta laut hidup: ombak, kabut, bintang, pulau bertema, kapal berlayar, kartu info bab, daftar kru
- [x] [C] Urutan bebas: setelah prolog, Banda/Morotai/Kei bisa dimainkan dengan urutan apa pun; Weh terbuka setelah ketiganya
- [x] [C] Twist muncul setelah pulau kru kedua (urutan mana pun)
- [x] [C] Ditarik maju dari minggu 6: draf dialog & map Morotai, dialog Kei, palet warna per map
- [x] [C] Save/load otomatis per bab, menu pengaturan (volume, kecepatan teks, timing tangkis)
- [x] [C] Layar judul (Continue / New Game / Settings)
- [ ] [A] Review alur bab dan finalisasi pertanyaan terbuka di story bible

**Selesai jika:** pemain bisa main dari layar judul → prolog → bab 1 → kembali ke peta, dengan aset sementara.

## Minggu 5 — Aset Higgsfield

- [ ] [A] Selesaikan koneksi Higgsfield MCP
- [ ] [C] Tes gaya visual **2D low-poly + tekstur painterly**: 3–4 gambar kunci untuk mengunci arah art → [A] setujui
- [ ] [C] Portrait 6 karakter × 3 ekspresi (Tama, Lira, Maren, Kael, Oren, Nakhoda)
- [ ] [C] Sprite 4 unit pemain dan 6 jenis musuh
- [ ] [C] 3 tileset: kebun rempah (Banda), benteng hujan (Morotai), desa tenggelam (Kei)
- [ ] [C] 5 background cerita, ±30 ikon, layar judul, ikon aplikasi
- [ ] [C] Script pemrosesan aset: hapus background, potong, samakan ukuran
- [ ] [C] Ganti semua aset sementara dengan aset final

**Selesai jika:** tidak ada lagi aset kotak/placeholder di game.

## Minggu 6 — Konten

- [ ] [C] 15–18 map pertempuran untuk 5 bab
- [ ] [C] Naskah dialog semua bab dalam bahasa Inggris
- [ ] [C] 5 pertempuran bos: Ranjang Kosong, Zirah Tanpa Tuan, Penghuni Karang, Bayangan Tama, Nakhoda
- [ ] [C] 2 ending: Kembali dan Menyeberang
- [ ] [C] Musik dan SFX (sumber: Higgsfield bila tersedia, atau aset CC0)
- [ ] [A] Baca seluruh naskah, tandai bagian yang kurang terasa

**Selesai jika:** game bisa ditamatkan dari awal sampai kedua ending.

## Minggu 7 — Balancing & closed testing

- [ ] [C] Simulasi balancing per map dan per bab
- [ ] [C] Perbaikan bug dari hasil tes
- [ ] [C] Optimasi performa untuk HP kelas menengah
- [ ] [A] Upload build ke **closed testing** di Play Console paling lambat awal minggu ini
- [ ] [A] Kumpulkan minimal 12 tester (target 15–20 untuk cadangan)

**Selesai jika:** build closed test sudah live dan tester mulai bermain.

## Minggu 8 — Polish & persiapan rilis

- [ ] [C] Perbaikan dari masukan tester (ditampung, tidak mengganti build di tengah tes kecuali bug kritis)
- [ ] [C] Teks store listing (deskripsi pendek dan panjang) dalam bahasa Inggris
- [ ] [C] Screenshot dan feature graphic
- [ ] [A] Kebijakan privasi, content rating, data safety form

**Selesai jika:** semua isian Play Console lengkap dan build rilis siap.

## Minggu 9 — Rilis

- [ ] [A] Setelah 14 hari closed test, ajukan akses produksi
- [ ] [A] Rilis ke produksi setelah disetujui
- [ ] [C] Siapkan patch 1.0.1 dari masukan awal

---

## Catatan penting

- **Aturan closed testing Google Play:** akun developer personal yang dibuat setelah 13 November 2023 wajib menjalankan
  closed test dengan minimal 12 tester yang ikut terus-menerus selama 14 hari sebelum bisa mengajukan akses produksi
  ([sumber](https://support.google.com/googleplay/android-developer/answer/14151465)).
  Persyaratan ini dicek per aplikasi, jadi tetap berlaku untuk game ini walaupun akunmu sudah pernah merilis game lain.
  Kalau akunmu dibuat sebelum tanggal itu, minggu 7–9 bisa dipercepat.
- **Risiko terbesar:** konsistensi aset Higgsfield (minggu 5) dan jumlah dialog (minggu 6).
  Kalau minggu 5 molor, minggu 6 bisa dimulai dengan menulis naskah lebih dulu.
- **Dipotong untuk nanti** (lihat story bible): Vela, kru opsional, lapisan kenangan, perbedaan tinggi tanah,
  ending Tenggelam, konten sampingan, terjemahan Indonesia.
