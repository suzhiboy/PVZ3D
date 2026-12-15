extends RefCounted

## Additional species. Each moving part uses a single vertex-painted surface.
const Brush := preload("res://scripts/plant_mesh.gd")
const INK := Color("#331d29")
const GREEN := Color("#6abb3a")
const DARK := Color("#267443")
const LIME := Color("#bddf45")
const GOLD := Color("#ffb326")
const IVORY := Color("#fff7d9")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const O := Vector3.ZERO


static func build(rig, kind: String) -> void:
	var b := Brush.new()
	var head := Node3D.new()
	head.name = "Head"
	rig.head = head
	rig.sway.add_child(head)
	match kind:
		"starfruit", "marigold", "goldmagnet", "umbrellaleaf", "plantern":
			_stem(b, rig.sway, head, kind)
		"cactus", "cattail", "tanglekelp":
			_thicket(b, rig.sway, head, kind)
		"spikeweed", "spikerock", "torchwood", "gravebuster", "flowerpot":
			_ground(b, head, kind)
		"cobcannon":
			_corn(b, rig.sway, head)
		"garlic", "coffeebean", "imitater":
			_bulb(b, head, kind)
		_:
			push_error("Missing plant model %s" % kind)


static func _leaves(b, size: float, y: float, count := 6) -> void:
	for i in range(count):
		var a := TAU * i / count + 0.32
		var ray := Vector3(cos(a),0,sin(a)) * size
		b.leaf(UP * y, ray * 0.65 + UP * (y + 0.32), ray + UP * (y + 0.015), size * 0.33, GREEN if i % 2 else LIME)


static func _dots(b, x: float, y: float, gap: float, r: float) -> void:
	for s in [-1.0, 1.0]:
		var p := Vector3(x,y,gap*s)
		b.oval(p, Vector3(0.64,1.25,0.9)*r, INK)
		b.oval(p+Vector3(0.55,0.42,0.15)*r, Vector3.ONE*r*0.29, Color.WHITE, O, 9, 6)


static func _stem(b, sway, head, kind: String) -> void:
	head.position.y = 0.69 if kind != "umbrellaleaf" else 0.48
	_leaves(b, 0.46, 0.018)
	b.sprig(O, Vector3(-0.12,0.38,0.05),head.position,0.072,0.045,DARK)
	b.bake(sway, "Sepals")
	match kind:
		"marigold":
			for i in range(14):
				var a := TAU*i/14
				b.oval(Vector3(-0.02,0.317*cos(a),0.317*sin(a)), Vector3(0.078,0.145,0.111), IVORY if i%2 else Color("#fffdf6"), X*a)
			b.oval(X*0.066,Vector3(0.157,0.287,0.287),Color("#ffad23"))
			b.bake(head,"Petals")
			_dots(b,0.205,0.034,0.105,0.041)
			b.smile(0.216,-0.052,0.091,0.047)
			for s in [-1.0,1.0]:
				b.oval(Vector3(0.189,-0.056,s*0.163), Vector3(0.017,0.024,0.046), Color("#ea5931"),UP*(-s*0.5))
		"starfruit":
			# Puffy five-point profile with rounded tips and a darker golden rim.
			for layer in [[-0.188,0.005],[-0.165,0.43],[-0.08,0.86],[0.0,1.0],[0.065,0.9],[0.163,0.43],[0.19,0.005]]:
				for j in range(60):
					var a := TAU*j/60
					var t := 0.5+0.5*cos(5*a)
					var r: float = (0.268 + pow(t,2.4)*0.27)*layer[1]
					b.vertex(Vector3(layer[0],cos(a)*r,-sin(a)*r),Color("#e98b16").lerp(Color("#ffe644"),clampf(1.35-absf(layer[1]),0,1)))
			b.stitch(7,60)
			b.bake(head,"Star")
			b.eyes(0.16,0.038,0.08,0.067)
			b.smile(0.188,-0.046,0.073,0.036)
			for i in range(3):
				b.oval(Vector3(0.145-i*0.004,0.167+i*0.018,0.028-i*0.025), Vector3.ONE*0.016,IVORY)
		"goldmagnet":
			for i in range(12):
				var a := PI*i/12
				var d := PI*(i+1)/12
				var p := Vector3(0,-cos(a-PI/2)*0.26,cos(a)*0.26)
				var q := Vector3(0,-sin(d)*0.26,cos(d)*0.26)
				b.sprig(p,(p+q)*0.5,q,0.108,0.108,GOLD,12)
			for s in [-1.0,1.0]:
				b.lathe(Z*s*0.26,[[-0.04,0.109],[0.19,0.11],[0.2,0.118,IVORY],[0.31,0.118,Color("#ffe068")],[0.33,0.1],[0.33,0.0]],GOLD,O,8)
			b.oval(Vector3(0.05,-0.222,0),Vector3(0.105,0.141,0.19),GOLD)
			b.bake(head,"Magnet")
			_dots(b,0.144,-0.201,0.076,0.035)
			b.smile(0.151,-0.257,0.046,0.022)
		"umbrellaleaf":
			b.oval(O,Vector3(0.18,0.325,0.19),Color("#b5d754"))
			for layer in range(2):
				for i in range(9):
					var a := TAU*i/9 + layer*0.35
					var ray := Vector3(cos(a),0,sin(a))*(0.6-layer*0.21)
					b.leaf(UP*0.28, UP*(0.67+layer*0.16)+ray*0.88,ray+UP*(0.08+layer*0.31),0.205-layer*0.06,DARK if layer==0 and i%2 else GREEN)
			b.bake(head,"Canopy")
			_dots(b,0.168,-0.064,0.071,0.027)
			b.smile(0.163,-0.122,0.041,0.018)
		"plantern":
			var bronze := Color("#60362b")
			b.lathe(O,[[-0.35,0.04],[-0.29,0.32],[-0.24,0.29],[0.22,0.32],[0.235,0.48],[0.405,0.07],[0.45,0.0]],bronze,UP*PI/4,4)
			b.oval(UP*0.425,Vector3.ONE*0.065,GOLD)
			for i in range(4):
				var f := Vector3(cos(i*PI/2+PI/4),0,sin(i*PI/2+PI/4))
				b.sprig(f*0.32-UP*0.244,f*0.337,f*0.36+UP*0.241,0.025,0.029,bronze)
				b.sprig(f*0.38+UP*0.25,f*0.55+UP*0.32,f*0.49+UP*0.12,0.02,0.005,DARK)
				b.leaf(f*0.34+UP*0.25,f*0.58+UP*0.26,f*0.53+UP*0.09,0.075,GREEN)
			b.bake(head,"Copper")
			b.lathe(O,[[-0.235,0.32],[0.217,0.354,Color("#ffef78")]],GOLD,UP*PI/4,4)
			b.bake(head,"Lamp",false).material_override=Art.toon(Color.WHITE,{"glow":1.3,"outline":false})
			_dots(b,0.248,0.005,0.094,0.042)
			b.smile(0.24,-0.076,0.06,0.028)
	b.bake(head,"Expression",false)


static func _thicket(b, sway, head, kind: String) -> void:
	if kind=="cactus":
		head.position.y=0.48
		b.lathe(O,[[-0.48,0.0],[-0.46,0.19],[-0.2,0.26],[0.24,0.244,LIME],[0.37,0.21],[0.42,0.14],[0.44,0.0]],Color("#89ae22"),O,50,1,10,0.065)
		for s in [-1.0,1.0]:
			b.sprig(Vector3(0,-0.26,0.17*s),Vector3(0,-0.29,0.47*s),Vector3(0,0.12*s,0.45*s),0.105,0.082,GREEN)
			b.oval(Vector3(0,0.12*s,0.45*s),Vector3(0.11,0.18,0.11),LIME)
			for j in range(3):
				var p := Vector3(0.035,0.12*s+0.07*j,0.53*s)
				b.sprig(p,p+Z*0.042*s,p+Z*0.088*s+UP*0.046,0.022,0.001,IVORY,6)
		for i in range(8):
			var a := TAU*i/8
			b.oval(Vector3(0.093*cos(a),0.49,0.093*sin(a)),Vector3(0.085,0.136,0.058),Color("#de363a") if i%2 else Color("#fa5748"),Vector3(0,-a,-0.74))
			for j in range(3):
				if i in [0,1,7] and j>0: continue
				var d := Vector3(cos(a),0,sin(a))
				var p := d*0.238 + UP*(j*0.26-0.28)
				b.sprig(p,p+d*0.06,p+d*0.088+UP*0.072,0.034,0.0,IVORY,7)
		b.oval(UP*0.57,Vector3.ONE*0.092,GOLD)
		b.bake(head,"Crown")
		b.eyes(0.226,0.159,0.099,0.09,true)
		b.oval(Vector3(0.266,0.017,0),Vector3(0.082,0.042,0.074),Color("#587022"))
		b.oval(Vector3(0.34,0.017,0),Vector3(0.013,0.021,0.045),INK)
	elif kind=="cattail":
		head.position.y=0.443
		b.oval(UP*0.045,Vector3(0.53,0.067,0.55),GREEN)
		b.sprig(O,Vector3(-0.62,0.071,0.42),Vector3(-0.19,0.831,0.43),0.035,0.023,DARK)
		b.oval(Vector3(-0.205,0.84,0.435),Vector3(0.093,0.211,0.094),Color("#a4522c"),Z*(-0.42))
		b.sprig(Vector3(-0.16,0.94,0.43),Vector3(-0.085,1.09,0.435),Vector3(0.01,1.19,0.43),0.038,0.0,Color("#9b361f"))
		b.bake(sway,"Tail")
		b.oval(O,Vector3(0.342,0.334,0.405),Color("#ee91ad"))
		for s in [-1.0,1.0]:
			b.lathe(Vector3(0,0.198,s*0.236),[[-0.025,0.142],[0.068,0.124],[0.22,0.013]],Color("#e47699"),X*s*0.38,12,0.74)
			b.oval(Vector3(0.234,-0.202,s*0.198),Vector3(0.123,0.092,0.107),IVORY)
		b.oval(X*0.203-UP*0.025,Vector3(0.176,0.251,0.319),IVORY)
		b.bake(head,"Hood")
		_dots(b,0.363,0.004,0.128,0.037)
		b.oval(X*0.384-UP*0.042,Vector3(0.026,0.023,0.034),Color("#923644"))
		for s in [-1.0,1.0]:
			b.sprig(Vector3(0.383,-0.064,0),Vector3(0.38,-0.132,0.045*s),Vector3(0.367,-0.073,0.096*s),0.01,0.009,INK)
			for j in range(2):
				b.sprig(Vector3(0.32,-0.025-j*0.045,s*0.18),Vector3(0.31,-0.012,s*0.31),Vector3(0.27,0.055-j*0.147,0.448*s),0.009,0.002,INK)
	else:
		head.position.y=0.2
		b.oval(O,Vector3(0.326,0.22,0.34),Color("#392330"))
		for i in range(14):
			var a := TAU*i/14
			var d := Vector3(cos(a),0,sin(a))
			var p := d*0.339
			var q := p+UP*(0.21+0.13*sin(a*7.5))+Z*0.087
			b.sprig(p-UP*0.13,d*0.65-UP*0.11,q,0.069,0.031,DARK)
			b.leaf(q-0.04*UP,q+0.23*UP-d*0.13,q+0.28*UP+d*0.11,0.076,GREEN,d)
		b.bake(head,"Tendrils")
		for s in [-1.0,1.0]:
			b.oval(Vector3(0.293,0.052,s*0.135),Vector3(0.039,0.055,0.117),Color("#fb4530"),Vector3(-s*0.51,-s*0.48,0))
			b.oval(Vector3(0.33,0.054,s*0.13),Vector3(0.016,0.027,0.011),GOLD)
	b.bake(head,"Face",false)


static func _ground(b, head, kind: String) -> void:
	match kind:
		"flowerpot":
			var clay := Color("#c65825")
			b.lathe(O,[[0.0,0.0],[0.014,0.31],[0.05,0.34],[0.213,0.423,Color("#ed8541")],[0.22,0.468],[0.308,0.478],[0.334,0.45,Color("#ffad61")],[0.333,0.41],[0.27,0.395,Color("#863d26")],[0.269,0]],clay)
			b.oval(UP*0.276,Vector3(0.4,0.03,0.4),Color("#623821"))
			for i in range(13):
				var a := TAU*i/13
				b.oval(Vector3(0.3*cos(a),0.295,0.3*sin(a)),Vector3(0.051,0.027,0.026),Color("#865231"),UP*(-a),8,5)
			b.bake(head,"Clay")
			_dots(b,0.38,0.154,0.081,0.03)
			b.smile(0.366,0.106,0.053,0.019)
		"torchwood", "gravebuster":
			var fire: bool = kind=="torchwood"
			var wood := Color("#89401e") if fire else Color("#373a40")
			var bark := Color("#ba6127") if fire else Color("#606062")
			b.lathe(O,[[0.0,0.001],[0.023,0.433],[0.214,0.334],[0.528,0.301,bark],[0.646,0.351,bark],[0.659,0.28,wood],[0.54,0.0,INK]],wood,O,40,0.96,8,0.075)
			for i in range(10):
				var a := TAU*i/10
				var d := Vector3(cos(a),0,sin(a))
				b.sprig(d*0.27+UP*0.28,d*0.362+UP*0.049,d*0.596+UP*0.029,0.114,0.016,wood)
				if i in [0,1,9]: continue
				b.sprig(d*0.369+UP*0.052,d*0.291+UP*0.334,d*0.35+UP*0.62,0.036,0.016,bark)
				if not fire:
					b.sprig(d*0.31+UP*0.46,d*0.64+UP*0.38,d*0.48+UP*0.825,0.055,0.013,wood)
					b.leaf(d*0.5+UP*0.72,d*0.65+UP*0.84,d*0.68+UP*0.74,0.072,GREEN)
			b.bake(head,"Bark")
			if fire:
				for i in range(9):
					var a := TAU*i/9
					var h := 0.35+0.104*sin(i*4.16)
					b.lathe(Vector3(cos(a)*0.18,0.567,sin(a)*0.18),[[0.0,0.02],[0.125,0.135,Color("#ff851b")],[h*0.73,0.084,GOLD,0.062],[h,0.0001,Color("#fff580"),-0.052]],Color("#ff490c"),UP*a,11)
				b.lathe(UP*0.663,[[0,0.15],[0.251,0.146],[0.457,0.056,Color("#fff36c"),-0.069],[0.612,0.001,IVORY,0.024]],Color("#ffb611"))
				b.bake(head,"Flame",false).material_override=Art.toon(Color.WHITE,{"glow":1.2,"outline":false})
			else:
				b.oval(X*0.307+UP*0.22,Vector3(0.072,0.135,0.238),INK)
				for s in [-1.0,1.0]:
					for j in range(5):
						b.oval(Vector3(0.369-abs(j-2)*0.011,0.218+s*0.075,(j-2)*0.08),Vector3(0.029,0.049,0.036),Color("#afaf92"))
			b.eyes(0.299,0.422,0.126,0.103,true)
			if fire: b.smile(0.344,0.22,0.123,-0.05)
		_:
			var rock: bool = kind=="spikerock"
			var body := Color("#646376") if rock else Color("#a16a2a")
			b.oval(UP*0.109,Vector3(0.402,0.126,0.55),body)
			for i in range(13):
				var a := TAU*i/13
				var d := Vector3(cos(a)*0.32,0,sin(a)*0.444)
				b.oval(d+UP*0.113,Vector3(0.125,0.096,0.116),body.lightened(0.12),O,10,6)
				if i!=0:
					b.lathe(d+UP*0.156,[[0,0.086],[0.057,0.077],[0.211+0.054*sin(i*2.17),0.002,IVORY,0.062]],Color("#8999bc") if rock else Color("#d2ad5f"),UP*(-a),6)
			if rock:
				for i in range(4):
					b.lathe(Vector3(-0.034,0.184,(i-1.5)*0.204),[[0,0.11],[0.134,0.071],[0.294,0.0,IVORY,0.068]],Color("#7d87a9"),O,5)
			b.bake(head,"Spurs")
			b.eyes(0.404,0.152,0.083,0.072,true)
	b.bake(head,"Expression",false)


static func _corn(b, sway, head) -> void:
	head.position.y=0.52
	for s in [-1.0,1.0]:
		for d in [-1.0,1.0]:
			var p := Vector3(d*0.344,0.193,s*0.242)
			b.lathe(p,[[-0.086,0],[-0.084,0.177],[0,0.205],[0.079,0.18],[0.083,0.01,IVORY]],Color("#cb9331"),X*PI/2,30,1,15,0.05)
			b.oval(p+Z*0.083*s,Vector3(0.129,0.129,0.029),Color("#f7dd8e"))
			b.oval(p+Z*0.111*s,Vector3(0.046,0.046,0.019),Color("#a57732"))
	b.oval(UP*0.26,Vector3(0.624,0.139,0.26),Color("#84552d"))
	b.bake(sway,"Carriage")
	b.oval(O,Vector3(0.566,0.222,0.224),GOLD)
	for j in range(9):
		var k := (j-3.5)/5.0
		var r := 0.213-0.082*pow(k,4)
		for i in range(12):
			var a := TAU*i/12
			b.oval(Vector3((j-3.18)*0.091,cos(a)*r,sin(a)*r),Vector3(0.06,0.069,0.061),Color("#ffd634") if (i+j)%3 else GOLD,X*a,8,5)
	for i in range(8):
		var a := i*TAU/8
		var ray := Vector3(0,cos(a),sin(a))
		b.leaf(-X*0.626,ray*0.519-X*0.108,X*(0.147+0.102*sin(a*3))+ray*0.269,0.164, GREEN if i%2 else DARK,ray)
	b.bake(head,"Husk")


static func _bulb(b, head, kind: String) -> void:
	match kind:
		"garlic":
			head.position.y=0.346
			b.lathe(O,[[-0.34,0.0],[-0.327,0.216],[-0.247,0.36],[-0.117,0.438,IVORY],[0.083,0.398,IVORY],[0.256,0.239,IVORY],[0.341,0.103],[0.438,0.037],[0.452,0.001]],Color("#decbad"),O,48,0.84,7,0.073)
			for s in [-1.0,1.0]:
				b.sprig(UP*0.36,Vector3(0,0.68,0.126*s),Vector3(0,0.439,0.22*s),0.03,0.004,Color("#af9b75"))
			b.bake(head,"Cloves")
			b.eyes(0.314,0.063,0.12,0.104)
			b.smile(0.384,-0.116,0.137,0.039)
			for s in [-1.0,1.0]:
				b.oval(Vector3(0.375,-0.178,0.035*s),Vector3(0.045,0.064,0.033),Color.WHITE)
		"coffeebean":
			head.position.y=0.45
			b.oval(O,Vector3(0.264,0.441,0.247),Color("#984220"),X*0.32)
			b.sprig(Vector3(0.036,-0.412,-0.129),Vector3(0.448,-0.165,-0.077),Vector3(0.1,0.39,0.128),0.022,0.012,Color("#4a241c"))
			for s in [-1.0,1.0]:
				for j in range(4):
					b.oval(Vector3(-0.061,0.19+j*0.073,s*(0.281+j*0.041)),Vector3(0.049,0.154,0.056),IVORY,X*(1.32-j*0.24)*s)
			b.bake(head,"Wings")
			b.eyes(0.229,0.115,0.128,0.121)
			b.oval(Vector3(0.263,-0.096,-0.024),Vector3(0.021,0.043,0.036),INK)
		"imitater":
			head.position.y=0.41
			b.lathe(O,[[-0.407,0.001],[-0.40,0.21],[-0.317,0.282],[-0.126,0.31],[0.238,0.241],[0.346,0.154],[0.38,0.0]],Color("#96909b"),O,28,0.84,5,0.028)
			b.oval(Vector3(-0.037,0.34,0.069),Vector3(0.252,0.096,0.286),Color("#302a3d"),X*0.36)
			b.sprig(UP*0.395,Vector3(0,0.477,0),Vector3(0,0.483,-0.068),0.025,0.022,INK)
			for i in range(11):
				var a := 2.39996*i
				b.oval(Vector3(0.244*cos(a),-0.302+0.041*i,0.292*sin(a)),Vector3.ONE*(0.018+i%3*0.006),Color("#615a69"),O,8,5)
			b.bake(head,"Beret")
			b.eyes(0.188,0.177,0.106,0.099)
			b.oval(Vector3(0.231,0.026,0),Vector3(0.019,0.041,0.043),INK)
	b.bake(head,"Face",false)
