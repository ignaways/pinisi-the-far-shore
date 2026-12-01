# Pinisi: The Far Shore

Tactical RPG turn-based untuk Android (Godot 4.3). Seorang pemuda bernama Tama
berlayar bersama kru arwah di Dusk Sea, membantu mereka berdamai dengan
penyesalan sebelum sampai ke The Far Shore.

Status: **minggu 3–4 selesai** — tangkis tepat waktu, 6 musuh, skill Tama, dialog, peta laut, save/load, layar judul. Visual masih placeholder low-poly yang digambar lewat kode.

## Menjalankan

1. Buka folder ini di Godot 4.3 (Import → pilih `project.godot`).
2. Tekan F5. Scene utama: `scenes/main.tscn` (layar judul → peta laut → bab).
   Untuk mencoba pertempuran saja: buka `scenes/battle/battle.tscn` dan tekan F6.

### Cara bermain (prototype)

- Giliran ditentukan oleh **CT**: setiap unit mengisi CT sebesar SPD-nya, dan unit yang mencapai 100 mendapat giliran.
  Urutan giliran berikutnya ditampilkan di kiri atas.
- Dalam satu giliran: **Move** sekali dan **Attack/Skill** sekali, urutannya bebas. **Standby** mengakhiri giliran.
- **Tangkis (Parry):** saat musuh menyerang unitmu, lingkaran putih mengecil ke lingkaran emas. Tap saat keduanya bertemu: Perfect = tanpa damage + serangan balik, Good = setengah damage. Timing bisa diubah ke Easy di Settings.
- Unit dengan lebih dari satu skill: tombol **Skills** membuka daftar skill.
  Kalau giliran diakhiri tanpa bergerak atau beraksi, giliran berikutnya datang lebih cepat.
- Saat memilih target: tap sekali untuk melihat **preview damage/heal**, tap lagi (atau **Confirm**) untuk eksekusi.
- Setelah bergerak tapi sebelum beraksi, tombol Move berubah jadi **Undo**.
- Tap unit mana pun (badannya juga bisa) untuk melihat kartunya di kiri bawah.
- **Speed x2**: percepat giliran musuh. **Auto**: pihak pemain dimainkan AI. **Restart**: ulang pertempuran.
- Di peta laut, tap pulau untuk melihat kartunya lalu **Set Sail**. Setelah prolog, Banda, Morotai, dan Kei bebas dipilih urutannya; Weh terbuka setelah ketiganya.

| Unit | Job | Skill |
| --- | --- | --- |
| Tama | Wanderer | Lantern Slash; belajar Kindled Mend (Banda), Steadfast (Morotai), Tide Pin (Kei) |
| Maren | Healer | Mend: menyembuhkan ally/diri sendiri, jarak 0–3 |
| Kael | Warden | Bulwark: DEF x2 sampai giliran berikutnya |
| Oren | Harpooner | Pinning Harpoon: serangan jarak 2–4, MOVE target -2 |

## Tes otomatis (headless)

```bash
godot --headless --path . --script res://tests/run_tests.gd -- sims=60
```

Berisi unit test (grid, data, timing tangkis, save/load, dialog), tes input, tes alur prolog dari awal
sampai akhir, dan simulasi banyak pertempuran AI vs AI untuk mengecek error, macet, dan balance.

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
scripts/data/game_data.gd      Data skill, unit, map (layout teks: . lantai, # blok, ~ air), dan bab
scripts/data/story_data.gd     Karakter, latar, dan naskah dialog
scripts/core/game_state.gd     Autoload GameState: progres, skill Tama, pengaturan, save/load
scripts/story/                 Dialog, peta laut, layar judul, pengaturan
scripts/main.gd                Alur game: judul → peta laut → langkah-langkah bab
scripts/battle/parry_prompt.gd Lingkaran tangkis tepat waktu
tests/                         Tes headless dan screenshot
```

## Rencana

Lihat [docs/ROADMAP.md](docs/ROADMAP.md) untuk urutan pengembangan per minggu.
