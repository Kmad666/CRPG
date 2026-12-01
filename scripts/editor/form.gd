extends VBoxContainer
## Small form builder for the editor inspectors, plus the shared editor theme.

const GOLD := Color(0.86, 0.7, 0.4)
const TEXT := Color(0.9, 0.85, 0.72)
const LABEL_W := 92.0


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 14
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.055, 0.04, 0.95)
	sb.border_color = Color(0.45, 0.34, 0.18)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(10)
	t.set_stylebox("panel", "PanelContainer", sb)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.15, 0.11, 0.075)
	btn.border_color = Color(0.42, 0.32, 0.17)
	btn.set_border_width_all(1)
	btn.set_content_margin_all(5)
	var hover: StyleBoxFlat = btn.duplicate()
	hover.bg_color = Color(0.27, 0.2, 0.12)
	var pressed: StyleBoxFlat = btn.duplicate()
	pressed.bg_color = Color(0.45, 0.32, 0.14)
	pressed.border_color = GOLD
	for type in ["Button", "OptionButton", "CheckBox"]:
		t.set_stylebox("normal", type, btn)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, GOLD)
		t.set_color("font_pressed_color", type, Color.WHITE)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0.03, 0.025, 0.02)
	field.border_color = Color(0.35, 0.27, 0.15)
	field.set_border_width_all(1)
	field.set_content_margin_all(4)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("normal", "TextEdit", field)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_color", "TextEdit", TEXT)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "ItemList", TEXT)
	return t


func clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()


func header(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", GOLD)
	add_child(l)


func note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 220
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.72, 0.67, 0.57))
	add_child(l)


func spacer(h := 6.0) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	add_child(c)


func _row(label: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = LABEL_W
	l.add_theme_font_size_override("font_size", 13)
	h.add_child(l)
	add_child(h)
	return h


func line(label: String, value: String, on_change: Callable) -> LineEdit:
	var h := _row(label)
	var e := LineEdit.new()
	e.text = value
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.text_changed.connect(on_change)
	h.add_child(e)
	return e


func text_box(label: String, value: String, on_change: Callable) -> TextEdit:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 13)
	add_child(l)
	var t := TextEdit.new()
	t.text = value
	t.custom_minimum_size = Vector2(220, 90)
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.text_changed.connect(func(): on_change.call(t.text))
	add_child(t)
	return t


func _spin(value: float, min_v: float, max_v: float, step: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.allow_greater = true
	s.allow_lesser = true
	s.value = value
	s.custom_minimum_size.x = 64
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


func number(label: String, value: float, min_v: float, max_v: float, step: float,
		on_change: Callable) -> SpinBox:
	var h := _row(label)
	var s := _spin(value, min_v, max_v, step)
	s.value_changed.connect(on_change)
	h.add_child(s)
	return s


## Three spin boxes (x, y, z). Calls on_change([x, y, z]).
func vec3(label: String, v: Array, step: float, on_change: Callable) -> Array:
	var h := _row(label)
	var boxes := []
	for k in 3:
		var s := _spin(float(v[k]), -1000, 1000, step)
		h.add_child(s)
		boxes.append(s)
	for s in boxes:
		s.value_changed.connect(func(_x): on_change.call(
				[boxes[0].value, boxes[1].value, boxes[2].value]))
	return boxes


func check(label: String, value: bool, on_change: Callable) -> CheckBox:
	var h := _row(label)
	var c := CheckBox.new()
	c.button_pressed = value
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(on_change)
	h.add_child(c)
	return c


## options: [[id, text], ...]. Calls on_change(id).
func choice(label: String, options: Array, current: String, on_change: Callable) -> OptionButton:
	var h := _row(label)
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.focus_mode = Control.FOCUS_NONE
	o.clip_text = true
	o.custom_minimum_size.x = 120
	var sel := 0
	for k in options.size():
		o.add_item(str(options[k][1]), k)
		if str(options[k][0]) == current:
			sel = k
	if options.size() > 0:
		o.select(sel)
	o.item_selected.connect(func(idx): on_change.call(str(options[idx][0])))
	h.add_child(o)
	return o


func color(label: String, value: Color, on_change: Callable) -> ColorPickerButton:
	var h := _row(label)
	var c := ColorPickerButton.new()
	c.color = value
	c.edit_alpha = false
	c.custom_minimum_size = Vector2(60, 26)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.focus_mode = Control.FOCUS_NONE
	c.color_changed.connect(on_change)
	h.add_child(c)
	return c


func button(label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	add_child(b)
	return b


## A row of buttons: specs = [[label, callable], ...]
func buttons(specs: Array) -> void:
	var h := HBoxContainer.new()
	for spec in specs:
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(spec[1])
		h.add_child(b)
	add_child(h)
