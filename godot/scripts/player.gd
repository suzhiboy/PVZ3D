class_name PlayerController
extends CharacterBody3D

## First-person gardener: walk, sprint (stamina), jump, wade, and swing a trowel.

signal footstep(surface: String)
signal water_feedback(pos: Vector3, strength: float, moving: bool)
signal sprint_changed(ratio: float)

const WALK := 2.85
const SPRINT := 4.85
const ACCEL := 15.0
const AIR_ACCEL := 4.5
const GRAVITY := 17.0
const JUMP := 5.0
const EYE := 1.58
const STAMINA_MAX := 100.0

var active := false
var yaw := 0.0
var pitch := 0.0
var stamina := STAMINA_MAX
var in_water := false
var sprinting := false
var climbing := false

var camera: Camera3D
var water_rect := Rect2()
var base_fov := 80.0
var mouse_sens := 0.0022
var invert_y := false

var _bob := 0.0
var _bob_amp := 0.0
var _step_dist := 0.0
var _land_dip := 0.0
var _regen_delay := 0.0
var _winded := false
var _jump_buffer := 0.0
var _ground_grace := 0.0
var _swing := 0.0
var _dig := 0.0
var _shake := 0.0
var _shake_t := 0.0
var _view: Node3D
var _view_home := Vector3(0.343, -0.285, -0.54)
var _swing_tween: Tween
var _dig_tween: Tween
var _climb_tween: Tween
var _water_step := 0.0
var _last_wet_pos := Vector3.ZERO


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.35
	slide_on_ceiling = true

	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.72
	shape.shape = cap
	shape.position = Vector3(0, 0.86, 0)
	add_child(shape)

	camera = Camera3D.new()
	camera.position = Vector3(0, EYE, 0)
	camera.fov = base_fov
	camera.near = 0.04
	camera.far = 260.0
	add_child(camera)
	camera.current = true
	_build_view_model()


func _build_view_model() -> void:
	_view = Node3D.new()
	_view.position = _view_home
	_view.rotation_degrees = Vector3(-8, 16, -6)
	_view.scale = Vector3.ONE * 0.5
	camera.add_child(_view)

	# Painted glove, stitched cuff and handle share a draw call. The curved
	# shovel has a rolled lip and tapers to a rounded point in the palm's axis.
	var b := preload("res://scripts/plant_mesh.gd").new()
	var teal := Color("#247960")
	var leather := Color("#dc9637")
	var seam := Color("#974a21")
	var trim := Color("#fad581")
	var brass := Color("#eaac50")
	var wrist := Vector3(0.088,-0.091,0.084)
	b.sprig(Vector3(0.236,-0.284,0.17),Vector3(0.175,-0.161,0.123),wrist,0.114,0.089,teal)
	b.lathe(wrist,[[-0.05,0.094],[-0.047,0.102],[0.015,0.098],[0.021,0.103,trim],[0.032,0.1,trim],[0.034,0.07]],Color("#3ba273"),Vector3(-0.53,0,0.62))
	b.oval(Vector3(0.021,-0.017,0.012),Vector3(0.091,0.114,0.099),leather,Vector3(-0.3,0,0.51))
	var axis := Vector3(-0.32,0.56,-0.76).normalized()
	var along := Quaternion(Vector3.UP,axis).get_euler()
	b.lathe(Vector3.ZERO,[[-0.155,0.001],[-0.151,0.038],[-0.131,0.044],[-0.118,0.041,brass],[-0.105,0.037,seam],[0.128,0.031,leather],[0.16,0.036,seam],[0.17,0.033]],Color("#924327"),along,18)
	for j in range(4):
		var p := axis * (0.069-j*0.043) + Vector3(-0.047,0.0,0.008)
		b.oval(p,Vector3(0.042,0.027,0.056),leather.lightened(0.081),along)
	b.oval(Vector3(0.03,0.052,0.014),Vector3(0.048,0.04,0.091),trim,Vector3(-0.58,0.33,0))
	b.lathe(Vector3.ZERO,[[0.141,0.036],[0.147,0.04],[0.162,0.04],[0.165,0.033],[0.197,0.031],[0.204,0.025],[0.22,0.023]],brass,along,16)
	var glove := b.bake(_view, "Glove", false)
	glove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var across := Vector3(1.0,0,0).cross(axis).cross(axis).normalized()
	var normal := axis.cross(across)
	var widths := [0.022,0.039,0.077,0.092,0.09,0.069,0.042,0.008,0.0001]
	for i in range(widths.size()):
		var center := axis * (0.189 + 0.034*i)
		for j in range(24):
			var a := TAU*j/24
			var w: float = sin(a) * widths[i]
			var pos := center + across*w + normal*(w*w*3.2 + cos(a)*0.006)
			var tint := Color("#7495a7").lerp(Color("#cddfe1"),absf(sin(a)))
			if absf(sin(a)) > 0.98 or i > 6: tint = Color("#fff4cd")
			b.vertex(pos,tint)
	b.stitch(widths.size(),24)
	var shovel := b.bake(_view, "Trowel", false)
	shovel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shovel.material_override = Art.toon(Color.WHITE,{"outline":false, "gloss":0.31, "rim":0.125})


func set_water_bounds(r: Rect2) -> void:
	water_rect = r


func spawn(pos: Vector3, new_yaw: float) -> void:
	climbing = false
	if _climb_tween and _climb_tween.is_running():
		_climb_tween.kill()
	if _view:
		_view.visible = true
	global_position = pos
	yaw = new_yaw
	pitch = 0.0
	_jump_buffer = 0.0
	_ground_grace = 0.0
	velocity = Vector3.ZERO
	in_water = false
	_water_step = 0.0
	_last_wet_pos = pos
	rotation = Vector3(0, yaw, 0)
	camera.rotation = Vector3.ZERO
	active = true


func look_at_yaw(y: float) -> void:
	yaw = y
	rotation.y = y


func _unhandled_input(event: InputEvent) -> void:
	if not active or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		yaw -= m.screen_relative.x * mouse_sens
		pitch -= m.screen_relative.y * mouse_sens * (-1.0 if invert_y else 1.0)
		pitch = clamp(pitch, -1.45, 1.45)
		rotation.y = yaw
		camera.rotation.x = pitch


## Scripted climb (the chimney). The path is walked at constant speed, so a
## shaft of five metres takes the same time whether it is one straight leg or
## five short ones.
func climb_to(path: Array, duration: float) -> void:
	if climbing or not active:
		return
	climbing = true
	_jump_buffer = 0.0
	_ground_grace = 0.0
	velocity = Vector3.ZERO
	if _view:
		_view.visible = false
	if _climb_tween and _climb_tween.is_running():
		_climb_tween.kill()
	var pts: Array[Vector3] = [global_position]
	for p in path:
		pts.append(p)
	_climb_tween = create_tween()
	_climb_tween.tween_method(func(t: float) -> void: global_position = _path_at(pts, t),
		0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_climb_tween.tween_callback(_end_climb)


func _path_at(pts: Array[Vector3], t: float) -> Vector3:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	var d: float = clampf(t, 0.0, 1.0) * total
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if d <= seg or i == pts.size() - 1:
			return pts[i - 1].lerp(pts[i], clampf(d / maxf(seg, 0.001), 0.0, 1.0))
		d -= seg
	return pts[pts.size() - 1]


func _end_climb() -> void:
	climbing = false
	velocity = Vector3.ZERO
	if _view:
		_view.visible = true


func _physics_process(delta: float) -> void:
	if not active:
		return
	var steady: bool = App.settings.steady
	if climbing:
		_shake = max(0.0, _shake - delta * 2.6)
		camera.rotation.z = 0.0 if steady else lerpf(camera.rotation.z, sin(_shake_t * 0.6) * 0.012, delta * 4.0)
		_shake_t += delta * 20.0
		return

	var was_in_water := in_water
	var impact_speed := maxf(0.0, -velocity.y)
	in_water = water_rect.has_point(Vector2(global_position.x, global_position.z)) and global_position.y < 0.5
	if in_water:
		_last_wet_pos = global_position
		if not was_in_water:
			var impact := clampf(0.7 + impact_speed * 0.12, 0.7, 1.6)
			water_feedback.emit(global_position, impact, false)
			_land_dip = -0.055 * impact
			_water_step = 0.18
	elif was_in_water:
		water_feedback.emit(_last_wet_pos, 0.55, false)
		_water_step = 0.0

	# movement is gated by `active` + the paused tree, not by mouse capture
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	if dir.length() > 1.0:
		dir = dir.normalized()

	# Wait for a usable reserve instead of flickering in and out of sprint.
	if stamina >= 0.2 * STAMINA_MAX:
		_winded = false
	sprinting = not _winded and Input.is_action_pressed("sprint") and input.length() > 0.2
	var before := stamina
	if sprinting:
		stamina = max(0.0, stamina - 21.0 * delta)
		_regen_delay = 0.9
		if stamina <= 0.0:
			_winded = true
			sprinting = false
	else:
		_regen_delay = max(0.0, _regen_delay - delta)
		if _regen_delay <= 0.0:
			stamina = min(STAMINA_MAX, stamina + 15.0 * delta)
	if before != stamina:
		sprint_changed.emit(stamina / STAMINA_MAX)

	var target_speed := (SPRINT if sprinting else WALK)
	if in_water:
		target_speed *= 0.62
	var target := dir * target_speed
	var accel := ACCEL if is_on_floor() else AIR_ACCEL
	if in_water:
		# Water drag makes the gardener feel slower to start and stop; the
		# movement stays responsive instead of turning into a boat.
		accel *= 0.58
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)

	_jump_buffer = 0.12 if Input.is_action_just_pressed("jump") else maxf(0.0, _jump_buffer - delta)
	_ground_grace = 0.09 if is_on_floor() else maxf(0.0, _ground_grace - delta)
	if _jump_buffer > 0.0 and _ground_grace > 0.0:
		velocity.y = JUMP * (0.78 if in_water else 1.0)
		_jump_buffer = 0.0
		_ground_grace = 0.0

	if not is_on_floor():
		velocity.y -= GRAVITY * delta * (0.7 if in_water else 1.0)
	elif velocity.y < 0.0:
		velocity.y = -0.5

	var airborne := not is_on_floor()
	move_and_slide()
	if in_water:
		var wading := Vector2(velocity.x, velocity.z).length()
		if wading > 0.35 and is_on_floor():
			_water_step -= delta * (1.4 if sprinting else 1.0)
			if _water_step <= 0.0:
				_water_step = 0.34 if sprinting else 0.46
				water_feedback.emit(global_position, 0.42 if sprinting else 0.3, true)

	# --- camera feel -------------------------------------------------------
	var horizontal := Vector2(velocity.x, velocity.z).length()
	_bob_amp = lerp(_bob_amp, 1.0 if is_on_floor() and horizontal > 0.4 else 0.0, delta * 8.0)
	_bob += horizontal * delta * (1.5 if in_water else 2.35)
	_land_dip = lerp(_land_dip, 0.0, delta * 9.0)
	if airborne and is_on_floor() and impact_speed > 3.0:
		_land_dip = -minf(0.08, impact_speed * 0.009)
	_shake = max(0.0, _shake - delta * 2.6)
	_shake_t += delta * 34.0

	var bob_y := sin(_bob * 2.0) * 0.032 * _bob_amp
	var bob_x := cos(_bob) * 0.026 * _bob_amp
	camera.position = Vector3(bob_x, EYE + bob_y + _land_dip, 0)
	if _shake > 0.0:
		camera.position += Vector3(sin(_shake_t) * 0.02, cos(_shake_t * 1.7) * 0.02, 0) * _shake
	camera.rotation.z = lerp(camera.rotation.z, -input.x * 0.018, delta * 6.0)
	camera.fov = lerp(camera.fov, base_fov + (4.0 if sprinting else 0.0), delta * 5.0)
	if steady:
		camera.position = Vector3.UP * EYE
		camera.rotation.z = 0.0
		camera.fov = base_fov

	# view model sway
	if _view:
		var sway := Vector3(-input.x * 0.05, -abs(bob_y) * 0.7 - 0.01, 0)
		_view.position = _view.position.lerp(_view_home + sway, delta * 9.0)
		_view.position.y = _view_home.y + sway.y - _dig
		_view.rotation.x = deg_to_rad(-8.0) - _swing
		_view.rotation.z = lerp(_view.rotation.z, -input.x * 0.09 - 0.1, delta * 8.0)

	# --- footsteps ---------------------------------------------------------
	if is_on_floor() and horizontal > 0.4:
		_step_dist += horizontal * delta
		var stride := 1.15 if sprinting else 0.95
		if in_water:
			stride = 0.8
		if _step_dist >= stride:
			_step_dist = 0.0
			footstep.emit(surface_now())
	else:
		_step_dist = min(_step_dist, 0.6)


func surface_now() -> String:
	if in_water:
		return "water"
	if global_position.y > 0.35:
		return "wood"
	return "grass"


func add_shake(amount: float) -> void:
	if App.settings.shake and not App.settings.steady:
		_shake = max(_shake, amount)


func play_trowel(swing := false) -> void:
	if _view == null:
		return
	# Independent offsets keep a quick plant after a shove from stranding the hand.
	if swing:
		if _swing_tween:
			_swing_tween.kill()
		_swing_tween = create_tween()
		_swing_tween.tween_property(self, "_swing", 1.05, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_swing_tween.tween_property(self, "_swing", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		if _dig_tween:
			_dig_tween.kill()
		_dig_tween = create_tween()
		_dig_tween.tween_property(self, "_dig", 0.16, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_dig_tween.tween_property(self, "_dig", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func eye_position() -> Vector3:
	return global_position + Vector3(0, EYE, 0)


func look_dir() -> Vector3:
	return -camera.global_transform.basis.z
