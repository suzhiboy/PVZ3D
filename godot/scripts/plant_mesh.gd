extends RefCounted

## Bake each moving part as a single indexed mesh painted in vertex colours.
var points := PackedVector3Array()
var normals := PackedVector3Array()
var pigment := PackedColorArray()
var triangles := PackedInt32Array()
const INK := Color("#29192b")
const IVORY := Color("#fff9df")
static var _paints := {}


func bake(parent: Node3D, label: String, outline := true) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = pigment
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	points.clear()
	normals.clear()
	pigment.clear()
	triangles.clear()
	if not _paints.has(outline):
		var mat := Art.toon(Color("#afafaf"), {"outline": false, "bands": 4.0,
			"rim": 0.084 if outline else 0.015, "gloss": 0.055 if outline else 0.018}).duplicate() as ShaderMaterial
		if outline:
			var line := Art.outline_mat().duplicate() as StandardMaterial3D
			line.albedo_color = Color("#352232")
			line.grow_amount = 0.009
			mat.next_pass = line
		_paints[outline] = mat
	return Art.put(parent, mesh, _paints[outline], Vector3.ZERO, Vector3.ZERO, Vector3.ONE, label)


func vertex(p: Vector3, tint: Color) -> void:
	points.append(p)
	pigment.append(tint)


## Smooth normals around each ring, including its seam.
func stitch(count: int, seg: int, closed := true) -> void:
	var first := normals.size()
	assert(first + count * seg == points.size())
	for i in range(count):
		var base := first + i * seg
		for j in range(seg):
			var a := base + j
			var b := base + ((j + 1) % seg)
			var prev := base + ((j + seg - 1) % seg)
			var around := points[b if closed or j < seg - 1 else a] - points[prev if closed or j > 0 else a]
			var along := points[a + seg if i < count - 1 else a] - points[a - seg if i > 0 else a]
			var normal := along.cross(around).normalized()
			normals.append(normal if normal.length_squared() > 0.1 else Vector3.UP)
			if i + 1 < count and (closed or j + 1 < seg):
				triangles.append_array(PackedInt32Array([a, b, a + seg, a + seg, b, b + seg]))


## [height, radius, optional color, offset X, offset Z]. Profiles may fold
## inwards for concave surfaces such as trumpets and mushroom caps.
func lathe(center: Vector3, profile: Array, color: Color, rot := Vector3.ZERO,
		seg := 24, thickness := 1.0, lobes := 0, ripple := 0.0) -> void:
	var basis := Basis.from_euler(rot)
	for ring in profile:
		var tint: Color = ring[2] if ring.size() > 2 else color
		var dx: float = ring[3] if ring.size() > 3 else 0.0
		var dz: float = ring[4] if ring.size() > 4 else 0.0
		for j in range(seg):
			var a := TAU * j / seg
			var r := maxf(0.0001, ring[1]) * (1.0 + ripple * cos(a * lobes))
			vertex(center + basis * Vector3(dx + r * cos(a) * thickness, ring[0], dz + r * sin(a)), tint)
	stitch(profile.size(), seg)


func oval(center: Vector3, radii: Vector3, color: Color, rot := Vector3.ZERO,
		seg := 16, rings := 10) -> void:
	var basis := Basis.from_euler(rot)
	for i in range(rings + 1):
		var elevation := (float(i) / rings - 0.5) * (PI - 0.003)
		var y := sin(elevation)
		var tint := color.darkened(maxf(0, -y) * 0.18)
		for j in range(seg):
			var a := TAU * j / seg
			vertex(center + basis * (radii * Vector3(cos(a) * cos(elevation), y, sin(a) * cos(elevation))), tint)
	stitch(rings + 1, seg)


func sprig(a: Vector3, b: Vector3, c: Vector3, start_radius: float, end_radius: float,
		color: Color, seg := 10) -> void:
	var up := Vector3.BACK if absf((c-a).normalized().z) < 0.85 else Vector3.RIGHT
	for i in range(9):
		var t := clampf((i - 1.0) / 6.0, 0, 1)
		var p := a.lerp(b, t).lerp(b.lerp(c, t), t)
		var axis := (b - a).lerp(c - b, t).normalized()
		var side := up.cross(axis).normalized()
		var normal := axis.cross(side)
		var r := maxf(0.0001, lerpf(start_radius, end_radius, t))
		if i == 0 or i == 8:
			p += axis * (0.36 if i == 8 else -0.36) * r
			r *= 0.001
		for j in range(seg):
			var angle := TAU * j / seg
			vertex(p + (normal * cos(angle) + side * sin(angle)) * r, color)
	stitch(9, seg)


## The midrib creases both sides of the leaf. The curve defines its curl.
func leaf(start: Vector3, control: Vector3, end: Vector3, half_width: float,
		color: Color, up := Vector3.UP) -> void:
	var side := up.cross(end - start).normalized()
	if side.length_squared() < 0.1:
		side = Vector3.BACK
	for i in range(11):
		var t := i * 0.1
		var center := start.lerp(control, t).lerp(control.lerp(end, t), t)
		var axis := (control - start).lerp(end - control, t).normalized()
		var normal := axis.cross(side).normalized()
		var w := half_width * pow(maxf(0.0001, sin(t * PI)), 0.68) * (0.82 + 0.31 * t)
		for j in range(12):
			var angle := TAU * j / 12
			var edge := absf(sin(angle))
			var crown := (0.2 * cos(angle) + 0.28 * (1.0 - edge)) * w
			var tint := color.darkened((1.0 - t) * 0.22 + 0.20 * float(cos(angle) < 0))
			if j == 0:
				tint = color.lightened(0.34)
			vertex(center + side * w * sin(angle) + normal * crown, tint)
	stitch(11, 12)


func eyes(x: float, y: float, gap: float, radius: float, angry := false) -> void:
	for sign_x in [-1.0, 1.0]:
		var s: float = sign_x
		var pos := Vector3(x,y,gap * s)
		oval(pos, Vector3(0.64,1.08,1.04) * radius, INK, Vector3.ZERO, 16, 9)
		oval(pos + Vector3.RIGHT * radius * 0.11, Vector3(0.6,1.0,0.95) * radius, IVORY)
		oval(pos + Vector3(0.70,0,-s * 0.14) * radius, Vector3(0.13,0.40,0.35) * radius, INK, Vector3.ZERO, 12, 7)
		oval(pos + Vector3(0.81,0.18,-s * 0.14 + 0.07) * radius, Vector3.ONE * radius * 0.118, Color.WHITE, Vector3.ZERO, 7, 4)
		if angry:
			oval(pos + Vector3(0.42,0.72,0) * radius, Vector3(0.44,0.25,1.28) * radius,
				INK, Vector3(-s * 0.43, 0, 0))


func smile(x: float, y: float, half_width: float, depth: float) -> void:
	var d := half_width * 0.13
	sprig(Vector3(x - d, y, -half_width), Vector3(x + d, y - 2 * depth, 0),
		Vector3(x - d, y, half_width), d, d, INK)
