extends "res://tests/regional_routes.gd"
## Matched gameplay-camera approaches. Use -- --capture [--before] with a display.
var native := false
var before := false

func run() -> void:
	native = DisplayServer.get_name()!="headless"
	before = native and "--before" in OS.get_cmdline_user_args()
	if native and "--capture" not in OS.get_cmdline_user_args():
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
	for id in p.character.realm_data.story_ids: p.character.story_completed.append(id)
	for enemy in w.threshold.enemies+w.realms.enemies: enemy.set_physics_process(false)
	for i in range(5): await physics_frame
	for area in ["threshold","aeralis","crucible"]:
		view = area
		var q: Node3D = w.expeditions[area]
		check(w.threshold.enter() if area=="threshold" else w.realms.enter(area),"entry")
		var side := -1 if area=="crucible" else 1
		var axis := Vector3.RIGHT*side
		var foot := q.to_global(Vector3(44,0,-11) if area=="threshold" else Vector3(side*24,0,37))
		var top := foot+axis*6+Vector3.UP*2
		p.rotation.y = -side*PI/2
		p.pivot.rotation.x = .21
		p.set_third_person(false)
		p.position = foot-axis*7+Vector3.UP*.05
		if native: await record(view+("-before" if before else "-after"),true)
		if not before: await walk(q,foot,axis,top)
		if area=="threshold": w.threshold.leave()
		else: w.realms.leave()
	print("OVERLOOKS_COMPLETE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)

func walk(q: Node3D,foot: Vector3,axis: Vector3,top: Vector3) -> void:
	await physics_frame
	for shift in [0,1,-1]:
		var offset: Vector3 = Vector3.BACK*shift
		p.position = foot-axis*3+offset+Vector3.UP*.05
		p.velocity = Vector3.ZERO
		if not leg(foot+offset,p.WALK_SPEED,"threshold"): continue
		# Monitor floor contact on each section of the climb and descent.
		for step in range(1,7):
			if not leg(foot.lerp(top,step/6.0)+offset,p.WALK_SPEED,"ascent"): break
		if not leg(top+axis*4+offset,p.WALK_SPEED,"interior"): continue
		var at := p.position
		if view=="threshold": w.threshold.check_fall()
		else: w.realms.check_fall()
		check(at==p.position and w.session_save.supported_position(at,p),"safe landing")
		if shift==0:
			var save: Dictionary = w.session_save.capture()
			check(w.session_save.restore(save) and at.distance_to(p.position)<.1,"resume in room")
			for third in [false,true]:
				p.set_third_person(third)
				p.pivot.rotation.x = -.06
				for frame in range(5): await physics_frame
				var ray := PhysicsRayQueryParameters3D.create(p.pivot.global_position,p.camera.global_position+axis*.1,1)
				check(p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"clear camera")
				if third: check(p.spring.get_hit_length()>3,"third-person clearance")
				if native: await record(view+("-third" if third else "-inside"),false)
		await physics_frame
		leg(foot-axis*2+offset,p.RUN_SPEED,"return")
	# Probe beside the telescope and the slag grate, and test their own faces.
	wall(top+axis*10+Vector3.BACK*2.25,axis,"end wall",.85)
	var obstacle: Vector3 = {"threshold":Vector3(4.4,0,3.8),"aeralis":Vector3(8.16,0,.45),"crucible":Vector3(8.78,0,-.76)}[view]
	var from := top+axis*(obstacle.x-2.2)+Vector3.BACK*obstacle.z+Vector3.UP*.17
	check(p.test_move(Transform3D(Basis(),from),axis*2.2),"solid fixture")
	wall(foot.lerp(top,.5)+Vector3.BACK*2,Vector3.BACK,"ramp rail",.78)
	for id in q.spec.points:
		if id=="boss": continue
		p.position=q.to_global(q.spec.points[id])+Vector3(0,.05,1.4)
		check(w.session_save.supported_position(p.position,p),"supported approach "+id)
		if id!="keeper" or view!="threshold":
			check(q.nearest().get("id")==id,"interaction "+id)

func record(id: String,measure: bool) -> void:
	for frame in range(45): await process_frame
	if measure:
		var times := []
		var last := Time.get_ticks_usec()
		for frame in range(180):
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now-last)/1000.0)
			last = now
		times.sort()
		print("METRIC ",id," median/p95/max ms %.2f %.2f %.2f"%[times[90],times[170],times.back()])
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/ci"))
	check(root.get_texture().get_image().save_jpg("res://build/ci/"+id+".jpg",.93)==OK,"capture")
