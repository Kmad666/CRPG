extends RefCounted
## The Ogre: a hulking figure hidden head to toe in a hooded robe with a
## rope belt. Huge shoulder span, hood sunk low between the shoulders,
## sleeves flaring to wrapped fists. About 3.3 m tall. Faces -Z.
## All ogres share this model; only the robe and eye colours change.

const LP := preload("res://scripts/lowpoly.gd")

const ROPE := Color(0.62, 0.52, 0.32)
const WRAP := Color(0.2, 0.17, 0.14)
const VOID := Color(0.02, 0.015, 0.015)


static func build(robe: Color, eyes := Color(1.0, 0.55, 0.2)) -> Node3D:
	var root := Node3D.new()
	root.name = "OgreModel"
	var cloth := LP.mat(robe)
	var cloth_dark := LP.mat(robe.darkened(0.25))
	var rope := LP.mat(ROPE)

	# Robe skirt, flaring to the ground
	LP.part(root, LP.cyl(0.62, 0.85, 1.5, 8), cloth, Vector3(0, 0.75, 0))
	# Torso wedge: far wider at the shoulders than the waist
	LP.part(root, LP.cyl(1.05, 0.62, 1.0, 6), cloth, Vector3(0, 1.95, 0),
			Vector3.ZERO, Vector3(1, 1, 0.62))

	for s in [-1, 1]:
		# Shoulder mantle
		LP.part(root, LP.ball(0.5, 7, 4), cloth_dark, Vector3(0.95 * s, 2.4, 0),
				Vector3.ZERO, Vector3(1.1, 0.75, 0.9))
		# Sleeve, flaring wide at the cuff
		LP.part(root, LP.cyl(0.26, 0.4, 1.45, 6), cloth, Vector3(1.15 * s, 1.6, 0.05),
				Vector3(0, 0, 8 * s))
		# Wrapped fist
		LP.part(root, LP.box(Vector3(0.42, 0.42, 0.42)), LP.mat(WRAP),
				Vector3(1.25 * s, 0.75, 0.05))

	# Hood, sunk low between the shoulders and tipped forward
	LP.part(root, LP.cyl(0.08, 0.55, 1.0, 7), cloth_dark, Vector3(0, 2.75, 0.05),
			Vector3(-12, 0, 0))
	# The dark inside the hood
	LP.part(root, LP.ball(0.33, 6, 3), LP.mat(VOID), Vector3(0, 2.6, -0.32),
			Vector3.ZERO, Vector3(1, 1.1, 0.6))
	# Two coals for eyes
	for s in [-1, 1]:
		LP.part(root, LP.box(Vector3(0.09, 0.05, 0.05)), LP.mat(eyes, 2.0, true),
				Vector3(0.12 * s, 2.65, -0.52), Vector3.ZERO, Vector3.ONE, false)

	# Rope belt with a hanging knot
	LP.part(root, LP.torus(0.62, 0.74, 10, 4), rope, Vector3(0, 1.42, 0))
	LP.part(root, LP.cyl(0.05, 0.05, 0.7, 4), rope, Vector3(0.18, 1.05, -0.62),
			Vector3(0, 0, 6), Vector3.ONE, false)
	LP.part(root, LP.cyl(0.05, 0.05, 0.55, 4), rope, Vector3(0.3, 1.1, -0.6),
			Vector3(0, 0, -10), Vector3.ONE, false)
	return root
