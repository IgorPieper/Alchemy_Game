extends RefCounted
## Fit visible artwork, rather than its transparent canvas, to every icon slot.

static var prepared: Dictionary = {}
static var prepared_loaded := false

static func prepared_resource(path: String, physical_path := "") -> String:
	if not prepared_loaded:
		prepared_loaded = true
		if FileAccess.file_exists("res://data/prepared_art.json"):
			prepared = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_art.json"))
	if not prepared.has(path):
		return ""
	var entry = prepared[path]
	var check_path = physical_path if not physical_path.is_empty() else path
	if OS.has_feature("editor") or (not check_path.begins_with("res://") and check_path.is_absolute_path()):
		if FileAccess.file_exists(check_path) and FileAccess.get_modified_time(check_path) != int(entry.modified):
			return ""
	return entry.resource if ResourceLoader.exists(entry.resource) else ""

static func load_prepared(path: String, physical_path := "") -> Texture2D:
	var resource = prepared_resource(path, physical_path)
	return load(resource) if not resource.is_empty() else null

const PROBE_SIZE = 128
const VISIBLE_ALPHA = 0.08
const EDGE_PADDING = 0.03

static func visible_region(image: Image) -> Rect2:
	if image == null or image.is_empty():
		return Rect2()
	var probe = image.duplicate()
	probe.clear_mipmaps()
	probe.resize(PROBE_SIZE, PROBE_SIZE, Image.INTERPOLATE_LANCZOS)
	var first = Vector2i(PROBE_SIZE, PROBE_SIZE)
	var last = Vector2i(-1, -1)
	for y in PROBE_SIZE:
		for x in PROBE_SIZE:
			if probe.get_pixel(x, y).a >= VISIBLE_ALPHA:
				first = first.min(Vector2i(x, y))
				last = last.max(Vector2i(x, y))
	if last.x < 0:
		return Rect2(Vector2.ZERO, image.get_size())
	var scale = Vector2(image.get_size()) / PROBE_SIZE
	var bounds = Rect2(Vector2(first) * scale, Vector2(last - first + Vector2i.ONE) * scale)
	var padding = maxf(bounds.size.x, bounds.size.y) * EDGE_PADDING
	return bounds.grow(padding).intersection(Rect2(Vector2.ZERO, image.get_size()))

static func fit(source: Texture2D) -> Texture2D:
	var image = source.get_image()
	if image == null or image.is_empty():
		return source
	var fitted = AtlasTexture.new()
	fitted.atlas = source
	fitted.region = visible_region(image)
	fitted.filter_clip = true
	return fitted

static func from_image(image: Image) -> Texture2D:
	if not image.has_mipmaps():
		image.generate_mipmaps()
	return fit(ImageTexture.create_from_image(image))
