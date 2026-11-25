extends CharacterBody2D

signal shifted(from_pos: Vector2, to_pos: Vector2)
signal emerged
signal died(source)
signal attack_started

enum State { PHYSICAL, SHADOW, RIDING, DEAD }
var state := State.PHYSICAL
var input_enabled := true
var movement_override := Vector2.ZERO
var shadow_system
var mission
var combat_system
var current_anchor
var visual
var aim_direction := Vector2.RIGHT
var last_safe_position := Vector2.ZERO
var attack_buffer := 0.0
var attack_phase := 0.0
var has_gate_key := false
var eject_timer := -1.0
var attack_elapsed := -1.0
var attack_direction := Vector2.RIGHT
var swing_hits: Dictionary = {}
var marker_time := 0.0
var facing_marker: Node2D

func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	var collider := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	collider.shape = circle
	add_child(collider)
	visual = preload("res://actors/actor_visual.gd").new()
	# The assassin sprite carries her own crimson-and-black palette, so it is not tinted.
	visual.tint = Color.WHITE
	add_child(visual)
	# Added after the sprite so the facing arrow stays visible when she aims upward.
	facing_marker = Node2D.new()
	facing_marker.draw.connect(_draw_facing_marker)
	add_child(facing_marker)
	last_safe_position = global_position

func is_hidden() -> bool:
	return state == State.SHADOW or state == State.RIDING

func is_alive() -> bool:
	return state != State.DEAD

func request_shift(anchor: Node) -> bool:
	if state == State.DEAD or not is_instance_valid(shadow_system):
		return false
	return shadow_system.try_shift(self, anchor)

func attach_anchor(anchor: Node) -> void:
	var from_pos := global_position
	current_anchor = anchor
	state = State.RIDING if is_instance_valid(anchor.owner_actor) else State.SHADOW
	global_position = anchor.global_position
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	attack_buffer = 0.0
	attack_phase = 0.0
	attack_elapsed = -1.0
	visual.attacking = false
	eject_timer = -1.0
	visual.visible = false
	facing_marker.queue_redraw()
	shifted.emit(from_pos, global_position)

func emerge() -> bool:
	if not is_hidden() or not is_instance_valid(shadow_system):
		return false
	return shadow_system.try_emerge(self)

func finish_emerge(at: Vector2) -> void:
	global_position = at
	last_safe_position = at
	current_anchor = null
	state = State.PHYSICAL
	velocity = Vector2.ZERO
	collision_layer = 2
	collision_mask = 1
	eject_timer = -1.0
	visual.visible = true
	emerged.emit()

func request_attack() -> bool:
	if state == State.RIDING and is_instance_valid(current_anchor) and is_instance_valid(current_anchor.owner_actor):
		var victim = current_anchor.owner_actor
		if victim.has_method("take_hit") and victim.is_alive():
			victim.take_hit(self)
			shadow_system.try_emerge(self, true)
			return true
	if state != State.PHYSICAL:
		return false
	attack_buffer = 0.12
	if attack_elapsed < 0.0:
		_start_attack()
	return true

func _start_attack() -> void:
	attack_buffer = 0.0
	attack_elapsed = 0.0
	attack_direction = aim_direction
	swing_hits.clear()
	visual.attacking = true
	attack_started.emit()

func _tick_attack(delta: float) -> void:
	attack_buffer = maxf(0.0, attack_buffer - delta)
	if attack_elapsed < 0.0:
		return
	attack_elapsed += delta
	if attack_elapsed >= 0.04 and attack_elapsed <= 0.14 and is_instance_valid(combat_system):
		combat_system.resolve_swing(self, global_position, attack_direction, 42.0, 110.0, swing_hits)
	if attack_elapsed >= 0.32:
		attack_elapsed = -1.0
		visual.attacking = false
		if attack_buffer > 0.0:
			_start_attack()
	queue_redraw()

func take_hit(source: Node) -> bool:
	if state != State.PHYSICAL:
		return false
	state = State.DEAD
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	attack_elapsed = -1.0
	visual.dead = true
	visual.attacking = false
	facing_marker.queue_redraw()
	died.emit(source)
	return true

func handle_primary(shift_held: bool, target: Vector2) -> void:
	if shift_held:
		attack_buffer = 0.0
		var anchor = shadow_system.anchor_at(target)
		if is_instance_valid(anchor):
			request_shift(anchor)
		else:
			shadow_system.show_feedback("SELECT A SHADOW")
	else:
		request_attack()

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or state == State.DEAD:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_primary(Input.is_physical_key_pressed(KEY_SHIFT), get_global_mouse_position())
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			if not Input.is_physical_key_pressed(KEY_SHIFT):
				request_attack()
		elif event.physical_keycode == KEY_E:
			if is_hidden():
				emerge()
			elif is_instance_valid(mission):
				mission.try_interact(self)
			else:
				for door in get_tree().get_nodes_in_group("doors"):
					if door.try_interact(self):
						break
		elif event.physical_keycode == KEY_R:
			if is_instance_valid(mission):
				mission.request_restart()
			else:
				get_tree().reload_current_scene()

func _physics_process(delta: float) -> void:
	if marker_time > 0.0:
		marker_time = maxf(0.0, marker_time - delta)
		queue_redraw()
	if state == State.DEAD:
		return
	if is_hidden():
		if is_instance_valid(current_anchor):
			global_position = current_anchor.global_position
			if not current_anchor.active and eject_timer < 0.0:
				eject_timer = 1.0
				shadow_system.show_feedback("SHADOW FADING — SHIFT OR EMERGE")
		else:
			eject_timer = 0.0
		if eject_timer >= 0.0:
			eject_timer -= delta
			if eject_timer <= 0.0:
				if not shadow_system.try_emerge(self, true):
					eject_timer = 0.2
		return
	_tick_attack(delta)
	var movement := movement_override
	if input_enabled:
		movement.x = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		movement.y = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		var mouse_offset := get_global_mouse_position() - global_position
		if mouse_offset.length_squared() > 4.0:
			aim_direction = mouse_offset.normalized()
	var target_velocity := movement.normalized() * 140.0 * (0.65 if attack_elapsed >= 0.0 else 1.0)
	velocity = velocity.move_toward(target_velocity, (1200.0 if movement != Vector2.ZERO else 1800.0) * delta)
	move_and_slide()
	last_safe_position = global_position
	visual.facing = aim_direction
	visual.moving = velocity.length_squared() > 4.0
	facing_marker.queue_redraw()

func _draw_facing_marker() -> void:
	if state != State.PHYSICAL:
		return
	# Arrow around her feet pointing where the mouse aims, which is where she strikes.
	var side := aim_direction.orthogonal()
	var tip := aim_direction * 25.0
	var base := aim_direction * 17.0
	var arrow := PackedVector2Array([tip, base + side * 5.0, base + aim_direction * 2.5, base - side * 5.0])
	facing_marker.draw_colored_polygon(arrow, Color(0.78, 0.62, 1.0, 0.8))
	facing_marker.draw_polyline(arrow + PackedVector2Array([tip]), Color(0.08, 0.04, 0.16, 0.85), 1.0)

func _draw() -> void:
	if marker_time > 0.0:
		# "You are here" arrow above her head; it fades out over the last second.
		var alpha := minf(1.0, marker_time)
		var bob := sin(marker_time * 6.0) * 3.0
		var tip := Vector2(0, -50 + bob)
		var colour := Color(0.85, 0.7, 1.0, alpha)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -9), tip + Vector2(-3, -9), tip + Vector2(-3, -17), tip + Vector2(3, -17), tip + Vector2(3, -9), tip + Vector2(7, -9)]), colour)
		draw_polyline(PackedVector2Array([tip, tip + Vector2(-7, -9), tip + Vector2(-3, -9), tip + Vector2(-3, -17), tip + Vector2(3, -17), tip + Vector2(3, -9), tip + Vector2(7, -9), tip]), Color(0.1, 0.05, 0.2, alpha), 1.0)
		draw_string(ThemeDB.fallback_font, tip + Vector2(-10, -21), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, colour)
	if attack_elapsed >= 0.04 and attack_elapsed <= 0.2:
		var t := clampf((attack_elapsed - 0.04) / 0.16, 0.0, 1.0)
		var start := attack_direction.angle() - 1.05 + t * 1.5
		draw_arc(Vector2.ZERO, 27.0 + 9.0 * t, start, start + 1.35, 16, Color(0.76, 0.9, 1.0, 1.0 - t), 3.0)
