extends SceneTree
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS " + label)
	else: failures += 1; push_error("FAIL " + label)
func run() -> void:
	if DisplayServer.get_name()!="headless":
		push_error("Wilderness fixture requires headless isolation")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/ci"))
	var profile := "res://build/ci/wild-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	var world = load("res://scenes/main.tscn").instantiate(); root.add_child(world)
	if world.player.character.persist or world.atlas.persist or world.player.migration_status!="isolated":
		push_error("Live profile in wilderness test")
		quit(1)
		return
	for i in range(6): await physics_frame
	var w = world.wilderness; var p = world.player; var s = p.character
	p.set_physics_process(false)
	for e in w.enemies: e.set_physics_process(false)
	var supported := true
	for e in w.enemies: supported = world.session_save.supported_position(e.global_position, e) and supported
	check(supported, "All authored creature spawns have clear supported ground")
	check(w.enemies.size()==19 and w.inside and world.combat_enemies()==w.enemies, "Home combat roster contains nineteen wilderness creatures")
	check(w.enemies.filter(func(e): return e.species=="wolf").size()==6 and w.enemies.filter(func(e): return e.species=="boar").size()==5, "Wilderness includes wolf packs and tusked boars")
	if w.enemies.size()!=19:
		quit(1)
		return
	for i in range(19):
		check(w.enemies[i].enemy_id=="wild_%d"%i,"stable roster index %d"%i)
	check(s.valid_wilderness({"defeated":["wild_11","wild_12"],"looted":["wild_11"]}),"historic proof")
	check(not s.valid_wilderness({"defeated":["wild_19"],"looted":[]}),"unknown new identity rejected")
	for i in range(13,19):
		var actor = w.enemies[i]
		check(actor.species==["hart","hart","scarab","scarab","shrike","shrike"][i-13],"regional species")
		for safe in [Vector3.ZERO,world.hunts.POSITION,Vector3(22,0,-16),world.archive_chapter.TRAIL,world.shore.TRAIL,world.convergence.TRAIL,world.stonewake.RELIC]:
			p.position = safe
			check(not actor.threatens_player(),"protected approach")
		p.position=actor.home+Vector3.BACK*1.6
		check(actor.threatens_player(),"habitat aggro "+actor.title)
		actor.cooldown=0
		actor._physics_process(.02)
		check(actor.windup>.65 and actor.label.text.contains("·"),"visible warning "+actor.title)
		p.set_paused(true)
		actor._physics_process(.02)
		check(actor.windup==0,"menu cancels")
		p.set_paused(false)
		p.invulnerable=0
		var hp: float=p.health
		actor.cooldown=0
		actor._physics_process(.02)
		p.position=actor.home+Vector3.FORWARD*2
		for tick in range(90): actor._physics_process(1.0/60)
		check(p.health==hp and actor.cooldown>0,"evade locked attack "+actor.title)
		for tick in range(22): actor._physics_process(1.0/60)
		p.position=actor.home+Vector3.BACK*1.6
		actor.cooldown=0
		actor._physics_process(.02)
		check(actor.windup>.65,"ready for follow-up")
		for tick in range(90): actor._physics_process(1.0/60)
		check(p.health<hp,"confirmed hit "+actor.title)
		p.health=p.derived.health
		actor.global_position=actor.home
	var bird = w.enemies[17]
	var bank = preload("res://scripts/refined_riverbank.gd")
	p.position=Vector3(22,bank.height_at(22,6),6)
	bird.cooldown=0
	bird._physics_process(.02)
	check(bird.windup>0 and bird.target_ring.visible,"sloped bank warning")
	var clear: bool = bird.rim_parts.size()==30
	for part in bird.rim_parts:
		var at: Vector3 = bird.target_ring.to_global(part.origin)
		clear = clear and at.y-.065>bank.height_at(at.x,at.z)
	check(clear,"warning above riverbank")
	var locked: Vector3 = bird.target_ring.global_position
	p.position.z+=.5
	bird._physics_process(.08)
	check(bird.target_ring.global_position==locked,"impact stays locked")
	bird.cancel_warning()
	var giant = w.enemies[11]
	check(giant.maximum_health==420 and giant.get_child(0).shape.height==4.5, "Colossus has giant collision and health")
	var wolf = w.enemies[0]
	p.position = wolf.home+Vector3(0,0,8); wolf.cooldown=0
	wolf._physics_process(.1)
	check(Vector2(wolf.velocity.x,wolf.velocity.z).length()>0, "Wolf pursues a player within its habitat")
	p.position=Vector3.ZERO; wolf.global_position=wolf.home+Vector3.RIGHT*2; wolf._physics_process(.1)
	check(wolf.windup==0 and wolf.velocity.x<0, "Distant or town player makes creature return home")
	wolf.parried(); wolf._physics_process(.1)
	check(wolf.velocity.x==0 and wolf.velocity.z==0, "Parry staggers creature without movement")
	world.adventure.enter(); wolf._physics_process(.1)
	check(not w.inside and not wolf.visible and wolf.collision_layer==0 and world.combat_enemies()!=w.enemies, "Dungeon entry disables wilderness visibility, collision and targeting")
	world.adventure.leave(); p.set_paused(false); wolf._physics_process(.1)
	check(wolf.visible and wolf.collision_layer==4, "Returning home reactivates living creatures")
	p.position=wolf.global_position+Vector3.BACK; p.invulnerable=0; p.blocking=false; wolf.stagger_time=0; wolf.windup=.01
	var health: float=p.health
	wolf._physics_process(.02)
	check(p.health<health, "Creature windup lands actual melee damage")
	wolf.receive_damage(1000,p,"","melee")
	check(wolf.dead and wolf.enemy_id in s.wilderness.defeated, "Creature uses normal damage and persistent defeat")
	var hide: int=s.materials.get("hide",0); var gold: int=s.gold
	check(w.loot() and s.materials.hide==hide+2 and s.gold==gold+8, "Harvest grants hide, meat and gold")
	check(not w.loot() and s.gold==gold+8, "Harvest is single claim")
	p.position=giant.global_position+Vector3.BACK*2; giant.receive_damage(10000,p,"","marksman")
	var ore: int=s.materials.get("iron_ore",0)
	check(w.loot() and s.materials.iron_ore==ore+8, "Giant awards forging materials")
	check(s.save_to(profile), "Wilderness progress saves")
	var loaded=preload("res://scripts/character_state.gd").new()
	check(loaded.load_from(profile) and loaded.wilderness==s.wilderness, "Defeat and harvest survive reload")
	check(not s.valid_wilderness({"defeated":[],"looted":["wild_0"]}) and not s.valid_wilderness({"defeated":["fake"],"looted":[]}), "Invalid and unearned claims rejected")
	var snapshot = world.session_save.capture()
	check(snapshot.area=="home" and snapshot.enemies.size()==17, "Session snapshot includes surviving wilderness creatures")
	for actor in w.enemies.slice(13):
		actor.receive_damage(5000,p,"","melee")
		check(actor.dead and not w.loot(),"no remote harvest")
		p.position=actor.home+Vector3.BACK
		var before: Dictionary = s.materials.duplicate()
		var wallet: int = s.gold
		check(w.loot() and not w.loot(),"harvest once")
		check(s.gold==wallet+actor.stats.gold,"habitat gold")
		for id in actor.stats.drops:
			check(s.materials[id]==before.get(id,0)+actor.stats.drops[id],"habitat drop "+id)
		check(actor.enemy_id in s.wilderness.looted and not actor.label.visible,"harvest persisted")
	check(s.save_to(profile) and loaded.load_from(profile) and loaded.wilderness==s.wilderness,"new species reload")
	check(not loaded.hunt.accepted,"kills do not start hunts")
	p.set_paused(true); check(not w.loot(), "Menus block harvesting")
	if failures==0:
		DirAccess.remove_absolute(profile)
		DirAccess.remove_absolute(profile+".bak")
	world.queue_free(); await process_frame
	print("WILDERNESS_COMPLETE checks=%d failures=%d" % [checks,failures]); quit(1 if failures else 0)
