extends SceneTree
## Run headless or with -- --capture. Exercise cleared routes with the shipping capsule.
var w: Node3D
var p: CharacterBody3D
var failures := 0
var checks := 0
var view := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("%s %s" % [view, label])

func wall(at: Vector3, normal: Vector3, label: String, offset := 1.1, furnished := false) -> void:
	for side in [-1, 1]:
		var start: Vector3 = at + normal * side * offset + Vector3.UP * (1.23 if furnished else .55)
		var hit := KinematicCollision3D.new()
		var blocked := false
		# Shelves and counters can occupy the first approach. Use a clear
		# neighboring line on the same wall and verify its facing normal.
		for shift in ([0.0,.45,-.45,.85,-.85,1.2,-1.2] if furnished else [0.0]):
			var from: Vector3 = start + normal.cross(Vector3.UP) * shift
			if not p.test_move(Transform3D(Basis(), from), -normal * side * offset * 1.4, hit):
				continue
			if hit.get_normal().dot(normal*side) > .8 and (not furnished or absf((hit.get_position()-at).dot(normal)) < .22):
				blocked = true
				break
		check(blocked, "%s at %s side %d" % [label, at, side])

# Called on a physics tick. Advance fixed ticks without waiting on rendering for each step.
func leg(target: Vector3, speed: float, label: String, jump := false) -> bool:
	var delta := 1.0 / Engine.physics_ticks_per_second
	var distance := (target - p.position).slide(Vector3.UP).length()
	var airborne := false
	var landing := false
	for tick in range(ceili(distance / speed / delta) + 90):
		var remaining := (target - p.position).slide(Vector3.UP)
		if remaining.length() < .1 and p.is_on_floor() and (not jump or landing):
			check(absf(p.position.y - target.y) < .34, label + " landing " + str(p.position))
			return true
		var horizontal := remaining.normalized() * minf(speed, remaining.length() / delta)
		var vertical := p.velocity.y - 18 * delta
		if jump and not airborne and p.is_on_floor():
			vertical = p.JUMP_SPEED
			airborne = true
		p.velocity = horizontal + Vector3.UP * vertical
		p.move_and_slide()
		if airborne and tick > 5 and p.is_on_floor(): landing = true
		if p.position.y < target.y - .6: break
	check(false, "%s stopped at %s heading to %s" % [label,p.position,target])
	return false

func route(origin: Vector3, points: Array, label: String) -> void:
	p.position = origin + points.front() + Vector3.UP * .2
	p.velocity = Vector3.ZERO
	for i in range(1, points.size()):
		if not leg(origin + points[i], p.WALK_SPEED, label): return
	for i in range(points.size()-2, -1, -1):
		if not leg(origin + points[i], p.RUN_SPEED, label, i == 0): return
	check(w.session_save.supported_position(p.position,p), label + " resume")

func buildings() -> void:
	for r in w.building_records:
		var o: Vector3 = r.origin
		var z: float = r.depth / 2
		wall(o + Vector3(0,0,-z), Vector3.BACK, r.id, .82, true)
		for side in [-1,1]:
			wall(o + Vector3(side * r.width / 2,0,0), Vector3.RIGHT, r.id, .82, true)
			wall(o + Vector3(side * minf(2,r.width/2-.5),0,z), Vector3.BACK, r.id, .82, true)
			var threshold := o + Vector3(0,0,z)
			p.position = threshold + Vector3(side * .85,.2,2.6)
			p.velocity = Vector3.ZERO
			if leg(threshold + Vector3(0,.25,-1.3), p.WALK_SPEED, r.id):
				check(w.session_save.supported_position(p.position,p), r.id + " aisle")
				leg(threshold + Vector3(0,0,2.4), p.RUN_SPEED, r.id)
				leg(threshold + Vector3(0,.22,.32), p.WALK_SPEED, r.id, true)
	for shop in p.character.shop_data.shops:
		var pos: Vector3 = w.session_save.vector(shop.position)
		p.position = pos + Vector3.BACK
		check(w.shops.nearby() == shop.id and w.session_save.supported_position(p.position,p), "shop " + shop.id)

func gate(chapter: Node3D, at: Vector3) -> void:
	wall(chapter.ORIGIN + at, Vector3.BACK, "locked gate")
	match chapter:
		w.shore: p.character.shore.relays = ["pump","relay"]
		w.lens: p.character.lens.activated = true
		w.choir: p.character.choir.activated = true
		w.threshold: p.character.threshold.air = true
	chapter._refresh()

func audit() -> void:
	buildings()
	route(Vector3.ZERO,[Vector3(8,0,-15.6),Vector3(19,0,-16.2),Vector3(26,0,-23)],"Watcher crossing")
	for ward in w.stonewake.WARDS: wall(ward.position,Vector3.RIGHT,ward.id)
	wall(w.stonewake.RELIC,Vector3.RIGHT,"Watcher relic",1.5)
	route(w.intro.ORIGIN,[Vector3(0,0,8),Vector3(1,0,-4),Vector3(0,0,-14)],"opening")
	wall(w.intro.ORIGIN + Vector3(7,0,0),Vector3.RIGHT,"opening wall",1.7)
	var lanes := {
		"adventure":[6,-46],"archive_chapter":[32,-64],"roots":[40,-68],
		"lens":[40,-65],"choir":[40,-69],"convergence":[40,-63],
		"winter":[36,-43],"seal":[36,-65],"threshold":[40,-70]
	}
	for id in w.session_save.AREAS:
		var chapter: Node3D = w.get(id)
		chapter.enter()
		check(w.session_save.area()==id and w.session_save.supported_position(p.position,p), id+" entry")
		var o: Vector3 = chapter.ORIGIN if id!="adventure" else chapter.dungeon.position
		if lanes.has(id): route(o,[Vector3(0,0,lanes[id][0]), Vector3(.8,0,-8), Vector3(0,0,lanes[id][1])],id)
		match id:
			"adventure": wall(o+Vector3(9.5,0,0),Vector3.RIGHT,id,1.5)
			"archive_chapter": wall(o+Vector3(5,0,-28),Vector3.BACK,id)
			"roots": wall(o+Vector3(8,0,-62),Vector3.RIGHT,id,3)
			"lens": wall(o+Vector3(-6,0,-55),Vector3.BACK,id)
			"choir": wall(o+Vector3(6,0,-57),Vector3.BACK,id)
			"convergence": wall(o+Vector3(4,0,-63),Vector3.RIGHT,id)
			"winter": wall(o+Vector3(17,0,-8),Vector3.BACK,id,2.3)
			"seal": wall(o+Vector3(22,0,-10),Vector3.RIGHT,id,1.8)
			"mountain":
				route(o,[Vector3(1,0,32),Vector3(2,0,-20),Vector3(11,0,-24),Vector3(11,0,-48),Vector3(0,0,-53),Vector3(0,0,-63)],id)
				for side in [-1,1]: wall(o+Vector3(side*7.6,0,-62),Vector3.RIGHT,"outpost seam",1.7)
			"shore":
				route(o,[Vector3(22,0,42),Vector3(20,0,26),Vector3(-23,.16,26)],"dock")
				route(o,[Vector3(0,0,17),Vector3(1,0,-29),Vector3(0,0,-57),Vector3(21,0,-57),Vector3(21,0,-98)],"pump to wreck")
				wall(o+Vector3(27,0,-82),Vector3.BACK,"hull")
			"threshold":
				for side in [-1,1]:
					wall(o+Vector3(side*20,0,-4),Vector3.RIGHT,"hull")
					wall(o+Vector3(side*9,0,8),Vector3.BACK,"airlock")
					wall(o+Vector3(side*7,0,-75),Vector3.BACK,"command",1.4)
		if id!="adventure":
			for station in ["forge","enchant"]:
				p.position = o + chapter.NODES[station] + Vector3(0,.12,1.4)
				check(chapter.station_nearby()==station and w.session_save.supported_position(p.position,p), id+" "+station)
		recover(id)
		await physics_frame
	for id in ["aeralis","crucible"]:
		check(w.realms.enter(id),id+" travel")
		var o: Vector3 = w.realms.roots[id].position
		route(o,[Vector3(0,0,19),Vector3(.55,0,-9),Vector3(0,0,-32)],id)
		for z in [2,-20]:
			for side in [-1,1]: wall(o+Vector3(side*2.2,0,z),Vector3.RIGHT,id+" rail")
		for pair in [["forge",4.6,16],["enchant",5.6,10],["attune",-5,16],["leave",0,19]]:
			p.position = o + Vector3(pair[1],.1,pair[2])
			check(w.realms.nearest().get("id")==pair[0] and w.session_save.supported_position(p.position,p),id+" "+pair[0])
		if id=="crucible":
			wall(o+Vector3(0,0,-38),Vector3.BACK,"engine")
			wall(o+Vector3(6,0,-36),Vector3.BACK,"console")
			for done in [false,true]:
				p.character.finale.shutdown=done
				w.realms.ending.refresh()
				route(o,[Vector3(0,0,-32),Vector3(6,0,-34.5)],"shutdown")
				p.position = o + Vector3(6,0,-34.5)
				check(w.realms.nearest().get("id")=="shutdown","console access")
		else:
			for side in [-1,1]:
				wall(o+Vector3(side*9.95,.5,9),Vector3.RIGHT,"pavilion panel")
				wall(o+Vector3(side*7,0,-39),Vector3.BACK,"final arch")
				for z in [9,-12,-34]:
					route(o,[Vector3(side*8.5,0,z+3.4),Vector3(side*8.5,.5,z+.6)],"pavilion")
		p.position = o + Vector3(3,-9,2)
		w.realms.check_fall()
		check(p.position.distance_to(o+Vector3(0,0,16))<.3,id+" fall recovery")
		recover(id)
		await physics_frame

func recover(id: String) -> void:
	var saved: Dictionary = w.session_save.capture()
	var pos := p.position
	p.invulnerable = 0
	p.receive_damage(100000,p.position+Vector3.BACK)
	check(w.session_save.area()=="home" and w.session_save.supported_position(p.position,p),id+" death")
	check(w.session_save.restore(saved) and p.position.distance_to(pos)<.1 and w.session_save.area()==id,id+" resume")
	if w.realms.inside: w.realms.leave()
	else: w.get(id).leave()
	check(w.session_save.supported_position(p.position,p),id+" return")

func run() -> void:
	if DisplayServer.get_name()!="headless" and "--capture" not in OS.get_cmdline_user_args():
		quit(1)
		return
	w = load("res://scenes/main.tscn").instantiate()
	root.add_child(w)
	w.capture_done = true
	p = w.player
	if p.character.persist or w.atlas.persist:
		quit(1)
		return
	p.set_physics_process(false)
	w.intro.build()
	for id in p.character.realm_data.story_ids: p.character.story_completed.append(id)
	for chapter in w.session_save.AREAS + ["realms","wilderness"]:
		for enemy in w.get(chapter).enemies:
			enemy.set_physics_process(false)
			enemy.collision_layer = 0
	for i in range(5): await physics_frame
	check(p.collision_mask==5,"shipping player layers")
	gate(w.shore,Vector3(21,0,-62))
	gate(w.lens,Vector3(0,0,-55))
	gate(w.choir,Vector3(0,0,-57))
	gate(w.threshold,Vector3(0,0,-43))
	for third in [false,true]:
		await physics_frame
		view = "third" if third else "first"
		p.set_third_person(third)
		await audit()
	print("REGIONAL_ROUTES_COMPLETE checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
