extends SkeletonModifier3D

## Post-animation pass for the imported rig. Skeleton space is +Z forward.
## All changes are per actor and leave the shared clips and gameplay root alone.
const CHOMP_SECONDS := 0.55
const STRIDE := 0.59
const RUSH_STRIDE := 0.76

class Leg:
	var thigh: int
	var shin: int
	var foot: int
	var toe: int
	var rest_upper: Transform3D
	var rest_lower: Transform3D
	var rest_foot: Transform3D
	var upper: Vector3
	var lower: Vector3

	func _init(sk: Skeleton3D, side: String) -> void:
		thigh = sk.find_bone("Thigh." + side)
		shin = sk.find_bone("Shin." + side)
		foot = sk.find_bone("Foot." + side)
		toe = sk.find_bone("Toes." + side)
		rest_upper = sk.get_bone_global_rest(thigh)
		rest_lower = sk.get_bone_global_rest(shin)
		rest_foot = sk.get_bone_global_rest(foot)
		upper = rest_lower.origin - rest_upper.origin
		lower = rest_foot.origin - rest_lower.origin

	## Intersect spheres around hip and ankle. The knee points forward, slightly
	## out to the side. The foot retains its bind orientation during contact.
	func solve(sk: Skeleton3D, target: Vector3, pitch: float) -> void:
		var hip := sk.get_bone_global_pose(thigh).origin
		var offset := target - hip
		var axis := offset.normalized()
		var reach := clampf(offset.length(), 0.05, upper.length() + lower.length() - 0.0005)
		var along := (upper.length_squared() - lower.length_squared() + reach * reach) / (2.0 * reach)
		var pole := Vector3(rest_foot.origin.x * 0.7, 0, 1).slide(axis).normalized()
		var knee := axis * along + pole * sqrt(maxf(0.0, upper.length_squared() - along * along))
		var calf := axis * reach - knee
		var thigh_basis := Basis(Quaternion(upper.normalized(), knee.normalized())) * rest_upper.basis
		var shin_basis := Basis(Quaternion(lower.normalized(), calf.normalized())) * rest_lower.basis
		var foot_basis := Basis(Vector3.RIGHT, pitch) * rest_foot.basis
		sk.set_bone_global_pose(thigh, Transform3D(thigh_basis, hip))
		sk.set_bone_global_pose(shin, Transform3D(shin_basis, hip + knee))
		sk.set_bone_global_pose(foot, Transform3D(foot_basis, hip + axis * reach))
		sk.set_bone_pose_rotation(toe, sk.get_bone_rest(toe).basis.get_rotation_quaternion())


var _unit: ZombieUnit
var _sk: Skeleton3D
var _hips: int
var _spine: int
var _chest: int
var _head: int
var _jaw: int
var _left: Leg
var _right: Leg
var _arm_l: int
var _arm_r: int
var _elbow_l: int
var _elbow_r: int
var _hand_l: int
var _hand_r: int
var _cycle := 0.0
var _clock := 0.0
var _walk := 0.0
var _bite := 0.0
var _grip := 0.0
var _rage := 0.0
var _float := 0.0
var _paddle := 0.0


func setup(unit: ZombieUnit, sk: Skeleton3D) -> void:
	name = "FieldMotion"
	_unit = unit
	_sk = sk
	_hips = sk.find_bone("Hips")
	_spine = sk.find_bone("Spine")
	_chest = sk.find_bone("Chest")
	_head = sk.find_bone("Head")
	_jaw = sk.find_bone("Jaw")
	_left = Leg.new(sk, "L")
	_right = Leg.new(sk, "R")
	_arm_l = sk.find_bone("UpperArm.L")
	_arm_r = sk.find_bone("UpperArm.R")
	_elbow_l = sk.find_bone("Forearm.L")
	_elbow_r = sk.find_bone("Forearm.R")
	_hand_l = sk.find_bone("Hand.L")
	_hand_r = sk.find_bone("Hand.R")
	_cycle = fposmod(unit.phase / TAU, 1.0)
	_clock = unit.phase
	_grip = 1.0 if unit.kind in ["newspaper", "screendoor", "flag"] else 0.0
	_float = 1.0 if unit.kind == "balloon" else 0.0
	sk.add_child(self)


func _process_modification_with_delta(delta: float) -> void:
	if _unit.dead or _unit.dying > 0.0:
		return
	var enraged := _unit.kind == "newspaper" and _unit.armor <= 0 and not _unit.showcase
	var airborne := _unit.flying > 0.0 or (_unit.kind == "balloon" and _unit.showcase)
	var swimming := _unit.kind == "ducky" and bool(_unit.get_meta("water_wet", false))
	var velocity := _unit.visual_speed()
	_clock += delta
	_rage = move_toward(_rage, float(enraged), 5.0 * delta)
	_float = move_toward(_float, float(airborne), 3.3 * delta)
	_paddle = move_toward(_paddle, float(swimming), 3.0 * delta)
	_walk = move_toward(_walk, float(velocity > 0.0), 7.5 * delta)
	_bite = move_toward(_bite, float(_unit.eating and _unit.stun <= 0.0), 10.0 * delta)
	if _unit._gear_lost or enraged:
		_grip = move_toward(_grip, 0.0, 6.5 * delta)
	# Integrate distance independently of AnimationPlayer so Hit cannot reset
	# the stance leg and changing speed does not change a planted foot's speed.
	var stride := lerpf(STRIDE, RUSH_STRIDE, _rage)
	_cycle = fposmod(_cycle + velocity * delta / stride, 1.0)
	var wave := _cycle * TAU
	var sway := -sin(wave - 0.2) * _walk * (1.0 - _float)
	var hips := _sk.get_bone_rest(_hips).origin
	hips.x += 0.024 * sway
	hips.y -= (0.068 + 0.014 * _rage + 0.015 * cos(2.0 * wave)) * _walk + _bite * 0.027
	hips.y += _paddle * (0.048 + sin(_clock * 4.6) * 0.036)
	_sk.set_bone_pose_position(_hips, hips)
	_sk.set_bone_pose_rotation(_hips, Quaternion(Vector3.BACK, 0.032 * sway))
	_step(_left, _cycle, stride, 1.0)
	_step(_right, fposmod(_cycle + 0.5, 1.0), stride, -1.0)
	_upper_body(wave)


func _step(leg: Leg, phase: float, stride: float, side: float) -> void:
	var stance := lerpf(0.58, 0.50, _rage)
	var swing := clampf((phase - stance) / (1.0 - stance), 0.0, 1.0)
	# A cubic recovery with the same derivative on both ends as the linear
	# ground phase. This avoids a discontinuity at heel contact.
	var sweep := stance * 0.5 - phase + smoothstep(0.0, 1.0, swing)
	var lift := sin(PI * swing)
	var goal := leg.rest_foot.origin
	goal.z = lerpf(goal.z, sweep * stride / ZombieUnit.HD_ZOMBIE_SCALE, _walk)
	goal.y += lift * lift * (0.104 + _rage * 0.046 + side * 0.013) * _walk
	var pitch := sin(TAU * swing) * lift * 0.14 * _walk
	if _float > 0.0 or _paddle > 0.0:
		var kick := side * lerpf(cos(_clock * 2.75), cos(_clock * 5.45), _paddle)
		var loose := leg.rest_foot.origin + Vector3(0, 0.025 + _paddle * 0.13 - kick * 0.031, -0.19 + 0.13 * kick)
		goal = goal.lerp(loose, maxf(_float, _paddle))
		pitch = lerpf(pitch, 0.51 + 0.19 * kick, maxf(_float, _paddle))
	leg.solve(_sk, goal, pitch)


func _upper_body(wave: float) -> void:
	var step := cos(wave - 0.2) * _walk * (1.0 - maxf(_float, _paddle))
	var breathing := sin(_clock * 1.9)
	var hit := clampf(_unit.hd_hit_lock / 0.24, 0.0, 1.0)
	var contact := pow(0.5 + 0.5 * cos(TAU * _unit._chomp_t / CHOMP_SECONDS), 2.0)
	var lunge := _bite * contact * (1.0 - hit)
	var lean := 0.029 * _walk + 0.11 * _rage + 0.081 * lunge
	_offset(_spine, Vector3(lean, -0.068 * step, 0.023 * sin(wave) * _walk))
	_offset(_chest, Vector3(0.055 * lunge + 0.012 * breathing, -0.046 * step, 0.0))
	_offset(_head, Vector3(-0.56 * lean + 0.025 * sin(2.0 * wave - 0.5) * _walk,
		0.072 * step + 0.024 * breathing, 0.035 * cos(wave + 0.48) * _walk))
	var jaw := lerpf(0.034 + breathing * 0.016, lerpf(0.135, -0.067, contact), _bite)
	var rest := _sk.get_bone_rest(_jaw).basis.get_rotation_quaternion()
	_sk.set_bone_pose_rotation(_jaw, rest * Quaternion(Vector3.RIGHT, jaw))
	var swing := step * (0.19 + _rage * 0.34)
	var paddle := sin(_clock * 5.45) * _paddle
	var left_grip := 0.0 if _unit.kind == "flag" else _grip
	_arm(_arm_l, _elbow_l, _hand_l, swing + paddle * 0.37, left_grip, -0.43)
	_arm(_arm_r, _elbow_r, _hand_r, -swing - paddle * 0.37, _grip, -0.55 if _unit.kind == "flag" else -0.43)


func _offset(bone: int, angles: Vector3) -> void:
	_sk.set_bone_pose_rotation(bone, Quaternion.from_euler(angles) * _sk.get_bone_pose_rotation(bone))


func _arm(arm: int, elbow: int, hand: int, swing: float, grip: float, angle: float) -> void:
	_rotate_arm(arm, swing - _paddle * 0.21 - _bite * 0.09, angle, grip)
	_rotate_arm(elbow, -_rage * 0.31 - _paddle * 0.18, -0.16, grip)
	if grip > 0.0:
		_rotate_arm(hand, 0.0, 0.57, grip)


## In a carried pose each joint rotates about the same model X axis, expressed
## in the parent's bind frame. The arms then stay aligned with the chest prop.
func _rotate_arm(bone: int, free_angle: float, held_angle: float, grip: float) -> void:
	var parent := _sk.get_bone_parent(bone)
	var axis := _sk.get_bone_global_rest(parent).basis.inverse() * Vector3.RIGHT
	var free := Quaternion(axis.normalized(), free_angle) * _sk.get_bone_pose_rotation(bone)
	if grip > 0.0:
		var held := Quaternion(axis.normalized(), held_angle) * _sk.get_bone_rest(bone).basis.get_rotation_quaternion()
		free = free.slerp(held, grip)
	_sk.set_bone_pose_rotation(bone, free)
