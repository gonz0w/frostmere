extends "res://scripts/enemy.gd"
## Short-range territorial creatures. Only the rig moves during the strike.
var species: String
var stats: Dictionary
var head: Node3D
var limbs: Array[Node3D] = []
var aim := Vector3.ZERO
var impact := Vector3.ZERO
var recoil := 0.0
var target_ring: Node3D

func _ready() -> void:
	stats = preload("res://scripts/habitats.gd").TYPES[species]
	title = stats.name
	health_override = stats.hp
	if species=="hart": role="boss"
	super._ready()
	rig.queue_free()
	rig = Node3D.new()
	add_child(rig)
	var shape: CollisionShape3D = get_child(0)
	shape.shape.radius = .89 if species=="hart" else .55
	shape.shape.height = 3.5 if species=="hart" else 1.95 if species=="shrike" else 1.34
	shape.position.y = shape.shape.height/2
	label.position.y = 5.7 if species=="hart" else 2.85 if species=="shrike" else 1.9
	preload("res://scripts/habitat_rig.gd").new().build(self)
	if dead: _show_corpse()

func threatens_player() -> bool:
	var at: Vector3 = adventure.world.player.position
	if dead or not adventure.inside or adventure.town_safe(at): return false
	if species=="shrike" and (at.x<21 or at.z>13): return false
	return home.distance_to(at)<10 and global_position.distance_to(at)<11

func _physics_process(delta: float) -> void:
	var active: bool = adventure.inside
	if visible!=active: visible=active
	var layer := 4 if active and not dead else 0
	if collision_layer!=layer: collision_layer=layer
	if dead: return
	var p: CharacterBody3D = adventure.world.player
	if not visible or p.paused or execution_locked:
		cancel_warning()
		_update_label()
		return
	cooldown = maxf(0,cooldown-delta)
	stagger_time = maxf(0,stagger_time-delta)
	recoil = maxf(0,recoil-delta)
	var offset := (p.position-global_position).slide(Vector3.UP)
	var movement := Vector3.ZERO
	if stagger_time>0 or not threatens_player() or not adventure.line_clear(global_position+Vector3.UP,p.position+Vector3.UP,self,p):
		cancel_warning()
		if stagger_time<=0 and global_position.distance_to(home)>.6:
			movement = (home-global_position).slide(Vector3.UP).normalized()*2
	elif windup>0:
		windup = maxf(0,windup-delta)
		if windup==0:
			target_ring.hide()
			recoil = .3
			cooldown = 2.6 if species=="hart" else 1.7
			var hit := offset.length()<=float(stats.reach) and aim.dot(offset.normalized())>(.05 if species=="hart" else .76)
			if species=="shrike": hit = p.position.distance_to(impact)<1.3
			label.modulate=Color("d8b59a")
			if hit: p.receive_damage(stats.damage,global_position,self if species!="shrike" else null)
	elif recoil<=0:
		if offset.length()>stats.reach:
			movement = offset.normalized()*float(stats.speed)
		elif cooldown<=0:
			aim = offset.normalized()
			rotation.y = atan2(-aim.x,-aim.z)
			windup = stats.warning
			impact = p.position
			if species=="shrike":
				target_ring.global_position = Vector3(impact.x,.06+adventure.world.Terrain.height_at(impact.x,impact.z),impact.z)
				target_ring.show()
			adventure.world.audio.sfx("block")
	if movement.length_squared()>.01:
		rotation.y = atan2(-movement.x,-movement.z)
	phase += delta*(3+movement.length()*2)
	velocity = movement+Vector3.UP*(velocity.y-18*delta)
	move_and_slide()
	pose(movement.length()>.1)
	_update_label()
	if windup>0:
		label.text = stats.cue
		label.modulate = Color("ffd378")

func pose(walking: bool) -> void:
	var motion: float = adventure.world.accessibility.motion_factor()
	var draw := 1.0-windup/float(stats.warning) if windup>0 else 0.0
	var snap := recoil/.3
	head.rotation.x = (snap*.6-draw*.58)*motion
	head.rotation.y = (draw*.8-snap*.55)*motion if species=="hart" else 0.0
	for i in range(limbs.size()):
		var side := 1 if i%2 else -1
		var limb := limbs[i]
		if species=="shrike":
			limb.rotation.z = side*(sin(phase*1.9)*.33+draw*.94-snap*.64)*motion
		elif species=="scarab" and i>=6:
			limb.rotation.y = side*(snap*.72-draw*.6)*motion
		else:
			limb.rotation.x = sin(phase+i/2*PI)*side*.41*motion if walking else 0.0
	if species=="shrike":
		var dive := maxf(snap,smoothstep(.75,1.0,draw))
		rig.position.y = (sin(phase)*.1-.62*dive)*motion
		rig.position.z = -maxf(0,(impact-global_position).slide(Vector3.UP).length()-.55)*dive*motion

func cancel_warning() -> void:
	if windup>0:
		cooldown=maxf(.5,cooldown)
		windup=0
		if not execution_locked: pose(false)
	target_ring.hide()
	label.modulate=Color("d8b59a")

func parried() -> void:
	super.parried()
	cancel_warning()

func finisher_surface() -> String:
	return {"hart":"bark","scarab":"shell","shrike":"crystal"}[species]

func _show_corpse() -> void:
	super._show_corpse()
	if is_instance_valid(target_ring): target_ring.hide()
