extends Node
## Dialogue Editor: write branching conversations.
##
## A dialogue is {"id", "name", "entry": [rules], "nodes": {id: node}}.
##   entry rule: {"if": [conditions], "node": id} — the first rule whose
##               conditions are all true picks the opening node.
##   node:       {"speaker", "text", "extra": [{"if", "text"}],
##                "effects": [...], "options": [...]}
##   option:     {"text", "next": node id or "end", "req": {"violence": 2}
##                or {"perk": id}, "if": [conditions], "effects": [...]}
## Conditions: flag, !flag, has:item, perk:id, quest_active:id, quest_done:id
## Effects: flag, unflag, give, take, rep, quest_start, quest_stage, outcome
## (an outcome finishes a quest your way: +1 to that stat, plus its perks).
##
## ▶ Test plays the conversation in the real dialogue panel using the
## stats, flags and items set under TEST AS; the game state is restored after.

const Form := preload("res://scripts/editor/form.gd")
const Content := preload("res://scripts/data/content.gd")
const UIScript := preload("res://scripts/ui.gd")

const START := "__start"
const EFFECT_TYPES := [
	["flag", "Set flag"], ["unflag", "Clear flag"], ["give", "Give item"], ["take", "Take item"],
	["rep", "Reputation"], ["quest_start", "Start quest"], ["quest_stage", "Quest stage"],
	["outcome", "Finish quest (outcome)"],
]
const REQ_TYPES := [["", "No check"], ["peace", "Peace"], ["violence", "Violence"],
		["cunning", "Cunning"], ["perk", "Perk"]]

var app = null
## Dialogue id to open on start ("" = new).
var open_id := ""

var dlg := {}
var sel := START
var testing := false
var _snapshot := {}
var test_stats := {"peace": 1, "violence": 1, "cunning": 1}
var test_flags := ""
var test_items := ""
var test_perks := ""
var test_speaker := "Bolg"


## Stands in for the NPC during a test, so lines get a speaker name.
class TestActor:
	extends RefCounted
	var display_name := ""

var ui_root: Control
var form
var node_list: ItemList
var open_menu: OptionButton
var status: Label
var test_ui


func _ready() -> void:
	_build_ui()
	test_ui = UIScript.new()
	test_ui.minimal = true
	test_ui.world = self
	add_child(test_ui)
	if open_id != "" and Library.dialogues.has(open_id):
		load_dialogue(Library.dialogues[open_id])
	else:
		new_dialogue()


# --- Data ---------------------------------------------------------------------

func new_dialogue() -> void:
	dlg = {
		"id": "", "name": "New Dialogue",
		"entry": [{"if": [], "node": "start"}],
		"nodes": {"start": {"speaker": "", "text": "\"...\"", "options": [{"text": "[Leave]", "next": "end"}]}},
	}
	_after_load()
	_set_status("New dialogue. Write the opening line, then add options and nodes.")


func load_dialogue(d: Dictionary) -> void:
	dlg = d.duplicate(true)
	if not dlg.has("nodes"):
		dlg["nodes"] = {}
	if not dlg.has("entry"):
		dlg["entry"] = []
	_after_load()
	_set_status("Opened " + str(dlg.get("name", "")))


func _after_load() -> void:
	sel = START
	_refresh_nodes()
	_refresh_editor()
	_refresh_open_menu()


func _node_ids() -> Array:
	return dlg.nodes.keys()


func _next_choices() -> Array:
	var out := [["end", "— End conversation —"]]
	for id in _node_ids():
		out.append([id, id])
	out.append(["__new", "+ New node…"])
	return out


func add_node(base := "node") -> String:
	var n := 1
	var id := "%s_%d" % [base, n]
	while dlg.nodes.has(id):
		n += 1
		id = "%s_%d" % [base, n]
	dlg.nodes[id] = {"speaker": "", "text": "", "options": [{"text": "[Leave]", "next": "end"}]}
	_refresh_nodes()
	return id


func delete_node(id: String) -> void:
	if not dlg.nodes.has(id):
		return
	dlg.nodes.erase(id)
	for nid in dlg.nodes:
		for o in dlg.nodes[nid].get("options", []):
			if o.get("next", "") == id:
				o["next"] = "end"
	var keep := []
	for r in dlg.entry:
		if r.get("node", "") != id:
			keep.append(r)
	dlg["entry"] = keep
	sel = START
	_refresh_nodes()
	_refresh_editor()


func rename_node(old_id: String, new_id: String) -> void:
	new_id = new_id.strip_edges().replace(" ", "_")
	if new_id == "" or new_id == old_id or new_id == "end" or new_id.begins_with("__"):
		return
	if dlg.nodes.has(new_id):
		_set_status("A node called \"%s\" already exists." % new_id)
		return
	var rebuilt := {}
	for nid in dlg.nodes:
		rebuilt[new_id if nid == old_id else nid] = dlg.nodes[nid]
	dlg["nodes"] = rebuilt
	for nid in dlg.nodes:
		for o in dlg.nodes[nid].get("options", []):
			if o.get("next", "") == old_id:
				o["next"] = new_id
	for r in dlg.entry:
		if r.get("node", "") == old_id:
			r["node"] = new_id
	sel = new_id
	_refresh_nodes()
	_refresh_editor()


static func parse_conditions(text: String) -> Array:
	var out := []
	for part in text.split(","):
		var t := part.strip_edges()
		if t != "":
			out.append(t)
	return out


# --- Saving -----------------------------------------------------------------------

func save() -> void:
	var id := Library.save_dialogue(dlg)
	_refresh_open_menu()
	_set_status("Saved \"%s\" (id: %s). NPCs can use it via Dialogue in the Level Editor." % [dlg.get("name", ""), id])


func export_dialogue() -> void:
	if str(dlg.get("id", "")) == "":
		save()
	_set_status(Library.export_json(dlg, str(dlg.id) + ".dialogue"))


func import_file() -> void:
	Library.import_json(_on_imported)


func _on_imported(d: Dictionary) -> void:
	if d.has("nodes"):
		load_dialogue(d)
		save()
	else:
		_set_status("That file isn't a dialogue.")


# --- Test ---------------------------------------------------------------------------

func test(from_node := "") -> void:
	if testing or test_ui.is_blocking():
		return
	_snapshot = {
		"stats": GameState.stats.duplicate(true), "perks": GameState.perks.duplicate(true),
		"inventory": GameState.inventory.duplicate(true), "flags": GameState.flags.duplicate(true),
		"reputation": GameState.reputation.duplicate(true), "quests": GameState.quests.duplicate(true),
		"custom_items": GameState.custom_items.duplicate(true),
	}
	GameState.stats = test_stats.duplicate()
	GameState.flags = {}
	for f in parse_conditions(test_flags):
		GameState.flags[f] = true
	GameState.inventory = parse_conditions(test_items)
	GameState.perks = parse_conditions(test_perks)
	GameState.quests = {}
	var d: Dictionary = dlg.duplicate(true)
	if from_node != "":
		d["entry"] = [{"if": [], "node": from_node}]
	testing = true
	var actor := TestActor.new()
	actor.display_name = test_speaker
	test_ui.start_dialogue(d, actor)
	_set_status("Testing… (game state is restored when the conversation ends)")


## Called by the dialogue panel when the conversation closes.
func on_dialogue_end() -> void:
	if not testing:
		return
	testing = false
	for k in _snapshot:
		GameState.set(k, _snapshot[k])
	_set_status("Test finished. Game state restored.")


# --- UI -----------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.theme = Form.make_theme()
	layer.add_child(ui_root)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.08, 0.065)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(bg)

	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 44
	ui_root.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	top.add_child(bar)
	var title := Label.new()
	title.text = "DIALOGUE EDITOR"
	title.add_theme_color_override("font_color", Form.GOLD)
	title.add_theme_font_size_override("font_size", 17)
	bar.add_child(title)
	for spec in [["New", new_dialogue], ["Save", save], ["Export", export_dialogue], ["Import", import_file]]:
		bar.add_child(_btn(spec[0], spec[1]))
	open_menu = OptionButton.new()
	open_menu.focus_mode = Control.FOCUS_NONE
	open_menu.custom_minimum_size.x = 200
	open_menu.item_selected.connect(_on_open_selected)
	bar.add_child(open_menu)
	var t := _btn("▶ Test", test.bind(""))
	t.add_theme_color_override("font_color", Form.GOLD)
	bar.add_child(t)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(fill)
	bar.add_child(_btn("Level Editor", _go_level_editor))
	bar.add_child(_btn("Menu", _go_menu))

	# Left: nodes + test settings
	var left := PanelContainer.new()
	left.anchor_bottom = 1
	left.offset_top = 50
	left.offset_bottom = -30
	left.offset_left = 6
	left.offset_right = 236
	ui_root.add_child(left)
	var lv := VBoxContainer.new()
	left.add_child(lv)
	var start_btn := _btn("⚑ Start rules & name", _select.bind(START))
	start_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	lv.add_child(start_btn)
	lv.add_child(_label("NODES"))
	node_list = ItemList.new()
	node_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node_list.focus_mode = Control.FOCUS_NONE
	node_list.item_selected.connect(_on_node_picked)
	lv.add_child(node_list)
	var row := HBoxContainer.new()
	lv.add_child(row)
	var add := _btn("+ Node", _on_add_node)
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(add)
	var del := _btn("Delete", _on_delete_node)
	del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(del)
	lv.add_child(_label("TEST AS"))
	var tf = Form.new()
	lv.add_child(tf)
	tf.number("Peace", test_stats.peace, 0, 10, 1, func(v): test_stats["peace"] = int(v))
	tf.number("Violence", test_stats.violence, 0, 10, 1, func(v): test_stats["violence"] = int(v))
	tf.number("Cunning", test_stats.cunning, 0, 10, 1, func(v): test_stats["cunning"] = int(v))
	tf.line("Flags", test_flags, func(v): test_flags = v)
	tf.line("Items", test_items, func(v): test_items = v)
	tf.line("Perks", test_perks, func(v): test_perks = v)
	tf.line("Speaker", test_speaker, func(v): test_speaker = v)

	# Centre: editor
	var main := PanelContainer.new()
	main.anchor_right = 1
	main.anchor_bottom = 1
	main.offset_left = 242
	main.offset_right = -6
	main.offset_top = 50
	main.offset_bottom = -30
	ui_root.add_child(main)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(scroll)
	form = Form.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 7)
	scroll.add_child(form)

	status = Label.new()
	status.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	status.offset_top = -26
	status.offset_left = 242
	status.clip_text = true
	status.add_theme_font_size_override("font_size", 12)
	ui_root.add_child(status)


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Form.GOLD)
	l.add_theme_font_size_override("font_size", 12)
	return l


func _set_status(text: String) -> void:
	if status:
		status.text = text


func _go_level_editor() -> void:
	if app:
		app.open_level_editor("")


func _go_menu() -> void:
	if app:
		app.show_menu()


func _refresh_open_menu() -> void:
	open_menu.clear()
	open_menu.add_item("Open dialogue…", 0)
	var choices := Library.dialogue_choices()
	for k in choices.size():
		open_menu.add_item(str(choices[k][1]), k + 1)
		open_menu.set_item_metadata(k + 1, choices[k][0])
	open_menu.select(0)


func _on_open_selected(idx: int) -> void:
	if idx <= 0:
		return
	var id: String = open_menu.get_item_metadata(idx)
	if Library.dialogues.has(id):
		load_dialogue(Library.dialogues[id])


func _refresh_nodes() -> void:
	node_list.clear()
	var starts := []
	for r in dlg.entry:
		starts.append(r.get("node", ""))
	for id in _node_ids():
		node_list.add_item(("⚑ " if starts.has(id) else "   ") + id)
	var i := _node_ids().find(sel)
	if i >= 0:
		node_list.select(i)


func _on_node_picked(i: int) -> void:
	_select(_node_ids()[i])


func _select(id: String) -> void:
	sel = id
	if id == START:
		node_list.deselect_all()
	_refresh_editor()


func _on_add_node() -> void:
	var id := add_node()
	_select(id)
	_refresh_nodes()


func _on_delete_node() -> void:
	if sel != START:
		delete_node(sel)


func _later() -> void:
	call_deferred("_refresh_editor")


# --- Editor panes -----------------------------------------------------------------------

func _refresh_editor() -> void:
	form.clear()
	if sel == START or not dlg.nodes.has(sel):
		_start_pane()
	else:
		_node_pane(sel)


func _start_pane() -> void:
	form.header("Dialogue")
	form.line("Name", str(dlg.get("name", "")), func(v): dlg["name"] = v)
	form.note("ID: " + (str(dlg.id) if str(dlg.get("id", "")) != "" else "(set on first save)"))
	form.spacer(6)
	form.header("Start rules")
	form.note("When the conversation opens, the first rule whose conditions are all true picks the opening node. Leave \"If\" empty for the default and keep it last.")
	for i in dlg.entry.size():
		var r: Dictionary = dlg.entry[i]
		var card = _card()
		card.line("If", ", ".join(r.get("if", [])), func(v): r["if"] = parse_conditions(v))
		var nodes := []
		for id in _node_ids():
			nodes.append([id, id])
		card.choice("Start at", nodes, str(r.get("node", "")), func(v): _set_rule_node(r, v))
		card.buttons([["▲", _move_rule.bind(i, -1)], ["▼", _move_rule.bind(i, 1)], ["Remove", _remove_rule.bind(i)]])
	form.button("+ Rule", _add_rule)
	form.spacer(6)
	form.note("Conditions: a flag (bolg_dead), !flag for not, has:item_id, perk:id, quest_active:id, quest_done:id. Separate with commas.")


func _set_rule_node(r: Dictionary, v: String) -> void:
	r["node"] = v
	_refresh_nodes()


func _card():
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.09, 0.07)
	sb.border_color = Color(0.32, 0.25, 0.14)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	form.add_child(panel)
	var f = Form.new()
	f.add_theme_constant_override("separation", 5)
	panel.add_child(f)
	return f


func _add_rule() -> void:
	var first: String = _node_ids()[0] if not _node_ids().is_empty() else ""
	dlg.entry.append({"if": [], "node": first})
	_refresh_nodes()
	_later()


func _move_rule(i: int, d: int) -> void:
	var j := i + d
	if j < 0 or j >= dlg.entry.size():
		return
	var tmp = dlg.entry[i]
	dlg.entry[i] = dlg.entry[j]
	dlg.entry[j] = tmp
	_later()


func _remove_rule(i: int) -> void:
	dlg.entry.remove_at(i)
	_refresh_nodes()
	_later()


func _node_pane(id: String) -> void:
	var n: Dictionary = dlg.nodes[id]
	form.header("Node: " + id)
	var row := HBoxContainer.new()
	var id_edit := LineEdit.new()
	id_edit.text = id
	id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(id_edit)
	row.add_child(_btn("Rename", func(): rename_node(id, id_edit.text)))
	row.add_child(_btn("▶ Test from here", test.bind(id)))
	form.add_child(row)
	form.line("Speaker", str(n.get("speaker", "")), func(v): n["speaker"] = v)
	form.note("Empty speaker = the NPC's own name.")
	var text: TextEdit = form.text_box("Text", str(n.get("text", "")), func(v): n["text"] = v)
	text.custom_minimum_size.y = 150
	form.note("Put spoken lines in \"quotes\"; narration without. [b]bold[/b] and [i]italic[/i] work.")

	form.spacer(4)
	form.header("Extra paragraphs (only if…)")
	if not n.has("extra"):
		n["extra"] = []
	for i in n.extra.size():
		var x: Dictionary = n.extra[i]
		var card = _card()
		card.line("If", ", ".join(x.get("if", [])), func(v): x["if"] = parse_conditions(v))
		var tb: TextEdit = card.text_box("Adds", str(x.get("text", "")), func(v): x["text"] = v)
		tb.custom_minimum_size.y = 60
		card.button("Remove paragraph", _remove_at.bind(n.extra, i))
	form.button("+ Paragraph", _append_to.bind(n.extra, {"if": [], "text": ""}))

	form.spacer(4)
	form.header("When this node opens")
	if not n.has("effects"):
		n["effects"] = []
	_effects_editor(form, n.effects)

	form.spacer(4)
	form.header("Options")
	if not n.has("options"):
		n["options"] = []
	for i in n.options.size():
		_option_card(n.options, i)
	form.button("+ Option", _append_to.bind(n.options, {"text": "", "next": "end"}))


func _option_card(options: Array, i: int) -> void:
	var o: Dictionary = options[i]
	var card = _card()
	var head := Label.new()
	head.text = "Option %d" % (i + 1)
	head.add_theme_color_override("font_color", Form.GOLD)
	card.add_child(head)
	card.line("Says", str(o.get("text", "")), func(v): o["text"] = v)
	card.choice("Then", _next_choices(), str(o.get("next", "end")), func(v): _set_next(o, v))
	# Visible threshold check (Fallout: New Vegas style)
	var req: Dictionary = o.get("req", {})
	var req_type := ""
	var req_val = 1
	for k in req:
		req_type = k
		req_val = req[k]
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = "Check"
	l.custom_minimum_size.x = Form.LABEL_W
	l.add_theme_font_size_override("font_size", 13)
	r.add_child(l)
	var type_btn := OptionButton.new()
	type_btn.focus_mode = Control.FOCUS_NONE
	for k in REQ_TYPES.size():
		type_btn.add_item(REQ_TYPES[k][1], k)
		if REQ_TYPES[k][0] == req_type:
			type_btn.select(k)
	type_btn.item_selected.connect(_on_req_type.bind(o))
	r.add_child(type_btn)
	if req_type == "perk":
		var perk_btn := OptionButton.new()
		perk_btn.focus_mode = Control.FOCUS_NONE
		perk_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ids := Content.PERKS.keys()
		for k in ids.size():
			perk_btn.add_item(Content.PERKS[ids[k]].name, k)
			if ids[k] == str(req_val):
				perk_btn.select(k)
		perk_btn.item_selected.connect(func(k): o["req"] = {"perk": ids[k]})
		r.add_child(perk_btn)
	elif req_type != "":
		var spin := SpinBox.new()
		spin.min_value = 1
		spin.max_value = 10
		spin.value = float(req_val)
		spin.value_changed.connect(func(v): o["req"] = {req_type: int(v)})
		r.add_child(spin)
	card.add_child(r)
	card.line("Only if", ", ".join(o.get("if", [])), func(v): _set_option_if(o, v))
	var eff_label := Label.new()
	eff_label.text = "When chosen:"
	eff_label.add_theme_font_size_override("font_size", 13)
	card.add_child(eff_label)
	if not o.has("effects"):
		o["effects"] = []
	_effects_editor(card, o.effects)
	card.buttons([["▲", _move_in.bind(options, i, -1)], ["▼", _move_in.bind(options, i, 1)],
			["Remove option", _remove_at.bind(options, i)]])


func _on_req_type(k: int, o: Dictionary) -> void:
	var t: String = REQ_TYPES[k][0]
	if t == "":
		o.erase("req")
	elif t == "perk":
		o["req"] = {"perk": Content.PERKS.keys()[0]}
	else:
		o["req"] = {t: 2}
	_later()


func _set_option_if(o: Dictionary, v: String) -> void:
	var c := parse_conditions(v)
	if c.is_empty():
		o.erase("if")
	else:
		o["if"] = c


func _set_next(o: Dictionary, v: String) -> void:
	if v == "__new":
		var id := add_node()
		o["next"] = id
	else:
		o["next"] = v
	_refresh_nodes()
	_later()


func _append_to(arr: Array, item: Dictionary) -> void:
	arr.append(item.duplicate(true))
	_later()


func _remove_at(arr: Array, i: int) -> void:
	if i >= 0 and i < arr.size():
		arr.remove_at(i)
	_later()


func _move_in(arr: Array, i: int, d: int) -> void:
	var j := i + d
	if j < 0 or j >= arr.size():
		return
	var tmp = arr[i]
	arr[i] = arr[j]
	arr[j] = tmp
	_later()


# --- Effects -------------------------------------------------------------------------

func _default_effect(t: String) -> Dictionary:
	var quest: String = Content.QUESTS.keys()[0]
	match t:
		"flag", "unflag":
			return {t: "my_flag"}
		"give", "take":
			return {t: Content.ITEMS.keys()[0]}
		"rep":
			return {"rep": [Content.FACTIONS.keys()[0], 1]}
		"quest_start":
			return {"quest_start": quest}
		"quest_stage":
			return {"quest_stage": [quest, Content.QUESTS[quest].stages.keys()[0]]}
		"outcome":
			return {"outcome": [quest, "peace"]}
	return {"flag": "my_flag"}


func _effects_editor(f, effects: Array) -> void:
	for i in effects.size():
		var e: Dictionary = effects[i]
		var t: String = e.keys()[0] if not e.is_empty() else "flag"
		var row := HBoxContainer.new()
		var type_btn := OptionButton.new()
		type_btn.focus_mode = Control.FOCUS_NONE
		for k in EFFECT_TYPES.size():
			type_btn.add_item(EFFECT_TYPES[k][1], k)
			if EFFECT_TYPES[k][0] == t:
				type_btn.select(k)
		type_btn.item_selected.connect(_on_effect_type.bind(effects, i))
		row.add_child(type_btn)
		var v = e.get(t)
		match t:
			"flag", "unflag":
				var le := LineEdit.new()
				le.text = str(v)
				le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				le.text_changed.connect(func(s): e[t] = s.strip_edges())
				row.add_child(le)
			"give", "take":
				row.add_child(_pick(_items(), str(v), func(id): e[t] = id))
			"rep":
				var facs := []
				for fid in Content.FACTIONS:
					facs.append([fid, Content.FACTIONS[fid]])
				row.add_child(_pick(facs, str(v[0]), func(id): v[0] = id))
				var sp := SpinBox.new()
				sp.min_value = -10
				sp.max_value = 10
				sp.value = float(v[1])
				sp.value_changed.connect(func(x): v[1] = int(x))
				row.add_child(sp)
			"quest_start":
				row.add_child(_pick(_quests(false), str(v), func(id): e[t] = id))
			"quest_stage":
				row.add_child(_pick(_quests(false), str(v[0]), func(id): _set_stage_quest(v, id)))
				var stages := []
				for s in Content.QUESTS.get(str(v[0]), {}).get("stages", {}):
					stages.append([s, s])
				row.add_child(_pick(stages, str(v[1]), func(id): v[1] = id))
			"outcome":
				row.add_child(_pick(_quests(true), str(v[0]), func(id): v[0] = id))
				var paths := [["peace", "Peace +1"], ["violence", "Violence +1"], ["cunning", "Cunning +1"]]
				row.add_child(_pick(paths, str(v[1]), func(id): v[1] = id))
		row.add_child(_btn("✕", _remove_at.bind(effects, i)))
		f.add_child(row)
	var add := _btn("+ Effect", _append_to.bind(effects, {"flag": "my_flag"}))
	add.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	f.add_child(add)


func _on_effect_type(k: int, effects: Array, i: int) -> void:
	effects[i] = _default_effect(EFFECT_TYPES[k][0])
	_later()


func _set_stage_quest(v: Array, id: String) -> void:
	v[0] = id
	v[1] = Content.QUESTS[id].stages.keys()[0]
	_later()


func _pick(options: Array, current: String, cb: Callable) -> OptionButton:
	var b := OptionButton.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.custom_minimum_size.x = 110
	for k in options.size():
		b.add_item(str(options[k][1]), k)
		if str(options[k][0]) == current:
			b.select(k)
	b.item_selected.connect(func(k): cb.call(str(options[k][0])))
	return b


func _items() -> Array:
	var out := []
	for id in Content.ITEMS:
		out.append([id, Content.ITEMS[id].name])
	return out


func _quests(with_outcomes: bool) -> Array:
	var out := []
	for id in Content.QUESTS:
		if with_outcomes and Content.QUESTS[id].get("outcomes", {}).is_empty():
			continue
		out.append([id, Content.QUESTS[id].title])
	return out
