extends RefCounted
## Pivot at each joint, batch cuboids by material within moving parts.
var b := preload("res://scripts/blocks.gd").new()
var actor: CharacterBody3D

func joint(at: Vector3) -> Node3D:
	var part := Node3D.new()
	part.position = at
	actor.rig.add_child(part)
	actor.limbs.append(part)
	return part

func build(e: CharacterBody3D) -> void:
	actor=e
	b.spatial_batching=false
	e.head=Node3D.new()
	e.rig.add_child(e.head)
	e.target_ring=Node3D.new()
	e.target_ring.top_level=true
	e.add_child(e.target_ring)
	e.target_ring.hide()
	match e.species:
		"hart": hart()
		"scarab": scarab()
		"shrike": shrike()

func hart() -> void:
	# Stone-plated elk with a lichen mantle, branch antlers and hanging brass bells.
	for i in range(16):
		var t := float(i)/15
		var radius := sin(PI*t)*.62+.86
		b.add("timber",Vector3(0,2.02+t*.29,1.38-t*2.88),Vector3(radius,radius,.24))
		b.add("stone_dark" if i%4 else "gold",Vector3(0,2.45+t*.3,1.38-t*2.88),Vector3(radius+.18,.44,.23))
		for side in [-1,1]:
			b.add("pine_light" if i%3 else "pine",Vector3(side*radius*.53,2.32+t*.25,1.38-t*2.88),Vector3(.19,.43+.12*(i%4),.24))
	for row in range(8):
		b.add("timber",Vector3(0,2.3+row*.15,-1.07-row*.06),Vector3(1.18-.06*row,.28,1.08))
		b.add("fur",Vector3(0,2.28+row*.15,-1.66-row*.06),Vector3(.72,.21,.24))
	b.finish(actor.rig)
	for end in [-1,1]:
		for side in [-1,1]:
			var leg := joint(Vector3(side*.49,1.86,end*.98))
			for j in range(10):
				var width := .5-j*.029
				b.add("gold" if j==6 else "timber",Vector3(0,-j*.17,end*.14*sin(j*.32)),Vector3(width,.23,width))
			b.add("coal",Vector3(0,-1.68,-.07),Vector3(.37,.33,.5))
			b.finish(leg)
	actor.head.position=Vector3(0,3.4,-1.55)
	for row in range(7):
		b.add("stone" if row<5 else "coal",Vector3(0,-row*.064,-row*.17),Vector3(1.04-row*.075,.78-row*.047,.29))
	for side in [-1,1]:
		b.add("window",Vector3(side*.384,.03,-.63),Vector3(.18,.16,.16))
		for i in range(13):
			var at := Vector3(side*(.36+i*.153),.22+i*.065+pow(i*.063,3),.04+i*.073)
			b.add("fur",at,Vector3(.24,.24,.25))
			if i in [2,5,8,11]:
				for j in range(5):
					b.add("gold" if j==4 else "snow",at+Vector3(side*.045*j,.15*j,-.08*j),Vector3(.19-j*.025,.19,.2-j*.026))
			if i in [6,10]:
				b.add("gold",at-Vector3.UP*.36,Vector3(.045,.6,.045))
				b.add("window",at-Vector3.UP*.7,Vector3(.15,.24,.15))
	b.finish(actor.head)

func scarab() -> void:
	for i in range(13):
		var r := sqrt(1.0-pow((i-6)*.15,2))
		b.add("coal",Vector3(0,.7,.16+(i-6)*.17),Vector3(1.65*r,.77*r,.22))
		for side in [-1,1]:
			b.add("iron" if i%4==0 else "pine",Vector3(side*r*.44,.67+r*.29,.16+(i-6)*.17),Vector3(.81*r,.65*r,.22))
			b.add("gold",Vector3(side*r*.13,.71+r*.6,.16+(i-6)*.17),Vector3(.1,.09,.2))
	b.finish(actor.rig)
	for j in range(3):
		for side in [-1,1]:
			var leg := joint(Vector3(side*.58,.6,(j-1)*.61))
			for i in range(7):
				b.add("iron" if i==3 else "coal",Vector3(side*i*.115,.22*sin(i*.74)-i*.05,0),Vector3(.19,.23,.2))
			b.finish(leg)
	for side in [-1,1]:
		var claw := joint(Vector3(side*.54,.61,-.71))
		for i in range(9):
			b.add("gold" if i>6 else "iron",Vector3(side*sin(i*.52)*.31,-i*.022,-i*.138),Vector3(.34-i*.023,.38-i*.025,.21))
		b.finish(claw)
	actor.head.position=Vector3(0,.72,-.93)
	b.add("stone_dark",Vector3.ZERO,Vector3(.88,.65,.62))
	for i in range(4): b.add("window",Vector3((i-1.5)*.19,.06,-.32),Vector3(.115,.1,.09))
	for j in range(6): b.add("gold",Vector3(0,.18+j*.1,-.22-j*.06),Vector3(.25-.03*j,.15,.14))
	b.finish(actor.head)

func shrike() -> void:
	b.materials.cloth.albedo_color=Color("136476")
	for row in range(10):
		var size := .38+sin(row*.34)*.38
		b.add("cloth",Vector3(0,1.47-row*.04,row*.18-.46),Vector3(size,size,.24))
		b.add("snow",Vector3(0,1.35-row*.04,row*.18-.46),Vector3(size*.8,size,.24))
	for side in [-1,1]:
		for i in range(6):
			b.add("gold",Vector3(.21*side,.91-i*.043,.05-.082*i),Vector3(.11,.16,.13))
	b.finish(actor.rig)
	for side in [-1,1]:
		var wing := joint(Vector3(.29*side,1.56,0))
		for i in range(14):
			var at := Vector3(i*side*.14,sin(i*.28)*.32,i*.05)
			b.add("cloth",at,Vector3(.19,.19,1.1-i*.04))
			b.add("gold",at+Vector3.FORWARD*(.53-i*.02),Vector3(.17,.14,.11))
			b.add("snow" if i%3 else "coal",at+Vector3.BACK*(.55-i*.01),Vector3(.11,.085,1.1-i*.032))
		b.finish(wing)
	actor.head.position=Vector3(0,1.67,-.52)
	b.add("snow",Vector3.ZERO,Vector3(.64,.58,.59))
	for side in [-1,1]:
		b.add("coal",Vector3(side*.27,0,-.22),Vector3(.23,.2,.31))
		b.add("window",Vector3(side*.252,.01,-.39),Vector3(.085,.09,.05))
		for i in range(6): b.add("cloth",Vector3(side*(.18+i*.025),.26+i*.05,.14+i*.09),Vector3(.12,.13,.17))
	for j in range(6):
		b.add("gold",Vector3(0,-.07-j*j*.008,-.28-j*.08),Vector3(.33-j*.047,.15,.115))
	b.finish(actor.head)
	for i in range(30):
		var a := TAU*i/30
		var offset := Vector3(cos(a)*1.3,0,sin(a)*1.3)
		var size := Vector3(.19,.13,.19)
		actor.rim_parts.append(Transform3D(Basis.from_scale(size),offset))
		b.add("window",offset,size)
	b.finish(actor.target_ring)
