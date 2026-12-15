extends RefCounted

## All forms are local to the plant. A model faces +X, with +Y up.
## Split a mesh only at an animation joint or a change of outline weight.
const Brush := preload("res://scripts/plant_mesh.gd")
const DARK := Color("#251828")
const CREAM := Color("#fff7d8")
const GREEN := Color("#75c43a")
const STEM := Color("#448f36")
const PEA := Color("#a6df35")
const GOLD := Color("#ffce34")
const RED := Color("#e43a3c")
const SKY := Color("#89e3fc")
const TWO := [-1.0, 1.0]
const FRONT := Vector3(0, 0, -PI * 0.5)
var b := Brush.new()
var rig: Art.PlantRig
var kind: String
var head: Node3D


func build(target: Art.PlantRig, species: String) -> void:
	rig = target
	kind = species
	match kind:
		"sunflower", "twinsunflower":
			flower()
		"peashooter", "repeater", "snowpea", "threepeater", "splitpea", "gatlingpea":
			shooters()
		"wallnut", "tallnut", "boomwallnut", "hugewallnut":
			nut()
		"puffshroom", "sunshroom", "fumeshroom", "hypnoshroom", "iceshroom", "doomshroom", "magnetshroom", "seashroom", "scaredyshroom", "gloomshroom":
			mushroom()
		"melonpult", "wintermelon", "kernelpult", "cabbagepult":
			pult()
		"chomper":
			maw()
		"cherrybomb", "potatomine", "squash", "jalapeno", "pumpkin", "lilypad":
			fruit()
		"bonkchoy", "snapdragon", "laserbean", "blover":
			special()
		_:
			preload("res://scripts/garden_plants.gd").build(rig, kind)


func joint(pos := Vector3.ZERO) -> void:
	head = Art.pivot(rig.sway, pos, "Head")
	rig.head = head


func rosette(size := 1.0, color := GREEN) -> void:
	for i in range(5):
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0 + 0.62)
		var high := 0.29 + 0.09 * sin(i * 4.2)
		b.leaf(Vector3(0, 0.036, 0), (d * 0.29 + Vector3.UP * high) * size,
			(d * (0.46 + 0.04 * cos(i)) + Vector3.UP * 0.028) * size,
			0.151 * size, color.darkened((i % 2) * 0.12))
	b.bake(rig.root, "Rosette")


func bright_eye(p: Vector3, r: float, yaw := 0.0, tall := 1.4) -> void:
	var axis := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	var rot := Vector3(0, yaw, 0)
	b.oval(p, Vector3(0.62, tall, 1) * r, DARK, rot, 14, 8)
	b.oval(p + axis * 0.60 * r + Vector3.UP * 0.5 * r, Vector3(0.16,0.32,0.28) * r,
		Color.WHITE, rot, 8, 5)
	b.oval(p + axis * 0.60 * r - Vector3.UP * 0.15 * r, Vector3.ONE * 0.115 * r,
		Color("#e7faff"), rot, 6, 4)


func flower() -> void:
	var twin := kind == "twinsunflower"
	rosette(1.07)
	joint(Vector3(0, 0.82, 0))
	for sign_x in TWO:
		var s: float = sign_x
		var y := 0.27 + 0.04 * s
		b.leaf(Vector3(0, y, 0), Vector3(-0.06, y+0.3, 0.27*s), Vector3(-0.08, y+0.02, 0.48*s), 0.115, GREEN)
	for idx in range(2 if twin else 1):
		var d := float(2 * idx - 1) if twin else 0.0
		var center := Vector3(-0.12 * d, 0.14 * d, 0.275 * d)
		b.sprig(Vector3(0, 0.02, 0), Vector3(-0.1, 0.48, 0.12*d),
			head.position + center, 0.058, 0.039, STEM)
		b.bake(rig.sway,"Stem%d" % idx)
		var disk := Art.pivot(head, center, "Flower%d" % idx)
		disk.rotation.y = -0.13 * d
		disk.rotation.z = 0.115
		disk.scale = Vector3.ONE * (0.69 if twin else 1.0)
		for i in range(16):
			var a := TAU * i / 16.0
			var radial := Vector3(0, cos(a) * 0.91, sin(a))
			var tint := GOLD.lerp(Color("#ff9d22"), 0.22 + sin(a * 3) * 0.19)
			b.oval(radial * 0.395 + Vector3.RIGHT * (0.012 * cos(a * 8)),
				Vector3(0.056, 0.136 + 0.013*cos(a*4.0), 0.084), tint, Vector3(a + 0.057*sin(a*3), 0, -0.108), 12, 8)
			b.oval(radial * 0.319 - Vector3.RIGHT * 0.052, Vector3(0.043, 0.135, 0.071),
				Color("#e98222"), Vector3(a+0.17, 0, 0), 9, 5)
		b.oval(Vector3(-0.056,0,0),Vector3(0.095,0.284,0.296), STEM)
		b.oval(Vector3(0.057,0,0),Vector3(0.147,0.301,0.353),Color("#b86c32"), Vector3.ZERO, 32, 18)
		b.bake(disk,"Corolla")
		for sign_x in TWO:
			var s: float = sign_x
			bright_eye(Vector3(0.194,0.05,0.132*s),0.043,-0.16*s,1.56)
			b.oval(Vector3(0.174,-0.024,0.212*s),Vector3(0.011,0.025,0.049),
				Color("#e38648"),Vector3(0,-0.32*s,0),12,6)
		for i in range(25):
			var a := TAU * i / 25
			b.oval(Vector3(0.129,cos(a)*0.258,sin(a)*0.303),Vector3(0.011,0.014,0.009),
				Color("#8b4923"),Vector3(a,0,0),6,4)
		b.smile(0.201, -0.044, 0.133, 0.059)
		b.bake(disk,"Smile",false)


func shooters() -> void:
	var triple := kind == "threepeater"
	var split := kind == "splitpea"
	var ice := kind == "snowpea"
	rosette(1.0, Color("#5bac61") if ice else GREEN)
	joint(Vector3(0, 0.739, 0))
	var count := 3 if triple else (2 if split else 1)
	for i in range(count):
		var side := float(i - 1)
		var pos := Vector3(0.04, 0, 0)
		if triple:
			pos = Vector3(-0.01, 0.265 if i == 1 else -0.14, side * 0.361)
		elif split:
			pos = Vector3(0.207 if i == 0 else -0.207, 0.065 * i, 0)
		b.sprig(Vector3(0,0.03,0), Vector3(-0.14,0.44, pos.z * 0.65), head.position + pos,
			0.058,0.039, STEM if not ice else Color("#529da8"))
		var pod := Art.pivot(head, pos, "Pod%d" % i)
		pod.scale = Vector3.ONE * (0.68 if triple else (0.74 if split else 1.0))
		if triple:
			pod.rotation.y = -side * 0.28
			rig.extra.append(pod)
		if split and i == 1:
			pod.rotation.y = PI
	b.bake(rig.sway,"Stalks")
	for i in range(count):
		pea(head.get_child(i), kind == "repeater" or kind == "gatlingpea" or (split and i == 1))


func pea(pod: Node3D, angry: bool) -> void:
	var ice := kind == "snowpea"
	var helm := kind == "gatlingpea"
	var col := SKY if ice else PEA
	var shade := Color("#2388c2") if ice else Color("#4a9729")
	b.lathe(Vector3.ZERO, [[-0.42,0], [-0.398,0.111], [-0.34,0.211], [-0.24,0.279],
		[-0.116,0.302], [0.018,0.291], [0.125,0.247], [0.22,0.172], [0.287,0.12],
		[0.348,0.126], [0.392,0.153], [0.421,0.195,shade], [0.452,0.202,col],
		[0.481,0.184,col], [0.482,0.148,shade], [0.459,0.135,shade.darkened(0.45)],
		[0.39,0.112,DARK], [0.314,0.071,DARK], [0.292,0,DARK]],col,FRONT,32,1.02)
	if helm:
		var olive := Color("#697137")
		b.lathe(Vector3(-0.15,0,0), [[-0.34,0],[-0.33,0.15],[-0.24,0.28],[-0.12,0.35],
			[0.039,0.36],[0.1,0.345],[0.12,0.35,olive.darkened(0.44)],[0.125,0.282]],
			olive,FRONT+Vector3(0,0,0.36),28)
		for side in TWO:
			var s: float = side
			b.sprig(Vector3(-0.076,0,0.326*s),Vector3(-0.016,-0.348,0.291*s),
				Vector3(0.02,-0.29,0.0),0.031,0.021,Color("#3d3539"))
		for i in range(4):
			var a := TAU * i / 4 + 0.7854
			var silver := Color("#abb2a3")
			b.lathe(Vector3(0.409,0.095*cos(a),0.095*sin(a)),[[0,0.053],[0.12,0.054],
				[0.133,0.059],[0.15,0.059],[0.151,0.034,DARK],[0.132,0,DARK]],silver,FRONT,12)
	elif ice:
		for i in range(10):
			var a := TAU * i / 10.0
			var v := Vector3(0,cos(a),sin(a))
			b.sprig(Vector3(-0.24,0,0)+v*0.12,Vector3(-0.36,0,0)+v*0.278,
				Vector3(-0.54 + cos(a * 5)*0.069,0,0)+v*0.36,0.093,0.004, SKY.lightened(0.4),5)
	elif kind != "splitpea":
		for i in range(4 if angry else 1):
			var a := float(i) * 1.53
			var v := Vector3(0,cos(a),sin(a))
			b.leaf(Vector3(-0.29,0.066,0), Vector3(-0.561,0.052,0)+v*0.334,
				Vector3(-0.655,0.01,0)+v*(0.129 if angry else 0.019),0.098,STEM,v)
	b.bake(pod,"Pod")
	for side in TWO:
		var s: float = side
		bright_eye(Vector3(0.116,0.083,0.228*s),0.052,-0.97*s,1.57)
		if angry:
			b.sprig(Vector3(0.035,0.218,0.192*s),Vector3(0.108,0.202,0.197*s),
				Vector3(0.194,0.123,0.166*s),0.017,0.028, DARK)
		b.oval(Vector3(-0.209,0.172,0.225*s),Vector3(0.06,0.015,0.024),
			col.lightened(0.61),Vector3(0.79*s,0,0.19),12,6)
	b.bake(pod,"Gaze",false)



func nut() -> void:
	joint()
	var tall := kind == "tallnut"
	var high := 1.33 if tall else 0.89
	var shell := Color("#b07a35") if tall else Color("#d49b41")
	if kind == "boomwallnut":
		shell = Color("#ed4331")
	elif kind == "hugewallnut":
		shell = Color("#ffc236")
		head.scale = Vector3(1.44,1.45,1.44)
	var low := shell.darkened(0.31)
	# Irregular seam, pores and crinkles are part of the shell surface.
	var rows := 28
	var seg := 48
	for j in range(rows + 1):
		var t := float(j) / rows
		var y := t * high
		var r := nut_radius(t, tall)
		for i in range(seg):
			var a := TAU * i / seg
			var face := smoothstep(0.45, 0.92, cos(a))
			var crease := sin(a*15 + sin(t*28))*sin(t*19+a*4) * (1.0 - face)
			var seam := pow(absf(sin(a - 0.06 * sin(t*8))), 65)
			var grained := r * (1.0 - 0.066*seam + 0.032*crease)
			var tint := low.lerp(shell, smoothstep(0.05, 0.63, t))
			tint = tint.lightened(0.063 * face + 0.11*crease - 0.23*seam)
			b.vertex(Vector3(cos(a)*grained*0.93, y, sin(a)*grained), tint)
	b.stitch(rows+1,seg)
	b.bake(head,"Shell")
	var y := high * (0.698 if tall else 0.576)
	var x := nut_radius(y/high, tall) * 0.93
	if kind == "boomwallnut":
		for side in TWO:
			var eye := Vector3(x - 0.022,y,side * 0.132)
			b.oval(eye,Vector3(0.062,0.104,0.103), DARK)
			b.oval(eye+Vector3.RIGHT*0.012,Vector3(0.059,0.096,0.094),Color("#ff8252"))
			b.oval(eye+Vector3.RIGHT*0.071,Vector3.ONE*0.018,DARK)
	else:
		b.eyes(x-0.011,y,0.136,0.104,tall)
	if not tall:
		b.smile(x+0.016,y-0.156,0.066,0.022)
	else:
		b.smile(x+0.029,y-0.218,0.089,-0.032)
	for i in range(34):
		var a := 0.57 + fmod(float(i)*2.37,TAU-1.14)
		var t := 0.12 + 0.73 * fmod(0.672*i+0.37,1.0)
		var r := nut_radius(t, tall)
		b.oval(Vector3(0.93*r*cos(a),high*t,r*sin(a)),Vector3(0.011,0.021,0.011),
			low,Vector3(0,-a,0.3*i),7,5)
	b.bake(head,"Expression",false)
	if kind in ["boomwallnut", "hugewallnut"]:
		return
	var damage := Art.pivot(head,Vector3.ZERO,"Cracks")
	for side in TWO:
		var s: float = side
		var previous := Vector3.ZERO
		for i in range(6):
			var a := s*(0.53+0.13*(i%2)+0.066*i)
			var t := 0.11 + (i * 0.076 if s > 0 else 0.85 - i * 0.091)
			var r := nut_radius(t, tall)+0.004
			var point := Vector3(0.93*r*cos(a),high*t,r*sin(a))
			if i > 0:
				b.sprig(previous, (previous+point)*0.5+Vector3(0.007,0,0), point,
					0.017,0.015 if i < 5 else 0.002, Color("#543018"),6)
			previous = point
		b.bake(damage,"Split" if s > 0 else "Fracture",false)
	damage.visible = false
	rig.extra.append(damage)


func nut_radius(t: float, tall: bool) -> float:
	return 0.411 * pow(maxf(0.00000001, sin(PI * t)), 0.29 if tall else 0.40) * (1.06 - t*0.126)



func nozzle(pos: Vector3, scale: float, col: Color, yaw := 0.0, tilt := 0.0) -> void:
	var profile := [[0,0.065], [0.128,0.045], [0.16,0.052], [0.193,0.086], [0.22,0.081],
		[0.227,0.057], [0.211,0.045,DARK], [0.157,0,DARK]]
	for ring in profile:
		ring[0] *= scale
		ring[1] *= scale
	b.lathe(pos,profile,col,Vector3(0,yaw,tilt-PI*0.5),18)


func mushroom() -> void:
	joint()
	# radius of bell, stem height, stem radius, bell height, cap and spots
	var traits: Array = {
		"puffshroom":[0.31,0.289,0.168,0.263,"#a462ca","#643475"],
		"sunshroom":[0.311,0.29,0.18,0.264,"#ffcc46","#c26d31"],
		"fumeshroom":[0.437,0.385,0.275,0.446,"#aa64ba","#6e367c"],
		"hypnoshroom":[0.36,0.342,0.178,0.422,"#88dfff","#d965c2"],
		"iceshroom":[0.31,0.392,0.257,0.13,"#a5eff8","#339dd7"],
		"doomshroom":[0.476,0.433,0.251,0.359,"#483446","#241823"],
		"magnetshroom":[0.211,0.265,0.112,0.112,"#b95088","#902e56"],
		"seashroom":[0.332,0.43,0.199,0.26,"#47bb69","#237444"],
		"scaredyshroom":[0.329,0.77,0.116,0.293,"#9853ad","#5a2564"],
		"gloomshroom":[0.397,0.428,0.143,0.416,"#ab61c8","#682a87"]
	}[kind]
	var r: float = traits[0]
	var h: float = traits[1]
	var stem: float = traits[2]
	var high: float = traits[3]
	var cap := Color(traits[4])
	var spot := Color(traits[5])
	var flesh := Color("#c6e7a3")
	var sea := kind == "seashroom"
	var ice := kind == "iceshroom"
	var doom := kind == "doomshroom"
	var trance := kind == "hypnoshroom"
	var magnet := kind == "magnetshroom"
	var gloom := kind == "gloomshroom"
	if kind == "sunshroom": flesh = CREAM
	if sea: flesh = Color("#a5e1b3")
	if trance or gloom or magnet: flesh = Color("#e4b3e0")
	if ice: flesh = SKY
	if doom: flesh = Color("#534957")
	var foot := 0.167 if sea else 0.0
	b.lathe(Vector3.ZERO, [[foot,0],[foot+0.008,0.84*stem],[foot+0.056,1.04*stem],
		[lerpf(foot,h,0.54),stem], [h-0.036,stem*0.91],[h,stem*1.068,flesh.darkened(0.22)],
		[h+0.069,0]],flesh,Vector3.ZERO,32,1.0,10,0.037 if ice or doom else 0.0)
	if sea:
		for i in range(8):
			var v := Vector3.RIGHT.rotated(Vector3.UP,i * TAU/8)
			b.sprig(v * 0.076 + Vector3.UP*0.227, v*0.135+Vector3.UP*0.066,
				v*0.343+Vector3.UP*0.022,0.034,0.01, Color("#9ee4f1"),7)
	if gloom:
		b.oval(Vector3(0,0.542,0),Vector3(0.421,0.39,0.405),cap,Vector3.ZERO,28,16)
		for i in range(8):
			var a := i * TAU/8
			var y := 0.404 if i%2==0 else 0.592
			nozzle(Vector3(0.286*cos(a),y,-0.286*sin(a)),1.31,spot.lightened(0.28),a)
		for i in range(4):
			var a := i * PI*0.5+0.75
			nozzle(Vector3(0.197*cos(a),0.738,-0.197*sin(a)),1.0,spot.lightened(0.23),a,0.87)
	else:
		var rim := cap.lerp(spot,0.55)
		var offset := -0.104 if trance or kind == "fumeshroom" else 0.0
		if trance:
			cap = Color("#ce93da")
		b.lathe(Vector3(0,h,0),[[-0.018,0,spot],[-0.03,r*0.85,rim],[-0.014,r*0.98,rim],
			[0.02,r,cap],[high*0.34,r*0.92,SKY if trance else cap,offset*0.28], [high*0.63,r*0.748,Color("#a5afea") if trance else cap,offset*0.53],
			[high*0.88,r*0.484,spot if trance else cap,offset*0.79],
			[high*0.976,0.239*r,cap.lightened(0.147),offset],[high,0,cap.lightened(0.19),offset]],cap,Vector3.ZERO,32)
		if kind in ["puffshroom","sunshroom","scaredyshroom","seashroom","fumeshroom"]:
			for i in range(11):
				var a := TAU * (i-8) / 3.0 + 0.25 if i>=8 else TAU * i / 8.0
				var ratio := 0.389 if i>=8 else 0.766
				var y := 0.906 if i>=8 else 0.575
				var p := Vector3(r*ratio*cos(a)+offset*y,h+high*y,-r*ratio*sin(a))
				var size := r*(0.181+0.023*sin(i))
				b.oval(p,Vector3(size,size*0.237,size),spot,Vector3(0,a,-ratio*1.15),11,6)
	if ice:
		for i in range(18):
			var a := i*2.399
			var v := Vector3.RIGHT.rotated(Vector3.UP,a)
			var rad := 0.087 if i%3==0 else 0.24
			var p := Vector3.UP*(h+0.02) + v*rad
			var tip := 0.16+0.18*(1.0-rad)+0.083*sin(i*9.12)
			b.lathe(p,[[0,0.051],[tip*0.63,0.09,spot], [tip,0,Color("#e1faff")]], SKY,
				Vector3(0,a,-rad*2.38),5)
	if magnet:
		b.oval(Vector3(0,0.493,0),Vector3(0.154,0.134,0.238),RED)
		for side in TWO:
			var s: float = side
			b.sprig(Vector3(0,0.493,0.015*s),Vector3(0,0.483,0.326*s),Vector3(0,0.771,0.24*s),
				0.111,0.103,RED,12)
			b.lathe(Vector3(0,0.749,0.244*s),[[0,0.0001],[0,0.124],[0.02,0.124],[0.145,0.115],[0.15,0]],
				Color("#d0d7d9"),Vector3(-0.19*s,0,0),12)
	if kind == "fumeshroom": nozzle(Vector3(0.205,h+0.166,0),1.55,cap.lightened(0.22),0.0,0.47)
	if kind in ["puffshroom","scaredyshroom","seashroom"]:
		nozzle(Vector3(stem*0.82,h-0.177,0),0.75,flesh.lightened(0.22),0.0,0.12)
	b.bake(head,"FruitingBody")
	if gloom:
		b.eyes(0.356,0.69,0.123,0.081)
		for side in TWO:
			b.oval(Vector3(0.387,0.741,0.12*side),Vector3(0.041,0.048,0.097),cap,Vector3(-0.21*side,0,0))
	elif doom:
		for side in TWO:
			b.oval(Vector3(0.446,h+0.03,0.117*side),Vector3(0.026,0.025,0.1),
				Color("#ff422d"),Vector3(-0.42*side,-0.27*side,0))
	elif trance:
		for side in TWO:
			var center := Vector3(0.157,0.216,side*0.076)
			b.oval(center, Vector3(0.024,0.069,0.067),CREAM)
			for i in range(42):
				var a := i * 0.317
				var radius := i*0.0015
				b.oval(center + Vector3(0.024-radius*0.145,cos(a)*radius,sin(a)*radius),Vector3.ONE*0.009,
					spot,Vector3.ZERO,6,4)
		b.oval(Vector3(0.18,0.102,0),Vector3(0.012,0.024,0.018),DARK)
	elif magnet:
		b.eyes(0.143,0.498,0.078,0.043,true)
	else:
		for side in TWO:
			var gap := stem*0.51
			bright_eye(Vector3(stem*0.853,h-0.107,gap*side),minf(stem*0.175,0.04),-0.48*side)
		if kind == "sunshroom": b.smile(stem,0.121,0.051,0.02)
		if ice: b.smile(stem+0.009,0.162,0.066,-0.034)
	b.bake(head,"Expression",false)



func pult() -> void:
	rosette(1.13)
	joint(Vector3(0,0.385,0))
	var corn := kind == "kernelpult"
	var cabbage := kind == "cabbagepult"
	var winter := kind == "wintermelon"
	var rind := Color("#2780b9") if winter else Color("#479c33")
	var stripe := Color("#7ceafd") if winter else Color("#9fcd41")
	if corn:
		b.oval(Vector3(0,0.062,0),Vector3(0.242,0.395,0.242),GOLD)
		for i in range(8):
			var y := -0.184 + i*0.086
			var r := 0.23*sqrt(1.0-pow((y-0.062)/0.379,2))
			for j in range(12):
				var a := j * TAU/12
				b.oval(Vector3(cos(a)*r,y,-sin(a)*r), Vector3(0.042,0.055,r*0.28),
					GOLD.lightened(0.067*((i+j)%4)), Vector3(0,a,0),8,5)
		for sign_x in TWO:
			b.leaf(Vector3(0,-0.28,0),Vector3(-0.071,-0.147,0.369*sign_x),
				Vector3(-0.139,0.193,0.27*sign_x),0.21,PEA,Vector3(0,0,sign_x))
	elif cabbage:
		b.oval(Vector3.ZERO,Vector3(0.33,0.316,0.339),PEA)
		for i in range(8):
			var a := 0.938 + (TAU-1.876)*i/7
			var v := Vector3(cos(a),0,sin(a))
			b.leaf(Vector3(0,-0.241,0),v*0.675,v*0.124+Vector3.UP*0.326,
				0.174, GREEN.lightened(0.073*(i%3)),v)
	else:
		melon(Vector3.ZERO,1.0,rind,stripe)
	b.bake(head,"Crop")
	var x := 0.262 if corn else 0.317
	for side in TWO:
		bright_eye(Vector3(x,0.035,0.105*side),0.037,-0.27*side)
	b.bake(head,"Face",false)
	var arm := Art.pivot(head, Vector3(-0.162,0.071,0), "Arm")
	rig.extra.append(arm)
	var seat := Vector3(-0.197,0.531,0)
	b.sprig(Vector3.ZERO,Vector3(-0.384,0.247,0),seat,0.048,0.039,STEM)
	b.lathe(seat,[[-0.062,0],[-0.055,0.084],[0.013,0.184],[0.05,0.196],
		[0.057,0.181],[0.02,0.131],[0,0]],GREEN,Vector3.ZERO,24,1.0,5,0.057)
	b.bake(arm,"Sling")
	var fruit_center := seat + Vector3.UP*0.133
	if corn:
		b.oval(fruit_center,Vector3(0.125,0.128,0.109),GOLD)
	elif cabbage:
		b.oval(fruit_center,Vector3.ONE*0.151,PEA)
		for side in TWO:
			b.leaf(seat,fruit_center+Vector3.BACK*side*0.274,fruit_center+Vector3.UP*0.162,0.142,GREEN,Vector3.BACK*side)
	else:
		melon(fruit_center,0.488,rind,stripe)
	b.bake(arm,"Payload")


func melon(center: Vector3, size: float, rind: Color, stripe: Color) -> void:
	for i in range(19):
		var t := (i/18.0-0.5)*(PI-0.004)
		for j in range(48):
			var angle := TAU*j/48+0.043*sin(i*1.8)
			var tint := stripe if j%6==0 else rind
			var v := Vector3(0.341*cos(angle)*cos(t),0.311*sin(angle)*cos(t),-0.397*sin(t))
			b.vertex(center+v*size,tint.darkened(maxf(0.0,-v.y)*0.55))
	b.stitch(19,48)


func maw() -> void:
	rosette(1.25)
	joint(Vector3(0,0.777,0))
	var purple := Color("#8f4399")
	var lip := Color("#a3ca7e")
	b.sprig(Vector3.ZERO,Vector3(-0.46,0.52,0),Vector3(-0.127,0.797,0),0.063,0.053,purple)
	b.bake(rig.sway,"Vine")
	b.oval(Vector3(-0.137,0,0),Vector3(0.234,0.277,0.288),purple)
	b.oval(Vector3(0.007,0,0),Vector3(0.157,0.279,0.27),DARK)
	b.bake(head,"Throat")
	for sign_x in TWO:
		var s: float = sign_x
		var jaw := Art.pivot(head,Vector3(-0.192,s*0.069,0),"Jaw" if s<0 else "UpperJaw")
		rig.extra.append(jaw)
		jaw.rotation.z = s*0.397
		var center := Vector3(0.221,0,0)
		b.lathe(center,[[0,0,DARK],[0,0.263,DARK],[0,0.304,lip],[0.027,0.313,lip],
			[0.054,0.305,lip],[0.058,0.287,purple],[0.142,0.247],[0.211,0.137],[0.229,0]],
			purple,Vector3(PI if s<0 else 0.0,0,0),32,1.286)
		for i in range(11):
			var a := (i-5)*0.294 + s*0.065
			var p := center+Vector3(0.338*cos(a),0,-0.261*sin(a))
			b.sprig(p,p+Vector3(0.019,-s*0.076,0),p+Vector3(-0.011,-s*0.14,0),0.041,0.001,CREAM,8)
		for i in range(7):
			var a := (i-3)*0.477
			var p := center+Vector3(-0.21*cos(a),s*0.126,-0.229*sin(a))
			b.sprig(p,p+Vector3(-0.09,s*0.11,0),p+Vector3(-0.167,s*0.153,-0.076*sin(a)),
				0.047,0.001, GREEN,8)
		if s<0:
			b.oval(center+Vector3(0.064,0.011,0),Vector3(0.184,0.036,0.138),Color("#d34172"))
		b.bake(jaw,"Bite")


func fruit() -> void:
	joint()
	match kind:
		"cherrybomb":
			for side in TWO:
				var s: float = side
				var p := Vector3(0,0.242,s*0.225)
				b.oval(p,Vector3(0.236,0.25,0.235),RED.darkened(0.086 if s<0 else 0),Vector3.ZERO,24,14)
				b.sprig(p+Vector3.UP*0.202,Vector3(-0.06,0.737,0.211*s),Vector3(0,0.721,0),0.022,0.015,STEM)
				b.leaf(Vector3(0,0.718,0),Vector3(0.078,0.873,0.134*s),Vector3(0.01,0.709,0.28*s),0.096,GREEN)
				b.bake(head,"CherryA" if s<0 else "CherryB")
				var child := Art.pivot(head,p,"ScowlA" if s<0 else "ScowlB")
				child.rotation.y = -0.14*s
				b.eyes(0.211,0.025,0.072,0.061,true)
				b.smile(0.224,-0.102,0.071,-0.025)
				b.oval(Vector3(0.14,0.175,s*0.08),Vector3(0.042,0.012,0.025),Color("#ffd3bc"),Vector3(0,0,-0.67))
				b.bake(child,"Face", false)
		"potatomine":
			var tan := Color("#ce994c")
			b.lathe(Vector3.ZERO,[[0,0],[0.003,0.355],[0.04,0.405],[0.133,0.384],
				[0.196,0.325],[0.267,0.203],[0.301,0.092],[0.307,0]],tan,Vector3.ZERO,32,0.91)
			b.sprig(Vector3(0,0.283,0),Vector3(0,0.375,0),Vector3(0,0.462,0),0.044,0.038,Color("#86867a"))
			for i in range(8):
				var a := TAU*i/8.0
				b.oval(Vector3(0.239*cos(a),0.229,0.232*sin(a)), Vector3(0.038,0.014,0.026),
					tan.darkened(0.28),Vector3(0,-a,-0.43),8,5)
			b.bake(head,"Tuber")
			for i in range(15):
				var a := TAU*i/15
				b.oval(Vector3(0.4*cos(a),0.029,0.421*sin(a)),Vector3(0.082,0.064,0.11),
					Color("#87512f").darkened((i%3)*0.112), Vector3(0,-a,0),9,5)
			b.bake(rig.root,"Soil")
			for s in TWO:
				bright_eye(Vector3(0.295,0.183,0.137*s),0.038,-0.272*s)
				b.oval(Vector3(0.357,0.114,0.033*s),Vector3(0.027,0.043,0.03),CREAM)
			b.bake(head,"Smile",false)
			rig.extra.append(Art.ball(head,0.107,Vector3(0,0.518,0),Art.toon(RED),Vector3.ONE,20,12,"Led"))
		"jalapeno":
			b.lathe(Vector3.ZERO,[[0.101,0,RED,0,-0.421],[0.039,0.071,RED,0,-0.216],
				[0.158,0.131,RED,0,-0.086],[0.386,0.184],[0.566,0.234],
				[0.704,0.226],[0.778,0.159],[0.787,0]],RED)
			b.sprig(Vector3(0,0.742,0),Vector3(0,0.98,0.032),Vector3(0,0.916,0.198),0.043,0.014,STEM)
			b.bake(head,"Pepper")
			b.eyes(0.202,0.616,0.097,0.091,true)
			b.oval(Vector3(0.194,0.418,0),Vector3(0.037,0.074,0.138),DARK)
			for i in range(5):
				b.oval(Vector3(0.225,0.418,0.041*(i-2)),Vector3(0.018,0.052,0.021),CREAM)
			b.bake(head,"Grimace",false)
		"squash":
			var green := Color("#afce61")
			b.lathe(Vector3.ZERO,[[0,0],[0.012,0.266],[0.081,0.391],[0.23,0.433],
				[0.38,0.399],[0.538,0.33],[0.684,0.281],[0.758,0.212],[0.76,0]],green,Vector3.ZERO,48,0.99,7,0.037)
			b.sprig(Vector3(0,0.701,0),Vector3(0,0.915,0),Vector3(-0.04,0.894,0.137),0.057,0.027,STEM)
			b.bake(head,"Squash")
			b.eyes(0.325,0.515,0.112,0.087,true)
			b.smile(0.438,0.254,0.164,-0.074)
			for s in TWO:
				b.oval(Vector3(0.29,0.617,0.116*s),Vector3(0.087,0.069,0.159),green,Vector3(-0.44*s,0,0))
			b.bake(head,"Scowl",false)
		"pumpkin":
			var orange := Color("#f88b29")
			b.lathe(Vector3.ZERO,[[0,0.374],[0.076,0.507],[0.272,0.567],[0.432,0.528],[0.531,0.458],
				[0.527,0.397,GOLD],[0.48,0.363,GOLD],[0.306,0.411,orange.darkened(0.41)],
				[0.104,0.371],[0,0.374]],orange,Vector3.ZERO,60,1.0,10,0.045)
			b.bake(head,"Husk")
			for s in TWO:
				b.oval(Vector3(0.499,0.366,0.171*s),Vector3(0.042,0.103,0.106),
					DARK,Vector3(-0.47*s,-0.38*s,0))
				b.oval(Vector3(0.541,0.344,0.139*s),Vector3(0.022,0.036,0.029),GOLD)
			# Follow the outer ridges of the pumpkin with a notched grin.
			for edge in range(2):
				for i in range(49):
					var a := (i-24)*0.03
					var tooth := 0.039 if abs(i-16) <= 2 or abs(i-32) <= 2 else 0.0
					var y := 0.151 + a*a*0.251 + (0.056-tooth if edge==0 else -0.039)
					var r := (0.574 - 0.32 * absf(y - 0.272)) * (1.0+0.045*cos(10*a))
					b.vertex(Vector3(r*cos(a),y,-r*sin(a)),DARK)
			b.stitch(2,49,false)
			b.bake(head,"Carving",false)
		"lilypad":
			var seg := 48
			for ring in [[0.001,0],[0.577,0.014],[0.626,0.032],[0.623,0.063],[0.576,0.067],[0.001,0.046]]:
				for i in range(seg):
					var a := 0.255+(TAU-0.51)*i/(seg-1)
					b.vertex(Vector3(cos(a)*ring[0],ring[1],sin(a)*ring[0]*0.936), GREEN)
			b.stitch(6,seg,false)
			b.bake(head,"Pad")
			for i in range(7):
				var v := Vector3.RIGHT.rotated(Vector3.UP,0.694+(TAU-1.388)*i/6)
				b.sprig(Vector3.UP*0.052,v*0.252+Vector3.UP*0.055,v*0.598+Vector3.UP*0.068,
					0.01,0.002,STEM,6)
			for s in TWO:
				b.oval(Vector3(-0.431,0.082,0.135*s),Vector3(0.046,0.018,0.028),DARK)
				b.oval(Vector3(-0.444,0.096,0.135*s),Vector3.ONE*0.012,CREAM)
			b.bake(head,"Veins",false)



func special() -> void:
	rosette(1.0)
	joint(Vector3(0,0.666,0))
	b.sprig(Vector3.ZERO, Vector3(-0.113,0.373,0),head.position,0.056,0.036,STEM)
	b.bake(rig.sway,"Stem")
	match kind:
		"blover":
			for i in range(3):
				var a := TAU*i/3
				var d := Vector3(0,cos(a),sin(a))
				b.oval(d*0.326,Vector3(0.053,0.254,0.191), GREEN,Vector3(a,0,0.071))
				b.sprig(d*0.158+Vector3.RIGHT*0.042,d*0.3+Vector3.RIGHT*0.052,d*0.49+Vector3.RIGHT*0.033,0.016,0.005,STEM)
			b.bake(head,"Blades")
			b.oval(Vector3(0.072,0,0),Vector3(0.129,0.2,0.215), PEA)
			b.bake(head,"Center")
			for s in TWO: bright_eye(Vector3(0.193,0.04,0.073*s),0.021)
			b.oval(Vector3(0.204,-0.044,0),Vector3(0.012,0.034,0.027),DARK)
		"bonkchoy":
			b.lathe(Vector3.ZERO,[[-0.29,0],[-0.23,0.18],[-0.07,0.233],[0.148,0.289],[0.259,0.214],[0.277,0]],GREEN)
			for i in range(7):
				var a := i*TAU/7
				var d := Vector3(cos(a),0,sin(a))
				b.leaf(d*0.132+Vector3.UP*0.204,d*0.24+Vector3.UP*0.337,d*0.11+Vector3.UP*0.398,0.116,STEM,d)
			b.bake(head,"Cabbage")
			for side in TWO:
				var s: float = side
				var p := Vector3(0.193,0.013,0.362*s)
				b.sprig(Vector3(0,-0.181,0), Vector3(-0.121,-0.306,0.447*s),p,0.062,0.083,STEM)
				b.oval(p,Vector3(0.159,0.152,0.139),PEA)
				for i in range(3):
					b.oval(p+Vector3(0.104,0.039,0.071*(i-1)),Vector3(0.079,0.098,0.052),GREEN)
				b.bake(head,"Left" if s<0 else "Right")
			b.eyes(0.249,0.077,0.092,0.077,true)
			b.smile(0.253,-0.071,0.079,-0.018)
		"snapdragon":
			var flame := Color("#f37627")
			b.oval(Vector3.ZERO,Vector3(0.269,0.292,0.273),flame)
			for i in range(9):
				var d := Vector3.UP.rotated(Vector3.RIGHT,i*TAU/9)
				b.leaf(Vector3(-0.099,0,0),Vector3(-0.151,0,0)+d*0.38,Vector3(-0.384,0,0)+d*0.431,
					0.129,RED if i%2==1 else GOLD, Vector3.RIGHT)
			b.oval(Vector3(0.229,-0.047,0),Vector3(0.226,0.144,0.206),flame)
			b.oval(Vector3(0.266,-0.142,0),Vector3(0.177,0.045,0.189),DARK)
			b.oval(Vector3(0.24,-0.211,0),Vector3(0.18,0.057,0.151),GOLD)
			b.bake(head,"Dragon")
			b.eyes(0.197,0.124,0.116,0.079,true)
			for s in TWO:
				b.oval(Vector3(0.406,0.013,0.073*s),Vector3(0.018,0.031,0.021),DARK)
				b.sprig(Vector3(0.378,-0.108,0.115*s), Vector3(0.388,-0.144,0.116*s),Vector3(0.364,-0.184,0.118*s),0.026,0.001,CREAM)
		"laserbean":
			var jade := Color("#3fd498")
			b.lathe(Vector3.ZERO,[[-0.392,0],[-0.301,0.18],[-0.218,0.226],[-0.061,0.184,jade,-0.083],
				[0.12,0.225,jade,-0.013],[0.242,0.218],[0.344,0.16],[0.378,0]],jade)
			b.oval(Vector3(0.18,0.148,0),Vector3(0.079,0.099,0.219), DARK)
			b.leaf(Vector3(0,0.29,0),Vector3(-0.22,0.582,0),Vector3(-0.39,0.291,0),0.094,STEM)
			b.bake(head,"Bean")
			for s in TWO:
				b.oval(Vector3(0.245,0.151,s*0.085),Vector3(0.026,0.022,0.081),Color("#a9fffa"),Vector3(-0.31*s,0,0))
	b.bake(head,"Expression",false)
