class_name SectAtmosphere
extends RefCounted
## Environment state depends on the calendar, never the simulation RNG.

static func lighting(calendar: SectCalendar) -> Color:
	var span := float(calendar.settings["day_seconds"])
	var portion := fposmod(calendar.seconds,span)/span
	var sun := sin((portion-0.25)*TAU)
	if sun < 0.0:
		return Color(0.09,0.15,0.34,clampf(-sun*0.45,0.0,0.45))
	return Color(1.0,0.72,0.38,(1.0-smoothstep(0.0,0.58,sun))*0.13)

static func season_color(calendar: SectCalendar) -> Color:
	var season: String = calendar.parts()["season"]
	match season:
		"夏": return Color(0.79,0.91,0.44,0.10)
		"秋": return Color(0.88,0.58,0.26,0.16)
		"冬": return Color(0.65,0.81,0.92,0.20)
	return Color(0.80,0.95,0.64,0.04)

static func building_effect(canvas: Node2D, item: Dictionary, active: float, moment: float, night: float) -> void:
	var box: Rect2 = item["box"]
	var base := Vector2(box.get_center().x,box.end.y)
	var kind: String = item["kind"]
	if night > 0.20 and kind in ["hall","dorm","lantern","canteen","alchemy"]:
		var z: float = {"lantern":45.0,"hall":81.0,"canteen":51.0,"alchemy":54.0,"dorm":54.0}[kind]
		var lamp := base+Vector2(0,-z)
		for radius in [19.0,13.0,8.0]:
			canvas.draw_circle(lamp,radius,Color(0.98,0.71,0.30,0.085))
		canvas.draw_rect(Rect2(lamp-Vector2(2,2),Vector2(4,4)),Color(1.0,0.82,0.43,0.8))
	if active < 0.0:
		return
	var stage := fposmod(moment*0.7+float(item["id"])*0.17,1.0)
	match kind:
		"canteen","alchemy":
			var w := -13.0 if kind == "canteen" else -5.0
			var pot := base+Vector2(w,-86)
			for index in range(3):
				var age := fposmod(stage+index*0.32,1.0)
				var where := pot+Vector2(age*14.0,-age*25.0)
				canvas.draw_rect(Rect2(where,Vector2(3,2)*(2.0+age)),Color(0.9,0.91,0.77,(1.0-age)*0.65))
			if kind == "alchemy":
				canvas.draw_rect(Rect2(base+Vector2(0,-33),Vector2(5+floorf(stage*4),4)),Color(1.0,0.51,0.24,0.85))
		"formation","training","lumberyard","quarry","herb_field":
			var height: float = {"formation":51.0,"training":47.0,"lumberyard":35.0,"quarry":35.0,"herb_field":33.0}[kind]
			var color := Color("#dbedaa") if kind in ["herb_field","formation"] else Color("#f2ca8d")
			for index in range(3):
				var age := fposmod(stage+index*0.31,1.0)
				var radius := 20.0+6.0*index
				var offset := Vector2(cos(age*TAU)*radius,sin(age*TAU)*radius*0.30)
				var where := base+Vector2(0,-height-age*11.0)+offset
				canvas.draw_rect(Rect2(where.floor(),Vector2(3,2)),Color(color,(1.0-age)*0.75))

static func weather(canvas: Node2D, area: Rect2, calendar: SectCalendar, moment: float) -> void:
	var day := calendar.day_index()
	if day % 13 not in [5,6]:
		return
	for index in range(24):
		var tick := moment*(99.0+float(index%4)*12.0)
		var point := area.position+Vector2(fposmod(index*153.0+tick*0.34,area.size.x),
			fposmod(index*89.0+tick,area.size.y))
		var streak := Vector2(-3,-11)
		if area.has_point(point+streak):
			canvas.draw_line(point,point+streak,Color(0.72,0.87,0.84,0.22),1.0)
