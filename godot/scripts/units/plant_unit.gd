class_name PlantUnit
extends Node3D

## One planted unit. Match drives tick(); the node handles its own look.

var kind := "sunflower"
var def: Dictionary
var col := 0
var row := 0
var hp := 300.0
var max_hp := 300.0
var timer := 0.0
var age := 0.0
var armed := true
var chewing := 0.0
var dead := false
var on_water := false
var facing := 1.0

var rig: Art.PlantRig
var _phase := 0.0
var _flash := 0.0
var _damage_stage := 0
var _squash_state := 0
var _squash_t := 0.0
var _squash_target := Vector3.ZERO
var _burn := 0.0
var _arm_time := 0.0
var _left_hook := false
var _head_origin := Vector3.ZERO
var _head_scale := Vector3.ONE
var _split_back := false
var _flash_lock := 0.0
const PLANT_SCALE := 1.18


## +X is the model's front. Utility plants greet the player at the house.
static func visual_yaw(p_kind: String, p_facing: float) -> float:
	var combat := p_kind in ["peashooter", "snowpea", "repeater", "threepeater", "puffshroom",
		"gatlingpea", "splitpea", "scaredyshroom", "seashroom", "kernelpult", "melonpult",
		"wintermelon", "cabbagepult", "chomper", "bonkchoy", "snapdragon", "laserbean",
		"fumeshroom", "squash", "cactus", "cobcannon"]
	return 0.0 if combat == (p_facing > 0.0) else PI


func setup(p_kind: String, p_col: int, p_row: int, pos: Vector3, p_facing: float, water := false) -> void:
	kind = p_kind
	def = Data.plant(kind)
	col = p_col
	row = p_row
	hp = float(def["hp"])
	max_hp = hp
	on_water = water
	facing = p_facing
	position = pos
	rotation.y = visual_yaw(p_kind, facing)
	_phase = randf() * TAU
	rig = Art.plant_model(kind)
	add_child(rig.root)
	_head_origin = rig.head.position
	_head_scale = rig.head.scale
	rig.root.scale = Vector3(0.05, 0.05, 0.05)
	var big := Vector3.ONE * PLANT_SCALE
	var tw := create_tween()
	tw.tween_property(rig.root, "scale", big, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if kind in ["sunflower", "twinsunflower"]:
		timer = 6.0
	elif kind == "sunshroom":
		timer = 7.0
	elif kind in ["peashooter", "snowpea", "repeater", "threepeater", "puffshroom", "seashroom", "scaredyshroom", "gatlingpea", "splitpea"]:
		timer = 0.5
	elif kind in ["kernelpult", "melonpult", "wintermelon", "cabbagepult"]:
		timer = 2.2
	elif kind in ["fumeshroom", "gloomshroom"]:
		timer = 0.8
	elif kind == "magnetshroom":
		timer = 2.5
	elif kind in ["bonkchoy", "snapdragon", "laserbean"]:
		timer = 0.35
	elif kind == "blover":
		timer = 0.0
	elif kind == "potatomine":
		armed = false
		timer = 0.0
	else:
		timer = 0.0


func _process(delta: float) -> void:
	if dead:
		return
	_phase += delta
	if rig == null:
		return
	var sway := sin(_phase * 1.7) * 0.045
	if rig.sway:
		rig.sway.rotation.z = sway
	if rig.head:
		rig.head.rotation.z = sin(_phase * 2.2 + 0.6) * 0.06

	_flash_lock = maxf(_flash_lock - delta, 0.0)
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_clear_flash()

	match kind:
		"sunflower", "twinsunflower":
			if rig.head:
				rig.head.rotation.y = sin(_phase * 0.8) * 0.35
				rig.head.rotation.x = sin(_phase * 2.2) * 0.069
				rig.head.position.y = _head_origin.y + sin(_phase * 2.68) * 0.028
		"threepeater":
			for i in range(rig.extra.size()):
				rig.extra[i].rotation.z = 0.086 * sin(_phase * 2.1 + i * 1.7)
		"blover":
			var fan := rig.head.get_node_or_null("Blades") as Node3D
			if fan != null:
				fan.rotation.x += delta * (4.5 + 18.0 * age)
		"lilypad", "seashroom", "tanglekelp", "cattail":
			rig.head.rotation.z = sin(_phase * 1.3) * 0.023
			rig.sway.position.y = 0.02 * sin(_phase * 1.87)
			if kind == "cattail":
				rig.head.rotation.x = 0.08 * sin(_phase * 2.7)
				rig.head.rotation.y = 0.21 * sin(_phase * 1.3)
		"torchwood":
			rig.head.get_node("Flame").scale.y = 1.0 + 0.035 * sin(_phase * 11.0)
		"starfruit", "marigold", "coffeebean":
			rig.head.rotation.x = sin(_phase * 1.75) * 0.125
			rig.head.position.y = _head_origin.y + sin(_phase * 2.9) * 0.035
		"flowerpot", "spikeweed", "spikerock":
			rig.sway.rotation.z = 0.0
			rig.head.rotation.z = 0.0
		"wallnut", "tallnut", "pumpkin":
			rig.sway.rotation.z = 0.0
			rig.head.rotation.z = 0.011 * sin(_phase * 1.91)
		"chomper":
			if rig.extra.size() >= 2:
				var jaw: Node3D = rig.extra[0]
				var upper: Node3D = rig.extra[1]
				var angle := 0.387 + sin(_phase * 3.0) * 0.078
				if chewing > 0.0:
					angle = 0.053 + sin(_phase * 13.0) * 0.048
				var blend := 1.0 - exp(-delta * (24.0 if chewing > 0.0 else 5.0))
				jaw.rotation.z = lerpf(jaw.rotation.z, -angle, blend)
				upper.rotation.z = lerpf(upper.rotation.z, angle, blend)
				rig.head.position.x = _head_origin.x + 0.24 * smoothstep(15.68, 15.97, chewing)
		"potatomine":
			if rig.extra.size() > 0:
				var led: MeshInstance3D = rig.extra[0]
				var on: bool = armed and fmod(_phase, 1.0) < 0.5
				led.material_override = Art.toon(Color("#ff5a3c") if on else Color("#8a2a20"), {"glow": 1.6 if on else 0.0, "outline": false})
		"cherrybomb":
			var k: float = clamp(age / 1.1, 0.0, 1.0)
			if rig.head:
				rig.head.scale = Vector3.ONE * (1.0 + k * 0.28 + sin(age * 26.0) * 0.03 * k)
		"jalapeno":
			if _burn > 0.0:
				if rig.head:
					rig.head.scale = Vector3.ONE * (1.0 + sin(_phase * 40.0) * 0.06)
		"sunshroom":
			if rig.head:
				var grow: float = 1.0 if age < 36.0 else 1.28
				rig.head.scale = rig.head.scale.lerp(Vector3.ONE * grow, delta * 2.4)
		"doomshroom":
			var dk: float = clamp(age / 1.9, 0.0, 1.0)
			if rig.head:
				rig.head.scale = Vector3.ONE * (1.0 + dk * 0.3 + sin(age * 30.0) * 0.04 * dk)
		"iceshroom":
			var ik: float = clamp(age / 1.3, 0.0, 1.0)
			if rig.head:
				rig.head.scale = Vector3.ONE * (1.0 + ik * 0.18)
		"kernelpult", "melonpult", "wintermelon", "cabbagepult":
			if rig.extra.size() > 0:
				var pa: Node3D = rig.extra[0]
				if _arm_time > 0.0:
					_arm_time = maxf(0.0, _arm_time - delta)
					var t := 1.0 - _arm_time / 0.49
					pa.rotation.z = -0.86 * smoothstep(0, 0.175, t) * (1.0 - smoothstep(0.175, 1.0, t))
					var payload := pa.get_node_or_null("Payload") as Node3D
					if payload != null:
						payload.scale = Vector3.ONE * maxf(0.001, smoothstep(0.54, 1.0, t))
				else:
					pa.rotation.z = sin(_phase * 1.6) * 0.04


func tick(delta: float, m) -> void:
	if dead:
		return
	age += delta
	if chewing > 0.0:
		chewing -= delta

	match kind:
		"sunflower", "twinsunflower":
			timer -= delta
			if timer <= 0.0:
				timer = 9.2
				if kind == "twinsunflower":
					m.spawn_sun(global_position + Vector3(0.04, 0.88, 0.44), true)
				m.spawn_sun(global_position + Vector3(randf_range(-0.2, 0.2), 0.5, randf_range(-0.2, 0.2)), true)
		"sunshroom":
			timer -= delta
			if timer <= 0.0:
				var grown: bool = age > 36.0
				timer = 11.0 if grown else 8.0
				m.spawn_sun(global_position + Vector3(randf_range(-0.16, 0.16), 0.46, randf_range(-0.16, 0.16)),
					true, 25 if grown else 15)
		"kernelpult", "melonpult", "wintermelon", "cabbagepult":
			var tz = m.frontmost_zombie(row, global_position.x, 12.0)
			if tz == null:
				timer = min(timer, 0.3)
				return
			timer -= delta
			if timer <= 0.0:
				timer = float(def.get("cadence", 3.0))
				var butter := kind == "kernelpult" and randf() < float(def.get("butter", 0.0))
				m.lob_at(global_position + Vector3(0.16 * facing, 1.16, 0), row, tz.global_position.x,
					float(def["lob"]), kind, butter)
				_swing_arm()
				App.sfx_at("shoot", global_position, -9.0, 0.78 if kind in ["melonpult", "wintermelon"] else 1.15)
		"fumeshroom":
			var fr: float = float(def.get("range", 3.8))
			if m.lane_has_zombie(row, global_position.x, fr):
				timer -= delta
				if timer <= 0.0:
					timer = float(def.get("cadence", 1.6))
					_recoil()
					m.fume_cone(global_position, row, fr, float(def.get("fume", 20)))
					App.sfx_at("shoot", global_position, -12.0, 0.62)
			else:
				timer = min(timer, 0.2)
		"bonkchoy":
			var melee_target: ZombieUnit = m.frontmost_zombie(row, global_position.x, float(def.get("range", 1.9)), false)
			if melee_target == null:
				timer = min(timer, 0.18)
				return
			timer -= delta
			if timer <= 0.0:
				timer = float(def.get("cadence", 0.85))
				melee_target.damage(float(def.get("melee", 65)))
				m.melee_fx(melee_target.global_position, Color("#e7a54d"))
				_recoil()
				App.sfx_at("hit", melee_target.global_position, -8.0, randf_range(1.05, 1.22))
		"snapdragon":
			timer -= delta
			if timer <= 0.0:
				var hit_count: int = m.flame_cone(global_position, row, float(def.get("range", 3.3)), float(def.get("flame", 36)))
				timer = float(def.get("cadence", 1.8)) if hit_count > 0 else 0.22
				if hit_count > 0:
					_recoil()
		"laserbean":
			var laser_target: ZombieUnit = m.frontmost_zombie(row, global_position.x, 99.0)
			if laser_target == null:
				timer = min(timer, 0.22)
				return
			timer -= delta
			if timer <= 0.0:
				timer = float(def.get("cadence", 2.4))
				m.laser_row(global_position, row, float(def.get("beam", 72)))
				_recoil()
				App.sfx_at("shoot", global_position, -8.0, 1.35)
		"blover":
			if age > 0.75:
				m.blow_away()
				die()
		"iceshroom":
			if age > 1.3:
				m.freeze_all(float(def.get("freeze_all", 5.0)))
				die()
		"doomshroom":
			if age > 1.9:
				m.doom(global_position, Vector2i(col, row))
				die()
		"magnetshroom":
			timer -= delta
			if timer <= 0.0:
				if m.strip_metal_near(global_position, float(def.get("magnet", 4.6))) > 0:
					timer = 8.0
				else:
					timer = 1.2
		"gloomshroom":
			timer -= delta
			if timer <= 0.0:
				var radius := float(def["range"])
				if m.zombies_in_radius(global_position, radius).is_empty():
					timer = 0.16
					return
				timer = float(def["cadence"])
				m.gloom_pulse(global_position, radius, float(def["fume"]))
				_recoil()
				App.sfx_at("shoot", global_position, -10.0, 0.62)
		"splitpea":
			timer -= delta
			if timer <= 0.0:
				var front: bool = m.lane_has_zombie(row, global_position.x)
				var back: bool = m.lane_has_zombie(row, global_position.x, 99.0, true)
				if not front and not back:
					timer = 0.18
					return
				timer = float(def["cadence"])
				_split_back = back and not front
				if front:
					m.fire_pea(global_position + Vector3(0.54 * facing, 0.86, 0), row, float(def["shot"]), false, 0.0)
				if back:
					for i in range(2):
						m.fire_pea(global_position - Vector3(0.54 * facing, 0, 0), row, float(def["shot"]), false, 0.1 * i, 99.0, true)
				_recoil()
				App.sfx_at("shoot", global_position, -10.0, randf_range(0.94, 1.08))
		"peashooter", "snowpea", "repeater", "threepeater", "gatlingpea", "puffshroom", "seashroom", "scaredyshroom":
			if kind == "scaredyshroom":
				var hiding: bool = not m.zombies_in_radius(global_position, 2.3).is_empty()
				rig.head.scale.y = move_toward(rig.head.scale.y, 0.29 if hiding else 1.0, delta * 5.5)
				if hiding:
					return
			var rows: Array = [row]
			if kind == "threepeater":
				rows = [row - 1, row, row + 1]
			var reach: float = float(def.get("range", 99.0))
			var has_target := false
			for rr in rows:
				if rr < 0 or rr >= m.rows:
					continue
				if m.lane_has_zombie(rr, global_position.x, reach):
					has_target = true
					break
			if not has_target:
				timer = min(timer, 0.25)
				return
			timer -= delta
			if timer <= 0.0:
				timer = float(def.get("cadence", 1.4))
				var shots := int(def.get("shots", 1))
				for s in range(shots):
					for rr in rows:
						if rr < 0 or rr >= m.rows:
							continue
						m.fire_pea(global_position + Vector3(0.42 * facing, 0.86, 0), rr,
							float(def.get("shot", 25)), kind == "snowpea", s * 0.09, reach)
				_recoil()
				App.sfx_at("shoot", global_position, -10.0, randf_range(0.94, 1.08))
		"potatomine":
			if not armed and age > 8.0:
				armed = true
				App.sfx_at("select", global_position, -6.0, 1.4)
			if armed:
				var z = m.zombie_near(global_position, 0.95)
				if z != null:
					m.explode(global_position, 1.45, 2000.0)
					die()
		"cherrybomb":
			if age > 1.1:
				m.explode(global_position, 2.5, 2000.0)
				die()
		"jalapeno":
			_burn += delta
			if age > 1.0:
				m.burn_row(row)
				die()
		"chomper":
			if chewing > 0.0:
				return
			var z2 = m.zombie_near(global_position, 1.25)
			if z2 != null:
				m.devour(z2)
				chewing = 16.0
				App.sfx_at("chomp", global_position, -3.0, 1.0)
		"squash":
			if _squash_state == 0:
				var z3 = m.zombie_near(global_position, 1.7)
				if z3 != null:
					_squash_state = 1
					_squash_t = 0.0
					_squash_target = z3.global_position
			elif _squash_state == 1:
				_squash_t += delta
				var k: float = clamp(_squash_t / 0.38, 0.0, 1.0)
				if rig.head:
					var flat: float = 1.0 + k * 0.25
					rig.root.position.y = sin(k * PI) * 1.1
					rig.root.position.x = (_squash_target.x - global_position.x) * facing * smoothstep(0.0, 0.78, k)
					rig.root.scale = Vector3(flat, 1.0 - k * 0.2, flat) * PLANT_SCALE
				if k >= 1.0:
					m.explode(_squash_target, 1.5, 2000.0)
					die()


func _swing_arm() -> void:
	_arm_time = 0.49


func _recoil() -> void:
	if rig.head == null:
		return
	if kind == "bonkchoy":
		var fist := rig.head.get_node_or_null("Left" if _left_hook else "Right") as Node3D
		_left_hook = not _left_hook
		if fist != null:
			var punch := create_tween()
			punch.tween_property(fist, "position:x", 0.31, 0.061).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			punch.tween_property(fist, "position:x", 0.0, 0.21).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := create_tween()
	var beats := int(def.get("shots", 1))
	for i in range(beats):
		var shift := 0.054 if _split_back else -0.063
		tw.tween_property(rig.head, "position:x", _head_origin.x + shift, 0.039)
		tw.tween_property(rig.head, "position:x", _head_origin.x, 0.16 if i == beats-1 else 0.051).set_trans(Tween.TRANS_SINE)
	if kind in ["gloomshroom", "fumeshroom"]:
		var burst := create_tween()
		burst.tween_property(rig.head,"scale",_head_scale * Vector3(1.16,0.94,1.16),0.071)
		burst.tween_property(rig.head,"scale",_head_scale,0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func take_damage(amount: float) -> void:
	if dead:
		return
	hp -= amount
	# Bites arrive every simulation tick. Brief flashes preserve the shell colour.
	if _flash_lock <= 0.0:
		_flash_lock = 0.5
		_flash = 0.084
		_apply_flash()
	_update_damage_look()
	if hp <= 0.0:
		die()


func _update_damage_look() -> void:
	if kind in ["wallnut", "tallnut"] and rig.extra.size() > 0:
		var stage := 0
		if hp < max_hp * 0.66:
			stage = 1
		if hp < max_hp * 0.33:
			stage = 2
		if stage != _damage_stage:
			_damage_stage = stage
			var cracks: Node3D = rig.extra[0]
			cracks.visible = stage > 0
			var second := cracks.get_node_or_null("Fracture") as Node3D
			if second != null:
				second.visible = stage >= 2


func _apply_flash() -> void:
	var m := Art.unshaded(Color(1.0, 0.35, 0.25), 0.42)
	for p in rig.parts:
		if is_instance_valid(p):
			p.material_overlay = m


func _clear_flash() -> void:
	for p in rig.parts:
		if is_instance_valid(p):
			p.material_overlay = null


func die(_reason := "killed") -> void:
	if dead:
		return
	dead = true
	_clear_flash()
	var tw := create_tween()
	tw.tween_property(rig.root, "scale", Vector3(PLANT_SCALE * 1.15, 0.1, PLANT_SCALE * 1.15), 0.16).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(rig.root, "position:y", -0.12, 0.16)
	tw.tween_callback(queue_free)
