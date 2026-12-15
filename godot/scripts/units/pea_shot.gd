class_name PeaShot
extends Node3D

## A single pea. Pure kinematic movement so the simulation stays deterministic.

const SPEED := 9.5
const MAX_LIFETIME := 1.9

var lane := 0
var damage := 25.0
var freeze := false
var dir := -1.0
var dead := false
var max_dist := 99.0
var _life := 0.0
var reached_limit := false
var delay := 0.0
var _heated_by := -1
var _lit := false


func setup(pos: Vector3, lane_i: int, dmg: float, is_freeze: bool, direction: float, dist := 99.0) -> void:
	max_dist = dist
	position = pos
	lane = lane_i
	damage = dmg
	freeze = is_freeze
	dir = direction
	add_child(Art.pea_model(freeze))


func advance(delta: float) -> bool:
	if dead:
		return false
	if delay > 0.0:
		delay -= delta
		if delay > 0.0:
			return true
		delta = -delay
		visible = true
	# Match still tests this frame's last segment for impacts at the range limit.
	var limit := minf(MAX_LIFETIME, max_dist / SPEED)
	var next_life := minf(_life + delta, limit)
	position.x += dir * SPEED * (next_life - _life)
	_life = next_life
	reached_limit = _life >= limit
	position.y = 0.86 + sin(_life * 20.0) * 0.015
	return true


func hit() -> void:
	if dead:
		return
	dead = true
	queue_free()


func ignite(col: int) -> void:
	if _lit or col == _heated_by:
		return
	_heated_by = col
	# Two adjacent torches may be crossed in one long frame.
	var old := get_child(0)
	remove_child(old)
	old.queue_free()
	if freeze:
		freeze = false
		add_child(Art.pea_model(false))
		return
	_lit = true
	damage *= 2.0
	Art.ball(self, 0.115, Vector3.ZERO, Art.toon(Color("#ff9b22"), {"glow": 1.3, "outline": false}))
	Art.ball(self, 0.13, Vector3(-dir * 0.125, 0, 0), Art.additive(Color(1, 0.26, 0.04, 0.62)), Vector3(1.67, 0.8, 0.8))
