extends RefCounted

## Interactions involving more than one cell, plant or enemy. Match owns the
## simulation clock. Tweens only animate the outcome and never apply damage.
const AIR := Vector3.UP
const THORNS := ["spikeweed", "spikerock"]


func planted(m: Match, p: PlantUnit, packet: String) -> void:
	if packet == "imitater":
		App.mark_seen(packet)
		var mask := Art.plant_model(packet).root
		p.add_child(mask)
		p.rig.root.visible = false
		var change := mask.create_tween()
		change.tween_property(mask, "scale", Vector3.ONE * 1.25, 0.2)
		change.tween_property(mask, "scale", Vector3.ONE * 0.06, 0.12)
		change.tween_callback(p.rig.root.show)
		change.tween_callback(mask.queue_free)
	match p.kind:
		"plantern", "torchwood":
			var lamp := OmniLight3D.new()
			lamp.position = AIR * 0.83
			lamp.light_color = Color("#ffad44") if p.kind == "torchwood" else Color("#ffdf89")
			lamp.light_energy = 2.45 if m.world and m.world.night else 0.55
			lamp.omni_range = 3.8 if p.kind == "plantern" else 1.9
			p.add_child(lamp)
		"marigold": p.timer = 10.0
		"cobcannon": p.timer = 4.5


func hidden_from_peas(m: Match, z: ZombieUnit) -> bool:
	if z.kind not in ["snorkel", "digger"] or not z.submerged:
		return false
	for p in m.plants.values():
		if is_instance_valid(p) and p.kind == "plantern" and not p.dead and p.position.distance_to(z.position) < p.def["range"]:
			return false
	return true


func plant_tick(m: Match, p: PlantUnit, dt: float) -> void:
	match p.kind:
		"gravebuster":
			if p.age > 1.65:
				var cell := Vector2i(p.col, p.row)
				if m.craters.has(cell):
					m.craters[cell] = 0.0
				m._burst(p.position, Color("#b3805c"), 14, 1.7, 0.065)
				p.die()
			return
		"coffeebean":
			if p.age > 0.85:
				for nearby in m.plants.values():
					if is_instance_valid(nearby) and not nearby.dead and absi(nearby.col - p.col) <= 1 and absi(nearby.row - p.row) <= 1:
						nearby.set_meta("boost_until", m.time + 10.0)
						m._burst(nearby.position, Color("#ffd07f"), 8, 2.3, 0.05)
				p.die()
			return
		"marigold", "goldmagnet", "cactus", "cattail", "tanglekelp", "spikerock", "spikeweed", "starfruit", "cobcannon":
			p.timer -= dt
			if p.timer > 0.0:
				return
			p.timer = float(p.def.get("cadence", 0.1))
		_:
			return
	match p.kind:
		"marigold":
			m.spawn_coin(p.position + AIR * 0.68)
			p._recoil()
		"goldmagnet":
			for c in m.coins:
				if is_instance_valid(c) and not c.collected and not c.expired:
					m._collect_coin(c)
		"spikerock", "spikeweed", "tanglekelp":
			var hit := false
			for z in m.zombies_in_radius(p.position, 0.83):
				if z.lane != p.row or z.flying > 0.0:
					continue
				hit = true
				if p.kind == "tanglekelp":
					if m.world and m.world.water_fx:
						m.world.water_fx.splash(z.position, 1.5, false)
					z.start_dying(true)
					p.die()
					return
				if z.kind == "zomboni":
					z.start_dying(true)
					p.take_damage(350.0)
					if p.dead: return
				else:
					z.damage(p.def["melee"], false, true)
			if not hit: p.timer = 0.07
		"cobcannon", "starfruit", "cactus", "cattail":
			if not _shoot(m, p):
				p.timer = 0.2
			else:
				p._recoil()
				App.sfx_at("shoot", p.position, -9.0, 1.15)


func _shoot(m: Match, p: PlantUnit) -> bool:
	var target: ZombieUnit
	var nearest := INF
	var rays := {}
	for z: ZombieUnit in m.zombies:
		if not is_instance_valid(z) or z.dead or z.dying > 0 or z.charmed:
			continue
		var offset := z.position - p.position
		var distance := offset.length()
		if p.kind == "cobcannon":
			distance = -float(m.zombies_in_radius(z.position, 2.65).size())
		else:
			if hidden_from_peas(m,z): continue
			if p.kind == "cactus" and (z.lane != p.row or offset.x * p.facing < -0.25): continue
			if p.kind == "starfruit":
				if z.flying > 0: continue
				var angle := atan2(offset.z, offset.x * p.facing)
				var sector := posmod(roundi(angle * 5.0 / TAU), 5)
				if not rays.has(sector) or distance < p.position.distance_to(rays[sector].position):
					rays[sector] = z
				continue
			if z.flying > 0: distance -= 40.0
		if distance < nearest:
			nearest = distance
			target = z
	var start := p.position + AIR * 0.75
	if p.kind == "starfruit":
		if rays.is_empty(): return false
		for i in range(5):
			var d := Vector3(cos(i*TAU/5)*p.facing, 0, sin(i*TAU/5))
			_dart(m, p, start, rays.get(i), start + d*3.4)
		return true
	if target == null: return false
	if p.kind == "cobcannon":
		m.lob_at(start, target.lane, target.body_x, p.def["lob"], p.kind)
	else:
		_dart(m, p, start, target, target.position)
	return true


func _dart(m: Match, plant: PlantUnit, start: Vector3, z: ZombieUnit, end: Vector3) -> void:
	var star := plant.kind == "starfruit"
	var tip := Node3D.new()
	m.add_child(tip)
	tip.position = start
	if star:
		var paint := Art.toon(Color("#ffdc3a"), {"glow":0.52,"outline":false})
		for i in range(5):
			var a := TAU*i/5
			var ray := Vector3(0,cos(a),sin(a))
			Art.cone(tip,0.058,0.137,ray*0.052,paint,Vector3(a,0,0),6)
	else:
		var point := Art.cone(tip,0.054,0.33,Vector3.ZERO,Art.toon(Color("#ed8655")), Vector3.ZERO, 9)
		point.rotation.z = PI * 0.5
	if z != null:
		end = z.position + AIR * (z.flying + 0.87)
		if z.flying > 0:
			z.flying = 0.0
			z.dps = 60.0
			if z.rig.gear: z.rig.gear.hide()
			z.create_tween().tween_property(z.rig.root,"position:y",0.0,0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			m._burst(end,Color("#f68395"),9,2.3,0.054)
		z.damage(float(plant.def["shot"]))
	var tween := tip.create_tween()
	var travel := clampf(start.distance_to(end)/20.0, 0.075, 0.43)
	tip.basis = Basis(Quaternion(Vector3.LEFT,(end-start).normalized()))
	tween.tween_property(tip,"position",end,travel)
	if star: tween.parallel().tween_property(tip,"rotation:x",TAU,travel)
	tween.tween_callback(tip.queue_free)


func _protected(m: Match, p: PlantUnit) -> bool:
	for q in m.plants.values():
		if is_instance_valid(q) and not q.dead and q.kind == "umbrellaleaf" and absi(q.col-p.col) <= 1 and absi(q.row-p.row) <= 1:
			q._recoil()
			m._burst(q.position+AIR, Color("#95e16a"),8,2.1,0.05)
			return true
	return false


func _rear(m: Match, lane: int) -> PlantUnit:
	for col in range(m.cols):
		var cell := Vector2i(col,lane)
		var p: PlantUnit = m.shells.get(cell,m.plants.get(cell))
		if is_instance_valid(p) and not p.dead and p.kind not in THORNS:
			return p
	return null


func zombie_tick(m: Match, z: ZombieUnit, dt: float) -> void:
	if z.dying > 0.0 or z.stun > 0.0 or z.charmed:
		z.tick(dt,m)
		return
	var elapsed := float(z.get_meta("active_time",0.0)) + dt
	z.set_meta("active_time",elapsed)
	var cell := Vector2i(Data.col_at(m.yard,z.body_x),z.lane)
	match z.kind:
		"bungee":
			_bungee(m, z, elapsed)
			return
		"jackbox":
			if z.armor > 0 and m.plant_in_front(z) != null:
				for layer in [m.plants,m.shells,m.pads]:
					for p in layer.values():
						if is_instance_valid(p) and p.position.distance_to(z.position) < 2.3: p.die()
				m.explode(z.position,1.72,0.0)
				z.start_dying(true)
				return
		"catapult":
			var back := _rear(m,z.lane)
			if cell.x < m.cols and back and not z.has_meta("ammunition_empty"):
				z.speed = 0.0
				if elapsed >= float(z.get_meta("reload",0.0)):
					z.set_meta("reload",elapsed + 3.1)
					var count := int(z.get_meta("basketballs",0)) + 1
					z.set_meta("basketballs",count)
					if count >= 7: z.set_meta("ammunition_empty",true)
					var ball := Art.ball(m,0.157,z.position+AIR*1.33,Art.toon(Color("#ff7b30")))
					var shot := ball.create_tween()
					shot.tween_property(ball,"position",(ball.position+back.position)/2 + AIR*2.85,0.31).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
					shot.tween_property(ball,"position",back.position+AIR*0.85,0.31).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					shot.tween_callback(ball.queue_free)
					if not _protected(m,back): back.take_damage(105.0)
			else:
				z.speed = z.def["speed"]
		"gargantuar":
			if z.hp < z.max_hp * 0.5 and not z.has_meta("thrown"):
				z.set_meta("thrown",true)
				m.spawn_zombie("imp",z.lane)
				var imp: ZombieUnit = m.zombies[-1]
				var limit := Data.col_x(m.yard, 1)
				imp.body_x = z.body_x + z.dir * clampf((limit-z.body_x)*z.dir,0.0,6.0)
				imp.position.x = imp.body_x
				imp.stun = 0.64
				var toss := imp.create_tween()
				var from := Vector3((z.body_x-imp.body_x)*imp.dir,2.1,0)
				imp.rig.root.position = from
				toss.tween_property(imp.rig.root,"position",from * 0.5 + AIR*2.3,0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				toss.tween_property(imp.rig.root,"position",Vector3.ZERO,0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		"dr":
			if elapsed >= float(z.get_meta("rally",5.0)):
				z.set_meta("rally",elapsed+14.0)
				m.spawn_zombie("imp",(z.lane+1)%m.rows)
				m.spawn_zombie("cone",(z.lane+2)%m.rows)
		"zomboni":
			if cell.x >= 0 and cell.x < m.cols and not m.craters.has(cell) and not m.plants.has(cell) and not m.pads.has(cell) and not m.shells.has(cell):
				var ice := Art.box(m,Vector3(1.6,0.04,1.25),m.cell_center(cell)+AIR*0.03,Art.toon(Color("#88dbea"),{"alpha":0.78,"outline":false}))
				ice.set_meta("ice",true)
				m.craters[cell] = 45.0
				m._crater_nodes[cell] = ice
		"bobsled":
			var patch = m._crater_nodes.get(cell)
			z.speed = 1.14 if is_instance_valid(patch) and patch.has_meta("ice") else z.def["speed"]
	var ladder: PlantUnit = m.plant_in_front(z) if z.kind == "ladder" and z.vault_left > 0 else null
	z.tick(dt,m)
	if is_instance_valid(ladder) and z.vault_left == 0 and z.armor > 0:
		ladder.set_meta("ladder",true)
		var metal := Art.toon(Color("#98968b"))
		for side in [-0.2,0.2]:
			Art.box(ladder,Vector3(0.056,1.7,0.056),Vector3(0.49,0.76,side),metal,Vector3(0,0,0.33))
		for i in range(6):
			Art.box(ladder,Vector3(0.053,0.052,0.46), Vector3(0.70-i*0.08,0.15+i*0.235,0),metal)
	if z.eating and is_instance_valid(z.eat_target) and z.eat_target.kind == "garlic" and not z.smashing:
		var next := z.lane+1 if z.lane < m.rows-1 else z.lane-1
		z.lane = next
		z.eating = false
		z.eat_target = null
		z.create_tween().tween_property(z,"position:z",Data.row_z(m.yard,next),0.42).set_trans(Tween.TRANS_SINE)


func _bungee(m: Match, z: ZombieUnit, elapsed: float) -> void:
	if not z.has_meta("drop"):
		var p := _rear(m,z.lane)
		var col := p.col if p else 3
		z.set_meta("drop",col)
		z.body_x = Data.col_x(m.yard,col)
		z.position.x = z.body_x
	z.position.y = maxf(0.02, (absf(elapsed-1.9)-0.42)*4.3)
	if elapsed > 1.86 and not z.has_meta("grabbed"):
		z.set_meta("grabbed",true)
		var key := Vector2i(z.get_meta("drop"),z.lane)
		var target: PlantUnit = m.shells.get(key,m.plants.get(key))
		if is_instance_valid(target) and not target.dead and not _protected(m,target):
			target.die("dug")
	if elapsed > 3.65:
		z.dead = true
		z.queue_free()


func roll(m: Match, dt: float) -> void:
	for i in range(m.rolling_nuts.size()-1,-1,-1):
		var nut := m.rolling_nuts[i]
		var giant := nut.kind == "hugewallnut"
		var radius := 0.75 if giant else 0.521
		nut.age += dt
		var distance := 5.6 * dt * smoothstep(0.08,0.38,nut.age)
		nut.position.x += nut.facing * distance
		var angle := nut.rig.root.rotation.z + distance / radius
		nut.rig.root.rotation.z = angle
		nut.rig.root.position = Vector3(sin(angle), 1.0 - cos(angle), 0) * radius
		for z in m.zombies_in_radius(nut.position, radius + 0.25):
			if z.lane != nut.row or z.flying > 0.0 or z.submerged: continue
			if not giant:
				m.explode(nut.position, 2.45, 1800.0)
				nut.die()
				break
			if z.get_meta("last_roll",0) == nut.get_instance_id(): continue
			z.set_meta("last_roll",nut.get_instance_id())
			z.damage(1800.0)
			m.melee_fx(z.position,Color("#efbf68"))
		if nut.dead or (nut.position.x - m.escape_x) * nut.facing > 0:
			m.rolling_nuts.remove_at(i)
			if not nut.dead: nut.queue_free()
