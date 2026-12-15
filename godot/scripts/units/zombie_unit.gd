class_name ZombieUnit
extends AnimatableBody3D

## A zombie. Match drives tick(); this node owns the walk/eat/die animation.

const VAULT_TIME := 0.68
const IMPACT_TIME := 0.405
const FALL_TIME := 0.78
const HD_ZOMBIE_PATH := "res://assets/zombies/normal_zombie_animated.glb"
const HD_ZOMBIE_SCALE := 0.69
const USE_IMPORTED_RIG := true
const SUITS := ["basic", "cone", "bucket", "flag", "screendoor", "newspaper", "ducky", "balloon"]
const FIELD_BODY: ArrayMesh = preload("res://assets/zombies/field_body.res")
const SpecialSkeleton := preload("res://scripts/units/special_skeleton.gd")
const PortraitMesh := preload("res://scripts/units/portrait_mesh.gd")
const FieldMotion := preload("res://scripts/units/field_motion.gd")
const SpecialMotion := preload("res://scripts/units/special_motion.gd")

static var _hd_scene_cache: PackedScene
static var _hd_scene_tried := false
static var _hd_pending := false

signal died

var kind := "basic"
var def: Dictionary
var lane := 0
var hp := 200.0
var max_hp := 200.0
var armor := 0.0
var max_armor := 0.0
var speed := 0.44
var dps := 60.0
var dir := -1.0
var frozen := 0.0
var stun := 0.0
var dying := 0.0
var dead := false
var phase := 0.0
var eating := false
var eat_target: PlantUnit
var body_x := 0.0
var charmed := false
var charm_life := 0.0
## 撑杆跳：剩余可跳次数，跳过去以后就不再吃眼前这株
var vault_left := 0
## 气球：离地高度（0 表示正常走路）
var flying := 0.0
## 巨人：不啃，直接一棒砸掉
var smashing := false
var submerged := false
var retreating := false
var _yeti_in_yard := 0.0
var showcase := false
var demonstrating := false
var _demo_t := 0.0
var skeleton: Skeleton3D
var _motion: SpecialMotion
var _pending_upgrade := false
var _landing := 0.0
var _swing := 0.0

var rig: Art.ZombieRig
var hd_model: Node3D
var hd_anim: AnimationPlayer
var hd_hit_lock := 0.0
var _overlay: Material
var _flash := 0.0
var _chomp_t := 0.0
var _gear_lost := false
var _death_t := 0.0
var _death_height := 0.0
var _vault_t := -1.0
var _vault_from := 0.0
var _vault_to := 0.0
var _smash_cd := 0.0
var _scale := 1.0


func setup(p_kind: String, p_lane: int, pos: Vector3, p_dir: float) -> void:
	kind = p_kind
	def = Data.zombie(kind)
	lane = p_lane
	max_hp = float(def["hp"])
	hp = max_hp
	max_armor = float(def.get("armor", 0.0))
	submerged = p_kind == "digger"
	armor = max_armor
	speed = float(def["speed"]) * randf_range(0.94, 1.07)
	dps = float(def["dps"])
	dir = p_dir
	body_x = pos.x
	sync_to_physics = false
	position = pos
	rotation.y = 0.0 if dir > 0.0 else PI
	phase = randf() * TAU

	collision_layer = 4
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.55
	cs.shape = cap
	cs.position = Vector3(0, 0.78, 0)
	add_child(cs)

	setup_visual(kind, false)

	vault_left = int(def.get("vault", 0))
	flying = float(def.get("fly", 0.0))
	smashing = bool(def.get("smash", false))
	_scale = float(def.get("scale", 1.0))
	if _scale != 1.0:
		cap.radius *= _scale
		cap.height *= _scale
		cs.position = Vector3(0, 0.78 * _scale, 0)
	if flying > 0.0:
		rig.root.position.y = flying
		# a balloon zombie never eats: it sails over the whole lawn
		dps = 0.0


static func preview_actor(id: String) -> ZombieUnit:
	var actor := ZombieUnit.new()
	actor.sync_to_physics = false
	actor.collision_layer = 0
	actor.collision_mask = 0
	actor.setup_visual(id)
	return actor


## The briefing uses the exact same meshes as combat, without physics or random rolls.
func setup_visual(p_kind: String, preview := true) -> void:
	kind = p_kind
	showcase = preview
	if preview:
		def = Data.zombie(kind)
		speed = float(def.speed)
		armor = float(def.get("armor", 0.0))
		smashing = bool(def.get("smash", false))
		_scale = float(def.get("scale", 1.0))
	var scene := _hd_scene() if USE_IMPORTED_RIG else null
	var body := _field_body(scene) if scene else null
	if body and kind in SUITS:
		rig = _suit(scene, body)
	if rig == null:
		rig = Art.zombie_model(kind, body != null)
		skeleton = SpecialSkeleton.bind(rig, kind + ("_portrait" if body else ""))
		if body:
			PortraitMesh.mount(rig, body, kind)
		_motion = SpecialMotion.new()
		_motion.setup(rig, kind)
	rig.root.scale *= float(Data.zombie(kind).get("scale", 1.0))
	add_child(rig.root)
	_pending_upgrade = not preview and body == null and hd_requested()


## Shared geometry keeps every actor's pose and detachable props independent.
static func _field_body(scene: PackedScene) -> ArrayMesh:
	if FIELD_BODY.surface_get_material(0) == null:
		var source := scene.instantiate()
		var mesh := source.find_child("Zombie_SkinnedBody", true, false) as MeshInstance3D
		if not mesh or mesh.mesh.get_surface_count() != FIELD_BODY.get_surface_count():
			source.free()
			return null
		for i in FIELD_BODY.get_surface_count():
			FIELD_BODY.surface_set_material(i, mesh.mesh.surface_get_material(i))
		source.free()
	return FIELD_BODY


func _suit(scene: PackedScene, body: ArrayMesh) -> Art.ZombieRig:
	var model := scene.instantiate() as Node3D
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var mesh := model.find_child("Zombie_SkinnedBody", true, false) as MeshInstance3D
	if not (sk and player and mesh and ["Idle", "Walk", "Eat", "Hit", "Fall"].all(player.has_animation)):
		model.free()
		return null
	hd_model = model
	hd_anim = player
	skeleton = sk
	var visual := Art.ZombieRig.new()
	visual.root = Node3D.new()
	visual.root.name = "SuitedZombie"
	model.rotation.y = PI * 0.5
	model.scale = Vector3.ONE * HD_ZOMBIE_SCALE
	visual.root.add_child(model)
	mesh.mesh = body
	mesh.extra_cull_margin = 0.55
	visual.parts.append(mesh)
	visual.head = _socket(&"Head", Vector3(-0.017, 1.35, 0), 1.13)
	visual.gear = Node3D.new()
	visual.gear.name = "Gear"
	match kind:
		"cone", "bucket":
			visual.head.add_child(visual.gear)
		"flag":
			_socket(&"Hand.R", Vector3(-0.335, 0.40, -0.04)).add_child(visual.gear)
		"screendoor", "newspaper":
			var door := kind == "screendoor"
			_socket(&"Chest", Vector3(-0.22, 0.695 if door else 0.65, 0), 1.0 if door else 0.94).add_child(visual.gear)
		"balloon":
			_socket(&"Chest", Vector3(-0.02, 0.58, 0)).add_child(visual.gear)
		_:
			_socket(&"Hips", Vector3.ZERO).add_child(visual.gear)
	Art.UNDEAD_SCULPT.new().dress(visual, kind, Art.zombie_paint())
	FieldMotion.new().setup(self, skeleton)
	_setup_hd_animation()
	return visual


## Prop geometry is authored facing +X in metres. Undo the imported rest
## basis once. BoneAttachment3D then follows the final blended pose, including Hit.
func _socket(bone: StringName, origin: Vector3, size := 1.0) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.name = String(bone) + "Attachment"
	attachment.bone_name = bone
	skeleton.add_child(attachment)
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	attachment.transform = rest
	var socket := Node3D.new()
	var model_to_unit: Transform3D = hd_model.transform * skeleton.get_parent().transform * skeleton.transform
	socket.transform = (model_to_unit * rest).affine_inverse() * Transform3D(Basis.IDENTITY * size, origin)
	attachment.add_child(socket)
	return socket


## Prefetch on the title screen. Never block the render thread on an in-flight request.
static func warm_hd_scene() -> void:
	if not USE_IMPORTED_RIG or _hd_scene_tried or not ResourceLoader.exists(HD_ZOMBIE_PATH):
		return
	if ResourceLoader.load_threaded_request(HD_ZOMBIE_PATH, "PackedScene") == OK:
		_hd_pending = true
		_hd_scene_tried = true


static func hd_requested() -> bool:
	return _hd_pending


static func hd_loading() -> bool:
	if _hd_pending:
		var status := ResourceLoader.load_threaded_get_status(HD_ZOMBIE_PATH)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return true
		_hd_pending = false
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_hd_scene_cache = ResourceLoader.load_threaded_get(HD_ZOMBIE_PATH) as PackedScene
	return false


static func _hd_scene() -> PackedScene:
	if hd_loading():
		return null
	if not _hd_scene_tried:
		_hd_scene_tried = true
		if ResourceLoader.exists(HD_ZOMBIE_PATH):
			_hd_scene_cache = load(HD_ZOMBIE_PATH) as PackedScene
	return _hd_scene_cache


func _setup_hd_animation() -> void:
	for clip_name in ["Idle", "Walk", "Eat"]:
		hd_anim.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
	hd_anim.play("Idle", 0.0)
	hd_anim.seek(phase / TAU * hd_anim.current_animation_length, true)


func _play_hd(clip_name: StringName, blend := 0.14) -> void:
	if hd_anim.current_animation == clip_name:
		return
	hd_anim.play(clip_name, blend)
	if clip_name == &"Walk":
		hd_anim.seek(fposmod(phase / TAU, 1.0) * hd_anim.current_animation_length, true)


func visual_speed() -> float:
	if (showcase and not demonstrating) or dying > 0.0 or stun > 0.0 or eating:
		return 0.0
	return speed * (0.9 if charmed else (0.42 if frozen > 0.0 else 1.0))


func _update_hd_animation(speed_now: float) -> void:
	if hd_hit_lock > 0.0:
		return
	if eating and stun <= 0.0:
		_play_hd(&"Eat", 0.095)
		hd_anim.speed_scale = 1.0
	elif speed_now > 0.0 and flying <= 0:
		_play_hd(&"Walk")
		hd_anim.speed_scale = clampf(speed_now / 0.44, 0.32, 2.0)
	else:
		_play_hd(&"Idle")
		hd_anim.speed_scale = 1.0


func _play_hd_hit() -> void:
	if hd_anim == null or dying > 0.0 or hd_hit_lock > 0.0 or stun > 0:
		return
	hd_hit_lock = 0.24
	hd_anim.speed_scale = hd_anim.get_animation("Hit").length / hd_hit_lock
	hd_anim.play("Hit", 0.045)


## Run an in-place demonstration in the isolated stage. This never calls tick,
## damages anything, advances the gameplay RNG, or writes to the save file.
func demonstrate(on: bool) -> void:
	if not showcase:
		return
	demonstrating = on
	_demo_t = 0.0
	body_x = 0.0
	eating = false
	_swing = 0.0
	_vault_t = -1.0
	_landing = 0.0
	rig.root.position.y = 0.0
	if kind == "ducky":
		set_meta("water_wet", on)
	if kind == "catapult":
		set_meta("reload", 5.1 if on else -5.0)


func _demo_step(delta: float) -> void:
	_demo_t = fposmod(_demo_t + delta, 4.8)
	var t := _demo_t - 2.0
	if kind == "gargantuar":
		_swing = t if t > 0 and t < 0.82 else 0.0
		eating = _swing > 0.0
	elif kind in ["pole", "pogo", "dolphin", "ladder"]:
		_vault_t = t if t > 0 and t < VAULT_TIME else -1.0
		_landing = VAULT_TIME + 0.19 - t if t >= VAULT_TIME and t < VAULT_TIME + 0.19 else 0.0
		var v := clampf(t / VAULT_TIME, 0.0, 1.0)
		rig.root.position.y = 4.0 * v * (1.0 - v) * 0.58
	elif kind == "catapult":
		set_meta("active_time", _demo_t)
	elif kind not in ["balloon", "bungee", "dr", "zomboni", "bobsled", "dancer", "backup"]:
		eating = t >= 0 and t < 1.65
		_chomp_t = 0.55 - fposmod(t, 0.55)
	body_x += visual_speed() * delta


func _process(delta: float) -> void:
	if rig == null or dead:
		return
	if demonstrating:
		_demo_step(delta)
	if _pending_upgrade and dying <= 0 and not hd_loading():
		_pending_upgrade = false
		if _hd_scene_cache and not _gear_lost and _vault_t < 0:
			var offset := rig.root.position
			rig.root.free()
			rig = null
			_motion = null
			_overlay = null
			setup_visual(kind, showcase)
			rig.root.position = offset
	_flash = maxf(0.0, _flash - delta)
	hd_hit_lock = maxf(0.0, hd_hit_lock - delta)
	if dying <= 0:
		if hd_anim:
			_update_hd_animation(visual_speed())
			if flying > 0:
				rig.root.position.y = flying + sin(phase * 0.72) * 0.087
				rig.gear.rotation.z = 0.048 * sin(phase * 0.72 + 0.5)
		elif _motion:
			_motion.pose(self, delta)
	if _motion:
		SpecialSkeleton.sync(rig, skeleton)
	if _flash > 0:
		_apply_flash()
	elif charmed and dying <= 0:
		_apply_charm()
	elif freezing() and dying <= 0:
		_apply_freeze()
	else:
		_clear_flash()


func freezing() -> bool:
	return frozen > 0.0


func tick(delta: float, m) -> void:
	if dead:
		return

	if dying > 0.0:
		dying -= delta
		_death_t += delta
		if rig.root:
			var f := _death_t / FALL_TIME
			if hd_anim == null:
				rig.root.rotation.z = -1.53 * smoothstep(0.02, 0.79, f)
			rig.root.position.y = _death_height * (1.0 - smoothstep(0.0, 0.67, f)) - 0.28 * smoothstep(0.78, 1.0, f)
		if dying <= 0.0:
			_finish()
		return

	if stun > 0.0:
		stun -= delta
		return

	if frozen > 0.0:
		frozen -= delta

	var slow := 0.42 if frozen > 0.0 else 1.0
	_landing = maxf(0.0, _landing - delta)

	if charmed:
		charm_life -= delta
		if charm_life <= 0.0:
			start_dying(true)
			return
		var foe = m.zombie_foe_near(self, 0.95)
		if foe != null:
			eating = true
			phase += delta * 11.0
			foe.damage(180.0 * delta)
			_chomp_t -= delta
			if _chomp_t <= 0.0:
				_chomp_t = 0.55
				App.sfx_at("chomp", global_position + Vector3(0, 1.2, 0), -11.0, 0.9)
			return
		eating = false
		var back := speed * 0.9 * delta
		body_x -= dir * back
		global_position.x = body_x
		phase += back * 7.5
		if (dir < 0.0 and body_x > m.escape_x) or (dir > 0.0 and body_x < m.escape_x):
			start_dying(true)
		return

	if kind == "digger" and submerged:
		body_x += dir * speed * slow * delta
		global_position.x = body_x
		phase += delta * 6.0
		if (Data.col_x(m.yard, 0) - body_x) * dir <= -0.55:
			_turn_back()
		return
	if kind == "yeti" and not retreating and Data.inside(m.yard, body_x, global_position.z):
		_yeti_in_yard += delta
		if _yeti_in_yard >= 9.0:
			_turn_back()
			speed *= 1.65

	# A single vault also drives the dolphin leap and the ladder crossing.
	if _vault_t >= 0.0:
		_vault_t += delta
		var vk: float = clampf(_vault_t / VAULT_TIME, 0.0, 1.0)
		body_x = lerpf(_vault_from, _vault_to, vk)
		global_position.x = body_x
		var height := 0.72 if kind == "ladder" else 1.15
		rig.root.position.y = 4.0 * vk * (1.0 - vk) * height * _scale
		if kind in ["pole", "dolphin"] and vk >= 0.53 and not _gear_lost:
			_gear_lost = true
			_hide_gear()
		phase += delta * 6.0
		if vk >= 1.0:
			_vault_t = -1.0
			_landing = 0.19
			rig.root.position.y = 0.0
			if kind == "ladder":
				armor = 0.0
		return

	var target: PlantUnit = null if retreating and kind == "yeti" else m.plant_in_front(self)
	if kind == "snorkel":
		submerged = target == null and Data.is_water(m.yard, lane) and Data.inside(m.yard, body_x, global_position.z)
	_smash_cd = maxf(0.0, _smash_cd - delta)

	if target != null and vault_left > 0 and _can_cross(target, m) and flying <= 0.0:
		# plant the pole and hop clean over it
		var gap: float = ((target.global_position.x - body_x) * dir) + 0.95
		vault_left -= 1
		if kind == "ladder":
			_gear_lost = true
			_hide_gear()
		elif kind == "dolphin":
			speed *= 0.62
		_vault_t = 0.0
		_vault_from = body_x
		_vault_to = body_x + dir * maxf(gap, 1.1)
		eating = false
		App.sfx_at("shove", global_position + Vector3(0, 1.0, 0), -6.0, 1.35)
		return

	if kind == "gargantuar" and (_swing > 0 or (target and _smash_cd <= 0)):
		# Wind up first. Stun pauses this timer and removing the target can
		# waste the swing. Never transfer a hit to a freshly replanted nut.
		if _swing == 0.0:
			eating = true
			eat_target = target
			_smash_cd = 1.15
		var before := _swing
		_swing += delta
		if before < IMPACT_TIME and _swing >= IMPACT_TIME:
			if is_instance_valid(eat_target) and target == eat_target and not eat_target.dead:
				_smash(target, m)
		if _swing >= 0.82:
			_swing = 0.0
			eating = false
			eat_target = null
		return
	if target != null and smashing:
		if _smash_cd <= 0:
			_smash_cd = 1.15
			_smash(target, m)
		return

	if flying > 0.0:
		eating = false
		eat_target = null
		var air_step := speed * slow * delta
		body_x += dir * air_step
		global_position.x = body_x
		phase += air_step * 7.5
		if (dir < 0.0 and body_x < m.goal_x) or (dir > 0.0 and body_x > m.goal_x):
			m.breach(self)
		return

	if target != null:
		eating = true
		eat_target = target
		phase += delta * 11.0
		target.take_damage(dps * delta)
		# Only the finishing bite counts. Nearby actors, theft and crushing
		# must never trigger a conversion.
		if target.dead and target.kind == "hypnoshroom":
			m.charm_eater(self)
		_chomp_t -= delta
		if _chomp_t <= 0.0:
			_chomp_t = 0.55
			App.sfx_at("chomp", global_position + Vector3(0, 1.2, 0), -8.0, randf_range(0.85, 1.15))
		return

	eating = false
	eat_target = null
	var step := speed * slow * delta
	body_x += dir * step
	global_position.x = body_x
	phase += step * 7.5

	if retreating:
		if (body_x - m.escape_x) * dir > 0.0:
			_finish()
		return
	if (dir < 0.0 and body_x < m.goal_x) or (dir > 0.0 and body_x > m.goal_x):
		m.breach(self)


func _smash(target: PlantUnit, m) -> void:
	var where := target.global_position
	App.sfx_at("explode", where + Vector3.UP * 0.6, -8.0, 1.5)
	target.take_damage(99999.0)
	m.smash_fx(where)


func _turn_back() -> void:
	submerged = false
	retreating = true
	dir = -dir
	rotation.y = 0.0 if dir > 0.0 else PI
	eating = false
	eat_target = null


func _can_cross(target: PlantUnit, m) -> bool:
	if kind == "ladder":
		return target.kind in ["wallnut", "tallnut", "pumpkin"]
	return not m.vault_blocked(target)


## Hypno-shroom flipped this one: it now walks back up the lane, biting its
## former friends, and collapses once the spell runs out.
func charm(duration := 14.0) -> void:
	if dead or dying > 0.0 or charmed:
		return
	charmed = true
	_swing = 0.0
	submerged = false
	if retreating:
		dir = -dir
		retreating = false
	charm_life = duration
	eating = false
	eat_target = null
	rotation.y = 0.0 if -dir > 0.0 else PI
	App.sfx_at("groan2", global_position + Vector3(0, 1.3, 0), -4.0, 1.35)
	_flash = 0.2
	_apply_charm()


## Butter from a kernel-pult: a long stun with a pale crust, no damage over time.
func butter(duration := 4.0) -> void:
	if dead or dying > 0.0:
		return
	stun = max(stun, duration)
	_flash = 0.22
	_apply_flash()


## Ice-shroom's flash freeze.
func chill(duration := 5.0) -> void:
	if dead or dying > 0.0:
		return
	stun = max(stun, duration)
	frozen = max(frozen, duration + 0.8)
	_apply_freeze()


## Magnet-shroom pulls the bucket or helmet off. Returns false when there is
## nothing metal left to take.
func strip_metal() -> bool:
	if dead or dying > 0.0 or armor <= 0.0:
		return false
	if kind not in ["bucket", "football", "screendoor", "digger", "pogo", "ladder", "jackbox"] or _gear_lost:
		return false
	armor = 0.0
	_break_armor()
	_gear_lost = true
	if rig.gear and is_instance_valid(rig.gear):
		var tw := create_tween()
		tw.tween_property(rig.gear, "position", rig.gear.position + Vector3(0.9, 1.5, 0.2), 0.5)
		tw.parallel().tween_property(rig.gear, "rotation", Vector3(4.0, 2.0, 1.0), 0.5)
		tw.parallel().tween_property(rig.gear, "scale", Vector3(0.06, 0.06, 0.06), 0.5)
		tw.tween_callback(_hide_gear)
	return true


func _apply_charm() -> void:
	_set_overlay(Art.unshaded(Color(0.72, 0.42, 0.95), 0.42))


func damage(amount: float, crit := false, pierces_screen := false) -> void:
	if dead or dying > 0.0:
		return
	if armor > 0.0 and not (pierces_screen and kind == "screendoor"):
		var absorbed: float = min(armor, amount)
		armor -= absorbed
		amount -= absorbed
		if armor <= 0.0:
			_break_armor()
	if amount > 0.0:
		hp -= amount
	_update_gear()
	if hd_anim != null and hp > 0.0:
		_play_hd_hit()
	_flash = 0.09
	if dying <= 0.0:
		_apply_flash()
	if hp <= 0.0:
		start_dying(crit)


func _break_armor() -> void:
	if kind in ["ladder", "pogo"]:
		vault_left = 0
		if _vault_t < 0.0:
			rig.root.position.y = 0.0
	if kind == "digger":
		submerged = false
	if kind == "newspaper":
		speed = float(def.get("rage_speed", 1.15))
		App.sfx_at("groan2", global_position + Vector3(0, 1.4, 0), -4.0, 1.25)


func _update_gear() -> void:
	if _gear_lost:
		return
	var drop := armor <= 0.0 if max_armor > 0.0 else hp < max_hp * 0.5
	if drop and kind in ["cone", "bucket", "football", "screendoor", "newspaper", "pogo", "ladder", "digger", "jackbox"]:
		_gear_lost = true
		if rig.gear:
			var tw := create_tween()
			tw.tween_property(rig.gear, "position:y", rig.gear.position.y + 0.22, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(rig.gear, "position:y", rig.gear.position.y - 0.8, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(rig.gear, "rotation:x", 2.4, 0.24)
			tw.parallel().tween_property(rig.gear, "scale", Vector3(0.1, 0.1, 0.1), 0.24)
			tw.tween_callback(_hide_gear)


func _hide_gear() -> void:
	if is_instance_valid(rig) and is_instance_valid(rig.gear):
		rig.gear.visible = false


func _apply_flash() -> void:
	_set_overlay(Art.unshaded(Color(1.0, 0.9, 0.8), 0.45))


func _apply_freeze() -> void:
	_set_overlay(Art.unshaded(Color(0.55, 0.85, 1.0), 0.4))


func _clear_flash() -> void:
	_set_overlay(null)


func _set_overlay(material: Material) -> void:
	if rig == null or _overlay == material:
		return
	_overlay = material
	for part in rig.parts:
		if is_instance_valid(part):
			part.material_overlay = material


func start_dying(instant := false) -> void:
	if dying > 0.0 or dead:
		return
	dying = FALL_TIME if not instant else 0.001
	_death_height = rig.root.position.y
	_death_t = 0.0
	eating = false
	collision_layer = 0
	if hd_anim != null and not instant:
		hd_hit_lock = 0.0
		hd_anim.speed_scale = hd_anim.get_animation("Fall").length / (FALL_TIME * 0.93)
		hd_anim.play("Fall", 0.05)
	died.emit()
	App.sfx_at("groan3", global_position + Vector3(0, 1.2, 0), -6.0, randf_range(0.8, 1.0))


func _finish() -> void:
	if dead:
		return
	dead = true
	queue_free()


func shove(push: float) -> void:
	if dead or dying > 0.0:
		return
	body_x -= dir * push
	global_position.x = body_x
	stun = maxf(stun, 0.85)
	frozen = max(frozen, 1.2)
	_flash = 0.12
	_apply_flash()
