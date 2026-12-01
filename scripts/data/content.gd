extends RefCounted
## Game content tables. Edit these to add stats, items, perks, quests.

const STATS := {
	"peace": {
		"name": "Peace", "color": "#8fc4e8",
		"desc": "Restraint, mercy, and the strange strength of not hitting things.",
	},
	"violence": {
		"name": "Violence", "color": "#e0694f",
		"desc": "Might makes right. The Horde's oldest law, written in knuckles.",
	},
	"cunning": {
		"name": "Cunning", "color": "#9bd36a",
		"desc": "Lies, leverage, and making bigger ogres do what you want.",
	},
}

const FACTIONS := {
	"horde": "The Horde",
	"masters": "The Psion Masters",
	"strays": "The Strays (humans)",
}

const ITEMS := {
	"glass_eye": {
		"name": "Glass Eye",
		"desc": "A thick disc of clear glass in a black ring, tiny marks around the rim. "
			+ "Look through it and the world jumps closer. The Masters want every old-thing like this.",
	},
	"bolg_belt": {
		"name": "Bolg's Rope Belt",
		"desc": "Knotted the Horde way: one knot for every winter survived. Bolg had eleven.",
	},
	"brine_skin": {
		"name": "Brine-Skin",
		"desc": "A stitched bladder of bitter water. Ogres drink what would kill the small soft ones.",
	},
}

const PERKS := {
	"bloodied_knuckles": {
		"name": "Bloodied Knuckles",
		"desc": "The Horde steps aside for a fist that finishes the job.",
	},
	"taste_for_it": {
		"name": "Taste for It",
		"desc": "Something in you liked that. You'll notice violent openings others miss.",
	},
	"mercys_debt": {
		"name": "Mercy's Debt",
		"desc": "Bolg owes you his life. Ogres forget names, never debts.",
	},
	"steady_breath": {
		"name": "Steady Breath",
		"desc": "You stopped when every muscle said keep going. The poison air feels thinner.",
	},
	"forked_tongue": {
		"name": "Forked Tongue",
		"desc": "Ogres believe what they fear. Certain lies are now open to you.",
	},
	"eyes_in_the_sand": {
		"name": "Eyes in the Sand",
		"desc": "You've learned to make others watch for you.",
	},
	"still_water": {
		"name": "Still Water",
		"desc": "The Masters found calm in you. Calm is rare in an ogre. They are curious.",
	},
	"iron_skull": {
		"name": "Iron Skull",
		"desc": "You pushed back against a Master's mind. It hurt them. They will remember.",
	},
	"mirror_mind": {
		"name": "Mirror Mind",
		"desc": "You can show a Psion exactly what it expects to see.",
	},
}

## Quests run in sequence. Each ends with a choice: violence, peace or cunning.
## The chosen outcome gives +1 to that stat, its perks and reputation, then
## starts the next quest.
const QUESTS := {
	"bolg_tithe": {
		"title": "Sand-Tithe",
		"start_stage": "find",
		"stages": {
			"find": "Bolg says the sand coughed up an old-thing near the ruin. "
				+ "The Masters want it. He wants to be the one who brings it.",
			"confront": "You found the Glass Eye. Bolg wants it. Deal with Bolg.",
		},
		"outcomes": {
			"violence": {
				"summary": "You put Bolg in the sand for good.",
				"perks": ["bloodied_knuckles", "taste_for_it"],
				"rep": {"horde": 1},
			},
			"peace": {
				"summary": "You beat Bolg, then let him live.",
				"perks": ["mercys_debt", "steady_breath"],
				"rep": {"horde": -1, "masters": 1},
			},
			"cunning": {
				"summary": "You made Bolg do what you wanted without spilling a drop.",
				"perks": ["forked_tongue", "eyes_in_the_sand"],
				"rep": {"masters": 1},
			},
		},
		"next": "the_call",
	},
	"the_call": {
		"title": "The Listening Stone",
		"start_stage": "touch",
		"stages": {
			"touch": "The Masters' stone in your hut is humming. Answer it.",
		},
		"outcomes": {
			"peace": {
				"summary": "You let the Masters look, and showed them stillness.",
				"perks": ["still_water"],
				"rep": {"masters": 1},
			},
			"violence": {
				"summary": "You shoved a Master out of your skull.",
				"perks": ["iron_skull"],
				"rep": {"masters": -2, "horde": 1},
			},
			"cunning": {
				"summary": "You showed the Masters a meek ogre. They believed it.",
				"perks": ["mirror_mind"],
				"rep": {"masters": 1},
			},
		},
		"next": "glass_flats",
	},
	"glass_flats": {
		"title": "The Glass Flats",
		"start_stage": "seek",
		"stages": {
			"seek": "A stray human was seen in the Glass Flats. The Masters want it brought to them. "
				+ "(This is the end of the current build.)",
		},
		"outcomes": {},
	},
}
