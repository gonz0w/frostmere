extends Node3D
## One local expedition per existing destination. No separate travel or save slot.
const Rules = preload("res://scripts/expedition_rules.gd")
var world: Node3D
var state: RefCounted
var area: String
var spec: Dictionary
var boss: CharacterBody3D
var markers := {}
var lamps := {}
var dialog: ColorRect
var speech: Label
var choice: Button
var feedback := ""
var feedback_time := 0.0
var inside: bool:
	get: return world.threshold.inside if area=="threshold" else world.realms.inside and world.realms.current==area

func stage() -> int:
	return int(state.expeditions.get(area,{}).get("stage",Rules.OFFER))

func _ready() -> void:
	visible = inside
	state = world.player.character
	spec = Rules.ROUTES[area]
	position = world.threshold.ORIGIN if area=="threshold" else world.realms.roots[area].position
	preload("res://scripts/expedition_build.gd").new().build(self)
	boss = preload("res://scripts/expedition_beast.gd").new()
	boss.adventure = self
	boss.enemy_id = spec.id + "_guardian"
	boss.progress = {"defeated":[],"looted":[]}
	boss.role = "boss"
	boss.title = spec.boss
	boss.health_override = spec.hp
	boss.position = spec.points.boss
	add_child(boss)
	if stage()>=Rules.REMAINS:
		boss.dead = true
		boss._show_corpse()
	_build_dialog()
	state.changed.connect(refresh)
	refresh()

func target() -> String:
	return ["keeper","first","second","boss","boss","keeper",""][stage()]

func on_route() -> bool:
	var here: Vector3 = to_local(world.player.position)
	if area=="threshold": return here.x>15 and here.z>=-40 and here.z<=7
	return here.z>20

func objective() -> String:
	if area=="threshold" and not state.threshold.air: return "Restore life support, then speak to Rook."
	match stage():
		Rules.OFFER: return "Speak to " + spec.keeper + (" in the airlock." if area=="threshold" else " across the south bridge.")
		Rules.FIRST: return "Find the first %s · %s" % [spec.control,spec.rooms[0]]
		Rules.SECOND: return "Find the second %s · %s" % [spec.control,spec.rooms[1]]
		Rules.FIGHT: return "Defeat the %s · %s" % [spec.boss,spec.rooms[2]]
		Rules.REMAINS: return "Recover the " + spec.relic + " from the remains."
		Rules.RETURN: return "Return the %s to %s." % [spec.relic,spec.keeper]
	return "Complete · " + reward_text()

func reward_text() -> String:
	var prize: String = state.spell_definition(spec.reward).name if area=="aeralis" else state.items[spec.reward].name + " design"
	return state.definition("enchants",spec.formula).name + " and " + prize

func refresh() -> void:
	var step := stage()
	var opened: Array = state.expeditions.get(area,{}).get("caches",[])
	for id in lamps:
		var used: bool = id in opened or (id=="first" and step>=Rules.SECOND) or (id=="second" and step>=Rules.FIGHT)
		lamps[id].visible = not used
		markers[id].visible = not used
	boss.visible = step in [Rules.FIGHT,Rules.REMAINS]
	boss.collision_layer = 4 if step==Rules.FIGHT else 0
	boss._update_label()

func nearest() -> Dictionary:
	if not inside: return {}
	var pos: Vector3 = to_local(world.player.position)
	var current := stage()
	var best := 2.35
	var found := {}
	for id: String in spec.points:
		if id=="keeper" and area=="threshold": continue # Rook keeps his main dialogue.
		if id=="boss" and current!=Rules.REMAINS: continue
		if id.begins_with("cache") and id in state.expeditions.get(area,{}).get("caches",[]): continue
		var d := pos.distance_to(Vector3(spec.points[id]))
		if d>=best: continue
		best = d
		var text: String = spec.keeper
		if id=="boss": text = "Recover " + spec.relic
		elif id.begins_with("cache"): text = "Open supply cache"
		elif id!="keeper": text = ("Read inspection" if area=="threshold" and current>=(Rules.SECOND if id=="first" else Rules.FIGHT) else spec.control.capitalize())
		found = {"kind":"expedition","id":id,"text":"[ E ] "+text}
	return found

func interact(id: String) -> void:
	if world.player.paused or nearest().get("id")!=id: return
	if id=="keeper":
		open_dialog()
	elif not act(id):
		var index := 0 if id=="first" else 1
		if id in ["first","second"] and stage()>=Rules.SECOND+index:
			world.hud.announce(spec.rooms[index],spec.messages[index])
		else: world.hud.announce(world.atlas.quests[spec.id].name,objective())

func act(id: String) -> bool:
	if not inside or not spec.points.has(id) or world.player.position.distance_to(to_global(spec.points[id]))>=2.35: return false
	if area=="threshold" and not state.threshold.air: return false
	var step := stage()
	if id=="keeper" and step==Rules.OFFER:
		state.expeditions[area] = {"stage":Rules.FIRST,"caches":[]}
		world.hud.world_map.selected_quest = spec.id
		world.hud.world_map.quest_filter.select(0)
		world.hud.announce(world.atlas.quests[spec.id].name,objective())
	elif step==Rules.OFFER: return false
	elif id in ["cache_a","cache_b"]:
		var opened: Array = state.expeditions[area].caches
		if id in opened: return false
		opened.append(id)
		world.adventure.grant_materials({"arrow":24})
		world.adventure.grant_materials(spec.kit)
		for draught in ["healing_draught","magicka_draught"]:
			state.consumables[draught] = int(state.consumables.get(draught,0))+2
		world.hud.announce("Supply cache","24 arrows, two healing and two magicka draughts, plus local supplies.")
	elif id in ["first","second"] and id==target():
		var index := step-Rules.FIRST
		state.expeditions[area].stage = step+1
		world.audio.sfx("enchant")
		world.hud.announce(spec.rooms[index],spec.messages[index])
	elif id=="boss" and step==Rules.REMAINS and boss.dead:
		state.expeditions[area].stage = Rules.RETURN
		world.adventure.grant_materials(spec.materials)
		world.adventure.grant_materials({"rune_dust":3})
		world.hud.announce("Recovered " + spec.relic,objective())
	elif id=="keeper" and step==Rules.RETURN:
		state.expeditions[area].stage = Rules.DONE
		state.formulas.append(spec.formula)
		if area=="aeralis": state.known_spells.append(spec.reward)
		else: state.blueprints.append(spec.reward)
		world.audio.sfx("quest")
		world.hud.announce(reward_text(),spec.thanks)
	else: return false
	state._commit()
	return true

func can_damage_enemy(id: String) -> bool:
	return inside and id==boss.enemy_id and stage()==Rules.FIGHT

func mark_defeated(id: String) -> void:
	if can_damage_enemy(id) and boss.dead:
		state.expeditions[area].stage = Rules.REMAINS
		state._commit()
		world.hud.announce(spec.boss+" defeated",objective())

func line_clear(from: Vector3, to: Vector3, source: CollisionObject3D, victim: CollisionObject3D=null) -> bool:
	return world.adventure.line_clear(from,to,source,victim)

func reset_encounter() -> void:
	if not boss.dead:
		boss.health = boss.maximum_health
		boss.windup = 0
		boss.volley = 0
		boss.charge.hide()
		boss.warning_ring.hide()
		feedback_time = 0
		boss.cooldown = 1.5
		boss.stagger_time = 0
		boss.global_position = boss.home
		boss._update_label()

func _process(delta: float) -> void:
	visible = inside
	if feedback_time>0:
		if inside:
			world.adventure.feedback = feedback
			world.adventure.feedback_time = feedback_time
		feedback_time = maxf(0,feedback_time-delta)

func _build_dialog() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	dialog = ColorRect.new()
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.color = Color("161d2af5")
	layer.add_child(dialog)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 620
	column.add_theme_constant_override("separation",22)
	center.add_child(column)
	var title := Label.new()
	title.text = spec.keeper.to_upper() + "   /   " + world.atlas.quests[spec.id].name
	title.add_theme_font_size_override("font_size",24)
	title.modulate = Color(spec.color)
	column.add_child(title)
	speech = Label.new()
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.add_theme_font_size_override("font_size",18)
	column.add_child(speech)
	choice = Button.new()
	choice.custom_minimum_size.y = 44
	choice.pressed.connect(func():
		if dialog.visible and act("keeper"): close_dialog())
	column.add_child(choice)
	var back := Button.new()
	back.text = "Return"
	back.custom_minimum_size.y = 44
	back.pressed.connect(close_dialog)
	column.add_child(back)
	dialog.hide()

func open_dialog() -> void:
	world.player.dialog_open = true
	world.player.set_paused(true)
	speech.text = (spec.thanks if stage()==Rules.DONE else spec.offer) + "\n\n" + objective()
	choice.visible = stage() in [Rules.OFFER,Rules.RETURN]
	choice.text = "Return the " + spec.relic if stage()==Rules.RETURN else "Take the assignment"
	dialog.show()

func close_dialog() -> void:
	if dialog.visible:
		dialog.hide()
		world.player.dialog_open = false
		world.player.set_paused(false)
