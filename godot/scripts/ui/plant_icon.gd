class_name PlantIcon
extends TextureRect

## Renders a plant or zombie model into a tiny viewport so seed packets and
## menus can show the real 3D art instead of flat icons.

var kind := "sunflower"
var zombie := false
var spin := 0.45
## > 1 pulls the camera back, for larger preview panes that need margin.
var zoom := 1.0
var viewport: SubViewport
var model: Node3D
var _cam: Camera3D
var _t := 0.0
var _pending_hd := false


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.size = Vector2i(size * 1.5)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	texture = viewport.get_texture()

	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.near = 0.1
	_cam.far = 20.0
	viewport.add_child(_cam)

	var key := DirectionalLight3D.new()
	key.light_energy = 1.16
	key.light_color = Color("#fff3d8")
	key.rotation_degrees = Vector3(-32, 42, 0)
	viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.62
	rim.light_color = Color("#a9c8e8")
	rim.rotation_degrees = Vector3(-16, -120, 0)
	viewport.add_child(rim)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfd8e6")
	env.ambient_light_energy = 0.64
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)

	_build_model()


## Swap the model without rebuilding the whole viewport — the seed chooser
## reuses a fixed set of icons instead of spawning one per card.
func set_kind(k: String) -> void:
	if k == kind and model != null:
		return
	kind = k
	if is_inside_tree() and viewport != null:
		_build_model()


func _build_model() -> void:
	if model != null and is_instance_valid(model):
		model.queue_free()
		model = null
	if kind == "":
		return
	_pending_hd = false
	var node: Node3D
	if zombie:
		node = ZombieUnit.preview_actor(kind)
		_pending_hd = ZombieUnit.hd_requested()
	else:
		node = Art.plant_model(kind).root
	model = Node3D.new()
	model.add_child(node)
	viewport.add_child(model)

	# Measure in stage space so imported, merged and nested meshes all fit.
	var bounds := Art.model_aabb(node)
	node.position -= bounds.get_center()
	var pitch := 0.55 if bounds.size.y < bounds.size.z * 0.5 else 0.14
	_cam.position = Vector3(0, 8 * sin(pitch), 8 * cos(pitch))
	_cam.look_at(Vector3.ZERO)
	var width := Vector2(bounds.size.x, bounds.size.z).length()
	var height := bounds.size.y * cos(pitch) + width * sin(pitch)
	_cam.size = maxf(height, width * size.y / maxf(size.x, 1.0)) * zoom * 1.035
	model.rotation.y = _yaw()
	set_live(is_visible_in_tree())


func _yaw() -> float:
	if kind == "splitpea":
		return -0.14
	if kind in ["starfruit", "cactus", "cattail"]:
		return -PI / 3.0
	return -PI * 0.5 + (0.68 if kind in ["peashooter", "snowpea", "repeater", "threepeater", "chomper", "gatlingpea"] else 0.26)


func set_live(on: bool) -> void:
	if viewport == null:
		return
	var animate := on and spin != 0.0
	if is_instance_valid(model):
		model.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if animate:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	elif on:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(animate or (on and _pending_hd))


func _process(delta: float) -> void:
	if _pending_hd and not ZombieUnit.hd_loading():
		_build_model()
	_t += delta
	if is_instance_valid(model):
		model.rotation.y = _yaw() + sin(_t * spin) * 0.52
