extends RefCounted

## One vertex-painted mesh per joint. All variants face +X.
const INK := Color("242033")
const ECRU := Color("fff1ce")
const BONE := Color("f9dc9c")
const RED := Color("d5263e")
const WINE := Color("7e1d36")
const GOLD := Color("ffc245")
const STEEL := Color("91a8b7")
const SLATE := Color("435364")
const BRIGHT := Color("d6ebed")
const HAIR := Color("322335")
const LEATHER := Color("7b4332")
const RUBBER := Color("2c2533")
const TURQUOISE := Color("26b7be")
const BLUE := Color("267cc5")
const MELON := Color("fa7e37")
const MASK := Color("504050")
const AXLE := Vector3(1.570796, 0, 0)
const FRONT := Vector3(0, 0, -1.570796)

static var _geometry := {}
static var _library := {}
var _material: Material
var _rig
var _kind: String
var _skin := Color("95b099")
var _shadow := Color("577365")
var _suit := Color("784839")
var _trim := Color("a1694d")
var _legs := Color("416485")
var _bulk := 1.0
var _piece: Node3D
var _key: String
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func _joint(parent: Node3D, pos: Vector3, title: String) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.name = title
	parent.add_child(n)
	return n


func _begin(joint: Node3D, title: String) -> bool:
	_piece = joint
	_key = _kind + "/" + title
	if _library.has(_key):
		_attach(_library[_key])
		return false
	return true


func _attach(mesh: Mesh) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material
	part.name = _key.get_file()
	_piece.add_child(part)
	_rig.parts.append(part)


func _finish() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_INDEX] = _i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()
	_library[_key] = mesh
	_attach(mesh)


func _stamp(arrays: Array, p: Vector3, scale: Vector3, col: Color, rot: Vector3) -> void:
	var basis := Basis.from_euler(rot).scaled_local(scale)
	var normal := basis.inverse().transposed()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var offset := _v.size()
	for j in points.size():
		_v.append(p + basis * points[j])
		_n.append((normal * normals[j]).normalized())
		_c.append(col)
	for idx in indices:
		_i.append(offset + idx)


func _egg(p: Vector3, radii: Vector3, col: Color, rot := Vector3.ZERO, sides := 12) -> void:
	if not _geometry.has(sides):
		var sphere := SphereMesh.new()
		sphere.radius = 1
		sphere.height = 2
		sphere.radial_segments = sides
		sphere.rings = maxi(3, sides / 2 - 1)
		_geometry[sides] = sphere.get_mesh_arrays()
	_stamp(_geometry[sides], p, radii, col, rot)


func _box(p: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	if not _geometry.has("box"):
		_geometry["box"] = BoxMesh.new().get_mesh_arrays()
	_stamp(_geometry["box"], p, size, col, rot)


## Lathe bottom-to-top sections [height, width, depth, forward].
func _shape(rows: Array, col: Color, sides := 18, xf := Transform3D.IDENTITY) -> void:
	var base := _v.size()
	for j in rows.size():
		var row: Array = rows[j]
		var prev: Array = rows[maxi(0, j - 1)]
		var next: Array = rows[mini(rows.size() - 1, j + 1)]
		var dy: float = next[0] - prev[0]
		for k in sides:
			var a := TAU * k / sides
			var cs := cos(a)
			var sn := sin(a)
			var tangent := Vector3(-sn * row[1], 0, cs * row[2])
			var up := Vector3((next[1] - prev[1]) * cs + next[3] - prev[3], dy, (next[2] - prev[2]) * sn)
			_v.append(xf * Vector3(row[3] + cs * row[1], row[0], sn * row[2]))
			_n.append((xf.basis * up.cross(tangent)).normalized())
			_c.append(col)
			if j > 0:
				var l := base + (j - 1) * sides + k
				var r := base + (j - 1) * sides + (k + 1) % sides
				_i.append_array(PackedInt32Array([l, r, l + sides, r, r + sides, l + sides]))


func _rod(a: Vector3, b: Vector3, r: float, col: Color, end_r := -1.0, sides := 10) -> void:
	var axis := b - a
	var h := axis.length()
	var t := r if end_r < 0 else maxf(end_r, 0.0005)
	var key := Vector2(t / r, sides)
	if not _geometry.has(key):
		var m := CylinderMesh.new()
		m.bottom_radius = 1
		m.top_radius = t / r
		m.height = 1
		m.rings = 0
		m.radial_segments = sides
		_geometry[key] = m.get_mesh_arrays()
	_stamp(_geometry[key], (a + b) * 0.5, Vector3(r,h,r), col, Quaternion(Vector3.UP, axis / h).get_euler())


func _loop(p: Vector3, radius: float, thickness: float, col: Color, rot := Vector3.ZERO, sc := Vector3.ONE) -> void:
	var key := Vector2(thickness / radius, -1)
	if not _geometry.has(key):
		var torus := TorusMesh.new()
		torus.inner_radius = 1 - thickness / radius
		torus.outer_radius = 1 + thickness / radius
		torus.rings = 28
		torus.ring_segments = 6
		_geometry[key] = torus.get_mesh_arrays()
	_stamp(_geometry[key], p, sc * radius, col, rot)


func _palette() -> void:
	match _kind:
		"gargantuar", "yeti", "dr":
			_bulk = 1.38
			_suit = Color("81383d")
			_trim = LEATHER
			_skin = Color("839881")
			_legs = SLATE
			if _kind == "yeti":
				_suit = BRIGHT
				_legs = BRIGHT
				_skin = Color("8ba8ae")
			if _kind == "dr":
				_suit = Color("698e7d")
				_skin = Color("91b88e")
		"football", "pole", "dolphin", "bobsled", "imp", "dancer", "bungee", "ladder":
			_suit = RED
			_trim = WINE
			_legs = ECRU if _kind == "football" else (RED if _kind in ["pole", "bobsled", "dolphin"] else Color("313850"))
			if _kind == "football":
				_bulk = 1.24
			if _kind == "bungee":
				_legs = LEATHER
		"digger", "newspaper", "screendoor":
			_suit = Color("813039") if _kind == "digger" else Color("494958")
			_trim = Color("b55541") if _kind == "digger" else Color("766878")
			_legs = Color("3a394c")
		"jackbox":
			_suit = ECRU
			_trim = BONE
			_legs = Color("9779af")
		"balloon", "snorkel", "catapult", "zomboni", "backup", "pogo":
			_suit = Color("314d77")
			_trim = Color("3e77a4")
			if _kind == "pogo":
				_suit = Color("368859")
				_trim = Color("73b764")
			if _kind == "snorkel":
				_suit = SLATE
				_legs = SLATE
	_shadow = _skin.darkened(0.36)


func build(rig, kind: String, material: Material, with_portrait := false) -> void:
	_rig = rig
	_kind = kind
	_material = material
	_palette()
	var root := Node3D.new()
	rig.root = root
	var frame := _joint(root, Vector3.ZERO, "Body")
	rig.frame = frame
	var torso := _joint(frame, Vector3(0, 0.67, 0), "Torso")
	rig.torso = torso
	var head := _joint(torso, Vector3(0.185, 0.775, 0), "Head")
	rig.head = head
	rig.jaw = _joint(head, Vector3(0.10, -0.14, 0), "Jaw")
	var anchor := head
	if kind in ["newspaper", "screendoor", "ladder", "jackbox", "digger", "pole", "flag", "gargantuar", "balloon", "bungee"]:
		anchor = torso
	elif kind in ["ducky", "dolphin", "pogo", "catapult", "zomboni", "bobsled", "dr"]:
		anchor = root
	rig.gear = _joint(anchor, Vector3.ZERO, "Gear")
	if kind == "newspaper":
		rig.paper = rig.gear
	if kind == "imp":
		head.scale = Vector3.ONE * 1.19
	if kind == "football":
		head.position += Vector3(0.05, 0.05, 0)
	if kind in ["gargantuar", "yeti"]:
		head.position.x = 0.24
		head.scale = Vector3.ONE * 1.08
	if kind == "dr":
		head.position = Vector3(0.12,1.22,0)
		head.scale = Vector3.ONE * 0.85
	if kind in ["zomboni", "catapult"]:
		frame.position = Vector3(-0.17,0.11,0)
	if kind == "bobsled":
		frame.position = Vector3(0.60,0,0)
		frame.scale = Vector3.ONE * 0.73
	if kind == "dolphin":
		frame.position.y = 0.19
	if kind == "pogo":
		frame.position.y = 0.27
	if kind == "bungee":
		frame.rotation.z = -0.64
		frame.position = Vector3(-0.54,0.15,0)
	_torso(torso)
	for s in [-1,1]:
		_leg(frame, s)
		_arm(torso, s)
	if not with_portrait:
		_face(head)
	elif kind in ["pogo", "gargantuar", "imp", "football", "dr", "ladder", "snorkel", "yeti", "digger"] and _begin(head, "Expression"):
		if kind == "pogo":
			_glasses()
		elif kind == "snorkel":
			_loop(Vector3(-0.021,0.039,0),0.282,0.025,INK)
		else:
			for s in [-1, 1]:
				_egg(Vector3(0.262,0.127,0.138*s),Vector3(0.048,0.033,0.124),
					Color("506459") if kind != "yeti" else BRIGHT, Vector3(-0.34*s,0.35*s,0))
		_finish()
	_costume(head)
	_equipment(rig.gear)
	if kind in ["catapult", "zomboni"]:
		_wheels(rig.gear)
	if kind == "gargantuar":
		rig.passenger = _joint(torso, Vector3(-0.35,0.49,0.08), "Passenger")
		if _begin(rig.passenger,"ImpPassenger"):
			_mini(Vector3.ZERO, 0.79, false)
			_finish()


## Reuse only the accessories when dressing the imported, skinned body.
func dress(rig, kind: String, material: Material) -> void:
	_rig = rig
	_kind = kind
	_material = material
	_palette()
	_costume(rig.head)
	if kind == "newspaper" and _begin(rig.head, "Spectacles"):
		_glasses()
		_finish()
		rig.paper = rig.gear
	_equipment(rig.gear)


func _glasses() -> void:
	for side in [-1, 1]:
		var eye := Vector3(0.31, 0.052, 0.14 * side)
		_loop(eye, 0.13, 0.009, INK, FRONT)
		_rod(eye + Vector3(0, 0, 0.13 * side), Vector3(-0.08, 0.035, 0.286 * side), 0.008, INK)
	_rod(Vector3(0.307, 0.041, -0.025), Vector3(0.307, 0.041, 0.025), 0.008, INK)


func _torso(torso: Node3D) -> void:
	if not _begin(torso,"Jacket"):
		return
	var b := _bulk
	_shape([[-0.065,0.01,0.01,-0.04],[-0.06,0.21,0.235,-0.04],[-0.03,0.22,0.25,-0.045],
		[0.15,0.178,0.202,-0.045],[0.32,0.201,0.233,-0.044],[0.46,0.214,0.27,-0.015],
		[0.53,0.205,0.232,0.015],[0.585,0.154,0.155,0.038],[0.61,0.001,0.001,0.046]],_suit,20,Transform3D(Basis.from_scale(Vector3(b,1,b)),Vector3.ZERO))
	_rod(Vector3(0.06,0.49,0),Vector3(0.18,0.74,0),0.12,_shadow,0.09)
	_loop(Vector3(0.049,0.525,0),0.149,0.046,_trim)
	if _kind in ["basic","cone","bucket","flag","ducky","screendoor","newspaper","dancer","balloon"]:
		_egg(Vector3(0.171,0.307,0),Vector3(0.052,0.273,0.117),ECRU,Vector3(0,0,-0.1))
		for s in [-1,1]:
			_box(Vector3(0.182,0.28,0.118*s),Vector3(0.052,0.33,0.073),_trim,Vector3(0.36*s,0,-0.18))
			_box(Vector3(0.20,0.45,0.114*s),Vector3(0.065,0.17,0.11),_trim,Vector3(-0.68*s,0,-0.13))
		_egg(Vector3(0.224,0.426,0),Vector3(0.049,0.057,0.047),RED)
		_rod(Vector3(0.224,0.405,0),Vector3(0.25,0.086,0.046),0.026,RED,0.059,5)
		for j in 3:
			_box(Vector3(0.273+j*0.01,0.30-j*0.078,0.015+j*0.011),Vector3(0.011,0.024,0.067+j*0.009),BONE,Vector3(0.31,0,0))
	else:
		_loop(Vector3(-0.045,0.055,0),0.205*b,0.026,INK,Vector3.ZERO,Vector3(0.90,1.25,1.06))
		_box(Vector3(0.169*b,0.055,0),Vector3(0.042,0.069,0.099),GOLD)
		for j in 3:
			_egg(Vector3((0.145+j*0.021)*b,0.166+j*0.106,0),Vector3.ONE*0.027,GOLD if _kind != "yeti" else ECRU)
	if _kind in ["ladder","digger","newspaper"]:
		for j in 3:
			_loop(Vector3(-0.04,0.17 + j*0.114,0),0.206 + j*0.012,0.009,_trim,Vector3.ZERO,Vector3(0.96,1,1.1))
	if _kind == "yeti":
		for j in 14:
			var a := j*TAU/14
			_rod(Vector3(cos(a)*0.208,0.48,sin(a)*0.3),Vector3(cos(a)*0.34,0.13+0.067*(j%3),sin(a)*0.405),0.092,BRIGHT if j%2 else ECRU,0.001)
	_finish()


func _leg(frame: Node3D, s: int) -> void:
	var hip := _joint(frame,Vector3(-0.045,0.67,0.127*s*_bulk), "LeftHip" if s < 0 else "RightHip")
	var knee := _joint(hip, Vector3(0.069,-0.276,0),"Knee")
	if s < 0:
		_rig.hip_l = hip
		_rig.knee_l = knee
	else:
		_rig.hip_r = hip
		_rig.knee_r = knee
	hip.scale = Vector3(_bulk,1,_bulk)
	if _kind in ["dolphin","pogo"]:
		hip.rotation.x = (-0.45 if _kind == "dolphin" else -0.17)*s
	if _kind in ["bobsled", "dr"]:
		hip.hide()
	if _begin(hip,"Thigh"):
		_rod(Vector3(0,0,0),knee.position,0.114,_legs,0.089)
		_egg(knee.position,Vector3(0.096,0.091,0.089),_legs)
		_egg(Vector3(0.128,-0.266,0),Vector3(0.046,0.062,0.069),_legs.lightened(0.16))
		_finish()
	if _begin(knee,"Boot"):
		_rod(Vector3.ZERO,Vector3(-0.089,-0.30,0),0.074,_legs,0.093)
		_rod(Vector3(-0.07,-0.204,0),Vector3(-0.082,-0.254,0),0.107,_legs.lightened(0.12),0.11)
		var leather := RED if _kind in ["football","bobsled"] else LEATHER
		if _kind == "snorkel":
			leather = GOLD
		_shape([[-0.393,0.005,0.005,0],[-0.392,0.182,0.103,0],[-0.366,0.197,0.11,0],[-0.345,0.202,0.11,0]],RUBBER)
		_shape([[-0.35,0.203,0.111,0],[-0.309,0.194,0.109,-0.003],[-0.275,0.172,0.1,-0.012],[-0.25,0.114,0.093,-0.055],[-0.24,0.065,0.063,-0.08]],leather)
		for j in 3:
			_rod(Vector3(-0.012+j*0.035,-0.242-j*0.013,-0.063),Vector3(-0.012+j*0.035,-0.242-j*0.013,0.063),0.009,BONE)
		_finish()


func _arm(torso: Node3D, s: int) -> void:
	var arm := _joint(torso,Vector3(0,0.443,0.259*s*_bulk),"LeftArm" if s < 0 else "RightArm")
	var hand := _joint(arm, Vector3(0.29,-0.155,0.032*s),"Elbow")
	if s < 0:
		_rig.arm_l = arm
	else:
		_rig.arm_r = arm
	var reach := 0.0
	match _kind:
		"dancer", "backup": reach = 1.92 if s > 0 else -0.72
		"balloon", "ducky", "dolphin", "zomboni", "catapult": reach = -0.44
		"bungee": reach = 0.77
		"gargantuar": reach = -0.376 if s < 0 else -0.67
		"yeti": reach = -0.41
		"flag", "pole": reach = 0.19 if s < 0 else -0.54
		"screendoor", "ladder", "jackbox", "newspaper", "pogo", "digger": reach = 0.0
		_: reach = -0.32 if s < 0 else -0.91
	arm.rotation.z = reach
	if _kind in ["dancer", "backup"] and s > 0:
		arm.rotation.x = 0.71
	if _kind == "dr":
		arm.hide()
	var b := _bulk
	if _begin(arm,"Sleeve" + str(s)):
		_egg(Vector3.ZERO,Vector3(0.121,0.117,0.117)*b,_suit)
		_rod(Vector3.ZERO,hand.position,0.105*b,_suit,0.082*b)
		_egg(hand.position,Vector3.ONE*0.083*b,_suit)
		if _kind == "football":
			_egg(Vector3(-0.1,0.066,0.04*s),Vector3(0.26,0.158,0.167),RED,Vector3(0,0,0.18),18)
			_rod(Vector3(0.182,-0.083,0.02*s),Vector3(0.221,-0.108,0.025*s),0.133,ECRU)
		_finish()
	if _begin(hand,"Hand" + str(s)):
		var glove := INK if _kind in ["football","backup","jackbox"] else _skin
		_rod(Vector3.ZERO,Vector3(0.153,0.015,0),0.081*b,_suit,0.07*b)
		_rod(Vector3(0.116,0.01,0),Vector3(0.163,0.016,0),0.084*b,ECRU)
		_rod(Vector3(0.151,0.014,0),Vector3(0.231,0.017,0),0.058*b,_shadow,0.045*b)
		if _kind == "gargantuar" and s < 0:
			# Wrap each knuckle around the pole rather than leaving a flat hand.
			_egg(Vector3(0.234,0.014,0.032),Vector3(0.143,0.144,0.102),_skin)
			for j in 4:
				var q := Vector3(0.226 + 0.021*j,-0.077 + 0.052*j,-0.028)
				_egg(q+Vector3(0.091,-0.016,-0.011),Vector3(0.054,0.036,0.092),_skin,Vector3(0,-0.2,-0.34))
				_egg(q+Vector3(0.043,0.005,-0.090),Vector3(0.074,0.035,0.035),_skin,Vector3(0,-0.19,-0.34))
			_egg(Vector3(0.194,0.11,-0.059),Vector3(0.056,0.055,0.113),_skin,Vector3(0,0.57,0))
			_finish()
			return
		_egg(Vector3(0.263,0.022,0),Vector3(0.097,0.054,0.082)*b,glove)
		for j in 4:
			var z := (j-1.5)*0.042*b
			var knuckle := Vector3(0.372-0.012*absf(j-1.5),0.009,z)
			var tip := knuckle + Vector3(0.023,-0.054+(j%2)*0.012,z*0.13)
			_rod(Vector3(0.28,0.028,z*0.85),knuckle,0.023*b,glove,0.019*b,7)
			_rod(knuckle,tip,0.019*b,glove,0.015*b,7)
			_egg(knuckle,Vector3.ONE*0.019*b,glove,Vector3.ZERO,8)
			_egg(tip,Vector3.ONE*0.015*b,glove,Vector3.ZERO,8)
		_egg(Vector3(0.269,-0.003,-0.08*b*s),Vector3(0.066,0.029,0.032)*b,glove,Vector3(0,0,-0.34))
		_finish()


func _face(head: Node3D) -> void:
	if _begin(head,"Cranium"):
		_shape([[-0.194,0.001,0.001,0.025],[-0.166,0.142,0.154,0.028],[-0.11,0.205,0.219,0.017],
			[-0.043,0.246,0.241,0.006],[0.014,0.263,0.252,0],[0.089,0.283,0.278,-0.015],
			[0.16,0.271,0.265,-0.029],[0.218,0.233,0.239,-0.038],[0.273,0.18,0.172,-0.04],
			[0.311,0.108,0.11,-0.046],[0.327,0.001,0.001,-0.05]],_skin,26)
		for s in [-1,1]:
			_egg(Vector3(-0.039,-0.045,0.235*s),Vector3(0.042,0.065,0.038),_skin,Vector3(-0.43*s,0,0))
			_egg(Vector3(-0.025,-0.041,0.253*s),Vector3(0.019,0.034,0.021),_shadow)
			_egg(Vector3(0.192,-0.058,0.154*s),Vector3(0.057,0.053,0.059),_skin)
			_egg(Vector3(0.26,-0.061,0.022*s),Vector3(0.015,0.027,0.013),INK,Vector3(0.35*s,0,0))
			for j in 3:
				_egg(Vector3(0.079+j*0.021,0.03+j*0.035,(0.237-j*0.002)*s),Vector3.ONE*(0.016-j*0.002),_shadow,Vector3.ZERO,8)
		_egg(Vector3(0.245,-0.147,0),Vector3(0.048,0.077,0.168),INK,Vector3(0,0,-0.08),18)
		_egg(Vector3(0.272,-0.17,0),Vector3(0.028,0.034,0.106),WINE)
		for j in 4:
			var z := [-0.116,-0.052,0.021,0.115][j] as float
			_box(Vector3(0.287-0.017*absf(z)*8,-0.105+0.004*(j%2),z),Vector3(0.031,0.041+0.015*(j%2),0.043),ECRU,Vector3(0.13*(j-1.5),-z*1.9,0.08))
		for j in 5:
			var z := (j-2)*0.047
			_rod(Vector3(-0.148,0.246,z),Vector3(-0.20,0.325,z),0.011,HAIR,0.008,6)
			_rod(Vector3(-0.20,0.325,z),Vector3(-0.27,0.325+0.02*(j%2),z*1.4),0.008,HAIR,0.001,6)
		_finish()
	if _begin(head,"Eyes"):
		for s in [-1,1]:
			var eye := Vector3(0.239,0.048+0.009*s,0.118*s)
			var r: float = 0.104 + s*0.008
			_egg(eye-Vector3(0.019,0.007,0),Vector3(0.096,r+0.019,r+0.021),_shadow,Vector3.ZERO,18)
			_egg(eye,Vector3(0.099,r,r),ECRU if _kind != "digger" else Color("ffb2be"),Vector3.ZERO,20)
			var pupil := eye+Vector3(0.095,-0.018-0.01*s,-0.016*s)
			_egg(pupil,Vector3(0.015,0.031,0.029),INK if _kind not in ["gargantuar","yeti"] else WINE)
			_egg(pupil+Vector3(0.012,0.012,0.009),Vector3.ONE*0.008,Color.WHITE,Vector3.ZERO,8)
			if _kind in ["gargantuar","dr","yeti","football","pogo","imp","digger","ladder"]:
				_egg(eye+Vector3(0.047,0.084,0),Vector3(0.049,0.034,0.127),_shadow,Vector3(-0.34*s,0,0))
			if _kind in ["newspaper","pogo"]:
				_loop(eye+Vector3(0.082,-0.025,0),r+0.01,0.012,INK,FRONT)
				_rod(eye+Vector3(0.082,-0.025,s*r),Vector3(-0.029,0.016,s*0.274),0.01,INK)
		_finish()
	if _begin(_rig.jaw,"LowerJaw"):
		_egg(Vector3(0.049,-0.062,0),Vector3(0.149,0.069,0.171),_shadow,Vector3.ZERO,18)
		_egg(Vector3(0.072,-0.067,0),Vector3(0.148,0.054,0.164),_skin,Vector3.ZERO,18)
		for s in [-1,1]:
			_box(Vector3(0.191,-0.034,0.074*s),Vector3(0.032,0.047,0.045),BONE,Vector3(-0.13*s,-0.31*s,0.13))
		_finish()


func _costume(head: Node3D) -> void:
	if _kind not in ["dr","pogo","pole","backup","dancer","digger","dolphin","bobsled","snorkel","yeti","balloon","zomboni","jackbox","bungee","gargantuar","ladder"]:
		return
	if not _begin(head,"Headwear"):
		return
	match _kind:
		"pole", "backup", "balloon":
			_loop(Vector3(-0.02,0.18,0),0.251,0.044,RED if _kind == "backup" else BLUE,Vector3.ZERO,Vector3(1,1.2,1))
			for j in 8:
				var a := j*TAU/8
				_rod(Vector3(0.073*cos(a)-0.05,0.24,0.085*sin(a)),Vector3(0.174*cos(a)-0.159,0.395+0.069*cos(a),0.163*sin(a)),0.067,GOLD,0.002)
			if _kind == "backup":
				for s in [-1,1]:
					_egg(Vector3(0.321,0.059,0.119*s),Vector3(0.048,0.115,0.134),INK)
					_egg(Vector3(0.363,0.085,0.117*s),Vector3(0.01,0.014,0.067),STEEL,Vector3(0.33,0,0))
		"dancer":
			_egg(Vector3(-0.12,0.208,0),Vector3(0.39,0.33,0.397),HAIR,Vector3.ZERO,20)
			for j in 14:
				var a := j*TAU/14
				_egg(Vector3(cos(a)*0.283-0.12,0.224+0.074*cos(a)+0.029*(j%2),sin(a)*0.287),Vector3.ONE*0.143,HAIR.lightened(0.025*(j%3)))
			_loop(Vector3(-0.032,-0.1,0.269),0.044,0.01,GOLD,FRONT)
		"digger":
			_egg(Vector3(-0.023,0.154,0),Vector3(0.31,0.234,0.303),ECRU,Vector3.ZERO,20)
			_loop(Vector3(-0.039,0.172,0),0.321,0.033,STEEL)
			_rod(Vector3(0.21,0.24,0),Vector3(0.365,0.24,0),0.119,SLATE,0.124,20)
			_rod(Vector3(0.361,0.24,0),Vector3(0.382,0.24,0),0.102,GOLD,0.1,20)
			_egg(Vector3(0.385,0.24,0),Vector3(0.027,0.09,0.09),ECRU)
		"dolphin", "bobsled":
			_egg(Vector3(-0.097,0.06,0),Vector3(0.27,0.303,0.297),RED,Vector3.ZERO,20)
			_loop(Vector3(0.072,0.050,0),0.268,0.025,ECRU,FRONT)
		"snorkel":
			_loop(Vector3(0.009,0.032,0),0.249,0.03,INK)
			_loop(Vector3(0.327,0.039,0),0.179,0.026,INK,FRONT,Vector3(0.83,1,1.52))
			_loop(Vector3(0.354,0.039,0),0.174,0.018,GOLD,FRONT,Vector3(0.83,1,1.52))
			_rod(Vector3(0.323,-0.148,0),Vector3(0.279,-0.15,-0.308),0.033,INK)
			_rod(Vector3(0.279,-0.15,-0.308),Vector3(0.04,0.639,-0.326),0.032,RED)
			_rod(Vector3(0.055,0.59,-0.325),Vector3(0.031,0.667,-0.327),0.047,GOLD)
			_rod(Vector3(0.031,0.667,-0.327),Vector3(-0.098,0.7,-0.327),0.036,RED)
		"yeti":
			_egg(Vector3(-0.157,0.087,0),Vector3(0.383,0.346,0.361),BRIGHT,Vector3.ZERO,20)
			for j in 19:
				var a := j*TAU/19
				_rod(Vector3(0.105,cos(a)*0.222+0.03,sin(a)*0.247),Vector3(0.245,cos(a)*0.32-0.053-0.038*(j%2),sin(a)*0.304),0.087,Color("f5ffff"),0.003,9)
		"zomboni":
			_egg(Vector3(-0.055,0.214,0),Vector3(0.311,0.212,0.294),RED,Vector3.ZERO,20)
			_loop(Vector3(-0.047,0.18,0),0.288,0.048,WINE)
			_egg(Vector3(-0.18,0.429,0),Vector3.ONE*0.091,RED)
			for s in [-1,1]:
				_rod(Vector3(-0.14,0.128,0.213*s),Vector3(-0.398,-0.035,0.255*s),0.071,MELON,0.007)
		"pogo":
			_egg(Vector3(-0.123,0.215,0),Vector3(0.28,0.182,0.269),HAIR)
			_egg(Vector3(0.119,0.26,0.099),Vector3(0.175,0.115,0.147),HAIR)
		"jackbox":
			for j in 9:
				_rod(Vector3(-0.11,0.24,-0.132+j*0.034),Vector3(-0.24,0.448+0.034*(j%2),-0.22+j*0.058),0.035,HAIR,0.002)
			_egg(Vector3(0.271,-0.049,0),Vector3.ONE*0.052,RED)
		"gargantuar", "ladder", "bungee":
			_box(Vector3(0.009,0.189,0.239),Vector3(0.141,0.043,0.033),BONE,Vector3(-0.34,0,0.57))
			_box(Vector3(0.009,0.189,0.239),Vector3(0.141,0.043,0.037),ECRU,Vector3(-0.34,0,-0.71))
		"dr":
			_egg(Vector3(-0.072,0.212,0),Vector3(0.328,0.275,0.325),_skin,Vector3.ZERO,20)
			for s in [-1,1]:
				for j in 4:
					_egg(Vector3(0.123-j*0.132,0.375,0.085*s),Vector3(0.092,0.123,0.09),Color("cf9b98"))
	_finish()


func _equipment(gear: Node3D) -> void:
	if _kind in ["gargantuar", "catapult"]:
		_rig.swing = _joint(gear, Vector3.ZERO, "Swing")
		if _begin(_rig.swing, "SwingArm"):
			_swing_arm()
			_finish()
	if _kind == "cone":
		gear.rotation = Vector3(0.14,0,0.13)
	if _kind == "bucket":
		gear.rotation = Vector3(-0.14,0,-0.07)
	if _kind == "snorkel":
		gear.position = Vector3(-0.504,-0.448,0)
	if _kind in ["basic","backup","dancer","imp","yeti"] or not _begin(gear, "Equipment"):
		return
	match _kind:
		"cone":
			_box(Vector3(-0.046,0.217,0),Vector3(0.643,0.048,0.656),Color("d55a1a"),Vector3(0,0.17,0))
			_loop(Vector3(-0.047,0.242,0),0.259,0.024,MELON)
			_rod(Vector3(-0.044,0.242,0),Vector3(-0.044,0.737,0),0.264,MELON,0.047,24)
			_rod(Vector3(-0.044,0.325,0),Vector3(-0.044,0.418,0),0.234,ECRU,0.192,24)
			_rod(Vector3(-0.044,0.502,0),Vector3(-0.044,0.564,0),0.155,ECRU,0.128,24)
			_loop(Vector3(-0.044,0.737,0),0.042,0.011,MELON)
			_rod(Vector3(-0.044,0.734,0),Vector3(-0.044,0.739,0),0.031,WINE)
		"bucket":
			_rod(Vector3(-0.036,0.17,0),Vector3(-0.036,0.58,0),0.329,STEEL,0.266,24)
			_loop(Vector3(-0.036,0.181,0),0.328,0.027,SLATE)
			_loop(Vector3(-0.036,0.202,0),0.331,0.009,BRIGHT)
			_loop(Vector3(-0.036,0.374,0),0.297,0.012,BRIGHT)
			_loop(Vector3(-0.036,0.559,0),0.268,0.018,SLATE)
			for s in [-1,1]:
				_egg(Vector3(-0.03,0.25,s*0.317),Vector3.ONE*0.045,INK)
				_rod(Vector3(-0.03,0.25,s*0.347),Vector3(-0.415,0.038,s*0.211),0.012,SLATE)
				_egg(Vector3(0.205,0.289,s*0.185),Vector3(0.024,0.034,0.021),LEATHER)
			_rod(Vector3(-0.415,0.038,-0.211),Vector3(-0.415,0.038,0.211),0.012,SLATE)
			_rod(Vector3(-0.415,0.038,-0.097),Vector3(-0.415,0.038,0.097),0.024,LEATHER)
		"football":
			_egg(Vector3(-0.125,0.094,0),Vector3(0.306,0.355,0.341),RED,Vector3.ZERO,24)
			_egg(Vector3(0.073,0.24,0),Vector3(0.304,0.194,0.342),RED,Vector3.ZERO,24)
			_egg(Vector3(0.064,0.277,0),Vector3(0.314,0.171,0.048),ECRU)
			for s in [-1,1]:
				_egg(Vector3(0.01,-0.008,0.295*s),Vector3(0.124,0.145,0.059),RED)
				_egg(Vector3(0.046,-0.018,0.342*s),Vector3(0.064,0.081,0.026),ECRU)
				_egg(Vector3(0.052,-0.019,0.362*s),Vector3(0.031,0.044,0.013),INK)
				for j in 2:
					_rod(Vector3(0.05,-0.05,0.331*s),Vector3(0.412,-0.053-0.12*j,0.22*s),0.018,STEEL)
				_rod(Vector3(0.412,-0.05,0.22*s),Vector3(0.412,-0.179,0.22*s),0.016,STEEL)
			for j in 2:
				_rod(Vector3(0.412,-0.053-0.12*j,-0.222),Vector3(0.412,-0.053-0.12*j,0.222),0.018,BRIGHT)
		"flag":
			_rod(Vector3(0.597,-0.21,-0.317),Vector3(0.597,1.78,-0.317),0.027,LEATHER)
			_egg(Vector3(0.597,1.78,-0.317),Vector3.ONE*0.062,GOLD)
			for j in 8:
				var a := j*0.76
				_box(Vector3(0.60+0.058*sin(a),1.515+0.026*cos(a),-0.357-j*0.089),Vector3(0.032,0.391-(0.059 if j>5 else 0.0),0.113),RED,Vector3(0.069,-0.49*cos(a),0))
			for j in 6:
				_egg(Vector3(0.707+0.024*sin(j),1.509+0.05*(j%2),-0.552-0.052*j),Vector3(0.034,0.081,0.063),Color("ff969c"))
		"pole":
			_rod(Vector3(0.318,-0.611,-0.317),Vector3(1.027,1.507,-0.317),0.03,ECRU)
			for j in 6:
				var p := Vector3(0.325+0.113*j,-0.589+0.338*j,-0.317)
				_rod(p,p+Vector3(0.033,0.099,0),0.033,RED)
			_rod(Vector3(0.318,-0.641,-0.317),Vector3(0.355,-0.5,-0.317),0.048,INK)
		"newspaper":
			for s in [-1,1]:
				var xf := Transform3D(Basis(Vector3.UP,-0.29*s),Vector3(0.66,0.255,0.214*s))
				var rot := xf.basis.get_euler()
				_box(xf.origin,Vector3(0.023,0.47,0.464),ECRU,rot)
				_box(xf*Vector3(0.014,0.175,0),Vector3(0.009,0.047,0.382),SLATE,rot)
				_box(xf*Vector3(0.014,0.018,-0.091),Vector3(0.01,0.173,0.184),STEEL,rot)
				_egg(xf*Vector3(0.021,0.038,-0.091),Vector3(0.01,0.062,0.063),SLATE,rot)
				for j in 9:
					_box(xf*Vector3(0.014,0.108-j*0.037,0.103 if j < 6 else 0.0),Vector3(0.01,0.012,(0.178 if j < 6 else 0.39)-0.021*(j%2)),MASK,rot)
		"screendoor", "ladder":
			var door := _kind == "screendoor"
			var side := 0.405 if door else 0.271
			var x := 0.713
			var top := 0.694 if door else 1.031
			for s in [-1,1]:
				_box(Vector3(x,(top-0.581)/2,side*s),Vector3(0.072,top+0.581,0.072),SLATE)
				_box(Vector3(x+0.037,(top-0.581)/2,side*s),Vector3(0.016,top+0.581,0.041),STEEL)
				for j in 3:
					_egg(Vector3(x+0.049,-0.477+j*0.553,side*s),Vector3.ONE*0.022,BRIGHT)
			for j in (3 if door else 6):
				_box(Vector3(x,-0.546+j*(0.602 if door else 0.237),0),Vector3(0.062,0.069,side*2),STEEL)
			if door:
				for j in 9:
					_box(Vector3(x,-0.47+j*0.127,0),Vector3(0.015,0.013,0.793),SLATE)
				for j in 7:
					_box(Vector3(x,0.052,-0.338+j*0.112),Vector3(0.016,1.199,0.014),SLATE)
				_egg(Vector3(x+0.06,0.132,-0.308),Vector3.ONE*0.063,GOLD)
		"digger":
			_rod(Vector3(0.302,-0.26,0.304),Vector3(0.866,0.62,0.304),0.041,LEATHER)
			_rod(Vector3(0.847,0.598,0.304),Vector3(0.556,0.744,0.304),0.079,STEEL,0.008)
			_rod(Vector3(0.847,0.598,0.304),Vector3(1.133,0.343,0.304),0.079,SLATE,0.008)
		"balloon":
			for s in [-1,1]:
				_rod(Vector3(-0.09,0.197,0.243*s),Vector3(-0.228,1.42,0),0.017,BONE)
			_egg(Vector3(-0.228,1.918,0),Vector3(0.503,0.582,0.503),RED,Vector3.ZERO,28)
			_rod(Vector3(-0.228,1.3,0),Vector3(-0.228,1.431,0),0.088,WINE,0.03)
			for s in [-1,1]:
				_egg(Vector3(0.251,1.942,0.132*s),Vector3(0.02,0.091,0.043),WINE,Vector3(0.38*s,0,0))
				_rod(Vector3(0.255,1.749,0),Vector3(0.229,1.79,0.188*s),0.025,WINE)
			_egg(Vector3(0.147,2.19,0.208),Vector3(0.021,0.119,0.041),Color("ffa99a"),Vector3(-0.2,-0.44,0.53))
		"bungee":
			for s in [-1,1]:
				_rod(Vector3(0.155,0.432,0.193*s),Vector3(-0.159,0.14,0.161*s),0.038,INK)
				_rod(Vector3(-0.149,0.14,0.161*s),Vector3(-0.333,0.28,0),0.033,INK)
			_loop(Vector3(-0.342,0.302,0),0.089,0.027,STEEL,AXLE)
			_rod(Vector3(-0.371,0.374,0),Vector3(-1.64,2.075,0),0.031,LEATHER)
		"jackbox":
			_box(Vector3(0.498,0.177,0),Vector3(0.376,0.414,0.487),RED)
			_box(Vector3(0.498,0.391,0),Vector3(0.411,0.085,0.511),TURQUOISE)
			_box(Vector3(0.498,-0.024,0),Vector3(0.403,0.053,0.50),BLUE)
			for j in 5:
				var a := TAU*j/5
				_rod(Vector3(0.681,0.162,0),Vector3(0.689,0.162+cos(a)*0.162,sin(a)*0.162),0.069,ECRU,0.001,6)
			_rod(Vector3(0.431,0.162,0.241),Vector3(0.431,0.162,0.351),0.022,STEEL)
			_rod(Vector3(0.431,0.162,0.351),Vector3(0.431,0.286,0.351),0.021,STEEL)
			_egg(Vector3(0.435,0.286,0.365),Vector3.ONE*0.041,GOLD)
		"gargantuar":
			_box(Vector3(-0.344,0.437,0),Vector3(0.286,0.53,0.411),LEATHER)
			_box(Vector3(-0.349,0.663,0),Vector3(0.316,0.064,0.444),Color("ad6b3f"))
			for s in [-1,1]:
				_rod(Vector3(-0.305,0.622,0.183*s),Vector3(0.145,0.555,0.228*s),0.049,LEATHER)
				_rod(Vector3(0.145,0.555,0.228*s),Vector3(0.189,0.144,0.166*s),0.042,LEATHER)
				_box(Vector3(0.187,0.32,0.198*s),Vector3(0.055,0.083,0.105),GOLD,Vector3(0.1*s,0,0))
		"pogo":
			_rod(Vector3(0.317,0,0),Vector3(0.317,1.265,0),0.058,STEEL)
			for j in 5:
				_loop(Vector3(0.317,0.065+0.052*j,0),0.078,0.021,RED,Vector3(-0.12,0,0))
			_box(Vector3(0.164,0.262,0),Vector3(0.429,0.06,0.617),SLATE)
			_rod(Vector3(0.317,1.265,-0.384),Vector3(0.317,1.265,0.384),0.055,RED)
			_rod(Vector3(0.317,0,0),Vector3(0.317,0.066,0),0.076,INK)
		"ducky", "snorkel", "dolphin":
			_water_gear()
		"bobsled", "zomboni", "catapult", "dr":
			_vehicle()
	_finish()


func _water_gear() -> void:
	match _kind:
		"ducky":
			_loop(Vector3(0,0.621,0),0.412,0.137,GOLD)
			_egg(Vector3(0.435,0.764,0),Vector3(0.102,0.204,0.126),GOLD)
			_egg(Vector3(0.489,0.88,0),Vector3(0.162,0.148,0.148),GOLD,Vector3.ZERO,16)
			_egg(Vector3(0.641,0.836,0),Vector3(0.111,0.041,0.102),MELON)
			for s in [-1,1]:
				_egg(Vector3(0.551,0.922,0.117*s),Vector3.ONE*0.037,INK)
				_egg(Vector3(0.571,0.937,0.135*s),Vector3.ONE*0.013,Color.WHITE,Vector3.ZERO,8)
				_egg(Vector3(0,0.685,0.509*s),Vector3(0.212,0.094,0.074),Color("ffda57"),Vector3(0,0,-0.187))
		"snorkel":
			for s in [-1,1]:
				var p := Vector3(0,-0.051,s*0.117)
				_rod(p-Vector3(0,0.276,0),p+Vector3(0,0.207,0),0.106,GOLD,0.106,16)
				_egg(p+Vector3(0,0.207,0),Vector3.ONE*0.105,GOLD)
				_rod(p,p+Vector3(0,0.061,0),0.114,INK)
				_rod(p+Vector3(0,0.258,0),p+Vector3(0,0.365,0),0.044,SLATE)
		"dolphin":
			var gray := Color("688da7")
			_egg(Vector3(0.06,0.401,0),Vector3(0.781,0.318,0.281),gray,Vector3(0,0,0.14),24)
			_egg(Vector3(0.159,0.296,0),Vector3(0.727,0.241,0.263),BRIGHT,Vector3(0,0,0.14),22)
			_egg(Vector3(0.797,0.45,0),Vector3(0.296,0.089,0.14),gray,Vector3(0,0,0.12),18)
			_egg(Vector3(0.825,0.403,0),Vector3(0.266,0.076,0.128),ECRU,Vector3(0,0,0.12),18)
			_rod(Vector3(-0.354,0.36,0),Vector3(-0.99,0.217,0),0.252,gray,0.072,16)
			_rod(Vector3(-0.297,0.612,0),Vector3(-0.567,0.973,0),0.129,gray,0.009)
			for s in [-1,1]:
				_egg(Vector3(-1.067,0.238,0.162*s),Vector3(0.16,0.056,0.301),gray,Vector3(0.1,0.69*s,0))
				_egg(Vector3(0.263,0.298,0.342*s),Vector3(0.208,0.055,0.111),gray,Vector3(0,0.501*s,0.37))
				_egg(Vector3(0.59,0.568,0.192*s),Vector3.ONE*0.048,INK)
				_egg(Vector3(0.60,0.589,0.231*s),Vector3.ONE*0.013,ECRU,Vector3.ZERO,8)


func _mini(p: Vector3, f: float, hood: bool) -> void:
	var c := p + Vector3(0,0.677,0)*f
	_egg(p+Vector3(0,0.343,0)*f,Vector3(0.148,0.249,0.191)*f,RED)
	if hood:
		_egg(c-Vector3(0.084,0,0)*f,Vector3(0.184,0.221,0.218)*f,RED)
	_egg(c,Vector3(0.204,0.195,0.197)*f,_skin)
	_egg(c+Vector3(0.169,-0.088,0)*f,Vector3(0.037,0.054,0.091)*f,INK)
	for s in [-1,1]:
		_egg(c+Vector3(0.173,0.045,0.078*s)*f,Vector3.ONE*0.077*f,ECRU)
		_egg(c+Vector3(0.238,0.04,0.072*s)*f,Vector3.ONE*0.023*f,INK)
		_box(c+Vector3(0.204,-0.069,0.043*s)*f,Vector3(0.021,0.033,0.033)*f,ECRU)
		_rod(p+Vector3(0,0.439,0.148*s)*f,p+Vector3(0.228,0.402,0.226*s)*f,0.049*f,RED)
		_egg(p+Vector3(0.236,0.398,0.229*s)*f,Vector3.ONE*0.055*f,_skin)


func _vehicle() -> void:
	if _kind == "dr":
		var armor := Color("607f71")
		_egg(Vector3(0,1.159,0),Vector3(0.559,0.599,0.622),armor,Vector3.ZERO,24)
		_loop(Vector3(0,1.574,0),0.411,0.055,SLATE)
		_egg(Vector3(0.333,1.098,0),Vector3(0.42,0.414,0.493),SLATE,Vector3.ZERO,20)
		_box(Vector3(0.69,0.961,0),Vector3(0.196,0.185,0.486),INK)
		for j in 6:
			_box(Vector3(0.786,0.961,-0.194+0.078*j),Vector3(0.041,0.121,0.048),STEEL)
		for s in [-1,1]:
			_egg(Vector3(0.693,1.219,0.168*s),Vector3(0.083,0.107,0.163),GOLD,Vector3(0.372*s,0,0))
			_egg(Vector3(-0.121,1.228,0.622*s),Vector3(0.393,0.433,0.293),armor,Vector3.ZERO,18)
			_loop(Vector3(-0.119,1.219,0.829*s),0.205,0.035,STEEL,AXLE)
			_rod(Vector3(0.026,1.106,0.669*s),Vector3(0.411,0.572,0.672*s),0.171,SLATE,0.204)
			_egg(Vector3(0.409,0.592,0.669*s),Vector3(0.229,0.251,0.232),armor)
			for j in 3:
				_rod(Vector3(0.554,0.537,0.551*s+0.104*j*s),Vector3(0.721,0.315,0.524*s+0.124*j*s),0.06,STEEL,0.031)
			_rod(Vector3(0,0.973,0.283*s),Vector3(0,0.191,0.308*s),0.189,SLATE,0.252)
			_egg(Vector3(0.097,0.198,0.31*s),Vector3(0.377,0.195,0.261),armor)
			_box(Vector3(0.058,0.065,0.315*s),Vector3(0.709,0.118,0.484),INK)
		return
	if _kind == "bobsled":
		for j in 3:
			_mini(Vector3(0.091-0.441*j,0.391+j*0.054,0),1.011,true)
		_egg(Vector3(0,0.354,0),Vector3(1.22,0.274,0.39),RED,Vector3.ZERO,20)
		_egg(Vector3(0.929,0.423,0),Vector3(0.397,0.308,0.334),RED)
		for s in [-1,1]:
			_box(Vector3(0,0.086,0.249*s),Vector3(2.45,0.076,0.077),STEEL)
			_rod(Vector3(1.215,0.09,0.249*s),Vector3(1.362,0.286,0.249*s),0.045,STEEL)
			_egg(Vector3(0.001,0.352,0.371*s),Vector3(0.948,0.042,0.044),ECRU)
			_rod(Vector3(0.287,0.472,0.321*s),Vector3(0.912,0.64,0.271*s),0.048,RED)
		return
	var ice := _kind == "zomboni"
	var paint := BLUE if ice else MELON
	_box(Vector3(0,0.384,0),Vector3(1.61,0.32,0.95),SLATE)
	_box(Vector3(-0.06,0.617,0),Vector3(1.43,0.237,0.886),paint)
	_box(Vector3(0.421,0.721,0),Vector3(0.62,0.452,0.839),paint)
	for j in 5:
		_box(Vector3(0.737,0.757,-0.18+j*0.09),Vector3(0.051,0.206,0.047),SLATE)
	for s in [-1,1]:
		_egg(Vector3(0.741,0.8,0.326*s),Vector3(0.048,0.081,0.081),GOLD)
	if ice:
		_box(Vector3(0.936,0.446,0),Vector3(0.325,0.111,1.137),BLUE,Vector3(0,0,-0.207))
		_box(Vector3(-0.67,0.886,0),Vector3(0.389,0.563,0.907),BRIGHT)
		_box(Vector3(-0.67,1.149,0),Vector3(0.431,0.089,0.929),BLUE)
		for s in [-1,1]:
			for j in 3:
				_box(Vector3(-0.684,0.931,0.461*s),Vector3(0.263,0.036,0.023),BLUE,Vector3(0,0,j*PI/3))
	else:
		for s in [-1,1]:
			_rod(Vector3(-0.477,0.63,0.451*s),Vector3(-0.39,1.069,0.451*s),0.05,LEATHER)
			_egg(Vector3(-0.39,1.069,0.472*s),Vector3.ONE*0.078,STEEL)


func _swing_arm() -> void:
	if _kind == "gargantuar":
		_rod(Vector3(0.037,-0.428,-0.417),Vector3(1.219,0.896,-0.417),0.091,LEATHER,0.119,16)
		for j in 2:
			_box(Vector3(0.945+j*0.171,0.586+j*0.188,-0.417),Vector3(0.087,0.081,0.609),Color("a86538"),Vector3(0,0,-0.73))
			for s in [-1,1]:
				_egg(Vector3(0.954+j*0.171,0.589+j*0.188,-0.417+0.241*s),Vector3.ONE*0.066,STEEL)
	else:
		for s in [-1,1]:
			_rod(Vector3(0.561,0.626,0.451*s),Vector3(-0.905,1.306,0.451*s),0.052,SLATE)
		_egg(Vector3(-0.873,1.263,0),Vector3(0.25,0.108,0.495),SLATE)
		_egg(Vector3(-0.903,1.475,0),Vector3.ONE*0.223,MELON,Vector3.ZERO,16)
		_loop(Vector3(-0.903,1.475,0),0.219,0.01,INK,AXLE)
		_loop(Vector3(-0.903,1.475,0),0.219,0.01,INK)


func _wheels(gear: Node3D) -> void:
	var paint := BLUE if _kind == "zomboni" else MELON
	for j in 2:
		var axle := _joint(gear, Vector3(-0.538 + j*1.04,0.271,0), "RearAxle" if j == 0 else "FrontAxle")
		_rig.axles.append(axle)
		if not _begin(axle, "WheelPair"):
			continue
		for s in [-1,1]:
			_rod(Vector3(0,0,0.427*s),Vector3(0,0,0.626*s),0.268,RUBBER,0.265,24)
			_rod(Vector3(0,0,0.626*s),Vector3(0,0,0.667*s),0.179,STEEL,0.18,16)
			_egg(Vector3(0,0,0.676*s),Vector3(0.092,0.093,0.034),paint)
			for l in 6:
				var a := TAU*l/6
				_egg(Vector3(cos(a)*0.132,sin(a)*0.132,0.669*s),Vector3.ONE*0.021,INK,Vector3.ZERO,8)
			for l in 12:
				var a := TAU*l/12
				_box(Vector3(cos(a)*0.255,sin(a)*0.255,0.526*s),Vector3(0.033,0.078,0.21),MASK,Vector3(0.17*s,0,a))
		_finish()
	if _kind == "zomboni":
		_rig.roller = _joint(gear,Vector3(0.95,0.215,0),"IceRoller")
		if _begin(_rig.roller,"Drum"):
			_rod(Vector3(0,0,-0.517),Vector3(0,0,0.517),0.215,BRIGHT,0.215,24)
			for s in [-1,1]:
				_loop(Vector3(0,0,0.513*s),0.198,0.019,STEEL,AXLE)
				_egg(Vector3(0,0,0.514*s),Vector3(0.079,0.079,0.048),BLUE)
			for j in 6:
				var a := TAU*j/6
				_box(Vector3(cos(a)*0.213,sin(a)*0.213,0),Vector3(0.011,0.034,1.001),STEEL,Vector3(0,0,a))
			_finish()
