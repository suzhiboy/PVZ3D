extends RefCounted

## Share a single set of geometry and materials across every drop, shot and
## mower. Each instance still has its own transform and moving parts.
const Brush := preload("res://scripts/plant_mesh.gd")
const GOLD := Color("#ffbd28")
const AMBER := Color("#db7719")
const LIGHT := Color("#fff891")
const GREEN := Color("#72bb39")
const DARK := Color("#352836")
const RED := Color("#e04337")
const STEEL := Color("#a6b9ba")
const TIRE := Color("#352e3a")
const AXLE := Vector3(PI * 0.5, 0, 0)
const O := Vector3.ZERO
const UP := Vector3.UP
static var scenes := {}


static func model(id: String) -> Node3D:
	if scenes.has(id):
		return scenes[id].instantiate()
	var root := Node3D.new()
	root.name = id
	var b := Brush.new()
	match id:
		"Mower", "PoolMower":
			_mower(root, b, id == "PoolMower")
		"Sun":
			_sun(root, b)
		"Coin":
			_coin(root, b)
		_:
			_crop(root, b, id)
	for node in root.find_children("*", "", true, false):
		node.owner = root
	var scene := PackedScene.new()
	if scene.pack(root) == OK:
		scenes[id] = scene
	return root


static func _mower(root: Node3D, b: Brush, water: bool) -> void:
	# Deck, bumper, painted motor casing and vented cast-iron cowl.
	var paint := Color("#269ab0") if water else RED
	var edge := paint.darkened(0.38)
	b.lathe(O, [[0.111,0],[0.111,0.257],[0.132,0.294],[0.189,0.312],
		[0.204,0.311,edge],[0.224,0.316,paint],[0.272,0.306,paint],[0.296,0.252,paint],
		[0.301,0,paint]], TIRE, O, 32, 1.39, 4, -0.064)
	b.lathe(Vector3(-0.048,0,0),[[0.28,0],[0.28,0.189],[0.313,0.22],[0.379,0.205],
		[0.394,0.202,STEEL],[0.415,0.22,paint],[0.507,0.214,paint],[0.544,0.181,paint],
		[0.547,0.157,edge],[0.555,0.146,DARK],[0.562,0,DARK]],DARK,O,24,1.13,4,-0.041)
	for n in range(5):
		var x := float(n-2) * 0.044
		var z := 0.116 - pow(abs(x),2) * 4.84
		b.sprig(Vector3(x-0.048,0.559,-z),Vector3(x-0.048,0.579,0),Vector3(x-0.048,0.559,z),
			0.008,0.008, STEEL,6)
	for side in [-1.0,1.0]:
		var s: float = side
		var hook := Vector3(-0.215,0.238,0.202*s)
		var grip := Vector3(-0.731,0.925,0.231*s)
		b.sprig(hook,Vector3(-0.34,0.652,0.257*s),grip,0.022,0.021,STEEL,8)
		b.oval(hook,Vector3.ONE*0.044,DARK)
		b.oval(grip,Vector3.ONE*0.029,TIRE)
		b.oval(Vector3(-0.068,0.46,0.217*s),Vector3(0.126,0.028,0.011),Color("#fff5bf"))
		b.oval(Vector3(0.347,0.248,s*0.136),Vector3(0.057,0.051,0.061),DARK)
		b.oval(Vector3(0.375,0.26,s*0.136),Vector3(0.034,0.042,0.047),LIGHT)
		if water:
			b.oval(Vector3(0.0,0.058,s*0.264),Vector3(0.495,0.113,0.102),Color("#efe9c6"))
			for i in [-1,1]:
				b.oval(Vector3(i*0.239,0.057,s*0.265),Vector3(0.068,0.111,0.102),paint)
	b.sprig(Vector3(-0.731,0.925,-0.227), Vector3(-0.736,0.941,0),Vector3(-0.731,0.925,0.227),
		0.033,0.033,TIRE)
	b.sprig(Vector3(-0.24,0.339,0.161),Vector3(-0.599,0.428,0.209),
		Vector3(-0.706,0.893,0.216),0.008,0.009,DARK,6)
	b.bake(root,"Coachwork")
	for i in range(2):
		var axle := Art.pivot(root, Vector3(-0.269 if i==0 else 0.266,0.145,0),"Rear" if i==0 else "Front")
		for side in [-1.0,1.0]:
			var s: float = side
			var center := Vector3(0,0,0.309*s)
			var rot := AXLE*s
			b.lathe(center,[[-0.042,0],[-0.046,0.12],[-0.029,0.14],[0.029,0.14],[0.049,0.114],
				[0.05,0.094,STEEL],[0.043,0.079,paint],[0.047,0.051,paint],[0.055,0.042,DARK],
				[0.063,0.026,STEEL],[0.064,0,STEEL]],TIRE,rot,28)
			for n in range(8):
				var a := TAU*n/8
				var v := Vector3(cos(a),sin(a),0)
				b.oval(center+v*0.138,Vector3(0.009,0.019,0.033),Color("#554859"),Vector3(0,0,a),7,4)
				if n%2 == 0:
					b.oval(center+v*0.059+Vector3(0,0,0.048*s),Vector3.ONE*0.012,STEEL,O,7,4)
		b.bake(axle,"Wheels")


## The alpha falls to zero before reaching the quad boundary. Billboarding
## keeps the glow round when the player looks down or walks around the drop.
static func _glow(root: Node3D, label: String, diameter: float, strength: float) -> void:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1,0.96,0.53,0.93),Color(1,0.86,0.27,0.72),
		Color(1,0.69,0.15,0.25),Color(1,0.45,0.08,0.0)])
	ramp.offsets = PackedFloat32Array([0.0,0.25,0.58,0.973])
	var glow := GradientTexture2D.new()
	glow.width = 128
	glow.height = 128
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2.ONE * 0.5
	glow.fill_to = Vector2(1.0,0.5)
	glow.gradient = ramp
	var mat := Art.additive(Color(1,1,1,strength)).duplicate() as StandardMaterial3D
	mat.albedo_texture = glow
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	var halo := Art.quad(root, Vector2.ONE * diameter, mat,O,O,label)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _sun(root: Node3D, b: Brush) -> void:
	b.lathe(O,[[-0.113,0,LIGHT],[-0.097,0.105],[-0.033,0.165],[0,0.174,AMBER],
		[0.029,0.17,GOLD],[0.059,0.146,LIGHT],[0.085,0.121,GOLD],[0.11,0.07,LIGHT],
		[0.116,0,LIGHT]],GOLD,AXLE,32)
	for i in range(14):
		var d := Vector3.UP.rotated(Vector3.BACK,i*TAU/14)
		var tip := 0.296 if i%2==0 else 0.253
		b.leaf(d*0.122, d*0.181 + Vector3(-d.y,d.x,0)*0.019,d*tip,0.043,
			GOLD if i%2==0 else Color("#ff9e18"), Vector3.BACK)
	var core := b.bake(root,"Core",false)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.material_override = Art.toon(Color("#d1b87d"),{"glow":1.22,"rim":0.18,"outline":false})
	_glow(root,"Halo",0.96,0.72)


static func _coin(root: Node3D, b: Brush) -> void:
	b.lathe(O,[[-0.024,0],[-0.024,0.136],[-0.031,0.154,LIGHT],[-0.019,0.166,AMBER],
		[0.019,0.166,AMBER],[0.031,0.154,LIGHT],[0.024,0.136],[0.024,0]],GOLD,AXLE,40)
	for side in [-1.0,1.0]:
		var s: float = side
		b.lathe(Vector3(0,0,0.024*s),[[0,0.14,GOLD],[0.009,0.134,LIGHT],
			[0.01,0.124,GOLD],[0.003,0.114,AMBER],[0.003,0,AMBER]],GOLD,AXLE*s,32)
		for i in range(8):
			var a := i*TAU/8
			b.oval(Vector3(0.056*cos(a),0.056*sin(a),0.032*s),Vector3(0.039,0.017,0.009),
				GOLD,Vector3(0,0,a),10,6)
		b.oval(Vector3(0,0,0.036*s),Vector3(0.041,0.041,0.013),LIGHT,O,16,8)
	for i in range(32):
		var a := i*TAU/32
		b.oval(Vector3(0.165*cos(a),0.165*sin(a),0),Vector3(0.004,0.006,0.021),GOLD,Vector3(0,0,a),6,4)
	var medal := b.bake(root,"Medal",false)
	medal.material_override = Art.toon(Color("#c6bb99"),{"glow":0.29,"rim":0.28,"gloss":0.15,"outline":false})
	_glow(root,"Spark",0.63,0.37)


static func _crop(root: Node3D, b: Brush, id: String) -> void:
	match id:
		"Butter":
			b.lathe(O,[[-0.064,0],[-0.059,0.081],[-0.038,0.098],[0.047,0.098],
				[0.068,0.093,Color("#ffef98")],[0.073,0,Color("#fff5ae")]],
				Color("#ffca48"),O,24,1.21,4,-0.126)
		"melonpult", "wintermelon", "melon":
			var winter := id == "wintermelon"
			var rind := Color("#2780b9") if winter else Color("#479c33")
			var stripe := Color("#7ceafd") if winter else Color("#9fcd41")
			var sculpt := preload("res://scripts/plant_sculpt.gd").new()
			sculpt.b = b
			sculpt.melon(O,0.561,rind,stripe)
		"cabbagepult":
			b.oval(O,Vector3.ONE*0.153,Color("#bbdb39"))
			for i in range(5):
				var v := Vector3.RIGHT.rotated(UP,i*TAU/5)
				b.leaf(UP*-0.144,v*0.334,v*0.044+UP*0.145,0.113,GREEN,v)
		"cobcannon":
			b.oval(O,Vector3(0.149,0.393,0.149),GOLD)
			for i in range(9):
				var y := (i-4)*0.079
				var r := 0.142*sqrt(1.0-y*y/0.152)
				for j in range(10):
					var a := TAU*j/10
					b.oval(Vector3(r*cos(a),y,-r*sin(a)),Vector3(0.042,0.047,r*0.32),
						GOLD.lightened(0.062*((i+j)%4)),Vector3(0,a,0),8,5)
			for i in range(4):
				var v := Vector3.RIGHT.rotated(UP,i*PI*0.5)
				b.leaf(UP*-0.371, v*0.216-UP*0.321, v*0.187+UP*0.028,0.106,GREEN,v)
		"Pea", "FrozenPea":
			var frost := id=="FrozenPea"
			var col := Color("#60d7fc") if frost else Color("#91e337")
			b.oval(O,Vector3.ONE*0.104,col,O,16,9)
			for s in [-1.0,1.0]:
				b.oval(Vector3(0.018,0.073,s*0.071),Vector3(0.026,0.011,0.021),Color("#f2ffd4"),
					Vector3(0.73*s,0,0),9,6)
			if frost:
				_glow(root,"Frost",0.485,0.46)
				var halo := root.get_node("Frost") as MeshInstance3D
				halo.material_override.albedo_color = Color(0.19,0.69,1,0.54)
		_:
			b.lathe(O,[[-0.084,0],[-0.071,0.039],[-0.012,0.081],[0.04,0.09,GOLD],
				[0.074,0.079,LIGHT],[0.081,0,LIGHT]],GOLD,O,14,1.16)
	b.bake(root, "Harvest")
