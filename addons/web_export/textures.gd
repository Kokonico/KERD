@tool
extends EditorExportPlugin

const MODEL_DIR := "res://Models/"
const MENU_BACKGROUND := "res://Textures/Pasted 2026-11-15 at 17.33.29.png"
const CACHE_DIR := "res://.godot/web_export"
const CACHE_VERSION := 2
const MODEL_TEXTURE_SIZE := 512
const MODEL_TEXTURE_OVERRIDES := {
	"KERD trampoline DIFFUSE.png": 1024,
	"KERDLevelator.png": 1024,
	"Page 1.png": 1024,
	"WARDEN.png": 1024,
	"kerdlv2DEMOdiffuse.png": 1024,
}

func _get_name() -> String:
	return "WebExportTextures"

func _export_file(path: String, type: String, features: PackedStringArray) -> void:
	if "web" not in features or type != "CompressedTexture2D":
		return
	var menu_background := path == MENU_BACKGROUND
	if not menu_background and not path.begins_with(MODEL_DIR):
		return
	var extension := path.get_extension().to_lower()
	if extension not in ["png", "jpg", "jpeg"]:
		return
	var size_limit: int = 1280 if menu_background else MODEL_TEXTURE_OVERRIDES.get(path.get_file(), MODEL_TEXTURE_SIZE)
	var import_options := ConfigFile.new()
	import_options.load(path + ".import")
	var normal_map: bool = import_options.get_value("params", "compress/normal_map", 0) == 1
	var mode := PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY if menu_background else PortableCompressedTexture2D.COMPRESSION_MODE_BASIS_UNIVERSAL
	var source_hash := FileAccess.get_md5(path)
	var cached := "%s/%s-%d-%d-%d-%d.res" % [CACHE_DIR, source_hash, size_limit, mode, int(normal_map), CACHE_VERSION]
	var data := FileAccess.get_file_as_bytes(cached) if FileAccess.file_exists(cached) else PackedByteArray()
	if data.is_empty():
		var error := _save_web_texture(path, cached, size_limit, mode, normal_map)
		if error != OK:
			push_warning("Couldn't resize %s for Web export (error %d)." % [path, error])
			return
		data = FileAccess.get_file_as_bytes(cached)
	add_file(cached, data, true)

func _save_web_texture(path: String, cached: String, size_limit: int, mode: PortableCompressedTexture2D.CompressionMode, normal_map: bool) -> Error:
	var bytes := FileAccess.get_file_as_bytes(path)
	var image := Image.new()
	var error := image.load_png_from_buffer(bytes) if path.get_extension().to_lower() == "png" else image.load_jpg_from_buffer(bytes)
	if error != OK:
		return error
	var largest := maxi(image.get_width(), image.get_height())
	if largest > size_limit:
		var size := (Vector2(image.get_size()) * (float(size_limit) / largest)).round()
		image.resize(maxi(1, int(size.x)), maxi(1, int(size.y)), Image.INTERPOLATE_LANCZOS)
	if mode == PortableCompressedTexture2D.COMPRESSION_MODE_BASIS_UNIVERSAL:
		image.generate_mipmaps(normal_map)
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(image, mode, normal_map)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	if mkdir_error != OK:
		return mkdir_error
	var temporary := cached.get_basename() + "-%d.res" % OS.get_process_id()
	error = ResourceSaver.save(texture, temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, cached)
	if error != OK and FileAccess.file_exists(temporary):
		DirAccess.remove_absolute(temporary)
	return error
