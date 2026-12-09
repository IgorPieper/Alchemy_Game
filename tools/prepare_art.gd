extends SceneTree
## Build small, lossless runtime textures once, retaining the original artwork.
const Art = preload("res://src/element_art.gd")
const MANIFEST = "res://data/prepared_art.json"

func _init() -> void:
	var previous = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST)) if FileAccess.file_exists(MANIFEST) else {}
	var entries: Dictionary = {}
	DirAccess.make_dir_recursive_absolute("res://assets/render_cache")
	var changed := 0
	for directory in ["res://assets/elements", "res://data/custom_icons"]:
		for filename in DirAccess.get_files_at(directory):
			if filename.get_extension().to_lower() != "png":
				continue
			var path = directory.path_join(filename)
			var digest = FileAccess.get_sha256(path)
			if previous.has(path) and previous[path].sha256 == digest and FileAccess.file_exists(previous[path].resource):
				entries[path] = previous[path]
				entries[path].modified = FileAccess.get_modified_time(path)
				continue
			var source = ArtImage(path)
			if source == null:
				push_error("Unable to prepare artwork: " + path)
				quit(1)
				return
			var region = Art.visible_region(source)
			var pixels = source.get_region(Rect2i(region.position.floor(), region.size.ceil()).intersection(Rect2i(Vector2i.ZERO, source.get_size())))
			var factor = minf(1.0, 512.0 / maxf(pixels.get_width(), pixels.get_height()))
			if factor < 1:
				pixels.resize(maxi(1, roundi(pixels.get_width() * factor)), maxi(1, roundi(pixels.get_height() * factor)), Image.INTERPOLATE_LANCZOS)
			var probe = pixels.duplicate()
			probe.resize(128, 128, Image.INTERPOLATE_LANCZOS)
			var mask = BitMap.new()
			mask.create_from_image_alpha(probe, 0.08)
			pixels.generate_mipmaps()
			var texture = AtlasTexture.new()
			texture.atlas = ImageTexture.create_from_image(pixels)
			texture.region = Rect2(Vector2.ZERO, pixels.get_size())
			texture.set_meta("hit_mask", mask)
			var output = "res://assets/render_cache/" + filename.get_basename() + "-" + path.sha256_text().left(8) + ".res"
			if ResourceSaver.save(texture, output, ResourceSaver.FLAG_COMPRESS) != OK:
				push_error("Unable to save prepared artwork: " + output)
				quit(1)
				return
			entries[path] = {"sha256": digest, "modified": FileAccess.get_modified_time(path), "resource": output, "original_size": [source.get_width(), source.get_height()]}
			changed += 1
	var file = FileAccess.open(MANIFEST, FileAccess.WRITE)
	file.store_string(JSON.stringify(entries, "  "))
	file.close()
	print("ART PREPARATION: ", changed, " updated; ", entries.size(), " ready")
	quit()

func ArtImage(path: String) -> Image:
	var image = Image.new()
	return image if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK else null
