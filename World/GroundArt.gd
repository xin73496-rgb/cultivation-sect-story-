class_name SectGroundArt
extends RefCounted
## Projects terrain into small cached textures. Animated water is kept in a shared atlas.

const CHUNK := 8
const SIDES := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]

var chunks: Array[Dictionary] = []
var water: Array[Vector2] = []
var waters: Texture2D
var tile_history: Array[String] = []
var road_history: Dictionary = {}
var size := Vector2i.ZERO

func invalidate() -> void:
	size = Vector2i.ZERO

func rebuild(game: SectSimulation, art: SectArt) -> void:
	var roads := {}
	for site: SectBuilding in game.construction.buildings.values():
		if site.kind == "road":
			roads[site.origin] = site.level
	if size == game.world.size and tile_history == game.world.tiles and road_history == roads:
		return
	size = game.world.size
	tile_history = game.world.tiles.duplicate()
	road_history = roads
	chunks.clear()
	water.clear()
	waters = art.texture("Effects/water_atlas")
	for y in range(0,size.y,CHUNK):
		for x in range(0,size.x,CHUNK):
			var start := Vector2i(x,y)
			var span := Vector2i(CHUNK,CHUNK).min(size-start)
			_chunk(game,art,start,span)

func _chunk(game: SectSimulation, art: SectArt, start: Vector2i, span: Vector2i) -> void:
	var projection := game.projection
	var half := Vector2i(projection.half_tile)
	var origin := Vector2i(projection.to_world(Vector2(start))) - half - Vector2i((span.y-1)*half.x,0)
	var dimensions := Vector2i((span.x+span.y)*half.x,(span.x+span.y)*half.y+52)
	var surface := Image.create_empty(dimensions.x,dimensions.y,false,Image.FORMAT_RGBA8)
	var shore := art.bitmap(art.texture("Terrain/shore_atlas"))
	var left := art.bitmap(art.texture("Terrain/cliff_left"))
	var right := art.bitmap(art.texture("Terrain/cliff_right"))
	var cell_size := half*2
	for y in range(start.y,start.y+span.y):
		for x in range(start.x,start.x+span.x):
			var cell := Vector2i(x,y)
			var where := Vector2i(projection.to_world(Vector2(cell)))-half
			var local := where-origin
			var kind := game.world.terrain(cell)
			var variant := variation(cell)
			if kind != "water":
				if y == size.y-1:
					surface.blend_rect(left,Rect2i(Vector2i.ZERO,left.get_size()),local+Vector2i(0,half.y))
				if x == size.x-1:
					surface.blend_rect(right,Rect2i(Vector2i.ZERO,right.get_size()),local+Vector2i(0,half.y))
			var tile := art.building("road",road_history[cell]) if road_history.has(cell) 				else art.texture("Terrain/%s_%d" % [kind,variant])
			surface.blend_rect(art.bitmap(tile),Rect2i(Vector2i.ZERO,cell_size),local)
			if kind == "water":
				if variant != 1:
					water.append(Vector2(where))
				for side in range(SIDES.size()):
					if game.world.terrain(cell+SIDES[side]) not in ["","water"]:
						surface.blend_rect(shore,Rect2i(Vector2i(side*cell_size.x,0),cell_size),local)
	chunks.append({"box":Rect2(Vector2(origin),Vector2(dimensions)),"texture":ImageTexture.create_from_image(surface)})

func draw_on(canvas: Node2D, clip: Rect2, moment: float, quality: int) -> void:
	for part in chunks:
		if clip.intersects(part["box"]):
			canvas.draw_texture(part["texture"],part["box"].position)
	if quality == 0:
		return
	var step := floori(moment*4.0)
	for index in range(0,water.size(),3 if quality == 1 else 1):
		var where := water[index]
		if clip.has_point(where):
			var cell := Vector2(64,32)
			canvas.draw_texture_rect_region(waters,Rect2(where,cell),Rect2(Vector2(float((step+index)%4)*64,0),cell))

static func variation(cell: Vector2i) -> int:
	return (cell.x*71+cell.y*43+cell.x*cell.y*17)%3
