extends Button

var empty := true

func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _draw() -> void:
	if not empty:
		return
	var color = Color("80639e") if not disabled else Color("535067")
	var rect = Rect2(Vector2(1, 1), size - Vector2(2, 2))
	var points = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		draw_dashed_line(points[i], points[(i + 1) % 4], color, 1.0, 5.0)
