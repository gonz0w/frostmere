extends SceneTree
## Repeat the same gameplay camera path before and after the habitat pass.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	var w: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(w)
	w.capture_done = true
	var p: CharacterBody3D = w.player
	if p.character.persist or w.atlas.persist:
		quit(1)
		return
	p.set_physics_process(false)
	p.set_third_person(true)
	p.invulnerable = 90
	for i in range(6): await physics_frame
	for center in [Vector3(-26,0,-55),Vector3(30,0,-55),Vector3(-30,0,3),Vector3(26,0,5)]:
		p.position = center+Vector3.BACK*4
		p.pivot.rotation.x = -.13
		for frame in range(45): await process_frame
		var samples := []
		var last := Time.get_ticks_usec()
		var active := 0
		for frame in range(180):
			p.position = center+Vector3(sin(frame*.035)*1.8,0,4-frame*.032)
			p.position.y = w.Terrain.height_at(p.position.x,p.position.z)
			await process_frame
			var now := Time.get_ticks_usec()
			samples.append((now-last)/1000.0)
			last = now
			var attackers := 0
			for e in w.wilderness.enemies:
				if e.threatens_player(): attackers+=1
			active = maxi(active,attackers)
		samples.sort()
		print("METRIC ",center," roster=",w.wilderness.enemies.size()," engaged=",active," median/p95/max ms %.2f %.2f %.2f" % [samples[90],samples[170],samples.back()])
	print("WILDS_VIEWS_COMPLETE")
	quit()
