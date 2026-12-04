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
var ground := SectGroundArt.new()
var motion := SectDiscipleMotion.new()
var focus_motion: Tween
var active_sites: Dictionary = {}
var nearby: Dictionary = {}
var statics: Array[Dictionary] = []
var ordered: Array[Dictionary] = []

func configure(simulation: SectSimulation, assets: SectArt) -> void:
	if game != null and game.map_feedback.is_connected(_flash):
		game.map_feedback.disconnect(_flash)
		game.work_completed.disconnect(_work_completed)
	game = simulation
	game.map_feedback.connect(_flash)
	game.work_completed.connect(_work_completed)
	motion.clear()
	ground.invalidate()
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
	_stop_focus()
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
	_stop_focus()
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
	_stop_focus()
	var settings: Dictionary = game.data.game["camera"]
	var anchored := (pivot - offset) / zoom
	zoom = clampf(zoom * factor, settings["min_zoom"], settings["max_zoom"])
	offset = pivot + translation - anchored * zoom
	_limit_pan()
	queue_redraw()

func _stop_focus() -> void:
	if focus_motion != null and focus_motion.is_valid():
		focus_motion.kill()

func focus(cell: Vector2, highlight := false) -> void:
	_stop_focus()
	var target := frame.get_center()-game.projection.to_world(cell)*zoom
	if highlight:
		flash_where = cell
		focus_flash = 1.25
		focus_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		focus_motion.tween_method(_focus_at,offset,target,0.32)
	else:
		_focus_at(target)

func _focus_at(point: Vector2) -> void:
	offset = point
	queue_redraw()

func build_cell() -> Vector2i:
	return selected if preview_locked else hover

func _flash(at: Vector2, text: String, kind: String) -> void:
	if game.options["feedback"]:
		feedback.add(at,text,kind,game.calendar.seconds)
		queue_redraw()

func _work_completed(id: int, _site: int) -> void:
	motion.complete(id,game.calendar.seconds)

func _process(delta: float) -> void:
	if game == null:
		return
	if not game.options["feedback"]:
		feedback.notes.clear()
	feedback.update_to(game.calendar.seconds+game.calendar.accumulator)
	if focus_flash > 0.0:
		focus_flash = maxf(0.0,focus_flash-delta)
		queue_redraw()

func _draw() -> void:
	if game == null:
		return
	var background := art.texture("UI/mountain_mist")
	var screen := get_viewport_rect()
	var fit := maxf(screen.size.x/background.get_width(),screen.size.y/background.get_height())
	var backdrop := background.get_size()*fit
	draw_texture_rect(background,Rect2(screen.get_center()-backdrop*0.5,backdrop),false)
	if revision != game.world.revision:
		_rebuild()
	var moment := game.calendar.seconds+game.calendar.accumulator
	var quality := int(game.options["effects"])
	draw_set_transform(offset,0.0,Vector2(zoom,zoom))
	var visible := Rect2((frame.position-offset)/zoom,frame.size/zoom).grow(96)
	ground.draw_on(self,visible,moment,quality)
	_draw_selection()
	var items := _visible_items(visible,moment)
	ordered = SectDepthOrder.calculate(items)
	for item in ordered:
		var box: Rect2 = item["box"]
		if item.has("source"):
			draw_texture_rect_region(item["texture"],box,item["source"])
			var rank := int(item["rank"])
			if rank > 0:
				draw_rect(Rect2(box.position+Vector2(21,27),Vector2(3,2)),Color("#ffda89") if rank < 3 else Color("#f0b6ec"))
		else:
			draw_texture(item["texture"],box.position)
			if quality == 2 and item.get("tree",false) and int(item["tie"])%4 == 0:
				var swing := Vector2(roundf(sin(moment*1.8+item["tie"])*2.0),0)
				draw_rect(Rect2(box.position+Vector2(33,19)+swing,Vector2(3,2)),Color(0.76,0.88,0.58,0.58))
	_draw_preview()
	draw_set_transform(Vector2.ZERO)
	var light := SectAtmosphere.lighting(game.calendar)
	draw_rect(screen,SectAtmosphere.season_color(game.calendar).blend(light))
	if quality > 0:
		draw_set_transform(offset,0.0,Vector2(zoom,zoom))
		var effects := 0
		for item in ordered:
			if item.get("type","") == "building" and effects < 20:
				SectAtmosphere.building_effect(self,item,float(active_sites.get(item["id"],-1.0)),moment,light.a)
				effects += 1
		draw_set_transform(Vector2.ZERO)
	if quality == 2:
		SectAtmosphere.weather(self,frame,game.calendar,moment)
	if game.options["feedback"]:
		_draw_status(moment)
	feedback.draw_on(self,offset,zoom,game.projection,frame,portrait)
	if focus_flash > 0.0:
		var where := to_canvas(flash_where)+Vector2(0,-14.0*zoom)
		draw_arc(where,20.0+(1.25-focus_flash)*9.0,0,TAU,24,Color(1.0,0.84,0.37,focus_flash/1.25),2.0)

func _visible_items(visible: Rect2, moment: float) -> Array[Dictionary]:
	active_sites.clear()
	nearby.clear()
	var persons := {}
	for person: SectDisciple in game.agents.values():
		var point := game.render_position(person)
		persons[person.id] = point
		var cell := Vector2i(point.round())
		if not nearby.has(cell):
			nearby[cell] = []
		nearby[cell].append(person.id)
		if person.target != 0 and person.state == person.action:
			active_sites[person.target] = maxf(float(active_sites.get(person.target,-1.0)),person.progress())
	var items: Array[Dictionary] = []
	for item in statics:
		if visible.intersects(item["box"]):
			if item.get("kind","") == "herb_field" and active_sites.has(item["id"]):
				var stage := clampi(floori(float(active_sites[item["id"]])*4.0),0,3)
				if stage != 2:
					var animated := item.duplicate()
					animated["texture"] = art.texture("Effects/herb_%d_%d" % [item["level"],stage])
					items.append(animated)
					continue
			items.append(item)
	for person: SectDisciple in game.agents.values():
		var location: Vector2 = persons[person.id]
		if visible.has_point(game.projection.to_world(location)):
			items.append(_character_item(person,location,moment))
	items.sort_custom(func(left, right):
		if is_equal_approx(left["depth"],right["depth"]):
			return left["tie"] < right["tie"]
		return left["depth"] < right["depth"])
	return items

func _draw_status(moment: float) -> void:
	var limit := 0
	for item in ordered:
		if item.get("type","") != "person" or limit >= 2:
			continue
		var person: SectDisciple = game.agents[item["id"]]
		var cycle := fposmod(moment+person.id*1.48,9.2)
		if cycle > 1.45:
			continue
		var symbol := _status_icon(person)
		if symbol.is_empty():
			continue
		var box: Rect2 = item["box"]
		var at := (offset+Vector2(box.get_center().x,box.position.y)*zoom).floor()-Vector2(0,12)
		if not frame.has_point(at):
			continue
		draw_rect(Rect2(at-Vector2(12,12),Vector2(24,21)),Color("#35574d"))
		draw_rect(Rect2(at-Vector2(10,10),Vector2(20,17)),Color("#173530"))
		draw_colored_polygon(PackedVector2Array([at+Vector2(-3,9),at+Vector2(4,9),at+Vector2(0,13)]),Color("#35574d"))
		draw_texture_rect(art.icon(symbol),Rect2(at-Vector2(9,10),Vector2(18,18)),false)
		limit += 1

func _status_icon(person: SectDisciple) -> String:
	if person.stats["satiety"] < game.data.behavior["critical_satiety"]:
		return "hunger"
	if person.stats["energy"] < game.data.behavior["rest_below"] or person.state == "REST":
		return "rest"
	if person.state == "CULTIVATE":
		return "cultivate"
	if person.state in ["WORK","TRAIN"]:
		return "ready" if person.progress() < 0.10 else "work"
	return ""

func _rebuild() -> void:
	ground.rebuild(game,art)
	statics.clear()
	for y in range(game.world.size.y):
		for x in range(game.world.size.x):
			var cell := Vector2i(x,y)
			var kind := game.world.terrain(cell)
			if kind not in ["tree","rock"]:
				continue
			var sprite := art.texture("Terrain/%s_%d" % ["canopy" if kind == "tree" else "boulder",SectGroundArt.variation(cell)])
			var center := game.projection.to_world(Vector2(cell))
			var box := Rect2(center-Vector2(sprite.get_width()*0.5,sprite.get_height()-7),sprite.get_size())
			statics.append({"grid":Rect2(Vector2(cell)-Vector2(0.32,0.32),Vector2(0.64,0.64)),
				"depth":center.y,"tie":y*game.world.size.x+x,"box":box,"texture":sprite,"tree":kind == "tree"})
	for building: SectBuilding in game.construction.buildings.values():
		if building.kind == "road":
			continue
		var sprite := art.building(building.kind,building.level)
		var box := _building_box(building.origin,building.area.size,sprite)
		statics.append({"grid":Rect2(Vector2(building.origin)-Vector2(0.48,0.48),
			Vector2(building.area.size)-Vector2(0.04,0.04)),"depth":box.end.y-7,"tie":5000+building.id,
			"id":building.id,"type":"building","kind":building.kind,"level":building.level,"box":box,"texture":sprite})
	revision = game.world.revision

func _building_box(at: Vector2i, size: Vector2i, image: Texture2D) -> Rect2:
	var foot := game.projection.to_world(Vector2(at+size-Vector2i.ONE))
	foot.y += game.projection.half_tile.y
	return Rect2(foot+Vector2(-image.get_width()*0.5,6.0-image.get_height()),image.get_size())

func _character_item(person: SectDisciple, location: Vector2, moment: float) -> Dictionary:
	var center := game.projection.to_world(location)
	var pose := motion.pose(game,person,location,moment)
	var source := art.actor_region(pose["action"],pose["direction"],pose["frame"])
	var sharing: Array = nearby[Vector2i(location.round())]
	if sharing.size() > 1 and person.state == "MOVE":
		var side := 1.0 if person.direction in [0,3] else -1.0
		center.x += side*minf(6.0,4.0+float(sharing.find(person.id)))
	return {"grid":Rect2(location-Vector2(0.10,0.10),Vector2(0.20,0.20)),
		"depth":center.y,"tie":10000+person.id,"id":person.id,"type":"person",
		"box":Rect2(center-Vector2(source.size.x*0.5,40),source.size),"source":source,
		"rank":game.rank_index(person.stats["cultivation"]),"texture":art.texture("Characters/"+person.skin)}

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
	var sprite := art.building(preview_kind,1)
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
