extends "res://tools/benchmark_visual_polish.gd"
## Same paired scenarios, with viewport render timings and an unsorted frame trace.
## GPU timings may lag CPU observations; these are observations, not synchronized spans.
## Performance process/physics monitors refresh less often than frames. Zero-only GPU
## timings are marked unavailable; they do not mean rendering was free.
# Bracket the draw signals within each process-to-process interval. Keep missing
# or multiple draws unclassified instead of borrowing a previous frame's stamps.
var pre_draw_us := 0
var post_draw_us := 0
var draws_started := 0
var draws_ended := 0

func on_pre_draw() -> void:
	pre_draw_us = Time.get_ticks_usec()
	draws_started += 1

func on_post_draw() -> void:
	post_draw_us = Time.get_ticks_usec()
	draws_ended += 1

func _initialize() -> void:
	RenderingServer.frame_pre_draw.connect(on_pre_draw)
	RenderingServer.frame_post_draw.connect(on_post_draw)
	report_path = "res://build/visual-polish-timing.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): report_path = "res://build/" + arg.trim_prefix("--report=") + ".json"
	if "--no-vsync" in OS.get_cmdline_user_args(): DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	super._initialize()

func distribution(values: Array) -> Dictionary:
	var sorted = values.duplicate(); sorted.sort()
	return {"median": sorted[sorted.size()/2], "p95": sorted[mini(sorted.size()-1, ceili(sorted.size()*.95)-1)], "p99": sorted[mini(sorted.size()-1, ceili(sorted.size()*.99)-1)], "max": sorted.back()}

func sample(camera: Camera3D, origin: Vector3, eye: Vector3, target: Vector3, animate: Callable = Callable(), seconds: float = 5.0) -> Dictionary:
	# Diagnostic controls affect only this isolated process, never saved settings.
	if "--no-shadows" in OS.get_cmdline_user_args():
		for light in root.find_children("*", "Light3D", true, false): light.shadow_enabled=false
	var viewport := camera.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	camera.position=origin+eye; camera.look_at(origin+target)
	var warmup:=Time.get_ticks_usec()
	while Time.get_ticks_usec()-warmup<2000000:
		if animate.is_valid(): animate.call((Time.get_ticks_usec()-warmup)/1000000.0)
		await process_frame
	var trace: Array=[]; var times: Array=[]; var cpu: Array=[]; var gpu: Array=[]; var process: Array=[]; var physics: Array=[]; var draws: Array=[]
	var started:=Time.get_ticks_usec()
	var previous:=started
	var physics_count := Engine.get_physics_frames()
	var unclassified := 0
	draws_started = 0
	draws_ended = 0
	while Time.get_ticks_usec()-started<int(seconds*1000000):
		if animate.is_valid(): animate.call((Time.get_ticks_usec()-warmup)/1000000.0)
		await process_frame
		var now:=Time.get_ticks_usec()
		var interval: float=(now-previous)/1000.0
		var spans := [null, null, null]
		if draws_started == 1 and draws_ended == 1 and previous <= pre_draw_us and pre_draw_us <= post_draw_us and post_draw_us <= now:
			spans = [(pre_draw_us-previous)/1000.0, (post_draw_us-pre_draw_us)/1000.0, (now-post_draw_us)/1000.0]
		else:
			unclassified += 1
		previous = now
		draws_started = 0
		draws_ended = 0
		var physics_now := Engine.get_physics_frames()
		var render_cpu:=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		var render_gpu:=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		var process_ms:=Performance.get_monitor(Performance.TIME_PROCESS)*1000
		var physics_ms:=Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000
		var draw_count:=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		times.append(interval); cpu.append(render_cpu); gpu.append(render_gpu); process.append(process_ms); physics.append(physics_ms); draws.append(draw_count)
		trace.append([snappedf((now-started)/1000000.0,.0001),interval,render_cpu,render_gpu,process_ms,physics_ms,draw_count,
				spans[0], spans[1], spans[2], root.has_focus(), physics_now-physics_count, now])
		physics_count = physics_now
	assert(times.size()>10)
	var wall:=distribution(times)
	return {"unclassified_intervals":unclassified,"max_ms":wall.max,"frames":times.size(),"median_ms":wall.median,"p95_ms":wall.p95,"p99_ms":wall.p99,"render_cpu_ms":distribution(cpu),"render_gpu_ms":distribution(gpu),"gpu_timer_available":gpu.max()>0,"vsync":DisplayServer.window_get_vsync_mode(),"shadows_disabled":"--no-shadows" in OS.get_cmdline_user_args(),"process_ms":distribution(process),"physics_ms":distribution(physics),"draw_calls":distribution(draws),"trace_columns":["elapsed_s","wall_ms","render_cpu_ms","render_gpu_ms","process_ms","physics_ms","draw_calls",
			"pre_draw_ms","draw_signals_ms","post_draw_ms","focused_at_end","physics_ticks","end_ticks_us"],"trace":trace}
