class_name WeaveEffects
extends RefCounted

# Self-contained factory for all 6 weaves + quarterstaff arc + illusion smoke
# + Fire weave 5s illumination zones + Myrddraal/Red Sister visual cues.
# Fire+Fire: Fireball (3 dmg, small explosion, lights area for 5s)
# Air+Air: Gust (pushes enemies back, 0 dmg)
# Earth+Earth: Ground Eruption (2 dmg in circle around player)
# Fire+Air: Lightning at cursor (4 dmg, 1.0s delay with telegraph, lights area for 5s)
# Fire+Earth: Burning ground (4.0s duration, 1 dmg/sec, lights area for 5s)
# Air+Earth: Stone barrier (blocks enemies and Red Sister line-of-sight for 5.0s)


static func _make_light(color: Color, energy: float, scale_val: float) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = load("res://assets/ui/light_radial.png")
	light.color = color
	light.energy = energy
	light.texture_scale = scale_val
	return light


static func spawn_fire_light_zone(parent: Node, pos: Vector2, radius: float = 175.0, duration: float = 5.0) -> void:
	if not is_instance_valid(parent):
		return
	var zone := FireLightZoneFX.new()
	zone.position = pos
	zone.radius = radius
	zone.duration = duration
	zone.z_index = 2
	parent.add_child(zone)


static func spawn_shadow_burst(parent: Node, pos: Vector2) -> void:
	if not is_instance_valid(parent):
		return
	var fx := ShadowBurstFX.new()
	fx.position = pos
	fx.z_index = 24
	parent.add_child(fx)


static func spawn_link_sever_burst(parent: Node, pos: Vector2) -> void:
	if not is_instance_valid(parent):
		return
	var fx := LinkSeverFX.new()
	fx.position = pos
	fx.z_index = 26
	parent.add_child(fx)


static func spawn_bind_flash(parent: Node, pos: Vector2) -> void:
	if not is_instance_valid(parent):
		return
	var fx := BindFlashFX.new()
	fx.position = pos
	fx.z_index = 28
	parent.add_child(fx)


static func spawn_damage_number(parent: Node, pos: Vector2, amount: int, glancing: bool = false) -> void:
	if not is_instance_valid(parent):
		return
	var fx := DamageNumberFX.new()
	fx.position = pos
	fx.damage_text = "-%d" % amount if not glancing else "-%d (glancing)" % amount
	fx.is_glancing = glancing
	fx.z_index = 35
	parent.add_child(fx)


static func spawn_staff_arc(parent: Node, pos: Vector2, dir: Vector2, reach: float, half_arc: float) -> void:
	var fx := StaffArcFX.new()
	fx.position = pos
	fx.dir_angle = dir.angle()
	fx.reach = reach
	fx.half_arc = half_arc
	fx.z_index = 20
	parent.add_child(fx)


static func spawn_illusion_poof(parent: Node, pos: Vector2) -> void:
	var fx := IllusionPoofFX.new()
	fx.position = pos
	fx.z_index = 25
	parent.add_child(fx)


static func spawn_fireball(parent: Node, pos: Vector2, dir: Vector2) -> void:
	AudioManager.play_sfx("fireball_cast", -2.0, 0.08)
	var fb := FireballFX.new()
	fb.position = pos
	fb.direction = dir.normalized()
	fb.z_index = 22
	fb.add_child(_make_light(Color(1.0, 0.42, 0.16), 1.6, 1.5))
	parent.add_child(fb)


static func spawn_gust(parent: Node, pos: Vector2, dir: Vector2) -> void:
	AudioManager.play_sfx("gust", -1.5, 0.08)
	GameState.request_shake(4.0, 0.18)
	var gust := GustFX.new()
	gust.position = pos
	gust.dir = dir.normalized()
	gust.z_index = 22
	gust.add_child(_make_light(Color(0.56, 0.85, 1.0), 1.1, 1.6))
	parent.add_child(gust)


static func spawn_eruption(parent: Node, pos: Vector2) -> void:
	AudioManager.play_sfx("eruption", -1.0, 0.06)
	GameState.request_shake(12.0, 0.32)
	var erupt := EruptionFX.new()
	erupt.position = pos
	erupt.z_index = 18
	erupt.add_child(_make_light(Color(0.95, 0.62, 0.28), 1.3, 2.2))
	parent.add_child(erupt)


static func spawn_lightning(parent: Node, target_pos: Vector2) -> void:
	AudioManager.play_sfx("lightning_charge", -3.0, 0.05)
	var bolt := LightningFX.new()
	bolt.position = target_pos
	bolt.z_index = 30
	parent.add_child(bolt)


static func spawn_burning_ground(parent: Node, target_pos: Vector2) -> void:
	AudioManager.play_sfx("burn_cast", -2.0, 0.08)
	GameState.request_shake(5.0, 0.16)
	var patch := BurningGroundFX.new()
	patch.position = target_pos
	patch.z_index = 4
	patch.add_child(_make_light(Color(1.0, 0.38, 0.14), 1.4, 2.1))
	parent.add_child(patch)
	# Fire+Earth lights the area for 5 seconds and suppresses shadows
	spawn_fire_light_zone(parent, target_pos, 180.0, 5.0)


static func spawn_stone_barrier(parent: Node, target_pos: Vector2, aim_dir: Vector2) -> void:
	AudioManager.play_sfx("stone_rise", -1.5, 0.06)
	GameState.request_shake(7.0, 0.2)
	var wall := StoneBarrierFX.new()
	wall.position = target_pos
	var perp_angle: float = aim_dir.angle() + PI * 0.5
	wall.barrier_angle = clampf(wrapf(perp_angle, -PI * 0.5, PI * 0.5), -0.75, 0.75)
	wall.z_index = 10
	parent.add_child(wall)


# --- Inner Effect Classes ---

class FireLightZoneFX extends Node2D:
	var radius: float = 175.0
	var duration: float = 5.0
	var _t: float = 0.0
	var _light: PointLight2D = null

	func _ready() -> void:
		add_to_group("fire_light_zones")
		_light = WeaveEffects._make_light(Color(1.0, 0.62, 0.26), 1.65, radius / 54.0)
		add_child(_light)

	func contains_point(world_pt: Vector2, extra_margin: float = 0.0) -> bool:
		return global_position.distance_to(world_pt) <= radius + extra_margin

	func _process(delta: float) -> void:
		_t += delta
		var fade: float = 1.0 if _t < duration - 0.75 else clampf((duration - _t) / 0.75, 0.0, 1.0)
		var flicker: float = 0.92 + 0.08 * sin(_t * 15.0)
		if _light:
			_light.energy = 1.65 * fade * flicker
		queue_redraw()
		if _t >= duration:
			queue_free()

	func _draw() -> void:
		var fade: float = 1.0 if _t < duration - 0.75 else clampf((duration - _t) / 0.75, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.58, 0.20, 0.08 * fade))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color(1.0, 0.68, 0.30, 0.36 * fade), 2.5, true)


class ShadowBurstFX extends Node2D:
	var _t: float = 0.0
	const DUR: float = 0.42

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= DUR:
			queue_free()

	func _draw() -> void:
		var p: float = clampf(_t / DUR, 0.0, 1.0)
		var a: float = (1.0 - p) * 0.92
		draw_circle(Vector2.ZERO, 18.0 + p * 38.0, Color(0.02, 0.02, 0.06, a * 0.7))
		for i in range(10):
			var ang: float = float(i) * TAU / 10.0 - p * 1.8
			var dist: float = 8.0 + p * 56.0
			var r: float = (1.0 - p) * 16.0 + 3.0
			draw_circle(Vector2(cos(ang), sin(ang)) * dist, r, Color(0.03, 0.02, 0.08, a))
		draw_arc(Vector2.ZERO, 16.0 + p * 48.0, 0.0, TAU, 24, Color(0.42, 0.45, 0.65, a * 0.5), 2.5)


class LinkSeverFX extends Node2D:
	var _t: float = 0.0
	const DUR: float = 0.55

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= DUR:
			queue_free()

	func _draw() -> void:
		var p: float = clampf(_t / DUR, 0.0, 1.0)
		var a: float = (1.0 - p) * 0.95
		draw_arc(Vector2.ZERO, 12.0 + p * 58.0, 0.0, TAU, 24, Color(0.10, 0.06, 0.16, a), 5.0 * (1.0 - p) + 1.0)
		draw_arc(Vector2.ZERO, 8.0 + p * 42.0, 0.0, TAU, 20, Color(0.68, 0.62, 0.85, a * 0.75), 2.0)


class BindFlashFX extends Node2D:
	var _t: float = 0.0
	const DUR: float = 0.5

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= DUR:
			queue_free()

	func _draw() -> void:
		var p: float = clampf(_t / DUR, 0.0, 1.0)
		var a: float = (1.0 - p) * 0.9
		var r: float = 48.0 - p * 22.0
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(0.88, 0.16, 0.24, a), 4.5, true)
		draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 24, Color(1.0, 0.72, 0.75, a * 0.7), 2.2, true)


class StaffArcFX extends Node2D:
	var dir_angle: float = 0.0
	var reach: float = 92.0
	var half_arc: float = 1.05
	var _t: float = 0.0
	const DUR: float = 0.22

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= DUR:
			queue_free()

	func _draw() -> void:
		var p: float = clampf(_t / DUR, 0.0, 1.0)
		var alpha: float = (1.0 - p) * 0.85
		draw_arc(Vector2.ZERO, reach * (0.78 + 0.22 * p), dir_angle - half_arc, dir_angle + half_arc, 20, Color(0.95, 0.84, 0.62, alpha), 10.0 * (1.0 - p * 0.5), true)
		draw_arc(Vector2.ZERO, reach * 0.68, dir_angle - half_arc * 0.85, dir_angle + half_arc * 0.85, 16, Color(1.0, 0.96, 0.86, alpha * 0.7), 4.0, true)


class IllusionPoofFX extends Node2D:
	var _t: float = 0.0
	const DUR: float = 0.45

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= DUR:
			queue_free()

	func _draw() -> void:
		var p: float = clampf(_t / DUR, 0.0, 1.0)
		var a: float = (1.0 - p) * 0.85
		for i in range(8):
			var ang: float = float(i) * TAU / 8.0 + p * 1.4
			var dist: float = 10.0 + p * 52.0
			var r: float = (1.0 - p) * 20.0 + 4.0
			draw_circle(Vector2(cos(ang), sin(ang)) * dist, r, Color(0.05, 0.02, 0.09, a))
		draw_arc(Vector2.ZERO, 14.0 + p * 46.0, 0.0, TAU, 24, Color(0.35, 0.14, 0.48, a * 0.7), 3.0)


class FireballFX extends Node2D:
	var direction: Vector2 = Vector2.RIGHT
	var speed: float = 520.0
	var max_dist: float = 480.0
	var explosion_radius: float = 98.0
	var _traveled: float = 0.0
	var _exploded: bool = false
	var _boom_t: float = 0.0

	func _physics_process(delta: float) -> void:
		if not _exploded:
			var step: float = speed * delta
			position += direction * step
			_traveled += step
			queue_redraw()
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(enemy) and enemy.is_inside_tree():
					if global_position.distance_to(enemy.global_position + Vector2(0, -34)) <= 36.0:
						_explode()
						return
			if _traveled >= max_dist:
				_explode()
		else:
			_boom_t += delta
			queue_redraw()
			if _boom_t >= 0.36:
				queue_free()

	func _explode() -> void:
		_exploded = true
		AudioManager.play_sfx("fireball_boom", -1.0, 0.08)
		GameState.request_shake(11.0, 0.28)
		# Fire+Fire lights the explosion area for 5 seconds and removes shadows
		WeaveEffects.spawn_fire_light_zone(get_parent(), global_position, 180.0, 5.0)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.is_inside_tree():
				var d: float = global_position.distance_to(enemy.global_position)
				if d <= explosion_radius + 20.0 and enemy.has_method("take_damage"):
					var push: Vector2 = (enemy.global_position - global_position).normalized() * 240.0
					enemy.take_damage(3, push, true)
		for villager in get_tree().get_nodes_in_group("villagers"):
			if is_instance_valid(villager) and villager.is_inside_tree() and villager.has_method("is_hallucinated") and villager.is_hallucinated():
				if global_position.distance_to(villager.global_position) <= explosion_radius:
					villager.take_damage(2)

	func _draw() -> void:
		if not _exploded:
			draw_circle(Vector2.ZERO, 16.0, Color(1.0, 0.28, 0.10, 0.9))
			draw_circle(Vector2.ZERO, 9.5, Color(1.0, 0.85, 0.35, 1.0))
			draw_line(Vector2.ZERO, -direction * 26.0, Color(1.0, 0.45, 0.15, 0.65), 8.0)
		else:
			var p: float = clampf(_boom_t / 0.36, 0.0, 1.0)
			var r: float = explosion_radius * (0.35 + 0.72 * p)
			draw_circle(Vector2.ZERO, r, Color(1.0, 0.32, 0.08, (1.0 - p) * 0.55))
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(1.0, 0.78, 0.28, (1.0 - p) * 0.95), 7.0 * (1.0 - p) + 1.5)


class GustFX extends Node2D:
	var dir: Vector2 = Vector2.RIGHT
	var range_px: float = 235.0
	var half_arc: float = 0.78
	var _t: float = 0.0
	var _pushed: bool = false
	const DUR: float = 0.38

	func _ready() -> void:
		_push_enemies()

	func _push_enemies() -> void:
		if _pushed:
			return
		_pushed = true
		var cos_lim: float = cos(half_arc)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.is_inside_tree():
				var diff: Vector2 = enemy.global_position - global_position
				var dist: float = diff.length()
				if dist <= range_px + 20.0:
					var d_norm: Vector2 = diff.normalized() if dist > 0.01 else dir
					if d_norm.dot(dir) >= cos_lim or dist < 44.0:
						if enemy.has_method("apply_knockback"):
							enemy.apply_knockback(d_norm * 680.0)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= DUR:
			queue_free()

	func _draw() -> void:
		var p: float = clampf(_t / DUR, 0.0, 1.0)
		var a: float = (1.0 - p) * 0.85
		var ang: float = dir.angle()
		for i in range(3):
			var frac: float = clampf(p * 1.15 - float(i) * 0.14, 0.0, 1.0)
			if frac > 0.0:
				var rad: float = 36.0 + frac * range_px
				draw_arc(Vector2.ZERO, rad, ang - half_arc, ang + half_arc, 20, Color(0.62, 0.88, 1.0, a * (1.0 - float(i) * 0.22)), 6.0 * (1.0 - frac * 0.5))


class EruptionFX extends Node2D:
	var radius: float = 152.0
	var _t: float = 0.0
	const DUR: float = 0.52

	func _ready() -> void:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.is_inside_tree():
				var d: float = global_position.distance_to(enemy.global_position)
				if d <= radius + 18.0 and enemy.has_method("take_damage"):
					var push: Vector2 = (enemy.global_position - global_position).normalized() * 340.0
					enemy.take_damage(2, push, true)
		for villager in get_tree().get_nodes_in_group("villagers"):
			if is_instance_valid(villager) and villager.is_inside_tree() and villager.has_method("is_hallucinated") and villager.is_hallucinated():
				if global_position.distance_to(villager.global_position) <= radius:
					villager.take_damage(2)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t >= DUR:
			queue_free()

	func _draw() -> void:
		var p: float = clampf(_t / DUR, 0.0, 1.0)
		var a: float = (1.0 - p) * 0.9
		var r: float = radius * (0.28 + 0.72 * sqrt(p))
		draw_circle(Vector2.ZERO, r, Color(0.45, 0.28, 0.14, a * 0.32))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(0.84, 0.58, 0.30, a), 9.0 * (1.0 - p) + 2.0)
		for i in range(10):
			var ang: float = float(i) * TAU / 10.0 + 0.2
			var pt := Vector2(cos(ang), sin(ang)) * (r * 0.85)
			draw_line(pt * 0.35, pt, Color(0.68, 0.45, 0.22, a), 4.0)


class LightningFX extends Node2D:
	var radius: float = 90.0
	var delay: float = 1.0
	var _t: float = 0.0
	var _struck: bool = false
	var _flash_light: PointLight2D = null

	func _process(delta: float) -> void:
		_t += delta
		if not _struck and _t >= delay:
			_strike()
		queue_redraw()
		if _struck and _t >= delay + 0.32:
			queue_free()

	func _strike() -> void:
		_struck = true
		AudioManager.play_sfx("lightning_strike", 0.0, 0.06)
		GameState.request_shake(14.0, 0.35)
		_flash_light = WeaveEffects._make_light(Color(0.75, 0.92, 1.0), 2.8, 3.0)
		add_child(_flash_light)
		# Fire+Air lights the strike area for 5 seconds and removes shadows
		WeaveEffects.spawn_fire_light_zone(get_parent(), global_position, 175.0, 5.0)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and enemy.is_inside_tree():
				if global_position.distance_to(enemy.global_position) <= radius + 22.0 and enemy.has_method("take_damage"):
					var push: Vector2 = (enemy.global_position - global_position).normalized() * 280.0
					enemy.take_damage(4, push, true)
		for villager in get_tree().get_nodes_in_group("villagers"):
			if is_instance_valid(villager) and villager.is_inside_tree() and villager.has_method("is_hallucinated") and villager.is_hallucinated():
				if global_position.distance_to(villager.global_position) <= radius:
					villager.take_damage(3)

	func _draw() -> void:
		if not _struck:
			var p: float = clampf(_t / delay, 0.0, 1.0)
			var pulse: float = 0.65 + 0.35 * sin(_t * 22.0)
			draw_circle(Vector2.ZERO, radius * p, Color(0.56, 0.85, 1.0, 0.14 + 0.16 * p))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(0.72, 0.92, 1.0, 0.55 + 0.4 * pulse), 3.0)
			draw_arc(Vector2.ZERO, radius * (1.0 - p), 0.0, TAU, 24, Color(1.0, 0.62, 0.25, 0.85), 2.5)
		else:
			var fp: float = clampf((_t - delay) / 0.32, 0.0, 1.0)
			var a: float = 1.0 - fp
			draw_circle(Vector2.ZERO, radius * (0.85 + 0.25 * fp), Color(0.85, 0.95, 1.0, a * 0.6))
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(0, -480),
				Vector2(-24, -340),
				Vector2(18, -220),
				Vector2(-16, -110),
				Vector2(0, 0),
			])
			draw_polyline(pts, Color(0.65, 0.88, 1.0, a), 14.0 * a + 2.0, true)
			draw_polyline(pts, Color(1.0, 1.0, 1.0, a), 5.0 * a + 1.0, true)


class BurningGroundFX extends Node2D:
	var radius: float = 96.0
	var duration: float = 4.0
	var _t: float = 0.0
	var _tick_timer: float = 0.15

	func _process(delta: float) -> void:
		_t += delta
		_tick_timer -= delta
		if _tick_timer <= 0.0:
			_tick_timer = 1.0
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(enemy) and enemy.is_inside_tree():
					if global_position.distance_to(enemy.global_position) <= radius + 16.0 and enemy.has_method("take_damage"):
						enemy.take_damage(1, Vector2.ZERO, true)
		queue_redraw()
		if _t >= duration:
			queue_free()

	func _draw() -> void:
		var fade: float = 1.0 if _t < duration - 0.6 else clampf((duration - _t) / 0.6, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(0.75, 0.18, 0.05, 0.34 * fade))
		draw_arc(Vector2.ZERO, radius * 0.94, 0.0, TAU, 28, Color(1.0, 0.44, 0.14, 0.72 * fade), 4.0)
		for i in range(9):
			var ang: float = float(i) * TAU / 9.0 + _t * 0.7
			var rad_pt: float = radius * (0.28 + 0.52 * fmod(float(i) * 0.37, 1.0))
			var flicker: float = 8.0 + 6.0 * sin(_t * 11.0 + float(i) * 1.9)
			var pos := Vector2(cos(ang), sin(ang) * 0.78) * rad_pt
			draw_circle(pos, flicker, Color(1.0, 0.52, 0.12, 0.65 * fade))
			draw_circle(pos + Vector2(0, -flicker * 0.4), flicker * 0.55, Color(1.0, 0.88, 0.35, 0.75 * fade))


class StoneBarrierFX extends StaticBody2D:
	var duration: float = 5.0
	var barrier_angle: float = 0.0
	var _t: float = 0.0
	var _sprite: Sprite2D = null

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		rotation = barrier_angle
		_sprite = Sprite2D.new()
		_sprite.texture = load("res://assets/props/stone_barrier.png")
		_sprite.scale = Vector2(0.56, 0.56)
		_sprite.position = Vector2(0, -14)
		add_child(_sprite)

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(158.0, 38.0)
		col.shape = rect
		add_child(col)

		scale = Vector2(1.0, 0.2)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

	func _process(delta: float) -> void:
		_t += delta
		if _t >= duration - 0.5:
			modulate.a = clampf((duration - _t) / 0.5, 0.0, 1.0)
		if _t >= duration:
			queue_free()


class DamageNumberFX extends Node2D:
	var damage_text: String = "-15"
	var is_glancing: bool = false
	var _t: float = 0.0
	const DUR: float = 0.85

	func _process(delta: float) -> void:
		_t += delta
		position.y -= 36.0 * delta
		queue_redraw()
		if _t >= DUR:
			queue_free()

	func _draw() -> void:
		var p: float = clampf(_t / DUR, 0.0, 1.0)
		var alpha: float = 1.0 if p < 0.55 else clampf((1.0 - p) / 0.45, 0.0, 1.0)
		var font: Font = UITheme.get_bold_font()
		var font_size: int = 16 if is_glancing else 20
		var col: Color = Color(0.96, 0.78, 0.44, alpha) if is_glancing else Color(1.0, 0.34, 0.28, alpha)
		var outline_col := Color(0.02, 0.02, 0.05, alpha * 0.92)
		var box_w: float = 160.0
		var draw_pos := Vector2(-box_w * 0.5, 0.0)
		draw_string_outline(font, draw_pos, damage_text, HORIZONTAL_ALIGNMENT_CENTER, box_w, font_size, 4, outline_col)
		draw_string(font, draw_pos, damage_text, HORIZONTAL_ALIGNMENT_CENTER, box_w, font_size, col)
