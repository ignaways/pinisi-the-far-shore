extends RefCounted
## Static game data for the prototype: unit definitions and the first battle map.
## All in-game text is English (default language).

const PLAYER_UNITS := {
	"tama": {
		"id": "tama", "name": "Tama", "job": "Wanderer",
		"hp": 34, "atk": 10, "defense": 5, "mag": 3, "spd": 7, "move": 4,
		"range": [1, 1], "color": "e8b04a",
		"skill": {
			"name": "Lantern Slash", "desc": "A heavy strike (x1.6).",
			"type": "damage", "power": 1.6, "range": [1, 1], "target": "enemy", "cooldown": 2,
		},
	},
	"maren": {
		"id": "maren", "name": "Maren", "job": "Healer",
		"hp": 26, "atk": 6, "defense": 3, "mag": 10, "spd": 6, "move": 3,
		"range": [1, 1], "color": "7fc98b",
		"skill": {
			"name": "Mend", "desc": "Heal an ally or yourself (MAG x1.4).",
			"type": "heal", "power": 1.4, "range": [0, 3], "target": "ally", "cooldown": 1,
		},
	},
	"kael": {
		"id": "kael", "name": "Kael", "job": "Warden",
		"hp": 42, "atk": 9, "defense": 8, "mag": 1, "spd": 4, "move": 3,
		"range": [1, 1], "color": "7d9bd6",
		"skill": {
			"name": "Bulwark", "desc": "Double DEF until your next turn.",
			"type": "guard", "power": 0.0, "range": [0, 0], "target": "self", "cooldown": 2,
		},
	},
	"oren": {
		"id": "oren", "name": "Oren", "job": "Harpooner",
		"hp": 28, "atk": 9, "defense": 3, "mag": 2, "spd": 5, "move": 3,
		"range": [2, 4], "color": "d98a6a",
		"skill": {
			"name": "Pinning Harpoon", "desc": "Hit (x1.0) and cut the target's MOVE by 2 next turn.",
			"type": "pin", "power": 1.0, "range": [2, 4], "target": "enemy", "cooldown": 2,
		},
	},
}

const ENEMY_UNITS := {
	"drowned": {
		"id": "drowned", "name": "Drowned", "job": "The Drowned",
		"hp": 28, "atk": 11, "defense": 3, "mag": 0, "spd": 5, "move": 3,
		"range": [1, 1], "color": "5f8a8b", "skill": {},
	},
	"spitter": {
		"id": "spitter", "name": "Brine Spitter", "job": "The Drowned",
		"hp": 20, "atk": 10, "defense": 2, "mag": 0, "spd": 6, "move": 2,
		"range": [2, 3], "color": "4c6f86", "skill": {},
	},
	"hulk": {
		"id": "hulk", "name": "Barnacle Hulk", "job": "The Drowned",
		"hp": 46, "atk": 14, "defense": 6, "mag": 0, "spd": 3, "move": 2,
		"range": [1, 1], "color": "3f5a5e", "skill": {},
	},
}

## Prototype skirmish on a 9x9 flat isometric grid.
const PROTOTYPE_MAP := {
	"name": "Banda Shore (prototype)",
	"width": 9,
	"height": 9,
	"obstacles": [[3, 3], [5, 5], [3, 5], [5, 3], [1, 4], [7, 4], [4, 1], [4, 7]],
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
		{"id": "drowned", "cell": [8, 2]},
	],
}
