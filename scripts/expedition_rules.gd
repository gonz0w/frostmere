extends RefCounted
## Stages are ordered. A missing record means the offer has never been accepted.
enum { OFFER, FIRST, SECOND, FIGHT, REMAINS, RETURN, DONE }
const ROUTES = {
	"threshold":{
		"id":"cold_hold", "keeper":"Rook", "boss":"Vacuum Carapace", "relic":"research spool",
		"rooms":["Decontamination","Specimen Gallery","Coolant Pumps"], "control":"relay",
		"points":{"keeper":Vector3(-10,0,25),"first":Vector3(39,0,2),"second":Vector3(26,0,-17),
			"cache_a":Vector3(25,0,-5),"cache_b":Vector3(40,0,-19),"boss":Vector3(34,0,-32)},
		"formula":"pressure_seal", "reward":"coilbreaker", "materials":{"station_alloy":10,"navigation_cell":5,"steel_ingot":4},
		"kit":{"station_round":40},"hp":420,"color":"78ede3",
		"offer":"The lab keeps sending me the all-clear. Through the screaming. The east hull has two doors into Cold Hold. Reset the relays and bring me the research spool.",
		"messages":["Inspection 41 · All seals sound. One inspector missing. Inspection 42 submitted from inside specimen.","Inspection 42 · Interior warm. Teeth in excellent order. Declining the promotion."],
		"thanks":"Those are my initials. I signed a blank inspection in March. Never doing that again."},
	"aeralis":{
		"id":"observatory", "keeper":"Ione", "boss":"Astral Manta", "relic":"star chart",
		"rooms":["Mooring Court","Lens Garden","Observatory"], "control":"anchor",
		"points":{"keeper":Vector3(-7.35,0,26),"first":Vector3(-11,0,40),"second":Vector3(22,0,33),
			"cache_a":Vector3(-1,0,33),"cache_b":Vector3(12,0,42),"boss":Vector3(17,0,64)},
		"formula":"skyglass_ward","reward":"prism_lance","materials":{"aether_shard":6,"star_alloy":5},
		"kit":{"aether_shard":2},"hp":475,"color":"ae96ff",
		"offer":"The view is spectacular. We used to have a floor to enjoy it from. Set the two chart anchors and take my sky back from the thing that swallowed it.",
		"messages":["A thin line of starlight runs east, through the lens garden.","The lenses focus south. A shadow with a wingspan of seven stars passes over the chart."],
		"thanks":"There. North again. For three weeks I’ve been navigating by a very bright kitchen window."},
	"crucible":{
		"id":"debt_furnace","keeper":"Venn","boss":"Slag Devourer","relic":"signed contract",
		"rooms":["Chain Landing","Slag Gallery","Pressure Vault"],"control":"feed valve",
		"points":{"keeper":Vector3(7.35,0,26),"first":Vector3(11,0,34),"second":Vector3(-22,0,41),
			"cache_a":Vector3(1,0,42),"cache_b":Vector3(-12,0,33),"boss":Vector3(-17,0,64)},
		"formula":"soulbound_temper","reward":"cinderburst","materials":{"soul_ember":9,"cinder_alloy":10},
		"kit":{"hell_round":48},"hp":560,"color":"ff7135",
		"offer":"My employment agreement survived every signatory. Including me. Shut both feed valves and fetch the original from the pressure vault. Mind the teeth.",
		"messages":["The first chain slips. The feed runs west, under the slag gallery.","The last furnace coughs up a brass nameplate. It reads EMPLOYEE OF THE CENTURY."],
		"thanks":"You’ve brought my contract! Now for my resignation. A small fire should do."}
}

static func valid(data: Dictionary) -> bool:
	var records: Variant = data.get("expeditions",{})
	if not records is Dictionary: return false
	for key in records:
		if key not in ROUTES: return false
		var record: Variant = records[key]
		if not record is Dictionary or record.size()!=2 or not record.get("caches") is Array: return false
		var stage: Variant = record.get("stage")
		if not (stage is int or stage is float) or not is_finite(float(stage)) or stage<FIRST or stage>DONE or stage!=int(stage): return false
		var seen := []
		for cache in record.caches:
			if cache not in ["cache_a","cache_b"] or cache in seen: return false
			seen.append(cache)
		if key=="threshold" and not data.get("threshold",{}).get("air",false): return false
		var needs := ["convergence"] if key=="threshold" else ["threshold"] if key=="aeralis" else ["returning_light","winter_siege","broken_seal"]
		for prerequisite in needs:
			if prerequisite not in data.get("story_completed",[]): return false
	for key in ROUTES:
		var route: Dictionary = ROUTES[key]
		var done: bool = records.get(key,{}).get("stage",0)==DONE
		var rewards: Variant = data.get("known_spells" if key=="aeralis" else "blueprints",[])
		if not rewards is Array or not data.get("formulas",[]) is Array: return false
		if rewards.count(route.reward)!=int(done) or data.get("formulas",[]).count(route.formula)!=int(done): return false
	return true
