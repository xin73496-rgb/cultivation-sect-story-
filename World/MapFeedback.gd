class_name SectMapFeedback
extends RefCounted

const LIFE := 1.38
const LIMIT := 7
const COLORS := {"production": Color("#dcf5a6"), "building": Color("#ffe3a0"),
	"rank": Color("#f5d3ff"), "failure": Color("#ffbb93"), "cost": Color("#f3ca9b"), "upgrade":Color("#c4f1a8")}

var notes: Array[Dictionary] = []
var hammer: Texture2D = preload("res://Assets/Icons/build.png")
var font: Font = preload("res://Assets/Fonts/YunqiSans.otf")

func add(position: Vector2, text: String, kind: String, moment: float) -> void:
	update_to(moment)
	for note in notes:
		if note["kind"] == kind and note["text"] == text and note["age"] < 0.38 \
				and note["at"].distance_squared_to(position) < 0.65:
			return
	if notes.size() >= LIMIT:
		notes.pop_front()
	notes.append({"at":position,"text":text,"kind":kind,"born":moment,"age":0.0})

func update_to(moment: float) -> void:
	for index in range(notes.size()-1,-1,-1):
		var note: Dictionary = notes[index]
		note["age"] = maxf(0.0,moment-float(note["born"]))
		if note["age"] >= LIFE:
			notes.remove_at(index)

func draw_on(canvas: Node2D, origin: Vector2, zoom: float, iso: SectIso, frame: Rect2,
		portrait: bool) -> void:
	var font_size := 22 if portrait else 15
	for note in notes:
		var age: float = note["age"]
		var lift := 25.0 if note["kind"] == "cost" else 55.0
		lift += float(posmod(floori(note["at"].x+note["at"].y),3))*8.0
		var position := origin+iso.to_world(note["at"])*zoom+Vector2(0,-lift-age*24.0)
		if not frame.grow(18).has_point(position):
			continue
		var alpha := minf(1.0,(LIFE-age)*3.0)
		var color: Color = COLORS[note["kind"]]
		var text: String = note["text"]
		var aligned := position - Vector2(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x*0.5,0)
		canvas.draw_string_outline(font,aligned,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,4,Color(0.12,0.19,0.15,alpha))
		canvas.draw_string(font,aligned,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color(color,alpha))
		if note["kind"] in ["building","rank","upgrade"] and age < 0.65:
			var core := origin + iso.to_world(note["at"])*zoom
			var radius := 9.0+age*37.0
			if note["kind"] == "building":
				var tool := core+Vector2(-12,-71.0+sin(age*22.0)*5.0)
				canvas.draw_texture_rect(hammer,Rect2(tool,Vector2(23,23)),false,Color(color,(0.65-age)*1.4))
			for point in [Vector2(-radius,0),Vector2(0,-radius*0.5),Vector2(radius,0)]:
				canvas.draw_rect(Rect2(core+point,Vector2(3,3)),Color(color,(0.65-age)*1.2))
