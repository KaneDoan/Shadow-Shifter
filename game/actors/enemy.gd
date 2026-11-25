extends CharacterBody2D

signal died(enemy, source)
const Rules = preload("res://core/rules.gd")
enum Mode { PATROL, ENGAGE, INVESTIGATE, ALERT, DEAD }

var enemy_id := "guard"
var display_name := "Guard"
var attack_style := "blade"
var visual_role := "guard"
var ai_enabled := true
var is_boss := false
var escape_override := false
var mode := Mode.PATROL
var shadow_system
var shadow_anchor
var visual
var player
var mission
var facing := Vector2.DOWN
var patrol_points: Array[Vector2] = []
var patrol_waits: Array[float] = []
var patrol_faces: Array[Vector2] = []
var patrol_index := 0
var patrol_speed := 48.0
var wait_timer := 0.0
var suspicion := 0.0
var last_seen := Vector2.ZERO
var investigate_time := 0.0
var attack_elapsed := -1.0
var attack_direction := Vector2.RIGHT
var attack_fired := false
var cone_points := PackedVector2Array()
var body_discovered := false

func _ready() -> void:
	add_to_group("enemies")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	var collider := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	collider.shape = circle
	add_child(collider)
	visual = preload("res://actors/actor_visual.gd").new()
	visual.role = visual_role
	# Each role now has its own sprite set, so enemies keep their original colours.
	visual.tint = Color.WHITE
	visual.accent = Color("e8bb70") if not is_boss else Color("f7b3d8")
	add_child(visual)
	shadow_anchor = preload("res://world/shadow_anchor.gd").new()
	shadow_anchor.owner_actor = self
	shadow_anchor.anchor_id = enemy_id + "_shadow"
	shadow_anchor.position = Vector2(0, 9)
	add_child(shadow_anchor)
	if is_instance_valid(shadow_system):
		shadow_system.register_anchor(shadow_anchor)

func is_alive() -> bool:
	return mode != Mode.DEAD

func take_hit(source: Node) -> bool:
	if not is_alive():
		return false
	mode = Mode.DEAD
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	attack_elapsed = -1.0
	visual.dead = true
	visual.attacking = false
	shadow_anchor.set_active(false)
	died.emit(self, source)
	queue_redraw()
	return true

func can_see(point: Vector2) -> bool:
	if not Rules.in_cone(global_position, facing, point, 160.0, 75.0):
		return false
	return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, point, 1)).is_empty()

func _physics_process(delta: float) -> void:
	if not is_alive() or not ai_enabled:
		return
	_update_cone()
	var sees_player: bool = is_instance_valid(player) and player.is_alive() and not player.is_hidden() and can_see(player.global_position)
	if sees_player:
		last_seen = player.global_position
		suspicion = minf(1.0, suspicion + delta / 0.3)
		if suspicion >= 1.0:
			mode = Mode.ENGAGE
			if is_instance_valid(mission):
				mission.confirm_detection(self)
	else:
		suspicion = maxf(0.0, suspicion - delta / 0.15)
		if mode == Mode.ENGAGE and attack_elapsed < 0.0:
			mode = Mode.INVESTIGATE
			investigate_time = 3.0
	if escape_override:
		visual.facing = facing
		visual.moving = true
		queue_redraw()
		return
	if attack_elapsed >= 0.0:
		_tick_attack(delta)
	elif mode == Mode.ENGAGE and sees_player:
		var offset: Vector2 = player.global_position - global_position
		facing = offset.normalized()
		var desired_range := 140.0 if attack_style == "shot" else (64.0 if attack_style == "thrust" else 48.0)
		if offset.length() <= desired_range:
			attack_elapsed = 0.0
			attack_direction = facing
			attack_fired = false
			velocity = Vector2.ZERO
		else:
			# Chasing guards close in 20% faster than before (82 px/s).
			velocity = facing * 98.0
			move_and_slide()
	elif mode == Mode.INVESTIGATE:
		investigate_time -= delta
		var offset := last_seen - global_position
		if offset.length() > 5.0 and can_see(last_seen):
			facing = offset.normalized()
			velocity = facing * 72.0
			move_and_slide()
		else:
			velocity = Vector2.ZERO
		if investigate_time <= 0.0:
			mode = Mode.ALERT
	else:
		_tick_patrol(delta)
	if is_instance_valid(mission):
		mission.request_guard_door(self)
	visual.facing = facing
	visual.moving = velocity.length_squared() > 4.0
	visual.attacking = attack_elapsed >= 0.0
	queue_redraw()

func _tick_patrol(delta: float) -> void:
	velocity = Vector2.ZERO
	if wait_timer > 0.0:
		wait_timer -= delta
		return
	if patrol_points.is_empty():
		return
	var target := patrol_points[patrol_index]
	var to_target := target - global_position
	if to_target.length() <= maxf(2.0, patrol_speed * delta):
		global_position = target
		wait_timer = patrol_waits[patrol_index] if patrol_index < patrol_waits.size() else 0.4
		if patrol_index < patrol_faces.size() and patrol_faces[patrol_index] != Vector2.ZERO:
			facing = patrol_faces[patrol_index]
		patrol_index = (patrol_index + 1) % patrol_points.size()
	else:
		var waypoint: Vector2 = target
		if is_instance_valid(mission) and not _clear_attack_line(target):
			waypoint = mission.level.navigation_target(global_position, target)
		var offset := waypoint - global_position
		facing = offset.normalized()
		velocity = facing * minf(patrol_speed, offset.length() / maxf(delta, 0.001))
		move_and_slide()

func _tick_attack(delta: float) -> void:
	attack_elapsed += delta
	var windup := 0.65 if attack_style == "shot" else (0.6 if attack_style == "thrust" else 0.45)
	velocity = Vector2.ZERO
	if attack_elapsed >= windup and attack_elapsed < windup + 0.12:
		if attack_style == "shot":
			if not attack_fired:
				var projectile = preload("res://actors/projectile.gd").new()
				projectile.direction = attack_direction
				projectile.source = self
				get_parent().add_child(projectile)
				projectile.global_position = global_position + attack_direction * 14.0
				attack_fired = true
		else:
			velocity = attack_direction * 120.0
			move_and_slide()
			var reach := attack_reach()
			var angle := attack_arc()
			if is_instance_valid(player) and player.is_alive() and not player.is_hidden():
				if Rules.in_cone(global_position, attack_direction, player.global_position, reach, angle) and _clear_attack_line(player.global_position):
					player.take_hit(self)
	if attack_elapsed >= windup + 0.7:
		attack_elapsed = -1.0

func _clear_attack_line(point: Vector2) -> bool:
	return get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, point, 1)).is_empty()

func attack_reach() -> float:
	return 52.0 if attack_style == "thrust" else 36.0

func attack_arc() -> float:
	return 40.0 if attack_style == "thrust" else 90.0

func attack_warning_polygon() -> PackedVector2Array:
	var windup := 0.6 if attack_style == "thrust" else 0.45
	if attack_style == "shot" or attack_elapsed < 0.0 or attack_elapsed >= windup + 0.12:
		return PackedVector2Array()
	var points := PackedVector2Array([Vector2.ZERO])
	for index in range(17):
		var angle := attack_direction.angle() + deg_to_rad(attack_arc() * (float(index) / 16.0 - 0.5))
		points.append(Vector2.from_angle(angle) * attack_reach())
	points.append(Vector2.ZERO)
	return points

func _update_cone() -> void:
	cone_points = PackedVector2Array([Vector2.ZERO])
	for index in range(17):
		var angle := facing.angle() + deg_to_rad(-37.5 + 75.0 * float(index) / 16.0)
		var endpoint := global_position + Vector2.from_angle(angle) * 160.0
		var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, endpoint, 1))
		if not hit.is_empty():
			endpoint = hit["position"]
		cone_points.append(to_local(endpoint))

func _draw() -> void:
	if not is_alive():
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.55))
		draw_circle(Vector2(0, 5), 9, Color(0.3, 0.05, 0.1, 0.65))
		draw_set_transform(Vector2.ZERO)
		return
	if cone_points.size() >= 3:
		var color := Color(0.9, 0.59, 0.2, 0.07 + suspicion * 0.11)
		if mode == Mode.ENGAGE:
			color = Color(1.0, 0.24, 0.2, 0.17)
		draw_colored_polygon(cone_points, color)
		draw_polyline(cone_points, Color(color.r, color.g, color.b, 0.3), 0.7)
	if suspicion > 0.01:
		draw_rect(Rect2(-10, -31, 20, 2), Color("292638"))
		draw_rect(Rect2(-10, -31, 20 * suspicion, 2), Color("ffb065"))
	if attack_elapsed >= 0.0:
		var windup := 0.65 if attack_style == "shot" else (0.6 if attack_style == "thrust" else 0.45)
		if attack_elapsed < windup + 0.12:
			var color := Color("ff654f") if attack_elapsed >= windup else Color("f2b95b")
			if attack_style == "shot":
				draw_line(attack_direction * 12.0, attack_direction * 145.0, color, 1.5)
			else:
				var warning := attack_warning_polygon()
				draw_colored_polygon(warning, Color(color.r, color.g, color.b, 0.28 if attack_elapsed >= windup else 0.12))
				draw_polyline(warning, color, 1.0)
			draw_arc(Vector2.ZERO, 11.0, 0, TAU * minf(1.0, attack_elapsed / windup), 20, color, 1.0)
	if is_boss:
		# Bobbing red arrow above his crown marks the assassination target.
		var tip := Vector2(0, -38 + sin(Time.get_ticks_msec() / 160.0) * 2.0)
		var arrow := PackedVector2Array([tip, tip + Vector2(-6, -8), tip + Vector2(-2.5, -8), tip + Vector2(-2.5, -15), tip + Vector2(2.5, -15), tip + Vector2(2.5, -8), tip + Vector2(6, -8)])
		draw_colored_polygon(arrow, Color("ff3b47"))
		draw_polyline(arrow + PackedVector2Array([tip]), Color(0.18, 0.02, 0.05), 1.0)
