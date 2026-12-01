extends RefCounted
## The Ogre: a hulking, hunched brute hidden head to toe in a hooded robe
## with a rope belt. Posture: upper body pitched forward over a wide-planted
## stance, a great hump of back and shoulders, the hooded head sunk low and
## thrust forward beneath the shoulder line, and long heavy arms hanging to
## the knees, ending in huge wrapped fists. About 3.1 m tall. Faces -Z.
## All ogres share this model; only the robe and eye colours change.

const LP := preload("res://scripts/lowpoly.gd")

const ROPE := Color(0.62, 0.52, 0.32)
const WRAP := Color(0.2, 0.17, 0.14)
const VOID := Color(0.02, 0.015, 0.015)
const LEAN := -22.0  # forward pitch of the upper body (degrees)


static func build(robe: Color, eyes := Color(1.0, 0.55, 0.2)) -> Node3D:
	var root := Node3D.new()
	root.name = "OgreModel"
	var cloth := LP.mat(robe)
	var cloth_dark := LP.mat(robe.darkened(0.25))
	var rope := LP.mat(ROPE)
	var wrap := LP.mat(WRAP)

	# --- Lower body: wide, planted stance ---------------------------------
	for s in [-1, 1]:
		LP.part(root, LP.cyl(0.22, 0.27, 0.8, 6), wrap, Vector3(0.44 * s, 0.4, 0.05),
				Vector3(0, 0, 7 * s))
		LP.part(root, LP.box(Vector3(0.46, 0.26, 0.7)), wrap, Vector3(0.52 * s, 0.13, -0.12),
				Vector3(0, -10 * s, 0))
	# Robe skirt, ending at mid-shin
	LP.part(root, LP.cyl(0.62, 0.98, 1.1, 8), cloth, Vector3(0, 1.05, 0))
	# Rope belt with a hanging knot
	LP.part(root, LP.torus(0.6, 0.73, 10, 4), rope, Vector3(0, 1.52, 0))
	LP.part(root, LP.cyl(0.05, 0.05, 0.7, 4), rope, Vector3(0.2, 1.15, -0.66),
			Vector3(0, 0, 6), Vector3.ONE, false)
	LP.part(root, LP.cyl(0.05, 0.05, 0.55, 4), rope, Vector3(0.32, 1.2, -0.64),
			Vector3(0, 0, -10), Vector3.ONE, false)

	# --- Upper body: pitched forward from the waist -----------------------
	var upper := Node3D.new()
	upper.name = "Upper"
	upper.position = Vector3(0, 1.5, 0)
	upper.rotation_degrees.x = LEAN
	root.add_child(upper)
	# Torso wedge, enormously wide at the shoulders
	LP.part(upper, LP.cyl(1.15, 0.62, 1.15, 6), cloth, Vector3(0, 0.58, 0),
			Vector3.ZERO, Vector3(1, 1, 0.7))
	# The hump of back muscle that rises above the head
	LP.part(upper, LP.ball(0.75, 7, 4), cloth_dark, Vector3(0, 0.95, 0.32),
			Vector3.ZERO, Vector3(1.25, 0.8, 0.9))
	# Shoulder mantles
	for s in [-1, 1]:
		LP.part(upper, LP.ball(0.55, 7, 4), cloth_dark, Vector3(1.02 * s, 1.0, 0),
				Vector3.ZERO, Vector3(1.1, 0.8, 1.0))

	# Head: low and thrust forward, below the shoulder line
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.95, -0.55)
	head.rotation_degrees.x = 10.0  # lifts the gaze a little out of the lean
	upper.add_child(head)
	LP.part(head, LP.cyl(0.08, 0.52, 0.95, 7), cloth_dark, Vector3(0, 0.3, 0.05),
			Vector3(22, 0, 0))  # hood tip droops back
	LP.part(head, LP.ball(0.33, 6, 3), LP.mat(VOID), Vector3(0, 0.15, -0.36),
			Vector3.ZERO, Vector3(1, 1.05, 0.6))
	for s in [-1, 1]:
		LP.part(head, LP.box(Vector3(0.09, 0.05, 0.05)), LP.mat(eyes, 2.0, true),
				Vector3(0.12 * s, 0.2, -0.56), Vector3.ZERO, Vector3.ONE, false)

	# Arms: long and heavy, hanging to the knees, elbows slightly bent
	for s in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(1.15 * s, 0.95, 0)
		# Cancel most of the lean so the arms hang, swung a touch forward.
		shoulder.rotation_degrees = Vector3(-LEAN - 10.0, 0, 10 * s)
		upper.add_child(shoulder)
		LP.part(shoulder, LP.cyl(0.3, 0.36, 0.95, 6), cloth, Vector3(0, -0.47, 0))
		var elbow := Node3D.new()
		elbow.position = Vector3(0, -0.95, 0)
		elbow.rotation_degrees = Vector3(-25, 0, -6 * s)
		shoulder.add_child(elbow)
		# Forearm sleeve flares wide at the cuff
		LP.part(elbow, LP.cyl(0.34, 0.48, 0.85, 6), cloth, Vector3(0, -0.42, 0))
		# Huge wrapped fist
		LP.part(elbow, LP.box(Vector3(0.5, 0.5, 0.52)), wrap, Vector3(0, -0.98, -0.02),
				Vector3(0, 0, 8 * s))
	return root
