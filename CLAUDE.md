# Pinisi: The Far Shore — notes for Claude

- Engine: Godot 4.3, GL Compatibility renderer, Android target, landscape 1280x720.
- All in-game text is English. Talk to the developer in Indonesian.
- Scripts reference each other with `preload` constants, not `class_name`
  (keeps headless runs working without an editor import).
- Game data (units, skills, maps) lives in `scripts/data/game_data.gd`; keep logic out of it.
- `battle.gd` must keep working with `anim_speed = 0` (instant, used by tests).
- Before committing, run the headless tests and keep them green:
  `godot --headless --path . --script res://tests/run_tests.gd -- sims=60`
  Balance target per map: AI-controlled players (no parries) win roughly 55–75%;
  the prologue (lantern_deck) is a tutorial and may sit near 100%. 60 sims is a smoke test
  (30 per map, noisy); judge balance with `-- sims=200` or more.
- Visual check: `xvfb-run -a godot --path . --resolution 1600x720 --script res://tests/screenshot.gd -- out=/tmp/shot.png frames=400 scenario=forecast`
  (battle: none, auto, forecast, result, parry, skills; story: title, seamap, dialog; `map=N`).
  Check 1280x720 and 1600x720.
- UI lives in `battle_hud.gd` (signals only); `battle.gd` owns rules and state.
- Actions are strings: "attack" or "skill:<index>" into `unit.skills`.
- Flow: `scenes/main.tscn` (main.gd) → title → sea map → chapter steps (dialog / battle).
  GameState is an autoload; use `get_node_or_null("/root/GameState")` so scenes still run alone.
  In `--script` test runs autoloads appear only after the first frames.
- Story text lives in `scripts/data/story_data.gd` (GDScript, so no export filter is needed).
- Roadmap: `docs/ROADMAP.md` — tick items off as they land.
- Story bible (design source of truth) is kept outside the repo, in Claude Docs.
