class_name SectSave
extends RefCounted
## The envelope covers the literal payload text, including complete RNG integers.

var data: SectData
var directory: String
var primary: String
var backup: String
var temporary: String
var backup_temporary: String

func _init(definitions: SectData, folder := "user://saves") -> void:
	data = definitions
	directory = folder
	primary = folder.path_join("sect.json")
	backup = folder.path_join("sect.bak.json")
	temporary = folder.path_join("sect.tmp")
	backup_temporary = folder.path_join("sect.bak.tmp")

func _parse(text: String) -> Variant:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return null
	return parser.data

func _decode(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"message": "暂无存档"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 8_000_000:
		return {"message": "无法读取存档文件"}
	var envelope = _parse(file.get_as_text())
	file.close()
	if not envelope is Dictionary or envelope.get("format") != "yunqi-sect":
		return {"message": "存档标记损坏"}
	if envelope.get("version") != data.game["save"]["version"]:
		return {"message": "存档版本不受支持"}
	var text = envelope.get("payload")
	if not text is String or text.sha256_text() != envelope.get("sha256"):
		return {"message": "存档内容校验失败"}
	var record = _parse(text)
	if not record is Dictionary:
		return {"message": "存档内容无法解析"}
	return {"record": record}

func _load_path(path: String) -> Dictionary:
	var result := _decode(path)
	if not result.has("record"):
		return result
	var game := SectSimulation.new(data)
	if not game.restore(result["record"]):
		return {"message": "存档状态不完整"}
	return {"game": game}

func load_game() -> Dictionary:
	var current := _load_path(primary)
	if current.has("game"):
		return {"game": current["game"], "recovered": false, "message": "存档已读取"}
	var fallback := _load_path(backup)
	if fallback.has("game"):
		return {"game": fallback["game"], "recovered": true,
			"message": "%s，已读取备份" % current["message"]}
	if FileAccess.file_exists(backup):
		return {"message": "%s，备份也无法读取" % current["message"]}
	return current

func write(game: SectSimulation) -> String:
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) != OK:
		return "无法创建存档目录"
	# Preserve newer saves against accidental writes from an older game version.
	if _decode(primary).get("message") == "存档版本不受支持":
		return "当前主存档版本不受支持，请先另存原文件"
	var payload := JSON.stringify(game.snapshot(), "", true, true)
	var text := JSON.stringify({"format": "yunqi-sect", "version": data.game["save"]["version"],
		"sha256": payload.sha256_text(), "payload": payload})
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return "无法创建临时存档"
	file.store_string(text)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or not _load_path(temporary).has("game"):
		return "临时存档校验失败"
	if _load_path(primary).has("game"):
		if DirAccess.copy_absolute(primary, backup_temporary) != OK \
				or not _load_path(backup_temporary).has("game") \
				or DirAccess.rename_absolute(backup_temporary, backup) != OK:
			return "备份更新失败"
	if DirAccess.rename_absolute(temporary, primary) != OK:
		return "主存档替换失败"
	return ""
