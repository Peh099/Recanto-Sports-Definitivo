extends Control
signal changed(value: Vector2)
var hit_point := Vector2.ZERO
var coverage := 1.0

func _ready() -> void:
	custom_minimum_size = Vector2(84, 68)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Escolha o ponto de contato na branca. Acima: seguida; abaixo: puxada; lados: efeito."

func _radius() -> float:
	return maxf(22.0, minf(size.x, size.y) * 0.42)

func _draw() -> void:
	var center := size * 0.5
	var radius := _radius()
	var cross := radius * 0.74
	draw_circle(center + Vector2(1.5, 2.5), radius, Color(0, 0, 0, 0.28))
	draw_circle(center, radius, Color("#eee9d6"))
	draw_arc(center, radius * 0.62, 0, TAU, 64, Color("#939f96"), 1, true)
	draw_line(center - Vector2(cross, 0), center + Vector2(cross, 0), Color("#a8afa6"), 1, true)
	draw_line(center - Vector2(0, cross), center + Vector2(0, cross), Color("#a8afa6"), 1, true)
	var mu := lerpf(0.32, 0.82, coverage)
	var risk := hit_point.length() / sqrt(maxf(0.001, 1 - hit_point.length_squared())) > mu
	draw_circle(center + Vector2(hit_point.x, -hit_point.y) * radius, 4.5, Color("#e66453") if risk else Color("#256981"))

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var radius := _radius()
		var p: Vector2 = (event.position - size * 0.5) / radius
		hit_point = Vector2(p.x, -p.y).limit_length(0.72)
		changed.emit(hit_point)
		queue_redraw()
		accept_event()
