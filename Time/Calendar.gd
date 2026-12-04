class_name SectCalendar
extends RefCounted

var settings: Dictionary
var seconds: float
var speed: int
var accumulator := 0.0

func _init(data: SectData) -> void:
	settings = data.calendar
	seconds = float(settings["start_offset_seconds"])
	speed = int(settings["default_speed"])

func day_index(at := -1.0) -> int:
	return floori((seconds if at < 0 else at) / float(settings["day_seconds"]) + 0.00000001)

func parts(at := -1.0) -> Dictionary:
	var moment := seconds if at < 0.0 else at
	var days := day_index(moment)
	var length := int(settings["days_per_season"])
	var season_count: int = settings["seasons"].size()
	var day_length := float(settings["day_seconds"])
	var units := maxf(0.0, moment - days * day_length) / day_length
	var daily_minutes := int(settings["hours_per_day"]) * 60
	var minutes := mini(daily_minutes - 1, int(units * daily_minutes + 0.000001))
	@warning_ignore("integer_division")
	return {"year": days / (length * season_count) + 1, "season": settings["seasons"][(days / length) % season_count],
		"day": days % length + 1, "hour": minutes / 60, "minute": minutes % 60}

func label(at := -1.0) -> String:
	var date := parts(at)
	return "%d年 %s季 %02d日" % [date["year"], date["season"], date["day"]]

func hour_label() -> String:
	var date := parts()
	return "%02d:%02d" % [date["hour"], date["minute"]]

func change_speed(requested: int) -> bool:
	for enabled in settings["speeds"]:
		if int(enabled) == requested:
			speed = requested
			return true
	return false

func snapshot() -> Dictionary:
	return {"seconds": seconds, "speed": speed, "accumulator": accumulator}

func restore(record: Dictionary) -> bool:
	for key in ["seconds", "speed", "accumulator"]:
		if not (record.get(key) is int or record.get(key) is float) \
				or not is_finite(float(record[key])) or float(record[key]) < 0.0:
			return false
	if not change_speed(int(record["speed"])) or record["accumulator"] >= settings["fixed_step"] + 0.000001:
		return false
	seconds = float(record["seconds"])
	accumulator = float(record["accumulator"])
	return true
