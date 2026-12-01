extends Node
## Autoload "GameState": the player's stats, perks, inventory, quests,
## reputation and world flags, plus save/load. Everything that should
## survive a save lives here.

signal changed
signal toast(text: String)
signal level_up(info: Dictionary)

const Content := preload("res://scripts/data/content.gd")
const SAVE_PATH := "user://save.json"
const STAT_IDS := ["peace", "violence", "cunning"]

var stats := {}
var perks: Array = []
var inventory: Array = []
var flags := {}
var reputation := {}
## quest id -> {"state": "active"|"done", "stage": String, "outcome": String}
var quests := {}
var current_area := "desert"
var player_pos = null
var in_dialogue := false
## Items invented in custom levels: id -> {"name", "desc"}
var custom_items := {}


func _ready() -> void:
	new_game()


func new_game() -> void:
	stats = {"peace": 1, "violence": 1, "cunning": 1}
	perks = []
	inventory = []
	flags = {}
	reputation = {}
	for f in Content.FACTIONS:
		reputation[f] = 0
	quests = {}
	custom_items = {}
	current_area = "desert"
	player_pos = null
	in_dialogue = false


# --- Checks -----------------------------------------------------------------

## Visible threshold check, e.g. {"violence": 2} or {"perk": "forked_tongue"}.
func meets_req(req: Dictionary) -> bool:
	for k in req:
		if k == "perk":
			if not perks.has(req[k]):
				return false
		elif stats.get(k, 0) < req[k]:
			return false
	return true


func req_label(req: Dictionary) -> String:
	var parts := []
	for k in req:
		if k == "perk":
			parts.append("Perk: " + Content.PERKS[req[k]].name)
		else:
			parts.append("%s %d" % [Content.STATS[k].name.to_upper(), req[k]])
	return "[" + ", ".join(parts) + "]"


func req_color(req: Dictionary) -> String:
	for k in req:
		if Content.STATS.has(k):
			return Content.STATS[k].color
	return "#d9b45a"


## What's missing, e.g. "you have Violence 1".
func req_shortfall(req: Dictionary) -> String:
	var parts := []
	for k in req:
		if k == "perk":
			if not perks.has(req[k]):
				parts.append("you lack this perk")
		elif stats.get(k, 0) < req[k]:
			parts.append("you have %s %d" % [Content.STATS[k].name, stats.get(k, 0)])
	return ", ".join(parts)


## Hidden conditions: all must be true.
func check(conds: Array) -> bool:
	for c in conds:
		var s: String = c
		var neg := s.begins_with("!")
		if neg:
			s = s.substr(1)
		var ok := false
		if s.begins_with("has:"):
			ok = inventory.has(s.substr(4))
		elif s.begins_with("perk:"):
			ok = perks.has(s.substr(5))
		elif s.begins_with("quest_active:"):
			ok = quest_state(s.substr(13)) == "active"
		elif s.begins_with("quest_done:"):
			ok = quest_state(s.substr(11)) == "done"
		else:
			ok = flags.get(s, false)
		if ok == neg:
			return false
	return true


func quest_state(qid: String) -> String:
	if not quests.has(qid):
		return ""
	return quests[qid].state


# --- Effects ----------------------------------------------------------------

func apply(effects: Array) -> void:
	for e in effects:
		for key in e:
			var v = e[key]
			match key:
				"flag":
					flags[v] = true
				"unflag":
					flags.erase(v)
				"give":
					give_item(v)
				"take":
					take_item(v)
				"rep":
					add_rep(v[0], v[1])
				"quest_start":
					start_quest(v)
				"quest_stage":
					set_stage(v[0], v[1])
				"outcome":
					choose_outcome(v[0], v[1])
	changed.emit()


func item_info(item_id: String) -> Dictionary:
	if Content.ITEMS.has(item_id):
		return Content.ITEMS[item_id]
	return custom_items.get(item_id, {"name": item_id, "desc": ""})


func register_item(item_id: String, item_name: String, desc: String) -> void:
	custom_items[item_id] = {"name": item_name, "desc": desc}


func give_item(item_id: String) -> void:
	inventory.append(item_id)
	toast.emit("Took: " + item_info(item_id).name)
	changed.emit()


func take_item(item_id: String) -> void:
	if inventory.has(item_id):
		inventory.erase(item_id)
		toast.emit("Lost: " + item_info(item_id).name)
		changed.emit()


func add_rep(faction: String, amount: int) -> void:
	reputation[faction] = reputation.get(faction, 0) + amount
	var word := "rises" if amount > 0 else "falls"
	toast.emit("%s: standing %s" % [Content.FACTIONS[faction], word])


func start_quest(qid: String) -> void:
	if quests.has(qid):
		return
	quests[qid] = {"state": "active", "stage": Content.QUESTS[qid].start_stage, "outcome": ""}
	toast.emit("New quest: " + Content.QUESTS[qid].title)
	changed.emit()


func set_stage(qid: String, stage: String) -> void:
	if quest_state(qid) != "active" or quests[qid].stage == stage:
		return
	quests[qid].stage = stage
	toast.emit("Journal updated: " + Content.QUESTS[qid].title)


## The heart of progression: finishing a quest your way gives +1 to that
## stat, the outcome's perks and reputation, then starts the next quest.
func choose_outcome(qid: String, outcome_id: String) -> void:
	if quest_state(qid) == "done":
		return
	var q: Dictionary = Content.QUESTS[qid]
	var o: Dictionary = q.outcomes[outcome_id]
	var before: int = stats[outcome_id]
	stats[outcome_id] = before + 1
	var gained := []
	for p in o.perks:
		if not perks.has(p):
			perks.append(p)
			gained.append(p)
	for f in o.get("rep", {}):
		add_rep(f, o.rep[f])
	quests[qid] = {"state": "done", "stage": "", "outcome": outcome_id}
	level_up.emit({
		"stat": outcome_id, "from": before, "to": before + 1,
		"perks": gained, "summary": o.summary, "quest": q.title,
	})
	if q.has("next"):
		start_quest(q.next)
	changed.emit()


# --- Save / load ------------------------------------------------------------

func save_game(pos: Vector3) -> bool:
	var d := {
		"stats": stats, "perks": perks, "inventory": inventory, "flags": flags,
		"reputation": reputation, "quests": quests, "area": current_area,
		"custom_items": custom_items,
		"pos": [pos.x, pos.y, pos.z],
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_game() -> bool:
	if not has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	new_game()
	for k in STAT_IDS:
		stats[k] = int(d.get("stats", {}).get(k, 1))
	perks = d.get("perks", [])
	inventory = d.get("inventory", [])
	flags = d.get("flags", {})
	for f in d.get("reputation", {}):
		reputation[f] = int(d.reputation[f])
	quests = d.get("quests", {})
	custom_items = d.get("custom_items", {})
	current_area = d.get("area", "desert")
	var p: Array = d.get("pos", [0, 0, 0])
	player_pos = Vector3(p[0], p[1], p[2])
	changed.emit()
	return true
