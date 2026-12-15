class_name Art
extends RefCounted

## Shared materials, runtime models and optional imported character rigs.

const TOON_SHADER := preload("res://shaders/toon.gdshader")
const TOON_ALPHA := preload("res://shaders/toon_alpha.gdshader")

static var _mat_cache: Dictionary = {}
static var _outline: StandardMaterial3D
static var _outline_thick: StandardMaterial3D

# --- palette ---------------------------------------------------------------
const INK := Color("#2a2420")
const STEM := Color("#4c8f38")
const STEM_DARK := Color("#3d7530")
const LEAF := Color("#69b94b")
const LEAF_DARK := Color("#4f9c3a")
const PEA := Color("#86cc4f")
const NUT := Color("#b3803f")
const NUT_LIGHT := Color("#c9964f")
const PETAL := Color("#f6c744")
const PETAL_DARK := Color("#e0a72c")
const NUT_CENTER := Color("#8a5622")
const WHITE := Color("#f6f1e2")
const EYE := Color("#241f1c")
const ICE := Color("#9ed9ea")
const ICE_DEEP := Color("#6fb8d4")
const CHERRY := Color("#c93a31")
const CHILI := Color("#d23b2b")
const SQUASH := Color("#8fae45")
const CHOMPER := Color("#8b57b3")
const CHOMPER_DARK := Color("#6f3f96")
const DIRT := Color("#6d5236")
const SKIN := Color("#a3b884")
const SKIN_DARK := Color("#8ba06c")
const SHIRT := Color("#625548")
const PANTS := Color("#49423b")
const METAL := Color("#9aa3a8")
const WOOD := Color("#8d6440")


# --- materials -------------------------------------------------------------

static func toon(color: Color, opts := {}) -> ShaderMaterial:
	var transparent: bool = float(opts.get("alpha", 1.0)) < 1.0
	var key := "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		str(opts.get("rim_color", Color(1.0, 0.98, 0.9))),
		color.to_html(true),
		str(opts.get("bands", 3.0)),
		str(opts.get("rim", 0.22)),
		str(opts.get("glow", 0.0)),
		str(opts.get("alpha", 1.0)),
		str(opts.get("outline", true)),
		str(opts.get("roughness", 0.88)),
		str(opts.get("gloss", 0.05)),
		str(opts.get("pigment", 0.035)),
	]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_ALPHA if transparent else TOON_SHADER
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("bands", float(opts.get("bands", 3.0)))
	m.set_shader_parameter("rim_amount", float(opts.get("rim", 0.22)))
	m.set_shader_parameter("rim_color", opts.get("rim_color", Color(1.0, 0.98, 0.9)))
	m.set_shader_parameter("glow", float(opts.get("glow", 0.0)))
	m.set_shader_parameter("roughness", float(opts.get("roughness", 0.88)))
	m.set_shader_parameter("gloss", float(opts.get("gloss", 0.05)))
	m.set_shader_parameter("pigment", float(opts.get("pigment", 0.035)))
	if transparent:
		m.set_shader_parameter("alpha", float(opts.get("alpha", 1.0)))
		m.render_priority = 1
	if opts.get("outline", true):
		m.next_pass = outline_mat()
	_mat_cache[key] = m
	return m


static func outline_mat() -> StandardMaterial3D:
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.albedo_color = Color(0.095, 0.072, 0.055)
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.grow = true
		_outline.grow_amount = 0.0085
		_outline.disable_ambient_light = true
	return _outline


static func outline_thick() -> StandardMaterial3D:
	if _outline_thick == null:
		_outline_thick = StandardMaterial3D.new()
		_outline_thick.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline_thick.albedo_color = Color(0.075, 0.056, 0.045)
		_outline_thick.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline_thick.grow = true
		_outline_thick.grow_amount = 0.04
		_outline_thick.disable_ambient_light = true
	return _outline_thick


static func unshaded(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var key := "u|%s|%s" % [color.to_html(true), str(alpha)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 1.0:
		m.render_priority = 2
	_mat_cache[key] = m
	return m


static func additive(color: Color) -> StandardMaterial3D:
	var key := "a|%s" % color.to_html(true)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.no_depth_test = false
	m.render_priority = 3
	_mat_cache[key] = m
	return m


static func tex_mat(tex: Texture2D, color := Color.WHITE, opts := {}) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = color
	m.roughness = 0.95
	m.uv1_scale = opts.get("uv", Vector3.ONE)
	m.uv1_triplanar = opts.get("triplanar", false)
	if opts.get("triplanar", false):
		m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


# --- mesh helpers ----------------------------------------------------------

static func put(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO,
		rot := Vector3.ZERO, scl := Vector3.ONE, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material,
		rot := Vector3.ZERO, nm := "") -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return put(parent, m, mat, pos, rot, Vector3.ONE, nm)


static func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material,
		rot := Vector3.ZERO, segments := 12, nm := "") -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return put(parent, m, mat, pos, rot, Vector3.ONE, nm)


## Tapered tube with individually sized ends. Local +Y is the wide end, which
## makes it useful for a flared pea-shooter muzzle without extra cone segments.
static func tube(parent: Node3D, bottom_r: float, top_r: float, height: float, pos: Vector3,
		mat: Material, rot := Vector3.ZERO, segments := 14, nm := "") -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return put(parent, m, mat, pos, rot, Vector3.ONE, nm)


static func cone(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material,
		rot := Vector3.ZERO, segments := 10, nm := "") -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = 0.02
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return put(parent, m, mat, pos, rot, Vector3.ONE, nm)


static func ball(parent: Node3D, radius: float, pos: Vector3, mat: Material,
		scl := Vector3.ONE, segments := 12, rings := 8, nm := "") -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = rings
	return put(parent, m, mat, pos, Vector3.ZERO, scl, nm)


## High-resolution rounded limb/segment. Used by the detailed zombie rebuild
## where faceted silhouettes are no longer acceptable.
static func capsule(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material,
		rot := Vector3.ZERO, segments := 28, rings := 10, nm := "") -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(height, radius * 2.02)
	m.radial_segments = segments
	m.rings = rings
	return put(parent, m, mat, pos, rot, Vector3.ONE, nm)


## A smooth capsule stretched between two local points. Quaternion alignment is
## exact, avoiding the stepped elbows/fingers of the old primitive build.
static func streak(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material,
		segments := 14, nm := "") -> MeshInstance3D:
	var d := b - a
	var length := d.length()
	if length < 0.0001:
		length = 0.0001
	var mi := capsule(parent, radius, length, (a + b) * 0.5, mat, Vector3.ZERO, segments, 6, nm)
	mi.quaternion = Quaternion(Vector3.UP, d / length)
	return mi


static func quad(parent: Node3D, size: Vector2, mat: Material, pos := Vector3.ZERO,
		rot := Vector3.ZERO, nm := "") -> MeshInstance3D:
	var m := QuadMesh.new()
	m.size = size
	return put(parent, m, mat, pos, rot, Vector3.ONE, nm)


static func pivot(parent: Node3D, pos: Vector3, nm := "") -> Node3D:
	var n := Node3D.new()
	n.position = pos
	if nm != "":
		n.name = nm
	parent.add_child(n)
	return n


# --- plant models ----------------------------------------------------------

class PlantRig extends RefCounted:
	var root: Node3D
	var sway: Node3D
	var head: Node3D
	var extra: Array[Node3D] = []
	var parts: Array[MeshInstance3D] = []


## Optional external replacements. Drop converted GLB files in the documented
## paths and the game will prefer them; missing or invalid files keep the
## procedural model, so an incomplete asset pack never breaks a match.
const EXTERNAL_PLANT_MODELS := {
	"sunflower": "res://assets/third_party/pvz/polyjo/sunflower.glb",
	"peashooter": "res://assets/third_party/pvz/polyjo/peashooter.glb",
	"wallnut": "res://assets/third_party/pvz/polyjo/wallnut.glb",
	"snowpea": "res://assets/third_party/pvz/polyjo/snowpea.glb",
	"repeater": "res://assets/third_party/pvz/polyjo/repeater.glb",
}


static func _external_plant_model(kind: String) -> PlantRig:
	var path := str(EXTERNAL_PLANT_MODELS.get(kind, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("External plant model is not a PackedScene: %s" % path)
		return null
	var instance := packed.instantiate()
	if not instance is Node3D:
		push_warning("External plant model root is not Node3D: %s" % path)
		instance.queue_free()
		return null
	var rig := PlantRig.new()
	rig.root = instance as Node3D
	# Imported Blockbench models face +Z; gameplay plants face +X.
	rig.root.rotation.y = PI * 0.5
	rig.sway = rig.root
	rig.head = rig.root
	_collect(rig.root, rig.parts)
	return rig


static func torus(parent: Node3D, inner: float, outer: float, pos: Vector3, mat: Material,
		rot := Vector3.ZERO, nm := "") -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 18
	m.ring_segments = 8
	return put(parent, m, mat, pos, rot, Vector3.ONE, nm)


static func hemisphere(parent: Node3D, radius: float, pos: Vector3, mat: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.is_hemisphere = true
	m.radial_segments = 16
	m.rings = 8
	return put(parent, m, mat, pos, rot, Vector3.ONE)


## Pack once so a full seed bank and a crowded lawn share mesh buffers.
## Only transforms, visibility, and material overrides vary per instance.
static var _plant_scenes: Dictionary = {}


static func plant_model(kind: String) -> PlantRig:
	var external := _external_plant_model(kind)
	if external != null:
		return external
	var rig := PlantRig.new()
	if _plant_scenes.has(kind):
		var packed: PackedScene = _plant_scenes[kind]
		rig.root = packed.instantiate()
		rig.sway = rig.root.get_node("Sway")
		rig.head = rig.root.get_node(rig.root.get_meta("head_path"))
		for path in rig.root.get_meta("extra_paths"):
			rig.extra.append(rig.root.get_node(path))
	else:
		rig.root = Node3D.new()
		rig.root.name = kind
		rig.sway = pivot(rig.root, Vector3.ZERO, "Sway")
		preload("res://scripts/plant_sculpt.gd").new().build(rig, kind)
		if rig.head == null:
			rig.head = rig.sway
		var paths: Array[NodePath] = []
		for child in rig.extra:
			paths.append(rig.root.get_path_to(child))
		rig.root.set_meta("head_path", rig.root.get_path_to(rig.head))
		rig.root.set_meta("extra_paths", paths)
		for child in rig.root.find_children("*", "", true, false):
			child.owner = rig.root
		var packed := PackedScene.new()
		if packed.pack(rig.root) == OK:
			_plant_scenes[kind] = packed
	_collect(rig.root, rig.parts)
	return rig


static func _collect(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			out.append(c)
		_collect(c, out)


# --- zombie models ---------------------------------------------------------

class ZombieRig extends RefCounted:
	var axles: Array[Node3D] = []
	var roller: Node3D
	var swing: Node3D
	var frame: Node3D
	var knee_l: Node3D
	var knee_r: Node3D
	var jaw: Node3D
	var passenger: Node3D
	var root: Node3D
	var hip_l: Node3D
	var hip_r: Node3D
	var arm_l: Node3D
	var arm_r: Node3D
	var head: Node3D
	var torso: Node3D
	var gear: Node3D
	var paper: Node3D
	var parts: Array[MeshInstance3D] = []


## Merge mesh bounds in the coordinate space of the preview or lineup stage.
static func model_aabb(root: Node3D, to_space := Transform3D.IDENTITY) -> AABB:
	var box := AABB()
	var first := true
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var local: AABB = m.custom_aabb if m.custom_aabb.has_volume() else m.mesh.get_aabb()
		var xf := to_space * m.global_transform
		for i in range(8):
			var corner := local.get_endpoint(i)
			var p := xf * corner
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	if first:
		box = AABB(Vector3(-0.3, 0.0, -0.3), Vector3(0.6, 0.9, 0.6))
	return box


const UNDEAD_SCULPT := preload("res://scripts/units/undead_sculpt.gd")
static var _zombie_paint: ShaderMaterial


static func zombie_paint() -> Material:
	if _zombie_paint == null:
		_zombie_paint = toon(Color.WHITE, {"outline": false, "rim": 0.13, "bands": 5.0,
			"pigment": 0.058, "gloss": 0.035, "roughness": 0.83}).duplicate()
		var ink := outline_mat().duplicate() as StandardMaterial3D
		ink.grow_amount = 0.005
		ink.albedo_color = Color("312737")
		_zombie_paint.next_pass = ink
	return _zombie_paint


static func zombie_model(kind: String, with_portrait := false) -> ZombieRig:
	var rig := ZombieRig.new()
	UNDEAD_SCULPT.new().build(rig, kind, zombie_paint(), with_portrait)
	return rig


# --- props -----------------------------------------------------------------

const GardenProps := preload("res://scripts/garden_props.gd")


static func mower_model(water := false) -> Node3D:
	return GardenProps.model("PoolMower" if water else "Mower")


static func sun_model() -> Node3D:
	var root := GardenProps.model("Sun")
	root.set_meta("halo", root.get_node("Halo"))
	return root


static func pea_model(frozen: bool) -> Node3D:
	return GardenProps.model("FrozenPea" if frozen else "Pea")


static func puff(color: Color) -> Node3D:
	var root := Node3D.new()
	var m := toon(color, {"bands": 2.0, "outline": false, "alpha": 0.85})
	var b := ball(root, 0.5, Vector3.ZERO, m, Vector3.ONE, 8, 6)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


static func lob_model(kind: String, butter: bool) -> Node3D:
	return GardenProps.model("Butter" if butter else kind)


static func coin_model() -> Node3D:
	var root := GardenProps.model("Coin")
	root.set_meta("spark", root.get_node("Spark"))
	return root
