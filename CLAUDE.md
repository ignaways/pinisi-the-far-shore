# Pinisi: The Far Shore — notes for Claude

- Engine: Godot 4.3, GL Compatibility renderer, Android target, landscape 1280x720.
- All in-game text is English. Talk to the developer in Indonesian.
- Scripts reference each other with `preload` constants, not `class_name`
  (keeps headless runs working without an editor import).
- Game data (units, skills, maps) lives in `scripts/data/game_data.gd`; keep logic out of it.
- `battle.gd` must keep working with `anim_speed = 0` (instant, used by tests).
- Before committing, run the headless tests and keep them green:
  `godot --headless --path . --script res://tests/run_tests.gd -- sims=60`
  Target balance for the prototype map: AI-controlled players win roughly 55–75%.
- Visual check: `xvfb-run -a godot --path . --script res://tests/screenshot.gd -- out=/tmp/shot.png frames=90`
- Story bible (design source of truth) is kept outside the repo, in Claude Docs.
