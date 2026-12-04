class_name SectSave
extends RefCounted
## Each writable slot is replaced only after validating its complete, serialized snapshot.

const MANUAL := ["manual_1", "manual_2", "manual_3"]
const AUTO := "auto"
const BACKUP := "backup"
const NAMES := {"manual_1": "手动存档 1", "manual_2": "手动存档 2", "manual_3": "手动存档 3",
	"auto": "自动存档", "backup": "备份存档"}
const NO_SAVE := "暂无存档"
const UNSUPPORTED := "存档版本不受支持"

var data: SectData
var directory: String
var primary: String
var backup: String
var temporary: String
var backup_temporary: String
var legacy_primary: String
var legacy_backup: String

func _init(definitions: SectData, folder := "user://saves") -> void:
	data = definitions
	directory = folder
	primary = slot_path(MANUAL[0])
	backup = slot_path(BACKUP)
	temporary = primary + ".tmp"
	backup_temporary = backup + ".tmp"
	legacy_primary = folder.path_join("sect.json")
	legacy_backup = folder.path_join("sect.bak.json")

func slots() -> Array[String]:
	return [MANUAL[0],MANUAL[1],MANUAL[2],AUTO,BACKUP]

func slot_path(id: String) -> String:
	return directory.path_join(id + ".json") if NAMES.has(id) else ""

func _read_path(id: String) -> String:
	var path := slot_path(id)
	if not FileAccess.file_exists(path):
		if id == MANUAL[0] and FileAccess.file_exists(legacy_primary):
			return legacy_primary
		if id == BACKUP and FileAccess.file_exists(legacy_backup):
			return legacy_backup
	return path

func _parse(text: String) -> Variant:
	var parser := JSON.new()
	return parser.data if parser.parse(text) == OK else null

func _decode(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"message": NO_SAVE}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 8_000_000:
		return {"message": "无法读取存档文件"}
	var envelope = _parse(file.get_as_text())
	file.close()
	if not envelope is Dictionary or envelope.get("format") != "yunqi-sect":
		return {"message": "存档标记损坏"}
	var version = envelope.get("version")
	if version != 1 and version != data.game["save"]["version"]:
		return {"message": UNSUPPORTED}
	var text = envelope.get("payload")
	if not text is String or text.sha256_text() != envelope.get("sha256"):
		return {"message": "存档内容校验失败"}
	var record = _parse(text)
	if not record is Dictionary:
		return {"message": "存档内容无法解析"}
	if version == 1:
		return {"record": record, "version": 1, "written": FileAccess.get_modified_time(path),
			"game_version": "0.1.x", "source": MANUAL[0]}
	if not SectDisciple.numbers([envelope.get("written")],1) or envelope["written"] <= 0 \
			or not envelope.get("game_version") is String or envelope["game_version"].is_empty() \
			or not envelope.get("slot") in [MANUAL[0],MANUAL[1],MANUAL[2],AUTO]:
		return {"message": "存档时间或槽位信息缺失"}
	return {"record": record, "version": int(version), "written": envelope["written"],
		"game_version": envelope["game_version"], "source": envelope["slot"]}

func _load_path(path: String) -> Dictionary:
	var result := _decode(path)
	if not result.has("record"):
		return result
	var game := SectSimulation.new(data)
	if not game.restore(result["record"],result["version"] == 1):
		return {"message": "存档状态不完整"}
	result.erase("record")
	result["game"] = game
	return result

func load_slot(id: String) -> Dictionary:
	if not NAMES.has(id):
		return {"message": "无效的存档槽位"}
	var result := _load_path(_read_path(id))
	result["slot"] = id
	if result.has("game"):
		result["recovered"] = id == BACKUP
		result["message"] = "已读取%s" % NAMES[id]
	return result

func _candidates() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for id in slots():
		entries.append(load_slot(id))
	return entries

func previews() -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for entry in _candidates():
		var id: String = entry["slot"]
		var card := {"id": id, "name": NAMES[id], "message": entry["message"],
			"occupied": FileAccess.file_exists(_read_path(id)), "valid": entry.has("game")}
		if entry.has("game"):
			var game: SectSimulation = entry["game"]
			card["sect"] = game.sect_name
			card["level"] = game.sect_level
			card["date"] = "%s %s" % [game.calendar.label(),game.calendar.hour_label()]
			card["real_time"] = Time.get_datetime_string_from_unix_time(int(entry["written"]),true) + " UTC"
			card["people"] = game.agents.size()
			card["spirit"] = game.ledger.stock["spirit"]
			card["game_version"] = entry["game_version"]
			card["legacy"] = entry["version"] == 1
			card["source"] = NAMES.get(entry["source"],"旧存档")
		cards.append(card)
	return cards

func load_recent(allow_backup := false) -> Dictionary:
	var latest: Dictionary = {}
	var fallback: Dictionary = {}
	var damaged := PackedStringArray()
	for result in _candidates():
		var id: String = result["slot"]
		if not result.has("game"):
			if result["message"] != NO_SAVE:
				damaged.append("%s · %s" % [NAMES[id],result["message"]])
			continue
		if id == BACKUP:
			fallback = result
		elif latest.is_empty() or result["written"] > latest["written"]:
			latest = result
	if not latest.is_empty():
		latest["warnings"] = damaged
		return latest
	if not fallback.is_empty() and allow_backup:
		fallback["warnings"] = damaged
		return fallback
	if not damaged.is_empty() or not fallback.is_empty():
		return {"message": "；".join(damaged) if not damaged.is_empty() else "没有可直接继续的存档",
			"requires_choice": true, "backup_available": not fallback.is_empty()}
	return {"message": NO_SAVE}

# Retains the original programmatic API for callers that opted into automatic backup recovery.
func load_game() -> Dictionary:
	return load_recent(true)

func write(game: SectSimulation, id: String = MANUAL[0]) -> String:
	if not id in [MANUAL[0],MANUAL[1],MANUAL[2],AUTO]:
		return "不能向此槽位写入"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) != OK:
		return "无法创建存档目录"
	var destination := slot_path(id)
	var previous := _read_path(id)
	if _decode(previous).get("message") == UNSUPPORTED:
		return "该槽位存档版本不受支持，请先另存原文件"
	var temp := destination + ".tmp"
	var payload := JSON.stringify(game.snapshot(),"",true,true)
	var envelope := {
		"format": "yunqi-sect", "version": data.game["save"]["version"],
		"written": Time.get_unix_time_from_system(), "slot": id,
		"game_version": ProjectSettings.get_setting("application/config/version"),
		"sha256": payload.sha256_text(), "payload": payload
	}
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file == null:
		return "无法创建临时存档"
	file.store_string(JSON.stringify(envelope,"",true,true))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or not _load_path(temp).has("game"):
		DirAccess.remove_absolute(temp)
		return "临时存档校验失败"
	if _load_path(previous).has("game"):
		if DirAccess.copy_absolute(previous,backup_temporary) != OK \
				or not _load_path(backup_temporary).has("game") \
				or DirAccess.rename_absolute(backup_temporary,backup) != OK:
			return "备份更新失败，原存档保留"
	if DirAccess.rename_absolute(temp,destination) != OK:
		return "存档替换失败，原存档保留"
	return ""
