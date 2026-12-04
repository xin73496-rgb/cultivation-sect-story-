class_name SectDisplayLayout
extends RefCounted

const PORTRAIT := Vector2i(720, 1280)
const LANDSCAPE := Vector2i(1280, 720)

static func logical_safe_rect(logical_size: Vector2, window_pixels: Vector2i,
		pixel_safe: Rect2i) -> Rect2:
	var whole := Rect2(Vector2.ZERO, logical_size)
	if not pixel_safe.has_area() or window_pixels.x <= 0 or window_pixels.y <= 0:
		return whole
	var window := Rect2i(Vector2i.ZERO, window_pixels)
	var safe := window.intersection(pixel_safe)
	if not safe.has_area():
		return whole
	var scale := logical_size / Vector2(window_pixels)
	return Rect2(Vector2(safe.position) * scale, Vector2(safe.size) * scale)
