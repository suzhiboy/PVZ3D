extends RefCounted

## A distant skyline, planted verges and tufts. Geometry is shared across
## matches, independent of the random stream that drives waves and drops.
const Brush := preload("res://scripts/plant_mesh.gd")
const UP := Vector3.UP
const O := Vector3.ZERO
static var _scenery: PackedScene


static func decorate(parent: Node3D) -> void:
	if _scenery:
		parent.add_child(_scenery.instantiate())
		return
	var root := Node3D.new()
	root.name = "Orchard"
	var rng := RandomNumberGenerator.new()
	rng.seed = 3948
	for yard in [Data.FRONT, Data.BACK]:
		_turf(root, yard, rng)
		_border(root, yard, rng)
	_skyline(root, rng)
	for child in root.get_children():
		child.owner = root
	_scenery = PackedScene.new()
	_scenery.pack(root)
	parent.add_child(root)


static func _turf(root: Node3D, yard: Dictionary, rng: RandomNumberGenerator) -> void:
	var b := Brush.new()
	for i in range(760):
		var x := rng.randf_range(yard.x0, yard.x1)
		var z := rng.randf_range(yard.z0, yard.z1)
		if Data.is_water(yard,Data.row_at(yard,z)) or (yard.id=="back" and absf(z)<1.89): continue
		var base := Vector3(x,0.009,z)
		var ang := rng.randf_range(0,TAU)
		var axis := Vector3(cos(ang),0,sin(ang))
		var scale := rng.randf_range(0.4,1.2)
		for j in range(3):
			var pos := base+axis*(j-1)*0.026
			var tip := pos + (UP*rng.randf_range(0.04,0.115)+axis*(j-1)*0.054)*scale
			var left := axis*scale*0.018
			var bottom := Color("#477635")
			var top := Color("#add959") if j==1 else Color("#83bc48")
			var start := b.points.size()
			for pt in [pos-left, pos+left, tip]:
				b.vertex(pt,top if pt==tip else bottom)
				b.normals.append(UP)
			b.triangles.append_array(PackedInt32Array([start,start+1,start+2,start+2,start+1,start]))
	var mi := b.bake(root, "MownTufts_"+yard.id, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _border(root: Node3D, yard: Dictionary, rng: RandomNumberGenerator) -> void:
	# Small clumps with a few taller flower heads have a less regular rhythm.
	var b := Brush.new()
	var colors := [Color("#f47d67"),Color("#fff6cc"),Color("#feb12e"),Color("#c48af3")]
	for side in [-1,1]:
		for i in range(46):
			var x := lerpf(yard.x0,yard.x1,(i+rng.randf())/46.0)
			var base := Vector3(x,0,side*(float(yard.z1)+rng.randf_range(0.21,0.56)))
			var height := rng.randf_range(0.15,0.39)
			for j in range(3):
				var a := TAU*j/3 + x
				var ray := Vector3(cos(a),0,sin(a))*0.223
				b.leaf(base,base+ray*0.52+UP*height,base+ray+UP*height*0.36,0.084,Color("#54933e") if j%2 else Color("#83bc42"))
			if rng.randf() < 0.46: continue
			var peak := base + UP * (height + rng.randf_range(0.06,0.18))
			b.sprig(base,base.lerp(peak,0.5)+Vector3.RIGHT*0.063,peak,0.014,0.008,Color("#528338"),5)
			var tone: Color = colors[(i/3)%4]
			for petal in range(6):
				var a := TAU*petal/6
				var offset := Vector3(cos(a),0.58*sin(a)*side,sin(a)*0.73)
				b.oval(peak+offset*0.049,Vector3(0.042,0.023,0.034),tone,Vector3(-side*0.62,-a,0),7,4)
			b.oval(peak+Vector3(0,0.013,-side*0.022),Vector3.ONE*0.031, Color("#ee9726"),O,8,5)
		b.bake(root,"FlowerBed_"+yard.id+str(side),false)


static func _skyline(root: Node3D, rng: RandomNumberGenerator) -> void:
	var b := Brush.new()
	var center := Vector3(-13.4,-1.4,0)
	for i in range(32):
		var angle := i*TAU/32
		var direction := Vector3(cos(angle),0,sin(angle))
		var distant := center + direction * rng.randf_range(56.0,69.0)
		var height := rng.randf_range(6.3,14.2)
		b.oval(distant,Vector3(16,height,18),Color("#709f9a") if i%2 else Color("#8fb6a9"),UP*angle,15,9)
		b.oval(center+direction*48,Vector3(12,height*0.56,12),Color("#668c69") if i%3 else Color("#5c9976"),O,14,8)
	b.bake(root,"HillCountry",false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(142):
		var angle := i*TAU/142
		var base := center + Vector3(cos(angle),0,sin(angle))*rng.randf_range(37.0,42.0)
		var h := rng.randf_range(2.5,6.4)
		var tone := Color("#396957").lerp(Color("#7aaa53"),rng.randf())
		b.oval(base+UP*h*0.56,Vector3(2.7,h*0.61,2.4),tone,O,10,7)
		if i%4==0:
			for k in range(3):
				b.lathe(base+UP*(h*0.64+k*1.26),[[0,0],[0.3,1.78-k*0.26],[3.3,0.01]],Color("#38745c").lightened(0.055*k),O,9)
	b.bake(root,"Treeline",false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A few neighbours beyond the road. Windows face the player's lawn.
	for i in range(5):
		var p := Vector3(23.1+rng.randf_range(0,3),0,(i-2.0)*8.3)
		var walls: Color = [Color("#dac597"),Color("#abaeb6"),Color("#ffd8a1"),Color("#a9cdac"),Color("#d5a78e")][i]
		var roof := Color("#814e45") if i%2==0 else Color("#48536c")
		var h := 3.4 if i%2==0 else 4.5
		var trim := Color("#fff2ce")
		var glass := Color("#52788c")
		var blocks := [[O+UP*h*0.5,Vector3(5.8,h,6.3),walls,0.0], [Vector3(0,h+0.55,1.73),Vector3(6.42,0.26,4.16),roof,0.462], [Vector3(0,h+0.55,-1.73),Vector3(6.42,0.26,4.16),roof,-0.462], [Vector3(0,h-0.14,0),Vector3(6.17,0.32,6.71),trim,0.0], [Vector3(0.3,h+1.3,1.7),Vector3(0.75,2,0.85),roof,0.0], [Vector3(-2.95,1.03,0),Vector3(0.2,2.06,1.24),roof,0.0]]
		for side in [-1,1]:
			var at := Vector3(-2.93,1.71,1.91*side)
			blocks.append_array([[at,Vector3(0.12,1.55,1.51),trim,0.0],[at-Vector3.RIGHT*0.085,Vector3(0.06,1.31,1.28),glass,0.0],[at-Vector3.RIGHT*0.13,Vector3(0.05,1.41,0.07),trim,0.0],[at-Vector3.RIGHT*0.13,Vector3(0.05,0.07,1.41),trim,0.0]])
		for block in blocks:
			Art.box(root,block[1],p+block[0],Art.toon(block[2],{"outline":false}),Vector3(block[3],0,0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Close the gable using horizontal siding courses.
		for j in range(9):
			Art.box(root,Vector3(5.77,0.19,6.2-0.69*j),p+UP*(h+0.17*j),Art.toon(walls.darkened(0.055),{"outline":false})).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
