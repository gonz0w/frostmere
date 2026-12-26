extends SceneTree
## Fixed shipping-camera transit views, with optional gameplay captures.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name()=="headless" or "--capture" not in OS.get_cmdline_user_args():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/ci"))
	var w: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(w)
	w.capture_done = true
	var p: CharacterBody3D = w.player
	if p.character.persist or w.atlas.persist:
		quit(1)
		return
	p.set_physics_process(false)
	for id in p.character.realm_data.story_ids: p.character.story_completed.append(id)
	for area in ["threshold","aeralis","crucible"]:
		var station: bool = area == "threshold"
		var entered: bool = w.threshold.enter() if station else w.realms.enter(area)
		if not entered:
			quit(1)
			return
		p.set_third_person(true)
		p.rotation = Vector3.ZERO
		p.pivot.rotation.x = -.14
		var start := p.position
		for frame in range(45): await process_frame
		var times := []
		var previous := Time.get_ticks_usec()
		for i in range(180):
			p.position = start + Vector3(0,0,-i*.06)
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now-previous)/1000.0)
			previous = now
		times.sort()
		print("METRIC %s size=%s samples=180 median=%.2f p95=%.2f max=%.2f" % [area,root.size,times[90],times[170],times.back()])
		if "--inspect" in OS.get_cmdline_user_args():
			var q: Node3D = w.expeditions[area]
			p.character.expeditions[area]={"stage":3,"caches":[]}
			if station:
				p.character.threshold.accepted = true
				p.character.threshold.power = true
				p.character.threshold.air = true
				w.threshold._refresh()
			q.refresh()
			q.boss.set_physics_process(false)
			var side := -1 if area=="aeralis" else 1
			var positions := [Vector3(32,.05,5),Vector3(32,.05,-9),Vector3(33,.05,-25)] if station else [Vector3(side*6,.05,29),Vector3(-side*17,.05,34),Vector3(-side*17,.05,56)]
			for index in range(3):
				p.set_third_person(index!=2)
				p.position = q.to_global(positions[index])
				p.rotation.y = 0 if station else PI
				q.boss.rotation.y = PI if station else 0
				p.pivot.rotation.x = .07 if index==2 else -.06
				w.hud.notice_time = 0
				await capture(area+"-"+str(index))
			w.accessibility.ui_scale = 1.5
			w.accessibility.reduced_motion = true
			w.accessibility.reduced_flashes = true
			w.accessibility.changed.emit()
			q.open_dialog()
			await capture(area+"-dialog")
			q.close_dialog()
			p.map_open=true
			p.set_paused(true)
			w.hud.world_map.set_view(true)
			await capture(area+"-map")
			w.hud.world_map.close()
			w.accessibility.ui_scale = 1.0
			w.accessibility.reduced_motion = false
			w.accessibility.reduced_flashes = false
			w.accessibility.changed.emit()
		if station: w.threshold.leave()
		else: w.realms.leave()
	print("DESTINATION_VIEWS_COMPLETE")
	quit()

func capture(label: String) -> void:
	for i in range(12): await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_jpg("res://build/ci/scaled-"+label+".jpg",.92)!=OK:
		push_error("Failed to capture "+label)
