extends Node2D

@export var patch_radius: float = 95.0

var is_lit: bool = false
var _vis_alpha: float = 1.0
var _pulse_t: float = 0.0


func _ready() -> void:
	add_to_group("shadow_patches")
	z_index = -6
	_pulse_t = randf() * TAU


func is_available_for_teleport() -> bool:
	return not is_lit


func _process(delta: float) -> void:
	_pulse_t += delta
	var lit_now: bool = false
	for zone in get_tree().get_nodes_in_group("fire_light_zones"):
		if is_instance_valid(zone) and zone.is_inside_tree() and zone.has_method("contains_point"):
			if zone.contains_point(global_position, patch_radius * 0.72):
				lit_now = true
				break
	is_lit = lit_now
	var target_a: float = 0.0 if is_lit else 1.0
	_vis_alpha = lerpf(_vis_alpha, target_a, clampf(delta * 7.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	if _vis_alpha <= 0.02:
		return
	var pulse: float = 0.94 + 0.06 * sin(_pulse_t * 2.1)
	var r: float = patch_radius * pulse
	# Layered deep shadow pool on the forest floor
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.72))
	draw_circle(Vector2.ZERO, r, Color(0.01, 0.01, 0.04, 0.42 * _vis_alpha))
	draw_circle(Vector2.ZERO, r * 0.74, Color(0.01, 0.01, 0.03, 0.56 * _vis_alpha))
	draw_circle(Vector2.ZERO, r * 0.46, Color(0.0, 0.0, 0.02, 0.68 * _vis_alpha))
	# Faint chilling rim visible slightly better when channelling
	var rim_a: float = (0.30 if GameState.is_channelling else 0.14) * _vis_alpha
	draw_arc(Vector2.ZERO, r * 0.92, 0.0, TAU, 28, Color(0.28, 0.30, 0.48, rim_a), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
