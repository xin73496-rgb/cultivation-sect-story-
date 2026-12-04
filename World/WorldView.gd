class_name SectWorldView
extends Node2D

var game: SectSimulation
var art: SectArt
var offset := Vector2.ZERO
var zoom := 1.0
var portrait := false
var feedback := SectMapFeedback.new()
var focus_flash := 0.0
var flash_where := Vector2.ZERO
var frame := Rect2(0, 100, 994, 525)
var hover := Vector2i(-1, -1)
var selected := Vector2i(-1, -1)
var chosen_building := 0
var chosen_person := 0
var preview_kind := ""
var preview_locked := false
var revision := -1
var ground: Array[Dictionary] = []
var statics: Array[Dictionary] = []
var ordered: Array[Dictionary] = []

func configure(simulation: SectSimulation, assets: SectArt) -> void:
	if game != null and game.map_feedback.is_connected(_flash):
		game.map_feedback.disconnect(_flash)
	game = simulation
	game.map_feedback.connect(_flash)
	feedback.notes.clear()
	focus_flash = 0.0
	art = assets
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	revision = -1
	reset_camera()
	queue_redraw()

func resize_frame(area: Rect2, first := false, phone := false) -> void:
	var shift := area.get_center() - frame.get_center()
	var changed_orientation := phone != portrait
	portrait = phone
	frame = area
	if first or changed_orientation:
		reset_camera()
	else:
		pan(shift)

func reset_camera() -> void:
	var settings: Dictionary = game.data.game["camera"]
	var width := (game.world.size.x + game.world.size.y) * game.projection.half_tile.x
	if portrait:
		var aspect := clampf(frame.size.y/maxf(1.0,frame.size.x),1.0,1.72)
		zoom = clampf(float(settings["portrait_zoom"])*(0.94+0.06*aspect),
			settings["min_zoom"],settings["max_zoom"])
	else:
		zoom = minf(float(settings["zoom"]),(frame.size.x-18.0)/width)
	var center := (Vector2(game.world.size) - Vector2.ONE) * 0.5
	offset = frame.get_center() + Vector2(0, 8) - game.projection.to_world(center) * zoom
	queue_redraw()

func to_canvas(cell: Vector2) -> Vector2:
	return offset + game.projection.to_world(cell) * zoom

func cell_at(canvas: Vector2) -> Vector2i:
	return game.projection.to_cell((canvas - offset) / zoom)

func pan(delta: Vector2) -> void:
	offset += delta
	_limit_pan()
	queue_redraw()

func _limit_pan() -> void:
	var last := Vector2(game.world.size) - Vector2.ONE
	var extent_left := game.projection.to_world(Vector2(0,last.y)).x
	var extent_right := game.projection.to_world(Vector2(last.x,0)).x
	var extent_bottom := game.projection.to_world(last).y
	var center := frame.get_center()
	# Every extremal cell may reach the viewport center at any allowed zoom.
	var margins := game.projection.half_tile
	var first := Vector2(extent_left,0) - margins
	var final := Vector2(extent_right,extent_bottom) + margins
	offset = offset.clamp(center - final * zoom,center - first * zoom)

func zoom_by(factor: float, pivot: Vector2, translation := Vector2.ZERO) -> void:
	var settings: Dictionary = game.data.game["camera"]
	var anchored := (pivot - offset) / zoom
	zoom = clampf(zoom * factor, settings["min_zoom"], settings["max_zoom"])
	offset = pivot + translation - anchored * zoom
	_limit_pan()
	queue_redraw()

func focus(cell: Vector2, highlight := false) -> void:
	offset = frame.get_center() - game.projection.to_world(cell) * zoom
	if highlight:
		flash_where = cell
		focus_flash = 1.25
	queue_redraw()

func build_cell() -> Vector2i:
	return selected if preview_locked else hover

func _flash(at: Vector2, text: String, kind: String) -> void:
	if game.options["feedback"]:
		feedback.add(at,text,kind)
		queue_redraw()

func _process(delta: float) -> void:
	if game != null and (not feedback.notes.is_empty() or focus_flash > 0.0):
		if game.options["feedback"]:
			feedback.advance(delta)
		else:
			feedback.notes.clear()
		focus_flash = maxf(0.0,focus_flash-delta)
		queue_redraw()

func _night_tone() -> Color:
	var span := float(game.data.calendar["day_seconds"])
	var time := fposmod(game.calendar.seconds,span)/span
	var sun := sin((time-0.25)*TAU)
	if sun < 0.0:
		return Color(0.09,0.15,0.32,clampf(-sun*0.30,0.0,0.30))
	var twilight := 1.0-smoothstep(0.0,0.58,sun)
	return Color(0.96,0.64,0.33,twilight*0.11)

func _draw() -> void:
	if game == null:
		return
	var background := art.texture("UI/mountain_mist")
	var screen := get_viewport_rect()
	var fit := maxf(screen.size.x / background.get_width(),screen.size.y / background.get_height())
	var backdrop := background.get_size() * fit
	draw_texture_rect(background,Rect2(screen.get_center()-backdrop*0.5,backdrop),false)
	if revision != game.world.revision:
		_rebuild()
	draw_set_transform(offset,0.0,Vector2(zoom,zoom))
	var visible := Rect2(-offset/zoom,screen.size/zoom).grow(86)
	for entry in ground:
		if not visible.has_point(entry["ground"]):
			continue
		for support in entry["support"]:
			draw_texture(support, entry["ground"] + Vector2(0, 16))
		draw_texture(entry["texture"],entry["ground"])
		for edge in entry["banks"]:
			draw_colored_polygon(edge,Color(0.69,0.70,0.43,0.65))
	_draw_selection()
	var items: Array[Dictionary] = []
	for item in statics:
		if visible.intersects(item["box"]):
			items.append(item)
	for person: SectDisciple in game.agents.values():
		items.append(_character_item(person))
	items.sort_custom(func(left, right):
		if is_equal_approx(left["depth"], right["depth"]):
			return left["tie"] < right["tie"]
		return left["depth"] < right["depth"])
	ordered = SectDepthOrder.calculate(items)
	for item in ordered:
		var box: Rect2 = item["box"]
		if item.has("source"):
			draw_texture_rect_region(item["texture"], box, item["source"])
		else:
			draw_texture(item["texture"], box.position)
	_draw_preview()
	draw_set_transform(Vector2.ZERO)
	draw_rect(screen,_night_tone())
	feedback.draw_on(self,offset,zoom,game.projection,frame,portrait)
	if focus_flash > 0.0:
		var where := to_canvas(flash_where) + Vector2(0,-14.0*zoom)
		draw_arc(where,20.0+(1.25-focus_flash)*9.0,0,TAU,24,Color(1.0,0.84,0.37,focus_flash/1.25),2.0)

func _rebuild() -> void:
	ground.clear()
	statics.clear()
	for y in range(game.world.size.y):
		for x in range(game.world.size.x):
			var cell := Vector2i(x, y)
			var kind := game.world.terrain(cell)
			var variation := (x * 71 + y * 43 + x * y * 17) % 3
			var center := game.projection.to_world(Vector2(cell))
			var texture := art.texture("Terrain/%s_%d" % [kind, variation])
			var supports: Array[Texture2D] = []
			if y == game.world.size.y - 1:
				supports.append(art.texture("Terrain/cliff_left"))
			if x == game.world.size.x - 1:
				supports.append(art.texture("Terrain/cliff_right"))
			var building := game.construction.by_cell(cell)
			if building != null and building.kind == "road":
				texture = _building_texture(building.kind, building.level)
			ground.append({"ground": center - game.projection.half_tile,
				"texture": texture, "support": supports, "depth": center.y,
				"banks": _banks(cell,center) if kind == "water" else []})
			if kind == "tree" or kind == "rock":
				var path := "Terrain/%s_%d" % ["canopy" if kind == "tree" else "boulder", variation]
				var landmark := art.texture(path)
				var box := Rect2(center - Vector2(landmark.get_width() * 0.5, landmark.get_height() - 7),
					landmark.get_size())
				statics.append({"grid": Rect2(Vector2(cell) - Vector2(0.32, 0.32), Vector2(0.64, 0.64)),
					"depth": center.y, "tie": y * game.world.size.x + x, "box": box, "texture": landmark})
	ground.sort_custom(func(left, right): return left["depth"] < right["depth"])
	for building: SectBuilding in game.construction.buildings.values():
		if building.kind != "road":
			var sprite := _building_texture(building.kind, building.level)
			var box := _building_box(building.origin, building.area.size, sprite)
			statics.append({"grid": Rect2(Vector2(building.origin) - Vector2(0.48,0.48),
					Vector2(building.area.size) - Vector2(0.04,0.04)),
				"depth": box.end.y - 7, "tie": 5000 + building.id, "id": building.id,
				"type": "building", "box": box, "texture": sprite})
	revision = game.world.revision

func _banks(cell: Vector2i, center: Vector2) -> Array[PackedVector2Array]:
	var edges: Array[PackedVector2Array] = []
	var diamond := game.projection.diamond(center)
	var neighbors := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
	for index in range(neighbors.size()):
		var adjacent: Vector2i = cell+neighbors[index]
		if game.world.terrain(adjacent) in ["","water"]:
			continue
		var start := diamond[index]
		var end := diamond[(index+1)%4]
		edges.append(PackedVector2Array([start,end,end.lerp(center,0.14),start.lerp(center,0.14)]))
	return edges

func _building_texture(kind: String, level: int) -> Texture2D:
	if kind in ["road", "lantern", "planter"] and level > 1:
		return art.texture("Buildings/" + kind + "_2")
	return art.texture("Buildings/" + kind)

func _building_box(at: Vector2i, size: Vector2i, image: Texture2D) -> Rect2:
	var foot := game.projection.to_world(Vector2(at + size - Vector2i.ONE))
	foot.y += game.projection.half_tile.y
	return Rect2(foot + Vector2(-image.get_width() * 0.5, 6.0 - image.get_height()), image.get_size())

func _character_item(person: SectDisciple) -> Dictionary:
	var location := game.render_position(person)
	var center := game.projection.to_world(location)
	var row := 7
	match person.state:
		"MOVE": row = person.direction
		"WORK":
			var site: SectBuilding = game.construction.buildings.get(person.target)
			row = 4
			if site != null and site.kind == "herb_field":
				row = 9 if person.progress() > 0.82 else 8
			elif site != null and site.kind in ["lumberyard","quarry"]:
				row = 9
		"EAT": row = 10
		"TRAIN": row = 11
		"CULTIVATE": row = 5
		"REST": row = 6
	var interval := float(game.data.behavior["walk_frame_seconds"])
	var animation := int(person.phase / (interval if person.state == "MOVE" else interval * 2.0)) % 4
	if person.state == "IDLE":
		animation = int(person.phase*2.0+person.id)%4
	if person.state == "MOVE":
		for other: SectDisciple in game.agents.values():
			if other.id != person.id and other.position.distance_squared_to(location) < 0.32:
				var side := 1.0 if person.direction in [0,3] else -1.0
				center.x += side*(4.0+float(person.id%2)*2.0)
				break
	return {"grid": Rect2(location - Vector2(0.10,0.10), Vector2(0.20,0.20)),
		"depth": center.y, "tie": 10000 + person.id, "id": person.id, "type": "person",
		"box": Rect2(center - Vector2(16,35), Vector2(32,42)),
		"source": Rect2(animation * 32, row * 42, 32, 42),
		"texture": art.texture("Characters/" + person.skin)}

func _draw_selection() -> void:
	if not preview_kind.is_empty():
		var at := build_cell()
		if not game.world.bounds().has_point(at):
			return
		var size := game.data.cell(game.data.buildings[preview_kind]["size"])
		var legal := game.construction.placement_problem(preview_kind, at).is_empty()
		var color := Color("#b3e2ab") if legal else Color("#f3907d")
		_outline(Rect2i(at,size), color, 0.28)
		return
	if chosen_building != 0:
		var building: SectBuilding = game.construction.buildings.get(chosen_building)
		if building != null:
			_outline(building.area, Color("#f3cf83"), 0.24)
	elif chosen_person != 0 and game.agents.has(chosen_person):
		var person: SectDisciple = game.agents[chosen_person]
		var point := game.projection.to_world(game.render_position(person))
		var ring := PackedVector2Array([point + Vector2(-13,0), point + Vector2(0,-6),
			point + Vector2(13,0), point + Vector2(0,6), point + Vector2(-13,0)])
		draw_polyline(ring, Color("#f3cf83"), 2.0, true)
	elif game.world.bounds().has_point(selected):
		_outline(Rect2i(selected,Vector2i.ONE), Color("#e7ce9c"), 0.15)
	elif game.world.bounds().has_point(hover):
		_outline(Rect2i(hover,Vector2i.ONE), Color(0.94,0.88,0.72,0.40), 0.0)

func _outline(area: Rect2i, color: Color, transparency: float) -> void:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var diamond := game.projection.diamond(game.projection.to_world(Vector2(x,y)))
			if transparency > 0.0:
				draw_colored_polygon(diamond, Color(color,color.a*transparency))
			diamond.append(diamond[0])
			draw_polyline(diamond,color,2.0,true)

func _draw_preview() -> void:
	var at := build_cell()
	if preview_kind.is_empty() or not game.world.bounds().has_point(at):
		return
	var size := game.data.cell(game.data.buildings[preview_kind]["size"])
	var sprite := _building_texture(preview_kind, 1)
	var valid := game.construction.placement_problem(preview_kind, at).is_empty()
	var color := Color(0.8,1.0,0.83,0.60) if valid else Color(1.0,0.48,0.42,0.57)
	if preview_kind == "road":
		draw_texture(sprite,game.projection.to_world(Vector2(at))-game.projection.half_tile,color)
	else:
		draw_texture(sprite,_building_box(at,size,sprite).position,color)

func item_at(canvas: Vector2) -> Dictionary:
	var point := (canvas - offset) / zoom
	for index in range(ordered.size()-1,-1,-1):
		var item := ordered[index]
		var box: Rect2 = item["box"]
		if not box.has_point(point):
			continue
		var relative := point - box.position
		if item.has("source"):
			relative += item["source"].position
		if art.pixel_is_visible(item["texture"], relative):
			return item
	return {}
