# Pinisi: The Far Shore

Tactical RPG turn-based untuk Android (Godot 4.3). Seorang pemuda bernama Tama
berlayar bersama kru arwah di Dusk Sea, membantu mereka berdamai dengan
penyesalan sebelum sampai ke The Far Shore.

Status: **fondasi battle (minggu 2)** — UI modern, visual placeholder low-poly, masih memakai aset sementara yang digambar lewat kode.

## Menjalankan

1. Buka folder ini di Godot 4.3 (Import → pilih `project.godot`).
2. Tekan F5. Scene utama: `scenes/battle/battle.tscn`.

### Cara bermain (prototype)

- Giliran ditentukan oleh **CT**: setiap unit mengisi CT sebesar SPD-nya, dan unit yang mencapai 100 mendapat giliran.
  Urutan giliran berikutnya ditampilkan di kiri atas.
- Dalam satu giliran: **Move** sekali dan **Attack/Skill** sekali, urutannya bebas. **Wait** mengakhiri giliran.
  Kalau giliran diakhiri tanpa bergerak atau beraksi, giliran berikutnya datang lebih cepat.
- Saat memilih target: tap sekali untuk melihat **preview damage/heal**, tap lagi (atau **Confirm**) untuk eksekusi.
- Setelah bergerak tapi sebelum beraksi, tombol Move berubah jadi **Undo**.
- Tap unit mana pun (badannya juga bisa) untuk melihat kartunya di kiri bawah.
- **Speed x2**: percepat giliran musuh. **Auto**: pihak pemain dimainkan AI. **Restart**: ulang pertempuran.
- Setelah menang, **Continue** membawa ke map berikutnya (Banda Shore → Kei Shallows).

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
xvfb-run -a godot --path . --resolution 1600x720 --script res://tests/screenshot.gd -- out=/tmp/shot.png frames=90 map=1 scenario=forecast
```

## Struktur

```
scenes/battle/battle.tscn      Scene pertempuran
scripts/battle/battle.gd       Alur giliran, input, rendering papan
scripts/battle/battle_hud.gd   Tombol, info, forecast, layar hasil
scripts/battle/battle_grid.gd  Grid isometrik, pathfinding, jangkauan
scripts/battle/battle_unit.gd  Unit dan gambar placeholder
scripts/battle/battle_ai.gd    AI musuh (dan mode Auto)
scripts/ui/                    Tombol HUD (bulat/diamond/pill + ikon), HP bar, strip giliran
scripts/data/game_data.gd      Data unit, skill, dan map (layout teks: . lantai, # blok, ~ air)
tests/                         Tes headless dan screenshot
```

## Rencana

Lihat [docs/ROADMAP.md](docs/ROADMAP.md) untuk urutan pengembangan per minggu.
