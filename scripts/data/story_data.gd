extends RefCounted
## Story text: characters, backgrounds and dialog scripts (English).
## Dialog line formats:
##   ["speaker_id", "expression", "Text"]   speaker "" = narrator
##   ["@bg", "background_id"]                change background (with a short fade)
##   ["@fade"]                               fade to black and back
## Expressions are kept for the final portraits (week 5); placeholders ignore them.
## This is a first draft of the script; it gets a full pass in week 6.

const CHARACTERS := {
	"tama": {"name": "Tama", "color": "e8b04a"},
	"lira": {"name": "Lira", "color": "e9a6b8"},
	"maren": {"name": "Maren", "color": "7fc98b"},
	"kael": {"name": "Kael", "color": "7d9bd6"},
	"oren": {"name": "Oren", "color": "d98a6a"},
	"ferryman": {"name": "The Ferryman", "color": "9b8fc7"},
}

## Placeholder backgrounds: vertical gradients (top, middle, bottom).
const BACKGROUNDS := {
	"deck_dusk": ["191329", "3b2a4f", "b86d55"],
	"banda": ["1d2224", "3c4a3a", "a7794a"],
	"sea_night": ["0c0f1c", "1b2540", "3a3f66"],
}

const DIALOGS := {
	"prologue_intro": [
		["@bg", "deck_dusk"],
		["", "", "The sky has been the colour of dusk for as long as anyone aboard can remember."],
		["", "", "A young man wakes on the deck of an old ship, a cracked compass clenched in his hand."],
		["maren", "stern", "Up you get. You've slept through two lantern-lightings already."],
		["tama", "confused", "Where... is this? I can't remember how I got here."],
		["maren", "soft", "Nobody does, at first. This is the Lantern Ship. I'm Maren. I patch people up."],
		["kael", "wry", "She means she shouts at people until they stop bleeding. I'm Kael. Warden. Don't ask what I guard."],
		["oren", "quiet", "...Oren."],
		["ferryman", "calm", "Welcome aboard, Tama. We sail for the Far Shore. Rest while the sea is quiet."],
		["tama", "confused", "How do you know my name?"],
		["ferryman", "calm", "Every soul aboard has a name. Few can still hear it."],
		["", "", "At the stern, a little girl sits drawing the same harbour over and over. She does not look up."],
		["", "", "Then the water begins to churn."],
		["oren", "alarmed", "Drowned! Port side!"],
		["kael", "grim", "On your feet, Tama. If you can hold a lantern, you can hold a blade."],
	],
	"prologue_outro": [
		["maren", "wry", "Not bad, for someone who doesn't remember his own boots."],
		["tama", "uneasy", "Those things... they were people once, weren't they?"],
		["ferryman", "calm", "Souls who held their regrets too tightly, for too long. The sea takes the rest."],
		["@fade"],
		["", "", "Ahead, an island rises from the dusk. The air smells of nutmeg, and of something rotten underneath."],
		["maren", "pained", "...Banda."],
		["ferryman", "calm", "The ship cannot pass while an island stands in our way. Each island belongs to someone aboard."],
		["kael", "soft", "And that one, I'd wager, belongs to our healer."],
		["", "", "Maren does not answer. She is already looking toward the shore."],
		["", "", "In Tama's hand, the cracked compass turns. Not toward the island, but back the way they came."],
	],
	"ch1_intro": [
		["@bg", "banda"],
		["", "", "Banda Island. A spice garden swallowed by roots, and a house of medicine choked with wilted flowers."],
		["maren", "pained", "I know this place. I worked here the year the fever came."],
		["tama", "soft", "You don't have to go in."],
		["maren", "stern", "Yes, I do. That's the whole point of an island, isn't it?"],
		["", "", "Inside, every bed is empty but one: a small bed by the window, overgrown with dark vines."],
		["maren", "breaking", "My daughter's. I was three streets away, holding a stranger's hand, when she..."],
		["kael", "soft", "Maren."],
		["maren", "breaking", "I chose them over her. Every single night, I chose them."],
		["", "", "The vines shudder. Something stirs among the roots, and the Drowned rise from the garden."],
		["oren", "quiet", "They feed on it. The guilt."],
		["tama", "determined", "Then let's give them nothing to eat."],
	],
	"ch1_outro": [
		["", "", "When the last of the Drowned sinks into the soil, a breeze moves through the garden."],
		["", "", "On the little bed, beneath the vines, lies a folded drawing."],
		["tama", "soft", "It's a picture. A woman in a healer's apron, and a crowd of very tall people behind her."],
		["", "", "Lira, who followed them ashore without a word, points at the tall figures. Then at Maren."],
		["maren", "tearful", "She drew everyone I helped. She wasn't angry. She was proud of me."],
		["maren", "tearful", "All this time I thought she was waiting for me to come home. She was waiting for me to stop apologising."],
		["", "", "The roots loosen. The wilted flowers lift their heads. Somewhere across the water, a bell rings."],
		["ferryman", "calm", "The island lets us pass. Well done, Maren."],
		["maren", "soft", "Tama. Come here. Hold out your hands."],
		["", "", "Warmth spreads through Tama's fingers, like a lantern lit from within."],
		["maren", "wry", "Kindled Mend. Someone ought to patch the others up when I'm busy."],
		["", "", "As the ship leaves Banda behind, Maren glances at the deck where Tama stands. She frowns, and says nothing."],
	],
}
