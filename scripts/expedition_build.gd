extends RefCounted
const Blocks = preload("res://scripts/blocks.gd")
var b := Blocks.new()
var q: Node3D
var wall: String
var trim: String

func build(chapter: Node3D) -> void:
	q = chapter
	wall = "stone" if q.area=="aeralis" else "coal" if q.area=="crucible" else "iron"
	trim = "gold" if q.area=="aeralis" else "iron" if q.area=="crucible" else "stone_dark"
	b.materials.window.albedo_color = Color(q.spec.color)
	b.materials.window.emission = Color(q.spec.color)
	b.materials.window.emission_energy_multiplier = .8
	if q.area=="threshold": cold_hold()
	else: terraces()
	preload("res://scripts/overlook_build.gd").new().build(self)
	for id in q.spec.points:
		var at: Vector3 = q.spec.points[id]
		if id=="boss": continue
		if id=="keeper":
			if q.area!="threshold": keeper(at)
			continue
		var cache: bool = id.begins_with("cache")
		box(at+Vector3.UP*.48,Vector3(1.45,.96,1),wall)
		for side in [-1,1]:
			b.add(trim,at+Vector3(.54*side,.52,0),Vector3(.1,1.04,1.07))
			for row in range(4):
				b.add(trim,at+Vector3(0,.15+row*.2,.51*side),Vector3(.8,.08,.08))
		if not cache:
			for i in range(16):
				var angle := TAU*i/16
				b.add(trim,at+Vector3(cos(angle)*.55,1.32+sin(angle)*.55,0),Vector3(.18,.18,.18))
		q.lamps[id] = b.piece(q,"window",at+Vector3.UP*(1.04 if cache else 1.32),Vector3(.8,.1,.8) if cache else Vector3(.4,.4,.4))
		q.markers[id] = sign_at(at+Vector3.UP*2.45,"Supplies" if cache else ("I  " if id=="first" else "II  ")+q.spec.control.capitalize())
	q.world.block_count += b.finish(q)

func box(at: Vector3,size: Vector3,key: String) -> void:
	b.add(key,at,size)
	q.world.realms._add_collision(q,at,size)

func sign_at(at: Vector3,text: String) -> Label3D:
	var sign := Label3D.new()
	sign.text = text
	sign.position = at
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.pixel_size = .0035
	sign.font_size = 26
	sign.visibility_range_begin = 3
	sign.visibility_range_end = 19
	sign.outline_size = 6
	q.add_child(sign)
	return sign

func keeper(at: Vector3) -> void:
	var model := preload("res://scripts/character_state.gd").new()
	model.origin_id = "grove_elf" if q.area=="aeralis" else "orckin"
	for slot in ["head","chest","hands","legs","feet"]:
		model.equip(model.add_item(("aether_" if q.area=="aeralis" else "cinder_")+slot),slot)
	model.unequip("main_hand")
	model.unequip("off_hand")
	var npc := preload("res://scripts/character_visual.gd").new()
	npc.position = at
	q.add_child(npc)
	npc.build(model)
	sign_at(at+Vector3.UP*2.4,q.spec.keeper+" · "+q.world.atlas.quests[q.spec.id].name)

func cold_hold() -> void:
	box(Vector3(32,-.5,-17),Vector3(24,1,46),"stone_dark")
	box(Vector3(32,7.8,-17),Vector3(24,.4,46),wall)
	box(Vector3(44,3.8,-26.5),Vector3(.5,7.6,27),wall)
	box(Vector3(44,3.8,-1.5),Vector3(.5,7.6,15),wall)
	box(Vector3(44,6,-11),Vector3(.5,3.2,4),trim)
	for z in [6,-40]: box(Vector3(32,3.8,z),Vector3(24,7.6,.5),wall)
	for z in [-8,-23]:
		for x in [24.5,39.5]: box(Vector3(x,3.8,z),Vector3(9,7.6,.5),wall)
		box(Vector3(32,6,z),Vector3(6,3.2,.5),trim)
		for i in range(15): b.add("window",Vector3(29.2+i*.4,4.3,z),Vector3(.24,.12,.6))
	# Recessed service panels and fan housings on the solid bulkheads.
	for z in [-39.7,-22.7,-7.7]:
		for side in [-1,1]:
			var center := Vector3(32+side*7,4.8,z)
			for k in range(32):
				var angle := TAU*k/32
				var radial := Vector3(cos(angle),sin(angle),0)
				b.add(trim,center+radial*1.95,Vector3(.45,.45,.26))
				if k%4==0:
					for j in range(6):
						b.add("iron",center+radial*(.4+.26*j)+Vector3.BACK*.18,Vector3(.31,.31,.21))
			b.add("window",center+Vector3.BACK*.28,Vector3(.54,.54,.2))
			for row in range(5):
				b.add(trim,Vector3(32+side*7.5,.48+.36*row,z),Vector3(8,.21,.19))
	for x in [28,36]:
		b.add(trim,Vector3(x,6.7,-17),Vector3(.7,.62,45))
		for row in range(22):
			b.add("window",Vector3(x,6.36,4-row*2),Vector3(.42,.12,1.35))
	for z in [2,-35]:
		sign_at(Vector3(19,3,z),"COLD HOLD")
		for side in [-1,1]:
			for i in range(9):
				b.add("window",Vector3(19.9,.25+i*.45,z+side*2),Vector3(.6,.16,.21))
	for i in range(46):
		for x in range(12):
			b.add(wall,Vector3(21+2*x,.012,5.5-i),Vector3(1.95,.024,.94))
		for x in [30,34]:
			b.add("window",Vector3(x,.035,5.5-i),Vector3(.09,.025,.76))
	for index in range(3):
		var z: float = [-1,-15,-32][index]
		sign_at(Vector3(32,3.6,z+4),q.spec.rooms[index])
		var light := OmniLight3D.new()
		light.position=Vector3(32,5,z)
		light.light_color=Color(q.spec.color)
		light.omni_range=15
		light.light_energy=1.1
		q.add_child(light)
		for side in [-1,1]:
			var x: float = 32+side*9.5
			for row in range(3):
				b.add(trim,Vector3(x+side*row*.48,7,z),Vector3(.39,.39,14))
			if index==0:
				for row in range(7):
					b.add("window",Vector3(x,2+row*.45,z-2),Vector3(.2,.1,4))
			elif index==1:
				for k in range(3):
					if side==1 and k==2: continue # Crew stair
					var at := Vector3(x,0,z-4+k*4)
					box(at+Vector3.UP*1.9,Vector3(1.8,3.8,2),trim)
					for tier in range(11):
						b.add("window" if tier%4==0 else "iron",at+Vector3(-side, .24+tier*.33,0),Vector3(.3,.24,1.55))
					for tooth in range(5):
						b.add("snow",at+Vector3(-side*1.15,2.8-tooth*.24,-.5+tooth*.18),Vector3(.25,.54,.12))
			else:
				var at := Vector3(x,0,z+2)
				box(at+Vector3.UP*3.5,Vector3(2.4,7,3),wall)
				for tier in range(16):
					b.add("window" if tier%5==0 else trim,at+Vector3.UP*(.2+tier*.42),Vector3(2.65,.16,3.3))

func bridge(at: Vector3,along_x: bool,length: float) -> void:
	var axis := Vector3.RIGHT if along_x else Vector3.BACK
	var across := Vector3.BACK if along_x else Vector3.RIGHT
	box(at-Vector3.UP*.24,axis*length+across*4.6+Vector3.UP*.48,trim)
	for side in [-1,1]:
		var rail: Vector3 = at+across*side*2.25
		box(rail+Vector3.UP*.58,axis*length+across*.18+Vector3.UP*1.16,wall)
		for i in range(int(length)):
			var point: Vector3 = rail+axis*(i+.5-length/2)
			b.add("window",point+Vector3.UP*1.17,axis*.84+across*.21+Vector3.UP*.06)
			b.add(trim,point+Vector3.UP*.55,Vector3(.28,1.23,.28))

func terraces() -> void:
	var sky: bool = q.area=="aeralis"
	var side := -1 if sky else 1
	bridge(Vector3(side*6,0,26),false,10)
	bridge(Vector3(-side*5.5,0,37),true,9)
	bridge(Vector3(-side*17,0,49),false,11)
	for index in range(3):
		var center: Vector3 = [Vector3(side*6,0,37),Vector3(-side*17,0,37),Vector3(-side*17,0,64)][index]
		var radius := 7 if index<2 else 10
		box(center-Vector3.UP*.6,Vector3(radius*2,1.2,radius*2),wall)
		for x in range(-radius,radius):
			for z in range(-radius,radius):
				var rim: bool = absf(x+.5)>radius-1 or absf(z+.5)>radius-1
				b.add(trim if rim or (x+z)%7==0 else wall,center+Vector3(x+.5,.018,z+.5),Vector3(.965,.036,.965))
		inlay(center,radius,sky)
		if index==2: vault(center,sky)
		sign_at(center+Vector3(0,3,-radius+1),q.spec.rooms[index])
		for sx in [-1,1]:
			for sz in [-1,1]:
				var corner := center+Vector3(sx*(radius-1),0,sz*(radius-1))
				var height := 3.0 + index*2
				box(corner+Vector3.UP*height/2,Vector3(.85,height,.85),wall)
				for ring in range(5):
					b.add(trim,corner+Vector3.UP*(height-ring*.18),Vector3(1.4-ring*.12,.12,1.4-ring*.12))
				if sky:
					for i in range(9):
						var width := .9-absf(i-4)*.16
						b.add("window",corner+Vector3.UP*(height+.3+i*.2),Vector3(width,.21,width))
				else:
					for i in range(22):
						b.add("iron",corner+Vector3.UP*(height+i*.45),Vector3(.55 if i%2 else .17,.58,.17 if i%2 else .55))
					for i in range(6): b.add("window",corner+Vector3(.43*sx,1+i*.4,0),Vector3(.1,.24,.31))
		if sky:
			for tier in range(9):
				b.add("stone_dark",center-Vector3.UP*(1.5+tier*.68),Vector3(radius*2-tier*1.45,.7,radius*2-tier*1.45))
			# Suspended brass orrery, seed lenses and a graduated meridian.
			for ring in range(index+1):
				for i in range(48):
					var angle := TAU*i/48
					var offset := Vector3(cos(angle)*5,sin(angle)*1.4,sin(angle)*5).rotated(Vector3.UP,ring*1.9)
					b.add("window" if i%6==0 else "gold",center+offset+Vector3.UP*(6+ring),Vector3(.24,.24,.71),-angle+ring*1.9)
			if index==1:
				# Flank the 4.6 m bridge, leaving a clear lane past the west cache.
				for x in [-3.1,3.4,4.6]:
					var at := center+Vector3(x,0,5.7)
					q.world.realms._add_collision(q,at+Vector3.UP*.65,Vector3(.54,1.3,.54))
					for j in range(6): b.add("window" if j==5 else "cloth",at+Vector3.UP*(.22*j+.1),Vector3(.66-.08*j,.24,.66-.08*j))
		else:
			for i in range(6):
				b.add("coal",center-Vector3.UP*(1.4+i*.6),Vector3(radius*2-i,.62,radius*2-i))
			for i in range(12):
				for edge in [-1,1]:
					b.add("window",center+Vector3(edge*(radius-.35),.05,(i-5.5)*radius/6),Vector3(.14,.05,.68))
			if index==1:
				for i in range(5):
					b.add("iron",center+Vector3(-5+i*2.5,5,0),Vector3(.45,.45,14))
					for j in range(9): b.add("window",center+Vector3(-5+i*2.5,4.8,-6+j*1.5),Vector3(.5,.13,.5))

# Flush floor markings and high spans stay outside the player capsule.
func inlay(center: Vector3,radius: int,sky: bool) -> void:
	for i in range(96):
		var a := TAU*i/96
		var d := Vector3(cos(a),0,sin(a))
		var point := center + d*(radius-2) + Vector3.UP*.05
		b.add("window" if i%3==0 else trim,point,Vector3(.23,.03,.23))
		if i%12==0:
			for k in range(1,8):
				b.add("gold" if sky else "iron",point-d*k*.29,Vector3(.3,.028,.3))
			b.add("window",point-d*2.4,Vector3(.49,.06,.49))

func vault(center: Vector3,sky: bool) -> void:
	for side in [-1,1]:
		for i in range(19):
			var at := center+Vector3(side*(9-i*.5),7+sin(PI*i/36)*4,9)
			b.add(trim,at,Vector3(.62,1,.9))
			b.add("window",at+Vector3(0,-.25,-.46),Vector3(.45,.16,.12))
			if sky:
				if i%3==0:
					b.add("gold",at-Vector3.UP*1.35,Vector3(.08,2,.08))
					b.add("window",at-Vector3.UP*2.4,Vector3(.41,.41,.41))
			else:
				b.add(wall,at+Vector3(0,.66,-9),Vector3(.6,.55,18))
				for z in [-7,0,7]:
					b.add(trim,at+Vector3(0,0,z-9),Vector3(.6,.64,.75))
	if sky:
		for i in range(64):
			var a := TAU*i/64
			var at := center+Vector3(5*cos(a),6+5*sin(a),12)
			b.add("gold" if i%4 else "window",at,Vector3(.51,.51,.5))
