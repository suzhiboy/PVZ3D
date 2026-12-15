extends RefCounted

## Pose the costume's joint controls in local +X. Travel, vault progress and
## contact events are simulation inputs. Nothing here changes combat state.
var r: Art.ZombieRig
var kind: String
var _elbow_l: Node3D
var _elbow_r: Node3D
var _arm_l: float
var _arm_r: float
var _frame: Transform3D
var _clock := 0.0
var _gait := 0.0
var _bite := 0.0
var _release := 0.0
var _submerge := 0.0
var _toss := 0.0
var _travel := 0.0
var _last_x := 0.0
var _started := false


func setup(rig: Art.ZombieRig, id: String) -> void:
	r = rig
	kind = id
	_frame = r.frame.transform
	_arm_l = r.arm_l.rotation.z
	_arm_r = r.arm_r.rotation.z
	_elbow_l = r.arm_l.get_node("Elbow")
	_elbow_r = r.arm_r.get_node("Elbow")


func pose(z: ZombieUnit, delta: float) -> void:
	if not _started:
		_last_x = z.body_x
		_submerge = float(z.submerged)
		_travel = z.phase
		_started = true
	var speed := z.visual_speed()
	var dt := 0.0 if z.stun > 0 else delta * (0.42 if z.freezing() else 1.0)
	_clock += dt
	var vault := z._vault_t >= 0.0
	var mounted := kind in ["dolphin", "pogo"] and not z._gear_lost
	var drive := kind in ["zomboni", "bobsled", "catapult", "dr"]
	var walk := speed > 0 and not (drive or mounted or vault or z.submerged or z.flying > 0)
	_gait = move_toward(_gait, float(walk), 8.0 * delta)
	_bite = move_toward(_bite, float(z.eating and not z.smashing and z.stun <= 0), 9.0 * delta)
	_release = move_toward(_release, float(z._gear_lost), 5.5 * delta)
	_submerge = move_toward(_submerge, float(z.submerged), 3.9 * dt)
	var distance := absf(z.body_x - _last_x)
	_last_x = z.body_x
	var sprint := kind in ["imp", "football"] or (kind == "pole" and not z._gear_lost) or z.retreating
	if walk:
		_travel += distance * TAU / ((1.06 if sprint else 0.82) * z._scale)
	var step := sin(_travel) * _gait
	var lift := cos(_travel) * _gait
	var stride := 0.43 if sprint else 0.31
	var hold := not z._gear_lost and kind in ["screendoor", "ladder", "pole", "flag", "digger", "pogo", "jackbox", "newspaper", "gargantuar"]
	var breath := sin(_clock * 2.44)
	var chew: float = pow(sin(PI * z._chomp_t / 0.55), 2.0) * _bite
	var landing := sin(PI * z._landing / 0.19)
	var y := _frame.origin.y + 0.018 * absf(lift) - 0.067 * landing
	var lean := -0.075 - (0.17 if sprint else 0.04) * _gait - 0.13 * _bite - 0.11 * (_bite - chew)
	r.hip_l.rotation.z = step * stride + 0.34 * maxf(0, lift) + landing * 0.25
	r.hip_r.rotation.z = -step * stride + 0.34 * maxf(0, -lift) + landing * 0.25
	r.knee_l.rotation.z = -0.57 * maxf(0, lift) - 0.52 * landing
	r.knee_r.rotation.z = -0.57 * maxf(0, -lift) - 0.52 * landing
	var swing := 0.012 if hold else (0.56 if sprint else 0.26)
	r.arm_l.rotation.z = lerpf(_arm_l, -0.33, _release) - step * swing
	r.arm_r.rotation.z = lerpf(_arm_r, -0.78, _release) + step * swing
	_elbow_l.rotation.z = 0.0 if hold else 0.15 * lift + 0.23 * _bite
	_elbow_r.rotation.z = 0.0 if hold else -0.15 * lift + 0.21 * _bite
	r.torso.rotation = Vector3(0.031 * step, -0.075 * step, lean + 0.012 * breath)
	r.head.rotation = Vector3(0.04 * breath, 0.054 * sin(_clock * 1.56), 0.043 * lift + 0.022 * breath - 0.12 * _bite + 0.13 * chew + 1.7 * z._flash)
	r.jaw.rotation.z = -0.016 * (1.0 + breath) + 0.07 * _bite - 0.29 * chew
	r.frame.rotation = _frame.basis.get_euler()
	match kind:
		"dancer", "backup":
			# Use one beat for the whole group. The backups answer half a beat later.
			var beat := _clock * TAU * 0.95 + (0.0 if kind == "dancer" else PI * 0.5)
			var accent := sin(beat)
			var bounce := absf(cos(beat))
			y += 0.052 * bounce
			r.torso.rotation += Vector3(0.15 * accent, 0.38 * accent, 0.08 * bounce)
			r.head.rotation.x -= 0.24 * accent
			r.head.rotation.z -= 0.17 * bounce
			r.arm_l.rotation.z = -0.31 - 0.67 * accent
			r.arm_r.rotation.z = 1.31 + 0.82 * accent
			r.arm_r.rotation.x = 0.61 + 0.37 * cos(beat)
			_elbow_l.rotation.z += 0.43 * bounce
			_elbow_r.rotation.z += 0.37 * sin(beat - 0.5)
			r.hip_l.rotation.x = maxf(0.0, accent) * 0.31
			r.hip_r.rotation.x = minf(0.0, accent) * 0.31
		"football":
			r.torso.rotation.y -= 0.17 * step
			r.head.rotation.z += 0.084
			_elbow_l.rotation.z += 0.49
			_elbow_r.rotation.z += 0.49
		"gargantuar":
			_giant(z, dt)
		"balloon":
			if z.flying > 0:
				r.root.position.y = z.flying + breath * 0.085
				r.gear.rotation.z = 0.06 * breath
		"pogo", "dolphin":
			y -= _release * _frame.origin.y
			r.hip_l.rotation.x = (0.17 if kind == "pogo" else 0.45) * (1.0 - _release)
			r.hip_r.rotation.x = -r.hip_l.rotation.x
			if mounted and not vault:
				if kind == "pogo":
					var arc := fposmod(_clock * 1.52, 1.0)
					var hop := 4.0 * arc * (1.0 - arc)
					r.root.position.y = 0.34 * hop
					r.torso.rotation.z -= 0.19 * (1.0 - hop)
					y -= 0.038 * (1.0 - hop)
				else:
					y += 0.045 * breath
					r.gear.rotation.z = 0.08 * breath
					r.torso.rotation.z -= 0.12
		"digger":
			y -= 1.55 * _submerge
			r.head.rotation.z += _submerge * 0.1 * sin(9.0 * _clock)
			if not z._gear_lost:
				_pivot(r.gear, Vector3(0.58, 0.18, 0.30), 0.19 * sin(_clock * 5.3))
		"snorkel":
			y -= 1.84 * _submerge
			var kick := _submerge * sin(7.2 * _clock)
			r.hip_l.rotation.z -= 0.77 * _submerge + 0.34 * kick
			r.hip_r.rotation.z -= 0.77 * _submerge - 0.34 * kick
			r.arm_l.rotation.z += 0.52 * kick
			r.arm_r.rotation.z -= 0.52 * kick
		"bungee":
			var reach := 1.0 - smoothstep(0.0, 0.49, absf(_clock - 1.9))
			r.frame.rotation.z -= 0.08 * breath + 0.39 * reach
			r.arm_l.rotation.z -= 0.56 * reach
			r.arm_r.rotation.z -= 0.64 * reach
			r.knee_l.rotation.z -= 0.46 + 0.31 * breath
			r.knee_r.rotation.z -= 0.46 - 0.31 * breath
		"catapult", "zomboni", "bobsled", "dr":
			_vehicle(z, distance)
		"imp":
			if z.rig.root.position.y > 0.03:
				r.frame.rotation.z = 0.33 + sin(_clock * 9.0) * 0.18
				r.arm_l.rotation.z = 1.2
				r.arm_r.rotation.z = 1.4
				r.knee_l.rotation.z = -0.84
				r.knee_r.rotation.z = -0.58
		"yeti":
			r.torso.rotation.x += 0.12 * step
			r.arm_l.rotation.x = 0.27 + 0.12 * step
			r.arm_r.rotation.x = -0.27 + 0.12 * step
	if vault:
		_vault(z)
	r.frame.position.y = y


func _vault(z: ZombieUnit) -> void:
	var t := clampf(z._vault_t / ZombieUnit.VAULT_TIME, 0.0, 1.0)
	var lift := sin(t * PI)
	var tuck := lift * lift
	r.torso.rotation.z -= 0.30 * lift
	r.head.rotation.z += 0.21 * lift
	r.hip_l.rotation.z = 1.10 * tuck
	r.hip_r.rotation.z = -0.52 * sin(TAU * t) + 0.49 * tuck
	r.knee_l.rotation.z = -0.94 * lift
	r.knee_r.rotation.z = -0.99 * lift
	if kind == "pole":
		var grip := Vector3(0.599, 0.228, -0.317)
		_pivot(r.gear, grip, 0.46 * sin(TAU * t) - 0.65 * tuck)
		r.arm_r.rotation.z += 1.57 * lift
	elif kind == "dolphin":
		r.gear.rotation.z = 0.47 * sin(TAU * t)
		r.arm_l.rotation.z += 1.22 * lift
		r.arm_r.rotation.z += 1.42 * lift


func _giant(z: ZombieUnit, dt: float) -> void:
	var raise := smoothstep(0.0, 0.26, z._swing)
	var strike := smoothstep(0.26, ZombieUnit.IMPACT_TIME, z._swing)
	var recover := smoothstep(ZombieUnit.IMPACT_TIME, 0.82, z._swing)
	var angle := raise * 0.64 - strike * 1.55 + recover * 0.91
	r.arm_l.rotation.z += angle * 0.64
	r.torso.rotation.z += 0.39 * angle
	r.head.rotation.z -= 0.18 * angle
	var shoulder := r.arm_l.position
	var grip := Vector3(0.437, 0.11, -0.417)
	r.swing.rotation.z = angle
	r.swing.position = shoulder + (grip - shoulder).rotated(Vector3.BACK, angle * 0.64) - r.swing.basis * grip
	if z.has_meta("thrown"):
		r.passenger.hide()
		_toss = minf(0.64, _toss + dt)
		r.arm_r.rotation.z += 2.41 * sin(_toss * PI / 0.64)


func _vehicle(z: ZombieUnit, distance: float) -> void:
	for axle in r.axles:
		axle.rotate_z(-distance / 0.271)
	if r.roller:
		r.roller.rotate_z(-distance / 0.215)
	r.torso.rotation.z += 0.026 * sin(_clock * 10.0)
	if kind == "catapult":
		var since := 3.1 + float(z.get_meta("active_time", 0.0)) - float(z.get_meta("reload", -5.0))
		var fling := smoothstep(0.0, 0.17, since) - smoothstep(0.17, 0.9, since)
		_pivot(r.swing, Vector3(-0.39, 1.07, 0), -1.07 * fling)
	elif kind == "bobsled":
		r.frame.rotation.x = 0.16 * sin(3.8 * _clock)
	elif kind == "dr":
		r.gear.rotation.x = 0.038 * sin(3.2 * _clock)
		r.head.rotation.y = 0.35 * sin(2.2 * _clock)


func _pivot(node: Node3D, center: Vector3, angle: float) -> void:
	node.rotation.z = angle
	node.position = center - node.basis * center
