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
## Rows are y (top to bottom), columns are x. Spawn cells are [x, y].
## The order here is also the order of "Continue" in standalone battle mode.
const MAPS := [
	{
		"id": "lantern_deck",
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
		"id": "kei_shallows",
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

## Chapters in story order. Steps run in sequence: {"dialog": id} or {"battle": map id}.
## `teaches_tama`: skill Tama learns when this chapter is completed.
## `pos`: island position on the sea map (0..1 of the screen).
const CHAPTERS := [
	{
		"id": "prologue", "title": "Prologue", "name": "The Lantern Ship", "playable": true,
		"pos": [0.13, 0.62],
		"steps": [{"dialog": "prologue_intro"}, {"battle": "lantern_deck"}, {"dialog": "prologue_outro"}],
	},
	{
		"id": "ch1", "title": "Chapter 1", "name": "Banda", "playable": true, "teaches_tama": "kindled_mend",
		"pos": [0.3, 0.36],
		"steps": [{"dialog": "ch1_intro"}, {"battle": "banda_shore"}, {"dialog": "ch1_outro"}],
	},
	{
		"id": "ch2", "title": "Chapter 2", "name": "Morotai", "playable": false, "teaches_tama": "steadfast",
		"pos": [0.47, 0.64], "steps": [],
	},
	{
		"id": "ch3", "title": "Chapter 3", "name": "Kei", "playable": false, "teaches_tama": "tide_pin",
		"pos": [0.62, 0.34], "steps": [],
	},
	{
		"id": "ch4", "title": "Chapter 4", "name": "Weh", "playable": false,
		"pos": [0.76, 0.62], "steps": [],
	},
	{
		"id": "final", "title": "Final", "name": "Seram", "playable": false,
		"pos": [0.88, 0.32], "steps": [],
	},
]
