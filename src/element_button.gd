extends Button
## Collection uses the whole tile; board pickup uses fitted artwork bounds.
## Reactions and deletion still require contact with opaque artwork.

var artwork: TextureRect
var alpha_mask: BitMap

func graphic_rect() -> Rect2:
	if not is_instance_valid(artwork) or artwork.texture == null:
		return Rect2()
	var source_size = artwork.texture.get_size()
	var ratio = minf(artwork.size.x / source_size.x, artwork.size.y / source_size.y)
	var drawn_size = source_size * ratio
	var offset = (artwork.size - drawn_size) / 2
	var transform = artwork.get_global_transform_with_canvas()
	return Rect2(transform * offset, drawn_size * transform.get_scale().abs())

func hits_global(point: Vector2) -> bool:
	var rect = graphic_rect()
	if not rect.has_point(point):
		return false
	if alpha_mask == null and artwork.texture.has_meta("hit_mask"):
		alpha_mask = artwork.texture.get_meta("hit_mask")
	if alpha_mask == null:
		var image = artwork.texture.get_image()
		image.clear_mipmaps()
		image.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		alpha_mask = BitMap.new()
		alpha_mask.create_from_image_alpha(image, 0.08)
	var pixel = Vector2i((point - rect.position) / rect.size * Vector2(alpha_mask.get_size()))
	return alpha_mask.get_bitv(pixel.clamp(Vector2i.ZERO, alpha_mask.get_size() - Vector2i.ONE))

func _has_point(point: Vector2) -> bool:
	if get_meta("collection", false):
		return Rect2(Vector2.ZERO, size).has_point(point)
	return graphic_rect().has_point(get_global_transform_with_canvas() * point)

func overlaps_rect(rect: Rect2) -> bool:
	var overlap = graphic_rect().intersection(rect)
	if not overlap.has_area():
		return false
	for y in range(floori(overlap.position.y), ceili(overlap.end.y)):
		for x in range(floori(overlap.position.x), ceili(overlap.end.x)):
			if hits_global(Vector2(x + 0.5, y + 0.5)):
				return true
	return false

func overlaps_artwork(other) -> bool:
	var overlap = graphic_rect().intersection(other.graphic_rect())
	if not overlap.has_area():
		return false
	for y in range(floori(overlap.position.y), ceili(overlap.end.y)):
		for x in range(floori(overlap.position.x), ceili(overlap.end.x)):
			var point = Vector2(x + 0.5, y + 0.5)
			if hits_global(point) and other.hits_global(point):
				return true
	return false
