extends CanvasLayer
## All on-screen UI, built in code:
## top bar, hover label, toasts, examine text, dialogue (with visible
## threshold checks), level-up popup, and Character / Inventory / Journal.

const Content := preload("res://scripts/data/content.gd")

const GOLD := Color(0.86, 0.7, 0.4)
const TEXT := Color(0.9, 0.85, 0.72)
const LOCKED := "#6e6253"

var world
## Minimal = dialogue + popups only (used by the Dialogue Editor's Test).
var minimal := false
var root: Control
var area_label: Label
var hover_label: Label
var hover_hint: Label
var toast_box: VBoxContainer

var text_panel: PanelContainer
var text_title: Label
var text_body: RichTextLabel
var _text_timer := 0.0

const DLG_W := 470.0
const TYPE_SPEED := 0.014  # seconds per character

var dlg_panel: PanelContainer
var dlg_scroll: ScrollContainer
var dlg_log: VBoxContainer
var dlg_options: RichTextLabel
var dlg_data := {}
var dlg_actor = null
var dlg_choices: Array = []
var _option_text := ""
var _reveal: Tween
var _current: RichTextLabel

var side_panel: PanelContainer
var side_title: Label
var side_body: RichTextLabel
var side_mode := ""

var lvl_panel: PanelContainer
var lvl_title: Label
var lvl_body: RichTextLabel
var lvl_queue: Array = []


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	if not minimal:
		_build_top_bar()
	_build_hover()
	_build_toasts()
	_build_text_panel()
	_build_dialogue()
	_build_side_panel()
	_build_levelup()
	GameState.toast.connect(show_toast)
	GameState.changed.connect(_refresh_side)
	GameState.level_up.connect(_on_level_up)


func is_blocking() -> bool:
	return dlg_panel.visible or lvl_panel.visible


# --- Construction ----------------------------------------------------------

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.045, 0.93)
	sb.border_color = Color(0.55, 0.42, 0.22)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(14)
	t.set_stylebox("panel", "PanelContainer", sb)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.14, 0.1, 0.07, 0.9)
	btn.border_color = Color(0.45, 0.34, 0.18)
	btn.set_border_width_all(1)
	btn.set_content_margin_all(6)
	var btn_hover: StyleBoxFlat = btn.duplicate()
	btn_hover.bg_color = Color(0.26, 0.19, 0.11, 0.95)
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_hover)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	return t


func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(p)
	return p


func _rich(min_width: float, fit := true) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = fit
	r.scroll_active = not fit
	r.custom_minimum_size.x = min_width
	r.selection_enabled = false
	return r


## Anchor a control to the bottom middle of the screen, growing upward.
func _anchor_bottom(c: Control, width: float, margin: float) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = -width / 2.0
	c.offset_right = width / 2.0
	c.offset_top = -margin - 40.0
	c.offset_bottom = -margin
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 16
	bar.offset_right = -16
	bar.offset_top = 10
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 6)
	root.add_child(bar)
	area_label = Label.new()
	area_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area_label.add_theme_font_size_override("font_size", 22)
	area_label.add_theme_color_override("font_color", GOLD)
	bar.add_child(area_label)
	var buttons := [
		["Character [C]", toggle_side.bind("character")],
		["Inventory [I]", toggle_side.bind("inventory")],
		["Journal [J]", toggle_side.bind("journal")],
		["Save [K]", func(): world.quick_save()],
		["Load [L]", func(): world.quick_load()],
	]
	for spec in buttons:
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(spec[1])
		bar.add_child(b)
	var help := Label.new()
	help.text = "Click: walk / act   ·   Right-click: examine   ·   WASD: walk   ·   Wheel: zoom"
	help.add_theme_color_override("font_color", Color(0.9, 0.85, 0.72, 0.55))
	help.add_theme_font_size_override("font_size", 13)
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 16
	help.offset_top = -30
	help.offset_bottom = -10
	root.add_child(help)


func _build_hover() -> void:
	hover_label = Label.new()
	hover_label.add_theme_color_override("font_color", GOLD)
	hover_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hover_label.add_theme_constant_override("outline_size", 6)
	hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hover_label)
	hover_hint = Label.new()
	hover_hint.add_theme_font_size_override("font_size", 12)
	hover_hint.add_theme_color_override("font_color", Color(0.9, 0.85, 0.72, 0.7))
	hover_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hover_hint.add_theme_constant_override("outline_size", 5)
	hover_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hover_hint)


func _build_toasts() -> void:
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_box.offset_left = -260
	toast_box.offset_right = 260
	toast_box.offset_top = 56
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)


func _build_text_panel() -> void:
	text_panel = _panel(root)
	_anchor_bottom(text_panel, 620, 40)
	var v := VBoxContainer.new()
	text_panel.add_child(v)
	text_title = Label.new()
	text_title.add_theme_color_override("font_color", GOLD)
	v.add_child(text_title)
	text_body = _rich(590)
	v.add_child(text_body)
	text_panel.gui_input.connect(_on_text_panel_input)
	text_panel.visible = false


func _on_text_panel_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		text_panel.visible = false


## Disco Elysium-style side panel: a tall column on the right where the
## conversation piles up as a scrolling log, choices at the bottom.
func _build_dialogue() -> void:
	dlg_panel = PanelContainer.new()
	dlg_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.026, 0.022, 0.95)
	sb.border_color = Color(0.32, 0.25, 0.14)
	sb.border_width_left = 2
	sb.content_margin_left = 30
	sb.content_margin_right = 26
	sb.content_margin_top = 20
	sb.content_margin_bottom = 22
	dlg_panel.add_theme_stylebox_override("panel", sb)
	dlg_panel.anchor_left = 1.0
	dlg_panel.anchor_right = 1.0
	dlg_panel.anchor_top = 0.0
	dlg_panel.anchor_bottom = 1.0
	dlg_panel.offset_left = -DLG_W
	dlg_panel.offset_right = 0
	dlg_panel.offset_top = 52
	dlg_panel.offset_bottom = 0
	root.add_child(dlg_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	dlg_panel.add_child(v)
	dlg_scroll = ScrollContainer.new()
	dlg_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dlg_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(dlg_scroll)
	dlg_log = VBoxContainer.new()
	dlg_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dlg_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dlg_log.alignment = BoxContainer.ALIGNMENT_END  # text rises from the bottom
	dlg_log.add_theme_constant_override("separation", 18)
	dlg_scroll.add_child(dlg_log)

	var rule := ColorRect.new()
	rule.color = Color(0.45, 0.35, 0.18, 0.6)
	rule.custom_minimum_size.y = 1
	v.add_child(rule)
	dlg_options = _rich(DLG_W - 60)
	dlg_options.meta_underlined = false
	dlg_options.add_theme_font_size_override("normal_font_size", 16)
	dlg_options.meta_clicked.connect(func(meta): _choose(int(str(meta))))
	v.add_child(dlg_options)
	dlg_panel.gui_input.connect(_on_dialogue_click)
	dlg_panel.visible = false


func _on_dialogue_click(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_skip_reveal()


func _build_side_panel() -> void:
	side_panel = _panel(root)
	side_panel.anchor_left = 1.0
	side_panel.anchor_right = 1.0
	side_panel.anchor_top = 0.0
	side_panel.anchor_bottom = 1.0
	side_panel.offset_left = -400
	side_panel.offset_right = -16
	side_panel.offset_top = 56
	side_panel.offset_bottom = -44
	var v := VBoxContainer.new()
	side_panel.add_child(v)
	side_title = Label.new()
	side_title.add_theme_font_size_override("font_size", 20)
	side_title.add_theme_color_override("font_color", GOLD)
	v.add_child(side_title)
	side_body = _rich(350, false)
	side_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(side_body)
	side_panel.visible = false


func _build_levelup() -> void:
	lvl_panel = _panel(root)
	lvl_panel.set_anchors_preset(Control.PRESET_CENTER)
	lvl_panel.offset_left = -280
	lvl_panel.offset_right = 280
	lvl_panel.offset_top = -170
	lvl_panel.offset_bottom = 170
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	lvl_panel.add_child(v)
	lvl_title = Label.new()
	lvl_title.add_theme_font_size_override("font_size", 26)
	lvl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lvl_title)
	lvl_body = _rich(530)
	lvl_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(lvl_body)
	var ok := Button.new()
	ok.text = "Continue"
	ok.focus_mode = Control.FOCUS_NONE
	ok.pressed.connect(_close_levelup)
	v.add_child(ok)
	lvl_panel.visible = false


# --- Small pieces ----------------------------------------------------------

func set_area_name(n: String) -> void:
	area_label.text = n


func set_hover(text: String, hint: String, mouse: Vector2) -> void:
	hover_label.text = text
	hover_label.visible = text != ""
	hover_label.position = mouse + Vector2(18, 10)
	hover_hint.text = hint
	hover_hint.visible = text != "" and hint != ""
	hover_hint.position = mouse + Vector2(18, 34)


func show_toast(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	toast_box.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


func show_text(title: String, body: String) -> void:
	text_title.text = title
	text_body.text = body
	text_panel.visible = true
	_text_timer = 4.0 + body.length() * 0.04


func close_panels() -> void:
	side_panel.visible = false
	side_mode = ""
	text_panel.visible = false


func _process(delta: float) -> void:
	if text_panel.visible:
		_text_timer -= delta
		if _text_timer <= 0.0:
			text_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k: int = event.physical_keycode
	if dlg_panel.visible:
		if k >= KEY_1 and k <= KEY_9:
			_choose(k - KEY_1)
		elif k == KEY_SPACE or k == KEY_ENTER:
			_skip_reveal()
		get_viewport().set_input_as_handled()
		return
	if lvl_panel.visible:
		if k == KEY_SPACE or k == KEY_ENTER or k == KEY_ESCAPE:
			_close_levelup()
		get_viewport().set_input_as_handled()
		return
	if minimal:
		return
	match k:
		KEY_C:
			toggle_side("character")
		KEY_I:
			toggle_side("inventory")
		KEY_J:
			toggle_side("journal")
		KEY_K:
			world.quick_save()
		KEY_L:
			world.quick_load()
		KEY_ESCAPE:
			close_panels()


# --- Dialogue --------------------------------------------------------------

## `dialogue` is a dialogue id from the Library, or a dialogue Dictionary
## (custom levels build simple ones from an NPC's "says" text).
func start_dialogue(dialogue, actor) -> void:
	var d: Dictionary = dialogue if dialogue is Dictionary else Library.get_dialogue(str(dialogue))
	if d.is_empty():
		return
	var start := "end"
	for e in d.entry:
		if GameState.check(e.get("if", [])):
			start = e.node
			break
	dlg_data = d
	dlg_actor = actor
	close_panels()
	for c in dlg_log.get_children():
		c.queue_free()
	GameState.in_dialogue = true
	dlg_panel.visible = true
	_show_node(start)


func _show_node(node_id: String) -> void:
	if node_id == "end" or not dlg_data.nodes.has(node_id):
		_end_dialogue()
		return
	var n: Dictionary = dlg_data.nodes[node_id]
	GameState.apply(n.get("effects", []))
	var speaker: String = n.get("speaker", dlg_actor.display_name if dlg_actor else "")
	var text: String = n.text
	for x in n.get("extra", []):
		if GameState.check(x.get("if", [])):
			text += "\n\n" + x.text
	if speaker.strip_edges() == "":
		_add_entry(text, true)
	else:
		_add_entry("[color=#d9b45a][b]%s[/b][/color] — %s" % [speaker.to_upper(), text], true)

	dlg_choices = []
	var lines := []
	for o in n.get("options", [{"text": "[Leave]", "next": "end"}]):
		if not GameState.check(o.get("if", [])):
			continue
		var num := dlg_choices.size() + 1
		var req: Dictionary = o.get("req", {})
		if req.is_empty():
			dlg_choices.append(o)
			lines.append("[url=%d]%d. %s[/url]" % [num - 1, num, o.text])
		elif GameState.meets_req(req):
			dlg_choices.append(o)
			lines.append("[url=%d]%d. [color=%s]%s[/color] %s[/url]" % [
					num - 1, num, GameState.req_color(req), GameState.req_label(req), o.text])
		else:
			# Fallout NV style: visible, but you can't attempt it.
			dlg_choices.append(null)
			lines.append("[color=%s]%d. %s %s  [i](%s)[/i][/color]" % [
					LOCKED, num, GameState.req_label(req), o.text, GameState.req_shortfall(req)])
	_option_text = "\n".join(lines)
	dlg_options.text = ""  # choices appear once the line has finished typing


## Adds a block to the log. Earlier blocks fade back, like Disco Elysium.
func _add_entry(bbcode: String, reveal: bool) -> void:
	_skip_reveal()
	for c in dlg_log.get_children():
		c.modulate = Color(1, 1, 1, 0.45)
	var r := _rich(DLG_W - 64)
	r.add_theme_font_size_override("normal_font_size", 17)
	r.add_theme_font_size_override("bold_font_size", 17)
	r.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	r.text = bbcode
	dlg_log.add_child(r)
	_current = r
	if reveal:
		r.visible_ratio = 0.0
		var secs := clampf(r.get_total_character_count() * TYPE_SPEED, 0.25, 3.5)
		_reveal = create_tween()
		_reveal.tween_property(r, "visible_ratio", 1.0, secs)
		_reveal.tween_callback(_show_options)
	_scroll_to_end()


func _skip_reveal() -> void:
	if _reveal != null and _reveal.is_valid() and _reveal.is_running():
		_reveal.kill()
		if is_instance_valid(_current):
			_current.visible_ratio = 1.0
		_show_options()


func _show_options() -> void:
	dlg_options.text = _option_text
	_scroll_to_end()


func _scroll_to_end() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var bar := dlg_scroll.get_v_scroll_bar()
	var tw := create_tween()
	tw.tween_property(dlg_scroll, "scroll_vertical", int(bar.max_value), 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _choose(i: int) -> void:
	if not dlg_panel.visible or dlg_options.text == "" or i < 0 or i >= dlg_choices.size():
		return
	var o = dlg_choices[i]
	if o == null:
		return
	# Log your reply, tagging a passed check.
	var tag := ""
	var req: Dictionary = o.get("req", {})
	if not req.is_empty():
		tag = "[color=%s]%s — Success][/color] " % [GameState.req_color(req),
				GameState.req_label(req).trim_suffix("]")]
	_add_entry("[color=#b9ae9a][b]YOU[/b][/color] — %s[color=#c9bfae]%s[/color]" % [tag, o.text], false)
	dlg_options.text = ""
	GameState.apply(o.get("effects", []))
	_show_node(o.get("next", "end"))


func _end_dialogue() -> void:
	_skip_reveal()
	dlg_panel.visible = false
	GameState.in_dialogue = false
	dlg_actor = null
	world.on_dialogue_end()
	_show_next_levelup()


# --- Level up --------------------------------------------------------------

func _on_level_up(info: Dictionary) -> void:
	lvl_queue.append(info)
	if not dlg_panel.visible:
		_show_next_levelup()


func _show_next_levelup() -> void:
	if lvl_queue.is_empty() or lvl_panel.visible:
		return
	var info: Dictionary = lvl_queue.pop_front()
	var stat: Dictionary = Content.STATS[info.stat]
	lvl_title.text = "THE PATH OF %s" % stat.name.to_upper()
	lvl_title.add_theme_color_override("font_color", Color(stat.color))
	var t := "[center][b]%s[/b] — %s[/center]\n\n" % [info.quest, info.summary]
	t += "[center][color=%s][font_size=22]%s  %d  →  %d[/font_size][/color][/center]\n" % [
			stat.color, stat.name.to_upper(), info.from, info.to]
	if not info.perks.is_empty():
		t += "\n[b]Perks gained from the experience:[/b]\n"
		for p in info.perks:
			t += "• [color=#d9b45a]%s[/color] — %s\n" % [Content.PERKS[p].name, Content.PERKS[p].desc]
	lvl_body.text = t
	lvl_panel.visible = true


func _close_levelup() -> void:
	lvl_panel.visible = false
	_show_next_levelup()


# --- Character / Inventory / Journal ---------------------------------------

func toggle_side(mode: String) -> void:
	if side_panel.visible and side_mode == mode:
		side_panel.visible = false
		side_mode = ""
		return
	side_mode = mode
	side_panel.visible = true
	_refresh_side()


func _refresh_side() -> void:
	if not side_panel.visible:
		return
	match side_mode:
		"character":
			side_title.text = "Character"
			side_body.text = _character_text()
		"inventory":
			side_title.text = "Inventory"
			side_body.text = _inventory_text()
		"journal":
			side_title.text = "Journal"
			side_body.text = _journal_text()


func _character_text() -> String:
	var t := ""
	for id in GameState.STAT_IDS:
		var s: Dictionary = Content.STATS[id]
		t += "[color=%s][font_size=20]%s  %d[/font_size][/color]\n[color=#a89a80]%s[/color]\n\n" % [
				s.color, s.name.to_upper(), GameState.stats[id], s.desc]
	t += "[b]Perks[/b]\n"
	if GameState.perks.is_empty():
		t += "[color=#a89a80]None yet. Finish a quest your way.[/color]\n"
	for p in GameState.perks:
		t += "• [color=#d9b45a]%s[/color] — %s\n" % [Content.PERKS[p].name, Content.PERKS[p].desc]
	t += "\n[b]Standing[/b]\n"
	for f in Content.FACTIONS:
		var v: int = GameState.reputation.get(f, 0)
		t += "%s: %s (%+d)\n" % [Content.FACTIONS[f], _rep_word(v), v]
	return t


func _rep_word(v: int) -> String:
	if v <= -3:
		return "Hated"
	if v < 0:
		return "Distrusted"
	if v == 0:
		return "Unknown"
	if v < 3:
		return "Noticed"
	return "Respected"


func _inventory_text() -> String:
	if GameState.inventory.is_empty():
		return "[color=#a89a80]Empty hands.[/color]"
	var t := ""
	for item_id in GameState.inventory:
		var it: Dictionary = GameState.item_info(item_id)
		t += "[color=#d9b45a]%s[/color]\n[color=#a89a80]%s[/color]\n\n" % [it.name, it.desc]
	return t


func _journal_text() -> String:
	var active := ""
	var done := ""
	for qid in GameState.quests:
		var q: Dictionary = GameState.quests[qid]
		var data: Dictionary = Content.QUESTS[qid]
		if q.state == "active":
			active += "[color=#d9b45a]%s[/color]\n%s\n\n" % [data.title, data.stages.get(q.stage, "")]
		else:
			var o: Dictionary = data.outcomes[q.outcome]
			var s: Dictionary = Content.STATS[q.outcome]
			done += "[color=#a89a80]%s[/color] — [color=%s]%s[/color]\n[color=#a89a80]%s[/color]\n\n" % [
					data.title, s.color, s.name, o.summary]
	if active == "" and done == "":
		return "[color=#a89a80]Nothing yet. Someone in the waste will have work for you.[/color]"
	var t := ""
	if active != "":
		t += "[b]Active[/b]\n" + active
	if done != "":
		t += "[b]Done[/b]\n" + done
	return t
