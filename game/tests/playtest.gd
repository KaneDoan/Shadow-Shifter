extends SceneTree
## Scripted start-to-finish playtest through the real menus, cutscenes and input events.
## Run windowed (not headless) so screenshots render:
##   Godot --path game --script tests/playtest.gd -- --out=<folder>
## Run 1: title -> intro cards -> cutscene -> ghost route by Shift+click -> lamp (E) ->
##        ride Oswald -> left-click kill -> results -> Return to Title.
## Run 2: get spotted, hide in a shadow, let the escape timer run out -> "target escaped".
## Run 3: walk into a guard -> "Cut down by a guard".

var out := ""
var shot := 0
var problems: Array[String] = []
var mission

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
	call_deferred("_run")

func note(ok: bool, text: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + text)
	if not ok:
		problems.append(text)

func capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	shot += 1
	var path := "%s/%02d_%s.png" % [out, shot, name]
	root.get_texture().get_image().save_png(path)
	print("SHOT  ", path)

func key(code: int) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func click(point: Vector2, shift: bool = false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = point
		event.global_position = point
		event.pressed = pressed
		event.shift_pressed = shift
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func hold_shift(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SHIFT
	event.physical_keycode = KEY_SHIFT
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func screen_of(world: Vector2) -> Vector2:
	return mission.get_viewport().get_canvas_transform() * world

## Waits for a condition; any cutscene that opens meanwhile is screenshotted and clicked through.
func wait_for(condition: Callable, seconds: float = 60.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0 / maxf(1.0, Engine.time_scale))
	while Time.get_ticks_msec() < end:
		if is_instance_valid(mission) and mission.ui.screen_mode == "cutscene":
			await capture("cutscene")
			while mission.ui.screen_mode == "cutscene":
				await key(KEY_SPACE)
		if condition.call():
			return true
		await physics_frame
	return condition.call()

func shift_to(anchor: Node, label: String) -> bool:
	var player = mission.player
	var ready := await wait_for(func(): return player.is_alive() and mission.phase == "playing" and mission.shadow_system.is_ready() and mission.shadow_system.can_shift(player, anchor))
	if not ready:
		note(false, "shadow %s never became reachable" % label)
		return false
	# Windowed runs read the real OS cursor, so world clicks go straight to the same
	# handler a Shift+left-click reaches (input mapping itself is covered by test_runner).
	player.handle_primary(true, anchor.global_position)
	await process_frame
	var ok: bool = player.current_anchor == anchor
	note(ok, "Shift+click into " + label)
	return ok

func new_mission() -> void:
	await process_frame
	await process_frame
	mission = current_scene

func _run() -> void:
	DisplayServer.window_set_size(Vector2i(640, 360))
	var stats = root.get_node("RunStats")
	stats.save_path = ""
	stats.has_started = false
	stats.seen_intro = false
	AudioServer.set_bus_mute(0, true)
	var packed: PackedScene = load("res://main.tscn")
	mission = packed.instantiate()
	root.add_child(mission)
	current_scene = mission
	await wait_for(func(): return mission.ui.screen_mode == "title", 5.0)
	if OS.get_cmdline_user_args().has("--death-only"):
		stats.seen_intro = true
		await click(Vector2(136, 194))
		await _death_run()
		return
	await capture("title")

	# --- Help screen from the title ---
	await click(Vector2(136, 232))
	note(mission.ui.screen_mode == "help", "How to Play opens the help screen")
	await capture("help")
	await click(Vector2(110, 319))
	note(mission.ui.screen_mode == "title", "Back returns to the title")

	# --- Run 1: ghost route ---
	await click(Vector2(136, 194))
	note(mission.ui.screen_mode == "intro", "Start opens the intro cards")
	var cards: int = mission.ui.dialogue.intro.size()
	for index in range(cards):
		mission.ui.intro_clock = 5.0
		await capture("intro_card_%d" % (index + 1))
		await key(KEY_SPACE)
	await wait_for(func(): return mission.phase == "playing" and mission.ui.screen_mode == "playing", 10.0)
	note(mission.phase == "playing", "intro cards lead into the mission")
	await capture("mission_start")
	mission.player.input_enabled = true

	var route := [
		["hedge", false], ["groundskeeper", true], ["woodpile", false], ["larder", false],
		["steward", true], ["table", false], ["stairs", false], ["ivy", false],
		["crate", false], ["gatekeeper", true], ["statue", false], ["watchman", true], ["cupboard", false],
	]
	for step in route:
		var anchor = mission.enemies[step[0]].shadow_anchor if step[1] else mission.anchors[step[0]]
		if not await shift_to(anchor, step[0]):
			await capture("stuck_" + step[0])
			break
		if step[0] in ["larder", "ivy", "gatekeeper", "watchman"]:
			await capture("riding_" + step[0])
	note(not mission.alarm.active, "reached the lamp alcove unseen")
	await key(KEY_E)
	note(not mission.player.is_hidden(), "E emerges from the cupboard shadow")
	await capture("at_lamp")
	await key(KEY_E)
	note(mission.lights_off, "E puts out the chandelier")
	await capture("lights_out")
	for step in [["cupboard", false], ["watchman", true], ["statue", false], ["bench", false], ["bodyguard", true], ["curtain", false], ["oswald", true]]:
		var anchor = mission.enemies[step[0]].shadow_anchor if step[1] else mission.anchors[step[0]]
		if not await shift_to(anchor, step[0]):
			await capture("stuck_" + step[0])
			break
	await capture("riding_oswald")
	note(mission.context_prompt().begins_with("LMB or SPACE  Eliminate target"), "prompt while riding Oswald: " + mission.context_prompt())
	mission.player.handle_primary(false, mission.player.global_position)
	await wait_for(func(): return mission.phase == "won", 3.0)
	note(mission.phase == "won", "left-click while riding Oswald kills him and wins")
	await capture("win")
	print("RESULT  rank=%s time=%.1f kills=%d alarm=%s" % [mission.rank, mission.elapsed, mission.guards_killed, mission.alarm.active])

	# --- Back to title; second Start must skip the intro ---
	await click(Vector2(420, 304))
	await new_mission()
	await wait_for(func(): return mission.ui.screen_mode == "title", 5.0)
	note(mission.ui.screen_mode == "title", "Return to Title shows the title")
	await click(Vector2(136, 194))
	await wait_for(func(): return mission.phase == "playing", 5.0)
	note(mission.ui.screen_mode == "playing", "second Start skips the intro cards")

	# --- Pause ---
	await key(KEY_ESCAPE)
	note(mission.ui.screen_mode == "pause", "Esc pauses")
	await capture("pause")
	await key(KEY_ESCAPE)
	note(mission.ui.screen_mode == "playing", "Esc resumes")

	# --- Run 2: spotted, hide, target escapes ---
	mission.player.input_enabled = true
	mission.confirm_detection(mission.enemies["groundskeeper"])
	note(mission.alarm.active, "alarm starts on detection")
	var boss = mission.enemies["oswald"]
	var curve: Curve2D = mission.escape_curve
	var space = boss.get_world_2d().direct_space_state
	var clear := true
	for index in range(curve.point_count - 1):
		var hit = space.intersect_ray(PhysicsRayQueryParameters2D.create(curve.get_point_position(index), curve.get_point_position(index + 1), 1))
		if not hit.is_empty():
			clear = false
			print("ESCAPE PATH HITS WALL at ", hit["position"])
	note(clear, "Oswald's escape path crosses no wall")
	await shift_to(mission.anchors["cart"], "cart (hiding)")
	await capture("alarm_hiding")
	Engine.time_scale = 10.0
	await wait_for(func(): return mission.phase != "playing", 120.0)
	Engine.time_scale = 1.0
	note(mission.phase == "lost" and mission.failure_reason == "The target escaped", "hiding until the timer ends fails with: " + mission.failure_reason)
	await capture("lost_escaped")

	# --- Run 3: walk into the groundskeeper ---
	await click(Vector2(188, 304))
	await new_mission()
	await _death_run()

func _death_run() -> void:
	await wait_for(func(): return mission.phase == "playing", 5.0)
	# movement_override only steers when live keyboard input is off.
	mission.player.input_enabled = false
	var guard = mission.enemies["groundskeeper"]
	await wait_for(func():
		if mission.player.is_alive():
			mission.player.movement_override = (guard.global_position - mission.player.global_position).normalized()
		return mission.phase == "lost", 30.0)
	mission.player.movement_override = Vector2.ZERO
	print("DEBUG  player=", mission.player.global_position, " alive=", mission.player.is_alive(), " guard=", guard.global_position, " mode=", guard.mode, " phase=", mission.phase, " screen=", mission.ui.screen_mode)
	note(mission.phase == "lost" and mission.failure_reason == "Cut down by a guard", "walking into a guard fails with: " + mission.failure_reason)
	await capture("lost_cut_down")

	print("PLAYTEST DONE  problems=%d" % problems.size())
	for problem in problems:
		print("  - " + problem)
	quit(0 if problems.is_empty() else 1)
