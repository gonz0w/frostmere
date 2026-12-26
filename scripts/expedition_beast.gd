extends "res://scripts/enemy.gd"
## Territorial guardians hold their arena. Lock aim before firing so a sidestep matters.
const RANGE := 32.0 # A hostile bolt travels 39 m before expiring.
var fins: Array[Node3D] = []
var jaw: Node3D
var aim := Vector3.ZERO
var charge: MeshInstance3D
var volley := 0
var warning_ring := Node3D.new()
var glow: StandardMaterial3D

func _ready() -> void:
	super._ready()
	rig.queue_free()
	rig = Node3D.new()
	add_child(rig)
	var shape: CollisionShape3D = get_child(0)
	shape.shape.radius = 1.35
	shape.shape.height = 3.6
	shape.position.y = 1.8
	label.position.y = 4.6
	var b := preload("res://scripts/blocks.gd").new()
	b.spatial_batching = false
	var sky: bool = adventure.area=="aeralis"
	var slag: bool = adventure.area=="crucible"
	var shell := "cloth" if sky else "stone_dark" if slag else "iron"
	var edge := "gold" if sky else "iron" if slag else "snow"
	glow = b.materials.window
	adventure.world.accessibility.changed.connect(update_glow)
	update_glow()
	b.materials.window.emission = Color(adventure.spec.color)
	b.materials.window.albedo_color = Color(adventure.spec.color)
	b.materials.cloth.albedo_color = Color("433d87")
	# Overlapping dorsal plates and a vented belly.
	for i in range(16):
		var t := (i-7.5)/8.0
		var radius := sqrt(1-t*t)
		var y := (1.1 if sky else .35)+i*(.12 if sky else .2)
		b.add(shell if i%4 else edge,Vector3(0,y,.25),Vector3(3*radius,.23,3.4*radius))
		for side in [-1,1]:
			b.add("window" if i%3==0 else "coal",Vector3(side*1.5*radius,y,.15),Vector3(.12,.14,1.8*radius))
			if i>8 and not sky:
				b.add(edge,Vector3(side*(1.3-t*.45),y+.18,1.2-t),Vector3(.24,.6,.55))
	for side in [-1,1]:
		# Stacked eyebrow ridges and inset eyes.
		for i in range(5):
			b.add(edge,Vector3(side*(.26+i*.19),2.56+i*.066,-1.38+i*.1),Vector3(.35,.25,.58))
			b.add("window",Vector3(side*(.28+i*.14),2.28+i*.06,-1.59+i*.07),Vector3(.17,.17,.18))
		if not sky and not slag:
			for leg in range(4):
				for k in range(8):
					var x: float = side*(1.1+minf(k,4)*.34)
					var y: float = 1.1+k*.26 if k<4 else (8-k)*.5-.22
					b.add(shell if k%3 else edge,Vector3(x,y,-1.2+leg*.86),Vector3(.5,.59,.38))
		if slag:
			# Forge bellows, two massive haunches and a pair of smokestacks.
			for k in range(12):
				var width := 1.1 + sin(k*.26)*.65
				var at := Vector3(side*(1.7+.28*sin(k*.3)),.15+k*.26,.25)
				b.add("iron" if k%4==0 else shell,at,Vector3(width,.29,2.1))
				b.add("window" if k%2 else "coal",at+Vector3.FORWARD*1.07,Vector3(width*.65,.15,.07))
			for k in range(10):
				b.add("iron",Vector3(side*(1.25-k*.055),2.7+k*.23,.65),Vector3(.67-.045*k,.28,.68-.05*k))
				b.add("window",Vector3(side*(1.25-k*.055),2.7+k*.23,.28+k*.025),Vector3(.12,.2,.12))
	if sky:
		for segment in range(18):
			b.add("cloth",Vector3(0,1.78+sin(segment*.4)*.38,1.7+segment*.26),Vector3(.52-segment*.023,.28,.32))
			b.add("window",Vector3(0,1.94+sin(segment*.4)*.38,1.7+segment*.26),Vector3(.09,.08,.16))
	b.finish(rig)
	for side in [-1,1]:
		var fin := Node3D.new()
		fin.position = Vector3(side*1.1,1.9,0)
		rig.add_child(fin)
		fins.append(fin)
		if sky:
			for i in range(22):
				var span := (22-i)*.19
				var at := Vector3(side*i*.23,sin(i*.33)*.28,i*.11)
				b.add("cloth",at,Vector3(.26,.32,span))
				b.add("gold",at+Vector3.FORWARD*span*.5,Vector3(.26,.24,.18))
				b.add("window",at+Vector3.UP*.17,Vector3(.26,.08,span*.2))
				if i%3==0: b.add("gold",at+Vector3.BACK*span*.5,Vector3(.1,.1,.84))
		elif slag:
			for i in range(8):
				b.add("iron" if i%3 else shell,Vector3(side*.98,.84-i*.21,-1.24-i*.14),Vector3(1.2,.35,1.1))
			for i in range(3):
				b.add("window",Vector3(side*(.61+i*.34),-.61,-2.82),Vector3(.18,.62,.22))
		else:
			for k in range(10):
				var at := Vector3(side*sin(k*.35)*.94,.14*k-1,-1.55-.14*k)
				b.add(edge if k%3==0 else shell,at,Vector3(.55,.36,.39))
				b.add("window",at+Vector3(0,.02,-.2),Vector3(.28,.12,.04))
		b.finish(fin)
	jaw = Node3D.new()
	jaw.position = Vector3(0,1.48,-1.2)
	rig.add_child(jaw)
	if slag:
		for i in range(32):
			var a := TAU*i/32
			var radial := Vector3(cos(a),sin(a),0)
			b.add("iron",radial*1.08+Vector3.FORWARD*.58,Vector3(.29,.29,.52))
			b.add("window",radial*.81+Vector3.FORWARD*.53,Vector3(.23,.23,.21))
			if i%2: b.add("coal",radial*.65+Vector3.FORWARD*.74,Vector3(.24,.24,.27))
	elif sky:
		for i in range(7):
			b.add("gold",Vector3(0,.46-i*.07,-.33-i*.11),Vector3(1.4-i*.2,.17,.31))
	else:
		b.add("coal",Vector3.ZERO,Vector3(1.86,.47,1.15))
		for i in range(9):
			b.add(edge,Vector3((i-4)*.2,.29,-.54),Vector3(.14,.32 if i%2 else .5,.14))
	b.finish(jaw)
	charge = b.piece(rig,"window",Vector3(0,1.95,-1.78),Vector3(.48,.48,.48))
	charge.hide()
	add_child(warning_ring)
	if slag:
		for i in range(60):
			var a := TAU*i/60
			b.add("window",Vector3(cos(a)*5.2,.12,sin(a)*5.2),Vector3(.37,.14,.37))
		b.finish(warning_ring)
	warning_ring.hide()
	if dead: _show_corpse()

func in_range() -> bool:
	return adventure.on_route() and global_position.distance_to(adventure.world.player.global_position)<=RANGE

func receive_damage(amount: float, source: Node = null, effect: String = "", skill: String = "", critical: bool = false) -> void:
	if not adventure.can_damage_enemy(enemy_id): return
	if not in_range():
		adventure.feedback = "Move closer to the guardian to pierce its guard."
		adventure.feedback_time = 1.5
		return
	super.receive_damage(amount,source,effect,skill,critical)

func update_glow() -> void:
	glow.emission_enabled = not adventure.world.accessibility.reduced_flashes

func _physics_process(delta: float) -> void:
	if dead or not adventure.can_damage_enemy(enemy_id) or adventure.world.player.paused or execution_locked: return
	var p: CharacterBody3D = adventure.world.player
	var offset := p.global_position-global_position
	var muzzle := global_position+Vector3.UP*2
	var clear: bool = in_range() and adventure.line_clear(muzzle,p.global_position+Vector3.UP,self,p)
	stagger_time = maxf(0,stagger_time-delta)
	cooldown = maxf(0,cooldown-delta)
	if not clear or stagger_time>0:
		windup = 0
	elif windup>0:
		windup = maxf(0,windup-delta)
		if windup<=0:
			strike(muzzle,p)
			cooldown = 2.6 if health>maximum_health*.5 else 1.8
			volley += 1
	else:
		rotation.y = atan2(-offset.x,-offset.z)
		if cooldown<=0:
			aim = (p.global_position+Vector3.UP-muzzle).normalized()
			windup = 1.35
			adventure.feedback = warning()
			adventure.feedback_time = windup
			adventure.world.audio.sfx("block")
	var motion: float = adventure.world.accessibility.motion_factor()
	phase += delta*2
	for i in range(fins.size()):
		fins[i].rotation.z = (-1 if i==0 else 1)*(.13*sin(phase)*motion+(.36 if windup>0 else 0.0))
	jaw.rotation.x = -.6 if windup>0 else .04*sin(phase)*motion
	warning_ring.visible = adventure.area=="crucible" and volley%2==1 and windup>0
	charge.visible = windup>0 and not warning_ring.visible
	charge.scale = Vector3.ONE*(1+(1.35-windup)*motion) if glow.emission_enabled else Vector3.ONE
	_update_label()
	if windup>0: label.text = warning()

func warning() -> String:
	match adventure.area:
		"threshold": return "Pressure jet · sidestep"
		"aeralis": return "Star fan · weave between rays"
	return "Slag wave · back away" if volley%2 else "Cinder spray · sidestep"

func strike(muzzle: Vector3, p: CharacterBody3D) -> void:
	if adventure.area=="crucible" and volley%2:
		if global_position.distance_to(p.global_position)<5.2:
			p.receive_damage(42,global_position,self)
		adventure.world.audio.sfx("hit")
		return
	var fan := 2 if adventure.area=="aeralis" else 1 if adventure.area=="crucible" else 0
	for i in range(-fan,fan+1):
		adventure.world.adventure.fire(muzzle,aim.rotated(Vector3.UP,i*.23),32 if fan==0 else 18,
				true,self,true,Color(adventure.spec.color))

func finisher_surface() -> String:
	return {"threshold":"alien","aeralis":"crystal","crucible":"furnace"}[adventure.area]

func update_execution_pose() -> void:
	var t := execution_weight()
	if not execution_locked: return
	warning_ring.hide()
	charge.hide()
	brace(1.27,t)
	match adventure.area:
		"threshold": # Snap both pincers shut before losing pressure.
			rig.rotation.x = .21*t
			jaw.rotation.x = -.85*t
			fins[0].rotation = Vector3(.37*t,-.58*t,0)
			fins[1].rotation = Vector3(.37*t,.58*t,0)
		"aeralis":
			rig.rotation.z = .41*t
			jaw.rotation.x = .38*t
			fins[0].rotation.z = -1.15*t
			fins[1].rotation.z = .46*t
		"crucible": # Jam the intake and lift one piston after the other.
			rig.rotation.x = .17*t
			jaw.rotation.z = 1.34*t
			fins[0].rotation.x = .87*t
			fins[1].rotation.x = .87*t*t

func _show_corpse() -> void:
	super._show_corpse()
	if not is_instance_valid(charge): return
	health = 0
	warning_ring.hide()
	charge.hide()
	match adventure.area:
		"threshold":
			rig.transform = Transform3D(Basis.from_scale(Vector3(1,.51,1)),Vector3.ZERO)
			jaw.basis = Basis.from_euler(Vector3(-.94,0,0))
			fins[0].basis = Basis.from_euler(Vector3(-.18,.52,0))
			fins[1].basis = Basis.from_euler(Vector3(-.23,-.37,0))
		"aeralis":
			rig.transform = Transform3D(Basis(Vector3.BACK,.07),Vector3.DOWN*1.04)
			jaw.basis = Basis.from_euler(Vector3(-.34,0,0))
			fins[0].basis = Basis.from_euler(Vector3(0,.42,-.38))
			fins[1].basis = Basis.from_euler(Vector3(0,-.26,-.12))
		"crucible":
			rig.transform = Transform3D(Basis(Vector3.RIGHT,-.13).scaled(Vector3(1,.62,1)),Vector3.ZERO)
			jaw.basis = Basis.from_euler(Vector3(-.3,0,1.89))
			fins[0].basis = Basis.from_euler(Vector3(-.23,0,.22))
			fins[1].basis = Basis.from_euler(Vector3(-.28,0,-.31))

func defeat_duration() -> float:
	if adventure.world.accessibility.reduced_motion: return .08
	return {"threshold":.69,"aeralis":.92,"crucible":.54}[adventure.area]
