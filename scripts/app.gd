extends Node
## Root of the game: title menu and switching between Play, the Level
## Editor and the Model Editor.

const WorldScript := preload("res://scripts/world.gd")
const LevelEditor := preload("res://scripts/editor/level_editor.gd")
const ModelEditor := preload("res://scripts/editor/model_editor.gd")
const DialogueEditor := preload("res://scripts/editor/dialogue_editor.gd")
const Form := preload("res://scripts/editor/form.gd")
const OgreModel := preload("res://scripts/ogre_model.gd")

var mode_node: Node = null
var menu_layer: CanvasLayer
var menu_stage: Node3D
var overlay: CanvasLayer
var back_btn: Button
var continue_btn: Button
var level_pick: OptionButton
var playtest_level := ""


func _ready() -> void:
	WorldScript._setup_input()
	_build_overlay()
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
	if shots != "":
		start_game(true)  # world.gd runs the screenshot script
	else:
		show_menu()


# --- Modes --------------------------------------------------------------------

func _set_mode(n: Node) -> void:
	if mode_node != null:
		remove_child(mode_node)
		mode_node.queue_free()
	_clear_menu()
	mode_node = n
	add_child(n)


func start_game(fresh: bool) -> void:
	if fresh:
		GameState.new_game()
	playtest_level = ""
	var w = WorldScript.new()
	w.app = self
	_set_mode(w)
	_show_back("◂ Menu")


func continue_game() -> void:
	if GameState.load_game():
		start_game(false)


func play_level(level_id: String) -> void:
	GameState.new_game()
	GameState.current_area = "lvl:" + level_id
	start_game(false)


func playtest(level_id: String) -> void:
	play_level(level_id)
	playtest_level = level_id
	_show_back("◂ Back to Level Editor")


func open_level_editor(level_id: String) -> void:
	var ed = LevelEditor.new()
	ed.app = self
	ed.open_id = level_id
	_set_mode(ed)
	back_btn.visible = false


func open_model_editor(model_id: String) -> void:
	var ed = ModelEditor.new()
	ed.app = self
	ed.open_id = model_id
	_set_mode(ed)
	back_btn.visible = false


func open_dialogue_editor(dialogue_id: String) -> void:
	var ed = DialogueEditor.new()
	ed.app = self
	ed.open_id = dialogue_id
	_set_mode(ed)
	back_btn.visible = false


func _on_back() -> void:
	if playtest_level != "":
		open_level_editor(playtest_level)
	else:
		show_menu()


# --- Menu -----------------------------------------------------------------------

func show_menu() -> void:
	if mode_node != null:
		remove_child(mode_node)
		mode_node.queue_free()
		mode_node = null
	back_btn.visible = false
	playtest_level = ""
	_clear_menu()
	_build_menu_stage()

	menu_layer = CanvasLayer.new()
	add_child(menu_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = Form.make_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(root)

	var box := VBoxContainer.new()
	box.anchor_left = 0.0
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = 90
	box.offset_right = 430
	box.offset_top = -250
	box.offset_bottom = 250
	box.add_theme_constant_override("separation", 10)
	root.add_child(box)

	var title := Label.new()
	title.text = "OGRE"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Form.GOLD)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "a CRPG of the ending world"
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.75, 0.68, 0.55))
	box.add_child(sub)
	box.add_child(_gap(18))

	box.add_child(_menu_btn("New Game", start_game.bind(true)))
	continue_btn = _menu_btn("Continue", continue_game)
	continue_btn.disabled = not GameState.has_save()
	box.add_child(continue_btn)
	box.add_child(_gap(10))

	var lbl := Label.new()
	lbl.text = "PLAY A LEVEL"
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Form.GOLD)
	box.add_child(lbl)
	var row := HBoxContainer.new()
	level_pick = OptionButton.new()
	level_pick.focus_mode = Control.FOCUS_NONE
	level_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_pick.clip_text = true
	var ids := Library.levels.keys()
	ids.sort()
	for k in ids.size():
		level_pick.add_item(str(Library.levels[ids[k]].get("name", ids[k])), k)
		level_pick.set_item_metadata(k, ids[k])
	row.add_child(level_pick)
	var go := Button.new()
	go.text = "▶"
	go.focus_mode = Control.FOCUS_NONE
	go.disabled = ids.is_empty()
	go.pressed.connect(_on_play_picked)
	row.add_child(go)
	box.add_child(row)
	box.add_child(_gap(10))

	box.add_child(_menu_btn("Level Editor", open_level_editor.bind("")))
	box.add_child(_menu_btn("Model Editor", open_model_editor.bind("")))
	box.add_child(_menu_btn("Dialogue Editor", open_dialogue_editor.bind("")))


func _on_play_picked() -> void:
	if level_pick.item_count == 0:
		return
	play_level(str(level_pick.get_item_metadata(level_pick.selected)))


func _menu_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 40
	b.add_theme_font_size_override("font_size", 18)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	return b


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


## A lone ogre standing in the haze behind the menu.
func _build_menu_stage() -> void:
	menu_stage = Node3D.new()
	add_child(menu_stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.12, 0.095)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.4, 0.34)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.15, 0.12)
	env.fog_density = 0.05
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	menu_stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 200, 0)
	sun.light_color = Color(0.85, 0.78, 0.62)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	menu_stage.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.22, 0.19, 0.15)
	ground.material_override = gm
	menu_stage.add_child(ground)
	var ogre := OgreModel.build(Color(0.55, 0.3, 0.18))
	ogre.position = Vector3(-3.0, 0, 3.0)
	ogre.rotation_degrees.y = -15
	menu_stage.add_child(ogre)
	var cam := Camera3D.new()
	cam.fov = 40
	menu_stage.add_child(cam)
	cam.global_position = Vector3(-1.2, 1.7, -7.5)
	cam.look_at(Vector3(0.6, 1.6, 0), Vector3.UP)
	cam.current = true


func _clear_menu() -> void:
	if menu_layer != null:
		menu_layer.queue_free()
		menu_layer = null
	if menu_stage != null:
		remove_child(menu_stage)
		menu_stage.queue_free()
		menu_stage = null


# --- Overlay (back button while playing) ----------------------------------------------

func _build_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 20
	add_child(overlay)
	back_btn = Button.new()
	back_btn.theme = Form.make_theme()
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.position = Vector2(16, 46)
	back_btn.pressed.connect(_on_back)
	back_btn.visible = false
	overlay.add_child(back_btn)


func _show_back(text: String) -> void:
	back_btn.text = text
	back_btn.visible = true


# --- CI screenshots ------------------------------------------------------------------

func after_game_shots(dir: String) -> void:
	open_level_editor("demo_camp")
	await _frames(40)
	var ed = mode_node
	for i in ed.level.objects.size():
		if ed.level.objects[i].get("type", "") == "npc":
			ed.select(i)
			break
	await _frames(20)
	_snap(dir + "/5_level_editor.png")
	open_model_editor("bone_totem")
	await _frames(30)
	mode_node.select(0)
	await _frames(10)
	_snap(dir + "/6_model_editor.png")
	open_dialogue_editor("bolg")
	await _frames(20)
	mode_node._select("demand")
	await _frames(20)
	_snap(dir + "/9_dialogue_editor.png")
	mode_node.test("demand")
	await _frames(240)
	_snap(dir + "/10_dialogue_test.png")
	playtest("demo_camp")
	await _frames(90)
	_snap(dir + "/7_custom_level.png")
	show_menu()
	await _frames(30)
	_snap(dir + "/8_menu.png")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _snap(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("Saved screenshot: ", path)
