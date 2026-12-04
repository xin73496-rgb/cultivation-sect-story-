extends SceneTree

var passed := 0
var failures: Array[String] = []

func _initialize() -> void:
	_check_safe_areas()
	_check_legacy_save()
	for failure in failures:
		printerr(failure)
	print("LAYOUT AND LEGACY  %d passed, %d failed" % [passed,failures.size()])
	quit(0 if failures.is_empty() else 1)

func _check(value: bool, name: String) -> void:
	if value:
		passed += 1
	else:
		failures.append(name)

func _check_safe_areas() -> void:
	var base := Vector2(SectDisplayLayout.PORTRAIT)
	var at_scale := SectDisplayLayout.logical_safe_rect(base,Vector2i(1080,1920),Rect2i(12,72,1050,1800))
	_check(at_scale.is_equal_approx(Rect2(8,48,700,1200)),"physical edge insets scale into logical coordinates")
	var tall := SectDisplayLayout.logical_safe_rect(Vector2(720,1560),Vector2i(1080,2340),Rect2i(0,87,1080,2187))
	_check(tall.is_equal_approx(Rect2(0,58,720,1458)),"9:19.5 notch and Android bottom inset")
	var clamped := SectDisplayLayout.logical_safe_rect(Vector2(720,1600),Vector2i(1080,2400),Rect2i(-6,72,1100,2390))
	_check(clamped.is_equal_approx(Rect2(0,48,720,1552)),"reported safe area is clipped to the application window")
	var unknown := SectDisplayLayout.logical_safe_rect(base,Vector2i(720,1280),Rect2i())
	_check(unknown.is_equal_approx(Rect2(Vector2.ZERO,base)),"unreported startup insets use the application window")
	var regular := SectDisplayLayout.logical_safe_rect(Vector2(1280,720),Vector2i(960,540),Rect2i(0,0,960,540))
	_check(regular.is_equal_approx(Rect2(0,0,1280,720)),"desktop viewport keeps its landscape baseline")

func _check_legacy_save() -> void:
	var data := SectData.new()
	var store := SectSave.new(data,"user://tests_v011_legacy_%d" % OS.get_process_id())
	var decoded := store._load_path("res://Tests/Fixtures/v0_1_legacy_save.json")
	_check(decoded.has("game"),"load unmodified V0.1 save emitted by original version")
	if not decoded.has("game"):
		return
	var game: SectSimulation = decoded["game"]
	_check(game.world.size == Vector2i(24,24) and game.agents.size() == 5,"legacy world and disciples restored")
	_check(game.ledger.stock["wood"] == 98 and game.ledger.stock["spirit"] == 455,"legacy resource ledger restored")
	var field := game.construction.by_cell(Vector2i(12,7))
	_check(field != null and field.id == 5 and field.kind == "herb_field","legacy facility id and footprint restored")
	_check(game.agents[1].priority == "herb_field" and game.agents[2].state == "WORK" \
		and game.agents[2].elapsed > 5.8,"assigned priority and active work restored")
	_check(game.behavior.claims.size() == 5 and is_equal_approx(game.calendar.seconds,22.7),
		"legacy work reservations and clock restored")
	game.advance(2.0)
	_check(game.ledger.stock["herb"] == 28 and field.completed == 2,"two saved work cycles resume and settle once")
	_check(store.write(game).is_empty(),"legacy session saves again under V0.1.1")
	var reopened := store.load_game()
	_check(reopened.has("game") and reopened["game"].ledger.stock["herb"] == 28,"new save reloads after legacy continuation")
	for path in [store.primary,store.backup,store.temporary,store.backup_temporary]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(store.directory)
