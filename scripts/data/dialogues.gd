extends RefCounted
## Dialogue trees.
##
## Each dialogue has:
##   "entry": list of {"if": [...conditions], "node": id}; the first match starts.
##   "nodes": id -> {speaker, text, extra, effects, options}
##
## Conditions (hidden; option just doesn't appear if false):
##   "flag_name", "!flag_name", "has:item", "perk:id",
##   "quest_active:id", "quest_done:id"
##
## "req" on an option is a VISIBLE threshold check (Fallout: New Vegas style):
##   {"violence": 2}  or  {"perk": "forked_tongue"}
##   If not met, the option is shown greyed out and can't be picked.
##
## Effects: {"flag": x} {"unflag": x} {"give": item} {"take": item}
##   {"rep": [faction, n]} {"quest_start": id} {"quest_stage": [id, stage]}
##   {"outcome": [quest_id, "violence" | "peace" | "cunning"]}
##
## "extra": [{"if": [...], "text": "..."}] adds paragraphs when conditions match.
## That's how the world remembers your choices in later conversations.

const DATA := {
	"bolg": {
		"entry": [
			{"if": ["bolg_spared"], "node": "after_spared"},
			{"if": ["bolg_tricked"], "node": "after_tricked"},
			{"if": ["bolg_informant"], "node": "after_informant"},
			{"if": ["has:glass_eye"], "node": "demand"},
			{"if": ["quest_active:bolg_tithe"], "node": "waiting"},
			{"if": [], "node": "greet"},
		],
		"nodes": {
			"greet": {
				"text": "\"HOLD, little brother.\"\n\nBolg plants himself in your way. Under his hood there's nothing but dark and two coals for eyes.\n\n\"The wind says the sand coughed up an old-thing by the ruin. Old-things belong to the Masters. Fetch it. Bring it to me. I will carry it to them.\"",
				"effects": [{"quest_start": "bolg_tithe"}],
				"options": [
					{"text": "\"Why do the Masters want old-things?\"", "next": "why"},
					{"text": "\"Why should I fetch anything for you?\"", "next": "why_me"},
					{"text": "\"I'll look.\" [Leave]", "next": "end"},
				],
			},
			"why": {
				"text": "Bolg shrugs. It's like watching a landslide.\n\n\"The Masters see things in the old-things that we can't. Pictures of the small soft ones. The ones who came before.\" He spits into the sand. \"Ugly little gods.\"",
				"options": [
					{"text": "\"Why should I fetch anything for you?\"", "next": "why_me"},
					{"text": "\"I'll look.\" [Leave]", "next": "end"},
				],
			},
			"why_me": {
				"text": "\"Because today I am bigger than you. Maybe not tomorrow. Today.\"",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
			"waiting": {
				"text": "\"Still empty hands, little brother. The ruin. Go.\"",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
			"demand": {
				"text": "Bolg's hood turns toward the glint in your fist.\n\n\"There. Give it.\"",
				"effects": [{"quest_start": "bolg_tithe"}, {"quest_stage": ["bolg_tithe", "confront"]}],
				"options": [
					{"text": "\"Why do you want it so badly?\"", "next": "demand_why"},
					{"text": "Hold it up to the light. \"This glass is cursed. It ate the last ogre who held it.\"",
						"req": {"cunning": 1}, "next": "lie"},
					{"text": "\"We both serve the Horde. Walk with me and we'll bring it to the Masters together.\"",
						"req": {"peace": 2}, "next": "together"},
					{"text": "Put him in the sand before he can blink.",
						"req": {"violence": 2}, "next": "fast_fight"},
					{"text": "\"No.\"", "next": "fight"},
				],
			},
			"demand_why": {
				"text": "\"Because the Master who gets it will remember the ogre who brought it. And I am tired of being forgotten.\"",
				"options": [
					{"text": "Hold it up to the light. \"This glass is cursed. It ate the last ogre who held it.\"",
						"req": {"cunning": 1}, "next": "lie"},
					{"text": "\"No.\"", "next": "fight"},
				],
			},
			"fight": {
				"text": "Bolg swings first. It's like being hit by a falling wall, and like a wall, you barely feel it. You hit back harder. Again. Again.\n\nBolg folds into the sand, wheezing through his hood.",
				"options": [
					{"text": "Finish it. Crush his throat.", "next": "killed",
						"effects": [{"flag": "bolg_dead"}, {"outcome": ["bolg_tithe", "violence"]}]},
					{"text": "Leave him breathing. \"Remember who spared you.\"", "next": "spared_now",
						"effects": [{"flag": "bolg_spared"}, {"outcome": ["bolg_tithe", "peace"]}]},
					{"text": "Kneel close. \"Tell the Masters you found it. Then tell me everything they say.\"",
						"req": {"cunning": 1}, "next": "informant_now",
						"effects": [{"flag": "bolg_informant"}, {"outcome": ["bolg_tithe", "cunning"]}]},
				],
			},
			"fast_fight": {
				"text": "He never sees it coming. One blow, and Bolg is a heap of robe in the sand.",
				"options": [
					{"text": "Finish it.", "next": "killed",
						"effects": [{"flag": "bolg_dead"}, {"outcome": ["bolg_tithe", "violence"]}]},
				],
			},
			"together": {
				"text": "Bolg is quiet for a long time. Then he laughs, a sound like gravel in a drum.\n\n\"Together. Fine. You are strange, little brother.\"",
				"options": [
					{"text": "[Leave]", "next": "end",
						"effects": [{"flag": "bolg_spared"}, {"outcome": ["bolg_tithe", "peace"]}]},
				],
			},
			"lie": {
				"text": "Bolg takes a step back. Then another.\n\n\"...Cursed?\" Under the hood, something swallows.",
				"options": [
					{"text": "\"Bury yourself in the dunes until sunset. It's the only cure.\"", "next": "tricked_now",
						"effects": [{"flag": "bolg_tricked"}, {"outcome": ["bolg_tithe", "cunning"]}]},
					{"text": "Laugh. \"No. But you believed it.\"", "next": "fight"},
				],
			},
			"killed": {
				"text": "Bolg stops wheezing. The wind starts burying him almost at once. His rope belt lies loose in the sand.",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
			"spared_now": {
				"text": "You let go. Bolg rolls onto his back and stares up at the poison-yellow sky for a long moment.\n\n\"...I will remember, little brother.\"",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
			"informant_now": {
				"text": "Bolg's coal-eyes flick to you, then away.\n\n\"...I will listen. I always listen.\"",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
			"tricked_now": {
				"text": "Bolg is already lumbering toward the dunes, holding his hands away from his body like they belong to someone else.",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
			"after_spared": {
				"text": "Bolg nods, slowly.\n\n\"The Masters' stone hums in your hut. It wants you, not me.\"",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
			"after_tricked": {
				"text": "Bolg is buried to the chest, staring at the sun.\n\n\"Is it sunset yet?\"",
				"options": [
					{"text": "\"Not yet.\" [Leave]", "next": "end"},
				],
			},
			"after_informant": {
				"text": "\"Nothing from the Masters yet. Your stone hums, though. Go and listen.\"",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
		},
	},

	"stone": {
		"entry": [
			{"if": ["quest_done:the_call"], "node": "quiet"},
			{"if": ["quest_done:bolg_tithe"], "node": "call"},
			{"if": [], "node": "dormant"},
		],
		"nodes": {
			"dormant": {
				"speaker": "The Listening Stone",
				"text": "A slab of black glass taller than you. Cold, even here. You press a palm to it.\n\nNothing answers. Not yet.",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
			"call": {
				"speaker": "A Master (inside your skull)",
				"text": "The moment your hand touches the stone, a voice opens inside your head like a door you didn't know was there.\n\n\"Little ogre. We felt you in the sand today.\"",
				"extra": [
					{"if": ["bolg_dead"], "text": "\"Bolg's mind went out like a coal dropped in water. You did that. Good. Or not good. We have not decided.\""},
					{"if": ["bolg_spared"], "text": "\"Bolg's mind is a bruise with your name on it. He will follow you now, whether he knows it or not.\""},
					{"if": ["bolg_tricked"], "text": "\"Bolg is sitting in a dune waiting for a sunset that won't cure him. We laughed. We don't laugh often.\""},
					{"if": ["bolg_informant"], "text": "\"Bolg thinks he spies for you. He spies for us. Now, so do you.\""},
					{"if": ["has:glass_eye"], "text": "\"And you carry an old-thing. We see it through your eyes. Keep it close. For now.\""},
				],
				"effects": [{"quest_start": "the_call"}],
				"options": [
					{"text": "\"What do you want?\"", "next": "probe"},
				],
			},
			"probe": {
				"speaker": "A Master (inside your skull)",
				"text": "\"We want to know what you are.\"\n\nSomething presses against the inside of your skull, cold fingers in warm mud, sorting.",
				"options": [
					{"text": "Show them stillness. Let them look.", "next": "end_call",
						"effects": [{"outcome": ["the_call", "peace"]}]},
					{"text": "Show them the fist. Push back.", "next": "end_call",
						"effects": [{"outcome": ["the_call", "violence"]}]},
					{"text": "Show them a false memory: a meek ogre who fetches things.",
						"req": {"cunning": 2}, "next": "end_call",
						"effects": [{"outcome": ["the_call", "cunning"]}]},
					{"text": "Grab the thought reaching into you, and crush it.",
						"req": {"violence": 2}, "next": "end_call",
						"effects": [{"flag": "hurt_a_master"}, {"outcome": ["the_call", "violence"]}]},
					{"text": "Ask them, gently, what they're afraid of.",
						"req": {"peace": 2}, "next": "afraid",
						"effects": [{"outcome": ["the_call", "peace"]}]},
					{"text": "\"Bolg tried to take the old-thing. Ask him why.\"",
						"req": {"perk": "forked_tongue"}, "next": "end_call",
						"effects": [{"flag": "framed_bolg"}, {"outcome": ["the_call", "cunning"]}]},
				],
			},
			"afraid": {
				"speaker": "A Master (inside your skull)",
				"text": "The pressure stops. For a moment, nothing.\n\n\"...The small soft ones. We are afraid of the small soft ones.\"",
				"options": [{"text": "...", "next": "end_call"}],
			},
			"end_call": {
				"speaker": "A Master (inside your skull)",
				"text": "The pressure lifts. The voice leaves something behind, like a stone in a shoe:\n\n[b]A stray human has been seen in the Glass Flats. Bring it to us.[/b]",
				"options": [{"text": "[Take your hand off the stone]", "next": "end"}],
			},
			"quiet": {
				"speaker": "The Listening Stone",
				"text": "The stone is silent. The Glass Flats are waiting.",
				"options": [{"text": "[Leave]", "next": "end"}],
			},
		},
	},
}
