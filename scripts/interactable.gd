extends StaticBody3D
## Anything the player can hover and click: examine, pick up, use, doors.
## Visual meshes are added as children by the area that creates it.

const LP := preload("res://scripts/lowpoly.gd")

var id := ""
var display_name := ""
## examine | pickup | use | door
var kind := "examine"
var data := {}
var radius := 0.5
var is_open := false
var _shape: CollisionShape3D


func setup(p_id: String, p_name: String, p_kind: String, size: Vector3,
		p_data: Dictionary, solid: bool) -> void:
	id = p_id
	display_name = p_name
	kind = p_kind
	data = p_data
	radius = maxf(size.x, size.z) * 0.5
	add_to_group("interactable")
	# Layer 1 blocks movement, layer 2 is click-only.
	collision_layer = 1 if solid else 2
	collision_mask = 0
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position.y = size.y / 2.0
	add_child(_shape)


## Fit the click/collision box to a local-space bounding box.
func setup_box(box: AABB) -> void:
	var shape: BoxShape3D = _shape.shape
	shape.size = Vector3(maxf(box.size.x, 0.3), maxf(box.size.y, 0.3), maxf(box.size.z, 0.3))
	_shape.position = box.get_center()
	radius = maxf(box.size.x, box.size.z) * 0.5


func set_solid(solid: bool) -> void:
	collision_layer = 1 if solid else 2


func verb() -> String:
	match kind:
		"pickup":
			return "Take"
		"use":
			return "Use"
		"door":
			if data.has("area"):
				return "Enter"
			return "Go through" if is_open else "Open"
	return "Examine"


## Secondary (right-click) hint shown on hover.
func alt_hint() -> String:
	if kind == "door" and data.has("toggle"):
		return "right-click: close" if is_open else "right-click: open"
	return "right-click: examine"


func set_highlight(on: bool) -> void:
	LP.highlight(self, on)
