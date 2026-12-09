extends Control

func _ready() -> void:
	resized.connect(queue_redraw)

func _draw() -> void:
	draw_style_box(_surface(), Rect2(Vector2.ZERO, size))

func _surface() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color("191d29")
	style.set_corner_radius_all(12)
	style.border_color = Color("3c4258")
	style.set_border_width_all(1)
	return style
