extends RefCounted
## Static game data: skills, units, battle maps and chapters.
## All in-game text is English (default language). No logic here.

## Skill types: damage, pin (damage + MOVE -2), heal (MAG x power + flat),
## guard (DEF x2 until next turn), drain (damage, heals self for half).
## Targets: enemy, ally (incl. self when range starts at 0), self.
const SKILLS := {
	"lantern_slash": {
		"name": "Lantern Slash", "short": "Slash", "desc": "A heavy strike (x1.6).",
		"type": "damage", "power": 1.6, "range": [1, 1], "target": "enemy", "cooldown": 2,
	},
	"kindled_mend": {
		"name": "Kindled Mend", "short": "Kindle", "desc": "Learned from Maren. Heal an ally or yourself.",
		"type": "heal", "power": 1.0, "flat": 8, "range": [0, 2], "target": "ally", "cooldown": 3,
	},
	"steadfast": {
		"name": "Steadfast", "short": "Steady", "desc": "Learned from Kael. Double DEF until your next turn.",
		"type": "guard", "power": 0.0, "range": [0, 0], "target": "self", "cooldown": 3,
	},
	"tide_pin": {
		"name": "Tide Pin", "short": "Tide Pin", "desc": "Learned from Oren. Hit from range (x0.9), MOVE -2.",
		"type": "pin", "power": 0.9, "range": [2, 3], "target": "enemy", "cooldown": 3,
	},
	"mend": {
		"name": "Mend", "short": "Mend", "desc": "Heal an ally or yourself (MAG x1.4).",
		"type": "heal", "power": 1.4, "flat": 0, "range": [0, 3], "target": "ally", "cooldown": 1,
	},
	"bulwark": {
		"name": "Bulwark", "short": "Bulwark", "desc": "Double DEF until your next turn.",
		"type": "guard", "power": 0.0, "range": [0, 0], "target": "self", "cooldown": 2,
	},
	"pinning_harpoon": {
		"name": "Pinning Harpoon", "short": "Pin", "desc": "Hit (x1.0) and cut the target's MOVE by 2 next turn.",
		"type": "pin", "power": 1.0, "range": [2, 4], "target": "enemy", "cooldown": 2,
	},
	# Enemy skills
	"crushing_tide": {
		"name": "Crushing Tide", "short": "Crush", "desc": "A slow, brutal blow (x1.5).",
		"type": "damage", "power": 1.5, "range": [1, 1], "target": "enemy", "cooldown": 3,
	},
	"tide_song": {
		"name": "Tide Song", "short": "Song", "desc": "Mends a fellow Drowned.",
		"type": "heal", "power": 1.0, "flat": 6, "range": [0, 3], "target": "ally", "cooldown": 1,
	},
	"devour_light": {
		"name": "Devour Light", "short": "Devour", "desc": "Bites (x1.3) and heals for half the damage.",
		"type": "drain", "power": 1.3, "range": [1, 1], "target": "enemy", "cooldown": 2,
	},
}

const PLAYER_UNITS := {
	"tama": {
		"id": "tama", "name": "Tama", "job": "Wanderer",
		"hp": 34, "atk": 10, "defense": 5, "mag": 3, "spd": 7, "move": 4,
		"range": [1, 1], "color": "e8b04a", "skills": ["lantern_slash"],
	},
	"maren": {
		"id": "maren", "name": "Maren", "job": "Healer",
		"hp": 26, "atk": 6, "defense": 3, "mag": 10, "spd": 6, "move": 3,
		"range": [1, 1], "color": "7fc98b", "skills": ["mend"],
	},
	"kael": {
		"id": "kael", "name": "Kael", "job": "Warden",
		"hp": 42, "atk": 9, "defense": 8, "mag": 1, "spd": 4, "move": 3,
		"range": [1, 1], "color": "7d9bd6", "skills": ["bulwark"],
	},
	"oren": {
		"id": "oren", "name": "Oren", "job": "Harpooner",
		"hp": 28, "atk": 9, "defense": 3, "mag": 2, "spd": 5, "move": 3,
		"range": [2, 4], "color": "d98a6a", "skills": ["pinning_harpoon"],
	},
}

## Six kinds of Drowned.
const ENEMY_UNITS := {
	"drowned": {
		"id": "drowned", "name": "Drowned", "job": "The Drowned",
		"hp": 28, "atk": 11, "defense": 3, "mag": 0, "spd": 5, "move": 3,
		"range": [1, 1], "color": "5f8a8b", "skills": [],
	},
	"spitter": {
		"id": "spitter", "name": "Brine Spitter", "job": "The Drowned",
		"hp": 20, "atk": 10, "defense": 2, "mag": 0, "spd": 6, "move": 2,
		"range": [2, 3], "color": "4c6f86", "skills": [],
	},
	"hulk": {
		"id": "hulk", "name": "Barnacle Hulk", "job": "The Drowned",
		"hp": 46, "atk": 14, "defense": 6, "mag": 0, "spd": 3, "move": 2,
		"range": [1, 1], "color": "3f5a5e", "skills": ["crushing_tide"],
	},
	"wraith": {
		"id": "wraith", "name": "Fog Wraith", "job": "The Drowned",
		"hp": 18, "atk": 9, "defense": 2, "mag": 0, "spd": 8, "move": 5,
		"range": [1, 1], "color": "8a9bb0", "skills": [],
	},
	"siren": {
		"id": "siren", "name": "Tide Siren", "job": "The Drowned",
		"hp": 22, "atk": 7, "defense": 3, "mag": 6, "spd": 6, "move": 3,
		"range": [1, 2], "color": "4f8a99", "skills": ["tide_song"],
	},
	"eater": {
		"id": "eater", "name": "Lantern Eater", "job": "The Drowned",
		"hp": 34, "atk": 11, "defense": 4, "mag": 0, "spd": 4, "move": 3,
		"range": [1, 1], "color": "3c4a52", "skills": ["devour_light"],
	},
}

## Battle maps. Layout: "." floor, "#" block, "~" water.
## `palette`: board colours (tile, rock, sea, water) and sky gradient, top to bottom.
## Rows are y (top to bottom), columns are x. Spawn cells are [x, y].
## The order here is also the order of "Continue" in standalone battle mode.
const MAPS := [
	{
		"id": "lantern_deck",
		"palette": {"tile": "8a6a52", "rock": "5a4436", "sea": "1f2f55", "water": "2f4e7a", "sky": ["191329", "33244a", "6b3f58", "b86d55"]},
		"name": "The Lantern Ship",
		"objective": "Drive the Drowned off the deck.",
		"layout": [
			"~~~...~~~",
			"~~.....~~",
			"~.......~",
			"~..#.#..~",
			"~.......~",
			"~..#.#..~",
			"~.......~",
			"~~.....~~",
			"~~~...~~~",
		],
		"players": [
			{"id": "tama", "cell": [4, 7]},
			{"id": "kael", "cell": [3, 7]},
			{"id": "maren", "cell": [4, 8]},
			{"id": "oren", "cell": [5, 8]},
		],
		"enemies": [
			{"id": "drowned", "cell": [4, 0]},
			{"id": "drowned", "cell": [3, 1]},
			{"id": "wraith", "cell": [6, 1]},
			{"id": "drowned", "cell": [5, 1]},
		],
	},
	{
		"id": "banda_shore",
		"palette": {"tile": "7f8a66", "rock": "6a6450", "sea": "24384f", "water": "34607a", "sky": ["1a2124", "34402f", "6f5a3c", "b07a4a"]},
		"name": "Banda Shore",
		"objective": "Defeat all the Drowned.",
		"layout": [
			".........",
			"....#....",
			".........",
			"...#.#...",
			".#.....#.",
			"...#.#...",
			".........",
			"....#....",
			".........",
		],
		"players": [
			{"id": "tama", "cell": [2, 7]},
			{"id": "kael", "cell": [1, 6]},
			{"id": "maren", "cell": [0, 8]},
			{"id": "oren", "cell": [1, 8]},
		],
		"enemies": [
			{"id": "drowned", "cell": [6, 1]},
			{"id": "drowned", "cell": [7, 2]},
			{"id": "spitter", "cell": [8, 0]},
			{"id": "hulk", "cell": [7, 0]},
			{"id": "siren", "cell": [8, 2]},
		],
	},
	{
		"id": "morotai_walls",
		"palette": {"tile": "7c8088", "rock": "565a66", "sea": "1e2a40", "water": "2f4a66", "sky": ["0f1420", "1e2738", "3b4458", "6a6a7a"]},
		"name": "Morotai Walls",
		"objective": "Break through the empty armour.",
		"layout": [
			".........",
			".##...##.",
			".#.....#.",
			".........",
			"...#.#...",
			".........",
			".#.....#.",
			".##...##.",
			".........",
		],
		"players": [
			{"id": "tama", "cell": [4, 8]},
			{"id": "kael", "cell": [3, 8]},
			{"id": "maren", "cell": [5, 8]},
			{"id": "oren", "cell": [4, 7]},
		],
		"enemies": [
			{"id": "hulk", "cell": [4, 0]},
			{"id": "drowned", "cell": [3, 1]},
			{"id": "drowned", "cell": [5, 1]},
			{"id": "spitter", "cell": [0, 0]},
			{"id": "wraith", "cell": [8, 0]},
		],
	},
	{
		"id": "kei_shallows",
		"palette": {"tile": "b8a888", "rock": "8a7f6a", "sea": "1f4a5e", "water": "3a8aa0", "sky": ["13233a", "22405a", "4f7f8a", "c49a6a"]},
		"name": "Kei Shallows",
		"objective": "Defeat all the Drowned.",
		"layout": [
			".........",
			"..#...#..",
			".........",
			"~~.~~~.~~",
			"~~.~~~.~~",
			".........",
			".#.....#.",
			".........",
			".........",
		],
		"players": [
			{"id": "tama", "cell": [4, 7]},
			{"id": "kael", "cell": [3, 7]},
			{"id": "maren", "cell": [4, 8]},
			{"id": "oren", "cell": [5, 8]},
		],
		"enemies": [
			{"id": "drowned", "cell": [2, 0]},
			{"id": "wraith", "cell": [6, 0]},
			{"id": "spitter", "cell": [3, 1]},
			{"id": "spitter", "cell": [5, 1]},
			{"id": "eater", "cell": [4, 0]},
			{"id": "drowned", "cell": [8, 1]},
		],
	},
]

## Chapters. Steps run in sequence: {"dialog": id} or {"battle": map id}.
## `requires`: chapters that must be cleared first, so Banda, Morotai and Kei
##   can be sailed to in any order after the prologue.
## `owner`: crew member whose regret the island holds (story_data character id).
## `teaches_tama`: skill Tama learns when this chapter is cleared.
## `theme`: look of the island on the sea map. `pos`: position on the map (0..1).
const CHAPTERS := [
	{
		"id": "prologue", "title": "Prologue", "name": "The Lantern Ship", "playable": true,
		"requires": [], "theme": "ship", "pos": [0.12, 0.56],
		"blurb": "Wake on the deck of the Lantern Ship and meet its crew.",
		"steps": [{"dialog": "prologue_intro"}, {"battle": "lantern_deck"}, {"dialog": "prologue_outro"}],
	},
	{
		"id": "ch1", "title": "Banda", "name": "The Spice Garden", "playable": true, "crew": true,
		"requires": ["prologue"], "owner": "maren", "teaches_tama": "kindled_mend",
		"theme": "spice", "pos": [0.3, 0.27],
		"blurb": "A house of medicine swallowed by roots. Maren's island.",
		"steps": [{"dialog": "ch1_intro"}, {"battle": "banda_shore"}, {"dialog": "ch1_outro"}],
	},
	{
		"id": "ch2", "title": "Morotai", "name": "The Rain Fortress", "playable": true, "crew": true,
		"requires": ["prologue"], "owner": "kael", "teaches_tama": "steadfast",
		"theme": "fort", "pos": [0.46, 0.6],
		"blurb": "An old fortress where the rain never stops. Kael's island.",
		"steps": [{"dialog": "ch2_intro"}, {"battle": "morotai_walls"}, {"dialog": "ch2_outro"}],
	},
	{
		"id": "ch3", "title": "Kei", "name": "The Drowned Village", "playable": true, "crew": true,
		"requires": ["prologue"], "owner": "oren", "teaches_tama": "tide_pin",
		"theme": "shallows", "pos": [0.61, 0.28],
		"blurb": "A fishing village under clear water. Oren's island.",
		"steps": [{"dialog": "ch3_intro"}, {"battle": "kei_shallows"}, {"dialog": "ch3_outro"}],
	},
	{
		"id": "ch4", "title": "Weh", "name": "Point Zero", "playable": false,
		"requires": ["ch1", "ch2", "ch3"], "owner": "lira",
		"theme": "harbor", "pos": [0.78, 0.47],
		"blurb": "A harbour frozen on the morning before the storm.",
		"steps": [],
	},
	{
		"id": "final", "title": "Seram", "name": "The Last Fog", "playable": false,
		"requires": ["ch4"], "owner": "ferryman",
		"theme": "dark", "pos": [0.91, 0.22],
		"blurb": "The Ferryman waits where the fog is thickest.",
		"steps": [],
	},
]

## Plays once, right after the second crew island is cleared (any order).
const MIDPOINT := {"after_crew_cleared": 2, "dialog": "twist", "flag": "twist_seen"}
