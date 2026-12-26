extends "res://tests/regional_routes.gd"
const Motion = preload("res://scripts/defeat_motion.gd")
var native := false

func run() -> void:
	native = DisplayServer.get_name()!="headless"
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
	p.set_process(false)
	p.set_physics_process(false)
	p.character.equip(p.character.add_item("iron_sword"),"main_hand")
	for id in p.character.realm_data.story_ids: p.character.story_completed.append(id)
	for enemy in w.wilderness.enemies+w.threshold.enemies+w.realms.enemies:
		enemy.set_physics_process(false)
	for frame in range(5): await physics_frame
	for index in [13,15,17]:
		await exercise(w.wilderness.enemies[index])
	for area in ["threshold","aeralis","crucible"]:
		var q: Node3D = w.expeditions[area]
		var b: CharacterBody3D = q.boss
		b.set_physics_process(false)
		check(w.threshold.enter() if area=="threshold" else w.realms.enter(area),"enter "+area)
		p.position=b.global_position+Vector3.BACK*2
		b.health=4
		check(not p.can_finish(b),"protected guardian")
		p.character.expeditions[area]={"stage":3,"caches":[]}
		q.refresh()
		await exercise(b)
		check(q.stage()==4,"exactly one set of remains")
		if area=="threshold": w.threshold.leave()
		else: w.realms.leave()
	print("FIELD_EXECUTIONS_COMPLETE checks=%d failures=%d"%[checks,failures])
	quit(1 if failures else 0)

func exercise(e: CharacterBody3D) -> void:
	view=e.title
	var joint: Node3D = e.limbs[0] if e.adventure==w.wilderness else e.fins[0]
	p.position=e.global_position+Vector3.BACK*2.4
	p.rotation=Vector3.ZERO
	p.pivot.rotation.x=.29 if e.title=="Cairn Hart" else -.11
	e.rotation.y=PI
	e.health=4
	e._update_label()
	if native:
		for i in range(4): await physics_frame
	var body := e.transform
	var wall_body := StaticBody3D.new()
	var obstacle := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=Vector3(1,2,.1)
	obstacle.shape=shape
	wall_body.add_child(obstacle)
	wall_body.position=e.global_position+Vector3(0,1,1.2)
	check(p.activate_finisher(),"open windup")
	p.update_finisher(.1)
	w.add_child(wall_body)
	await physics_frame
	p.update_finisher(.42)
	check(not e.execution_locked and e.health==4,"wall interrupts windup")
	check(not p.can_finish(e),"wall rejects execution")
	wall_body.queue_free()
	await physics_frame
	for third in [false,true]:
		p.set_third_person(third)
		var original := joint.transform
		check(p.activate_finisher() and p.finisher_target==e,"execution available")
		p.update_finisher(.32)
		check(joint.transform!=original and e.transform==body and e.health==4,"joint moves before impact")
		var reaction := Motion.capture(e.rig)
		e._physics_process(.02)
		check(Motion.capture(e.rig)==reaction,"pose locked")
		if native: await capture(e.enemy_id+("-third" if third else "-first"))
		p.set_paused(true)
		check(not e.execution_locked and joint.transform==original and e.health==4,"interrupt restores pose")
		p.set_paused(false)
	var xp: int = p.character.skills.xp.melee
	w.accessibility.reduced_motion=true
	w.accessibility.reduced_flashes=true
	w.accessibility.changed.emit()
	w.accessibility.show_fragments=false
	check(p.activate_finisher(),"restart")
	p.update_finisher(.51)
	check(e.dead and e.collision_layer==0 and e.has_node("DefeatMotion"),"immediate death and visual settling")
	p.cancel_finisher()
	e.receive_damage(5,p,"","melee")
	check(p.character.skills.xp.melee==xp+1,"one melee XP award")
	if e.has_node("DefeatMotion"):
		var anim: Node = e.get_node("DefeatMotion")
		anim.set_process(false)
		check(anim.duration<.1,"reduced motion")
		anim._process(.04)
		var mid := Motion.capture(e.rig)
		p.set_paused(true)
		anim._process(1)
		check(mid==Motion.capture(e.rig),"pause collapse")
		p.set_paused(false)
		anim._process(1)
		var final_pose := Motion.capture(e.rig)
		check(mid!=final_pose,"collapse finished")
		e._show_corpse()
		for node in final_pose:
			check(node.transform.is_equal_approx(final_pose[node]),"deterministic remains "+str(node.name))
		if e.adventure==w.wilderness:
			var loaded: CharacterBody3D = e.get_script().new()
			loaded.enemy_id=e.enemy_id
			loaded.species=e.species
			loaded.adventure=e.adventure
			loaded.progress=e.progress
			e.adventure.add_child(loaded)
			check(loaded.dead and loaded.health==0 and loaded.collision_layer==0,"reload death")
			check(loaded.rig.transform.is_equal_approx(e.rig.transform) and loaded.head.transform.is_equal_approx(e.head.transform),"reload pose")
			for i in range(e.limbs.size()):
				check(loaded.limbs[i].transform.is_equal_approx(e.limbs[i].transform),"reload limb")
			loaded.queue_free()
	check(not e.adventure.has_node("FinisherFragments"),"suppressed fragments")
	w.accessibility.reduced_motion=false
	w.accessibility.reduced_flashes=false
	w.accessibility.changed.emit()
	w.accessibility.show_fragments=true

func capture(id: String) -> void:
	for i in range(8): await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/ci"))
	check(root.get_texture().get_image().save_jpg("res://build/ci/"+id+".jpg",.91)==OK,"capture")
