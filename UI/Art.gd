class_name SectArt
extends RefCounted

var images: Dictionary = {}
var textures: Dictionary = {}
var actor: Dictionary

func _init() -> void:
	var settings = JSON.parse_string(FileAccess.get_file_as_string("res://Data/art.json"))
	actor = settings["actor"]

func texture(path: String) -> Texture2D:
	if not textures.has(path):
		textures[path] = load("res://Assets/" + path + ".png")
	return textures[path]

func icon(key: String) -> Texture2D:
	return texture("Icons/" + key)

func building_key(kind: String, level: int) -> String:
	return kind if level == 1 else "%s_%d" % [kind,level]

func building(kind: String, level: int) -> Texture2D:
	return texture("Buildings/" + building_key(kind,level))

func building_icon(kind: String, level := 1) -> Texture2D:
	return icon("building_" + building_key(kind,level))

func actor_region(action: String, direction: int, frame: int) -> Rect2:
	var cell := Vector2(actor["cell"][0],actor["cell"][1])
	var count := int(actor["frames"])
	var row: int = actor["actions"].find(action)
	return Rect2(Vector2((direction*count+posmod(frame,count))*cell.x,maxi(0,row)*cell.y),cell)

func bitmap(image: Texture2D) -> Image:
	if not images.has(image):
		var source := image.get_image()
		if source.get_format() != Image.FORMAT_RGBA8:
			source.convert(Image.FORMAT_RGBA8)
		images[image] = source
	return images[image]

func pixel_is_visible(image: Texture2D, at: Vector2) -> bool:
	var source := bitmap(image)
	var cell := Vector2i(at.floor())
	return Rect2i(Vector2i.ZERO,source.get_size()).has_point(cell) and source.get_pixelv(cell).a > 0.32
