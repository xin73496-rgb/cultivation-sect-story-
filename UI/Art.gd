class_name SectArt
extends RefCounted

var images: Dictionary = {}
var textures: Dictionary = {}

func texture(path: String) -> Texture2D:
	if not textures.has(path):
		textures[path] = load("res://Assets/" + path + ".png")
	return textures[path]

func icon(key: String) -> Texture2D:
	return texture("Icons/" + key)

func pixel_is_visible(image: Texture2D, at: Vector2) -> bool:
	if not images.has(image):
		images[image] = image.get_image()
	var bitmap: Image = images[image]
	var cell := Vector2i(at.floor())
	return Rect2i(Vector2i.ZERO, bitmap.get_size()).has_point(cell) \
		and bitmap.get_pixelv(cell).a > 0.32
