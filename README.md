# Pinisi: The Far Shore

Tactical RPG turn-based untuk Android (Godot 4.3). Seorang pemuda bernama Tama
berlayar bersama kru arwah di Dusk Sea, membantu mereka berdamai dengan
penyesalan sebelum sampai ke The Far Shore.

Status: **prototype battle (minggu 1)**, masih memakai aset sementara yang digambar lewat kode.

## Menjalankan

1. Buka folder ini di Godot 4.3 (Import → pilih `project.godot`).
2. Tekan F5. Scene utama: `scenes/battle/battle.tscn`.

### Cara bermain (prototype)

- Giliran ditentukan oleh **CT**: setiap unit mengisi CT sebesar SPD-nya, dan unit yang mencapai 100 mendapat giliran.
  Urutan giliran berikutnya ditampilkan di kiri atas.
- Dalam satu giliran: **Move** sekali dan **Attack/Skill** sekali, urutannya bebas. **Wait** mengakhiri giliran.
  Kalau giliran diakhiri tanpa bergerak atau beraksi, giliran berikutnya datang lebih cepat.
- Tap unit mana pun untuk melihat stat-nya.
- **Auto**: pihak pemain dimainkan AI. **Restart**: ulang pertempuran.

| Unit | Job | Skill |
| --- | --- | --- |
| Tama | Wanderer | Lantern Slash: serangan kuat x1.6 |
| Maren | Healer | Mend: menyembuhkan ally/diri sendiri, jarak 0–3 |
| Kael | Warden | Bulwark: DEF x2 sampai giliran berikutnya |
| Oren | Harpooner | Pinning Harpoon: serangan jarak 2–4, MOVE target -2 |

## Tes otomatis (headless)

```bash
godot --headless --path . --script res://tests/run_tests.gd -- sims=60
```

Berisi unit test grid dan simulasi banyak pertempuran AI vs AI untuk menangkap error,
pertempuran yang macet, dan mengecek balance (win rate pemain).

Screenshot (butuh display, misalnya `xvfb-run` di Linux):

```bash
xvfb-run -a godot --path . --script res://tests/screenshot.gd -- out=/tmp/shot.png frames=90
```

## Struktur

```
scenes/battle/battle.tscn      Scene pertempuran
scripts/battle/battle.gd       Alur giliran, input, UI, rendering
scripts/battle/battle_grid.gd  Grid isometrik, pathfinding, jangkauan
scripts/battle/battle_unit.gd  Unit dan gambar placeholder
scripts/battle/battle_ai.gd    AI musuh (dan mode Auto)
scripts/data/game_data.gd      Data unit, skill, dan map
tests/                         Tes headless dan screenshot
```

## Rencana

| Minggu | Target |
| --- | --- |
| 1–2 | Sistem pertempuran inti ✅ (prototype) |
| 3 | Tangkis tepat waktu, AI lebih cerdas, polish kelas |
| 4 | Dialog, cutscene, alur bab, save/load |
| 5 | Aset final dari Higgsfield |
| 6 | Map dan dialog untuk 5 bab |
| 7 | Balancing dan pengujian di HP |
| 8 | Polish dan rilis Play Store |
