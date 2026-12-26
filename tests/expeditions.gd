extends "res://tests/regional_routes.gd"
const State = preload("res://scripts/character_state.gd")
var fixture_dir := "res://build/ci/expeditions-%d-%d/" % [OS.get_process_id(),Time.get_ticks_usec()]
var profile := fixture_dir+"character.json"

func run() -> void:
	if DisplayServer.get_name()!="headless" and "--capture" not in OS.get_cmdline_user_args():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(fixture_dir))
	w = load("res://scenes/main.tscn").instantiate()
	root.add_child(w)
	w.capture_done = true
	p = w.player
	if p.character.persist or w.atlas.persist:
		quit(1)
		return
	p.set_physics_process(false)
	for frame in range(5): await physics_frame
	if w.expeditions.size()!=3:
		check(false,"missing destination quests")
		quit(1)
		return
	var s: RefCounted = p.character
	s.story_completed.append_array(["convergence","threshold","returning_light","winter_siege","broken_seal"])
	for chapter in [w.threshold,w.realms]:
		for enemy in chapter.enemies: enemy.set_physics_process(false)
	for area in ["threshold","aeralis","crucible"]:
		view = area
		var q: Node3D = w.expeditions[area]
		check(not q.act("keeper"),"remote acceptance rejected")
		if area=="threshold":
			check(w.threshold.enter(),"station entry")
			p.position = w.threshold.ORIGIN + Vector3(-10,.1,26)
			check(not q.act("keeper"),"life support prerequisite")
			s.threshold.accepted=true
			s.threshold.power=true
			s.threshold.air=true
			w.threshold._refresh()
		else: check(w.realms.enter(area),"realm entry")
		await exercise(q)
	await reenter_from_disk()
	print("EXPEDITIONS_COMPLETE checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)


func preload_profile(node: Node) -> void:
	# Load into a new player before any chapter constructs its actors.
	if node.get_script()==preload("res://scripts/player.gd"):
		check(node.character.load_from(profile+".restart"),"fresh profile load")

func reenter_from_disk() -> void:
	w.queue_free()
	await process_frame
	node_added.connect(preload_profile)
	w = load("res://scenes/main.tscn").instantiate()
	root.add_child(w)
	node_added.disconnect(preload_profile)
	w.capture_done = true
	p = w.player
	p.set_physics_process(false)
	for frame in range(5): await physics_frame
	check(not p.character.persist and not w.atlas.persist,"fresh world isolated")
	check(w.session_save.restore(p.character.session),"fresh session")
	var q: Node3D = w.expeditions.crucible
	check(q.inside and q.boss.dead and q.boss.visible and q.stage()==4,"restored remains")
	for id in ["aeralis","threshold"]:
		var done: Node3D = w.expeditions[id]
		check(done.stage()==6 and done.boss.dead and not done.boss.visible,"finished "+id)
	stand(q,"boss")
	check(q.act("boss") and not q.act("boss"),"fresh loot only once")
	check(not q.act("cache_a"),"no remote supplies")

func save_stage(q: Node3D, expected: int) -> void:
	var s: RefCounted = p.character
	check(q.stage()==expected,"stage %d" % expected)
	if not s.save_to(profile):
		check(false,"write stage %d" % expected)
		return
	var copy := State.new()
	check(copy.load_from(profile) and copy.expeditions==s.expeditions and copy.session.area==q.area,"load stage %d" % expected)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile))
	if expected==0 and q.area=="threshold":
		data.erase("expeditions")
		write_bad(data)
		check(copy.load_from(profile+".probe") and copy.expeditions.is_empty() and copy.threshold.air,"legacy save")
	if expected==6:
		for issue in ["gate","caches","stage","reward","unknown"]:
			var bad: Dictionary = data.duplicate(true)
			match issue:
				"gate":
					if q.area=="threshold": bad.threshold.air=false
					else: bad.story_completed.erase("threshold" if q.area=="aeralis" else "broken_seal")
				"caches": bad.expeditions[q.area].caches=["cache_a","cache_a"]
				"stage": bad.expeditions[q.area].stage=2.5
				"reward": bad.formulas.erase(q.spec.formula)
				"unknown": bad.expeditions["invalid"]=bad.expeditions[q.area]
			write_bad(bad)
			check(not copy.load_from(profile+".probe") and copy.expeditions==s.expeditions,"atomic rejection "+issue)

func write_bad(data: Dictionary) -> void:
	var f := FileAccess.open(profile+".probe",FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()

func stand(q: Node3D,id: String) -> void:
	p.position = q.to_global(q.spec.points[id])+Vector3(0,.05,1.4)
	p.velocity = Vector3.ZERO
	check(w.session_save.supported_position(p.position,p),"support "+id)
	check(w.nearest_interaction().get("id")==id,"prompt "+id)

func talk(q: Node3D) -> void:
	stand(q,"keeper")
	w.interact_nearby()
	if q.area=="threshold": check(w.threshold.act("cold_hold"),"Rook dialogue")
	check(q.dialog.visible and q.choice.visible and p.paused,"keeper offers action")
	q.choice.pressed.emit()
	check(not p.paused and not q.dialog.visible,"resume after dialogue")

func exercise(q: Node3D) -> void:
	var s: RefCounted = p.character
	var station: bool = q.area=="threshold"
	var story: Array = s.story_completed.duplicate()
	var side := -1 if q.area=="aeralis" else 1
	var b: CharacterBody3D = q.boss
	b.set_physics_process(false)
	await physics_frame
	save_stage(q,0)
	if station:
		for third in [false,true]:
			p.set_third_person(third)
			wall(q.position+Vector3(44,0,-16),Vector3.RIGHT,"eastern hull")
			for z in [-40,-23,-8,6]:
				wall(q.position+Vector3(28,0,z),Vector3.BACK,"laboratory partition")
			route(q.position,[Vector3(0,0,2),Vector3(32,0,2),Vector3(32,0,-35),Vector3(0,0,-35)],"laboratory loop")
		p.position=q.to_global(Vector3(43,0,-34))
		w.threshold.check_fall()
		check(q.to_local(p.position).x>42,"new hull recovery bounds")
		p.position=q.to_global(Vector3(46,-9,-34))
		w.threshold.check_fall()
		check(q.to_local(p.position).z==40,"station recovery")
	else:
		for third in [false,true]:
			p.set_third_person(third)
			if q.area=="aeralis":
				for x in [13.9,20.4,21.6]:
					wall(q.position+Vector3(x,0,42.7),Vector3.BACK,"lens garden crystal",.95)
			wall(q.position+Vector3(side*6+2.25,0,25),Vector3.RIGHT,"keeper bridge")
			wall(q.position+Vector3(-side*5,0,39.25),Vector3.BACK,"middle bridge")
			wall(q.position+Vector3(-side*17+2.25,0,49),Vector3.RIGHT,"guardian bridge")
			route(q.position,[Vector3(0,0,18),Vector3(6*side,0,18),Vector3(6*side,0,37),Vector3(-17*side,0,37),Vector3(-17*side,0,70)],"terraces")
		p.position=q.to_global(Vector3(-17*side,-9,76))
		w.realms.check_fall()
		check(q.to_local(p.position).z==16,"outer terrace fall")
	stand(q,"cache_a")
	check(not q.act("cache_a"),"no early supplies")
	talk(q)
	save_stage(q,1)
	w.accessibility.ui_scale = 1.5
	w.accessibility.reduced_motion = true
	w.accessibility.reduced_flashes = true
	w.accessibility.changed.emit()
	check(q.speech.get_theme_font_size("font_size")==27 and q.dialog.has_node("AccessibleScroll"),"dialogue scaling")
	check(not b.glow.emission_enabled and b.defeat_duration()<.1,"reduced effects")
	var menu: Control = w.hud.world_map
	menu.set_view(true)
	menu._show_quest()
	check(menu.quest_text.text.contains(q.objective()) and menu.place_text.text.contains(q.objective()),"journal and local map")
	menu.close()
	check(not q.act("keeper") and not q.act("cache_a"),"no repeated acceptance or remote claims")
	stand(q,"second")
	check(not q.act("second"),"no skipped control")
	b.receive_damage(9999,p)
	check(not b.dead and b not in w.combat_enemies(),"guardian dormant")
	var arrows: int = s.materials.get("arrow",0)
	for id in ["cache_a","first","cache_b","second"]:
		stand(q,id)
		w.interact_nearby()
		check(not q.act(id),"single use "+id)
		if id=="first":
			save_stage(q,2)
			recover(q.area)
			check(w.threshold.enter() if station else w.realms.enter(q.area),"revisit")
	check(int(s.materials.arrow)==arrows+48 and s.expeditions[q.area].caches.size()==2,"finite supplies")
	check(b in w.combat_enemies() and b.collision_layer==4,"guardian active")
	p.position = q.to_global(q.spec.points.keeper)
	b.receive_damage(50,p)
	b.cooldown = 0
	b._physics_process(.05)
	check(b.health==b.maximum_health and b.windup==0,"safe exit and remote damage rejection")
	var facing := 1 if station else -1
	p.position=b.global_position+Vector3(0,.08,2.2*facing)
	p.rotation.y = 0 if station else PI
	p.stamina = p.derived.stamina
	p.attack_cooldown = 0
	check(p.attack() and b.health<b.maximum_health,"shipping melee reaches guardian")
	p.position=b.global_position+Vector3(0,.08,5*facing)
	b.cooldown=0
	b._physics_process(.05)
	check(b.windup>1 and b.charge.visible and b.label.text.contains("·"),"visible windup")
	b._physics_process(1.4)
	check(b.volley>0 and not b.charge.visible,"attack resolves")
	w.adventure.clear_projectiles()
	if q.area=="crucible":
		b.cooldown = 0
		b._physics_process(.05)
		check(b.warning_ring.visible and not b.charge.visible,"slag radius telegraph")
		p.invulnerable = 0
		p.blocking = false
		var health: float = p.health
		b._physics_process(1.4)
		check(not b.warning_ring.visible and p.health<health,"slag wave hits inside radius")
		b.volley = 3
		b.cooldown = 0
		b._physics_process(.05)
		p.position.z -= 2
		p.invulnerable = 0
		health = p.health
		b._physics_process(1.4)
		check(not b.warning_ring.visible and p.health==health,"dodge slag wave")
	b.receive_damage(35,p)
	var hp: float = b.health
	save_stage(q,3)
	check(w.session_save.restore(s.session) and b.health==hp,"mid-fight reload")
	b.receive_damage(10000,p)
	save_stage(q,4)
	if q.area=="crucible": check(s.save_to(profile+".restart"),"save mixed progress")
	recover(q.area)
	check(w.threshold.enter() if station else w.realms.enter(q.area),"return to remains")
	check(b.dead and b.visible and b.collision_layer==0,"remains persist")
	check(not q.act("boss"),"no remote loot")
	stand(q,"boss")
	w.interact_nearby()
	check(not q.act("boss") and not q.act("keeper"),"no double loot or remote reward")
	save_stage(q,5)
	talk(q)
	save_stage(q,6)
	recover(q.area)
	check(w.threshold.enter() if station else w.realms.enter(q.area),"completed revisit")
	stand(q,"keeper")
	check(not b.visible and b not in w.combat_enemies(),"guardian stays defeated")
	check(not q.act("keeper") and story==s.story_completed,"single reward, main story unchanged")
	if station: w.threshold.leave()
	else: w.realms.leave()
	var uid: String = s.equipment.chest
	if q.area=="aeralis":
		p.magicka=100
		p.spell_cooldown=0
		check(p.cast_spell("prism_lance") and p.magicka<100,"portable spell")
		var bolt: Node = w.adventure.get_child(-1)
		check(bolt.get("pierces")==2,"piercing projectile")
		w.adventure.clear_projectiles()
	else:
		check(s.craft_recipe("craft_"+q.spec.reward,"forge").begins_with("Created"),"portable recipe")
		uid="gear_%d" % (s.next_id-1)
		check(s.improve(uid,"forge").begins_with("Improved") and s.equip(uid,"main_hand"),"temper and equip")
		if not station:
			var rounds: int = s.materials.hell_round
			p.attack_cooldown=0
			check(p.attack() and s.materials.hell_round==rounds-1,"Cinderburst uses Infernal Rounds")
			s.materials.hell_round=0
			p.attack_cooldown=0
			check(not p.attack(),"empty firearm")
	check(s.enchant_item(uid,q.spec.formula,"enchant").begins_with("Applied"),"portable enchantment")
	check(s.save_to(profile) and State.new().load_from(profile),"upgraded gear reload")
