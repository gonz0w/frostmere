extends RefCounted
## Local x runs up the stairs. All dimensions are in metres from the terrace edge.
var shell: RefCounted
var b: RefCounted
var origin: Vector3
var side: int
var wall: String
var trim: String

func at(x: float,y: float,z: float) -> Vector3:
	return origin+Vector3(side*x,y,z)

func solid(key: String,x: float,y: float,z: float,w: float,h: float,d: float) -> void:
	shell.box(at(x,y,z),Vector3(w,h,d),key)

func detail(key: String,x: float,y: float,z: float,w: float,h: float,d: float) -> void:
	b.add(key,at(x,y,z),Vector3(w,h,d))

func build(builder: RefCounted) -> void:
	shell = builder
	b = shell.b
	wall = shell.wall
	trim = shell.trim
	var area: String = shell.q.area
	side = -1 if area=="crucible" else 1
	origin = Vector3(44,0,-11) if area=="threshold" else Vector3(side*24,0,37)
	preload("res://scripts/tread_ramp.gd").build(shell.q,b,at(6,2,0),Vector3.LEFT*side,4,6,2,15,trim)
	for edge in [-2,2]:
		for step in range(6):
			var height := (step+.5)/3.0
			solid(wall,step+.5,height+.36,edge,1,1.63,.24)
			detail(trim,step+.5,height+1.21,edge,1,.09,.33)
			detail("window",step+.5,height+1.06,edge,.74,.08,.27)
	solid(wall,11,1.6,0,10,.8,10)
	# One projecting bay, with the workbench on its long wall.
	solid(wall,12,1.6,-5.85,6,.8,1.7)
	for span in [[7.5,3],[15.5,1]]:
		solid(wall,span[0],2.7,-4.87,span[1],1.4,.26)
	for x in [9,15]: solid(wall,x,2.7,-5.85,.26,1.4,1.7)
	solid(wall,12,2.7,-6.57,6,1.4,.26)
	solid(wall,11,2.7,4.87,10,1.4,.26)
	solid(wall,15.87,2.7,0,.26,1.4,10)
	for z in [-3.5,3.5]:
		solid(wall,6.13,2.7,z,.26,1.4,3)
		for x in [6.35,15.65]:
			solid(trim,x,4.65,z,.52,5.3,.52)
			for y in [2.15,3.3,6.65,7]:
				detail("gold" if area=="aeralis" else wall,x,y,z,.72,.15,.72)
	for i in range(10):
		for j in range(10):
			detail(trim if j in [3,6] else wall,6.5+i,2.014,j-4.5,.97,.028,.97)
	# Mark a used place at the desk with loose folios, a cup and a stool.
	solid("wood",12,2.59,-5.68,4,1.18,1.07)
	solid("timber",12.8,2.32,-4.45,.7,.64,.7)
	for i in range(6):
		detail("snow",10.68+.09*(i%2),3.21+i*.044,-5.6,.78,.046,.54)
	for i in range(3): detail("leather",13.3,3.27+i*.16,-5.7,.7,.16,.75)
	detail(trim,12,3.36,-5.6,.28,.36,.28)
	var lamp := OmniLight3D.new()
	lamp.position = at(11,5,0)
	lamp.light_color = Color(shell.q.spec.color)
	lamp.light_energy = 1.25
	lamp.omni_range = 9
	shell.q.add_child(lamp)
	match area:
		"threshold": crew_quarters()
		"aeralis": star_loft()
		"crucible": tally_house()

func crew_quarters() -> void:
	shell.sign_at(at(.1,3.5,0),"Night shift · Berths 7–8")
	for z in [-2,2]:
		solid(wall,3,4,z,6,8,.24)
		for x in [1,3,5]:
			detail(trim,x,4,z*.94,.26,6,.18)
			detail("window",x,3.4+x/3.0,z*.9,.12,1.26,.1)
	solid(wall,3,7.8,0,6,.4,4)
	solid(wall,11,7.8,-.85,10,.4,11.7)
	for z in [-3.5,3.5]: solid(wall,6.13,5.5,z,.26,4.2,3)
	solid(wall,11,5.5,4.87,10,4.2,.26)
	solid(wall,12,5.5,-6.57,6,4.2,.26)
	for x in [9,15]: solid(wall,x,5.5,-5.85,.26,4.2,1.7)
	for span in [[7.5,3],[15.5,1]]: solid(wall,span[0],5.5,-4.87,span[1],4.2,.26)
	solid(wall,15.87,5.5,0,.26,4.2,10)
	# A shuttered display of the station's survey, with an eclipsed planet.
	detail("coal",15.69,5,0,.16,3.22,6)
	for i in range(42):
		detail("window",15.58,5+sin(i*7.4)*1.4,cos(i*3.2)*2.85,.08,.055,.055)
	for i in range(-8,9):
		var half := sqrt(76-i*i)*.14
		detail("cloth",15.48,4.95+i*.14,.66,.11,.14,2*half)
		detail("window",15.41,4.95+i*.14,.66-half,.08,.14,.14)
	for x in [7,10,13]:
		detail(trim,x,7.32,0,.6,.55,9.8)
		detail("window",x,7,0,.34,.12,3)
	# Recessed double berth, one made up and one still in use.
	solid(trim,10.4,3.52,3.8,4,3.04,1.8)
	for y in [2.4,4]:
		detail("coal",10.4,y+.46,2.87,3.6,1.25,.12)
		detail("snow",10.4,y,2.72,3.54,.24,.24)
		detail("cloth",10,y+.22,2.7,2.48,.23,.3)
		detail("snow",11.76,y+.21,2.7,.67,.27,.32)
		for i in range(4):
			detail("fur",9.2+.4*i,y+.23,2.52,.09,.23,.05)
	for i in range(7): detail("iron",8.76,2.17+i*.39,2.53,.64,.09,.13)
	for x in [8.43,9.09]: detail(trim,x,3.45,2.61,.1,2.9,.14)

func star_loft() -> void:
	shell.sign_at(at(5.8,5.35,0),"The Navigator’s Loft")
	# Unequal eaves on a stepped canopy, open above the sighting instrument.
	for i in range(16):
		var height := 7.16+minf(i*.32,(15-i)*.19)
		detail("gold" if i%5==0 else "cloth",9.2,height,-6.55+i*.79,7.2,.36,.84)
		for j in range(2):
			detail("gold",5.62,height-.19*j,-6.55+i*.79,.17,.22,.83)
	solid(trim,6.32,6.75,0,.46,.48,9.8)
	for x in [6.36,15.65]:
		for z in [-3.5,3.5]:
			for i in range(12):
				var width := .18+minf(i,11-i)*.12
				detail("window",x,7.35+i*.16,z,width,.17,width)
	for i in range(8):
		detail("stone_dark",11,.93-.55*i,0,9.5-i,.56,9.5-i)
	# Sighting instrument on a stepped plinth. Two meridians and a lens.
	solid("stone",14.16,2.67,.45,1.65,1.34,1.65)
	for i in range(9):
		var width := 1.86-i*.14
		detail("gold" if i%3==0 else "stone",14.16,3.3+i*.095,.45,width,.1,width)
	for i in range(48):
		var a := TAU*i/48
		detail("gold",14.16,5.14+1.32*sin(a),.45+1.32*cos(a),.16,.2,.2)
		detail("window" if i%6==0 else "gold",14.16+1.1*sin(a),5.14+.49*cos(a),.45+cos(a),.18,.16,.16)
	for i in range(14):
		var width := .34+i*.035
		detail("gold" if i%4==0 else "cloth",13+i*.17,4.72+i*.075,.45,.21,width,width)
	detail("window",12.88,4.72,.45,.11,.29,.29)
	for x in [8,10,12]:
		solid("timber",x,2.27,3.97,1.94,.54,1.14)
		detail("cloth",x,2.65,3.97,1.75,.22,1)
		detail("gold",x,2.65,3.97,.18,.25,1.06)

func tally_house() -> void:
	shell.sign_at(at(5.8,5.25,0),"Ash Tithe · Weigh House")
	for x in [7,11,15]:
		solid(trim,x,6.95,0,.6,.58,10.6)
		for z in [-4.5,4.5]:
			for i in range(14):
				detail(trim,x,7+i*.49,z,.56 if i%2 else .15,.65,.15 if i%2 else .56)
	for i in range(13):
		detail("coal",11,7.46+i*.09,-6.43+i*.61,10.5,.35,.66)
		detail("iron",5.69,7.46+i*.09,-6.43+i*.61,.19,.52,.65)
	for z in [-3.5,3.5]:
		for i in range(7):
			detail("iron",6.1,6.62-i*.28,z*(.58+i*.061),.55,.35,.51)
	for i in range(7): detail("coal",11,.9-i*.6,0,9-i,.66,9-i)
	# Slag grate, lined crucibles and a suspended balance.
	solid("stone_dark",14.78,4.31,-.76,2,4.62,4.21)
	for i in range(12):
		detail("iron",14.78,2.28+i*.38,-.76,2.13,.13,4.32)
		detail("window",13.64,2.49+i*.19,-.76,.16,.19,2.6-absf(i-6)*.17)
	for i in range(6): detail("coal",13.51,3.6,-1.86+i*.44,.22,2.4,.16)
	for x in [8,10]:
		solid("iron",x,2.55,4,1.46,1.1,1.46)
		detail("window",x,3.12,4,1.2,.08,1.2)
		for i in range(4): detail("coal",x,2.2+i*.25,4,1.55,.08,1.55)
	solid("iron",12.8,3.38,3.48,.27,2.76,.27)
	detail("gold",12.8,4.76,3.48,2.92,.14,.19)
	for x in [11.61,13.99]:
		detail("gold",x,4.18,3.48,.07,1.16,.07)
		detail("gold",x,3.59,3.48,.96,.14,.96)
		for i in range(4): detail("coal",x,3.71+i*.12,3.48,.69-i*.13,.13,.69-i*.13)
