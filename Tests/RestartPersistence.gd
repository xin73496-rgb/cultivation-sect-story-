extends SceneTree
## Invoke with -- write, then -- read, using the same XDG data directory.

func _initialize() -> void:
	var data := SectData.new()
	var store := SectSave.new(data,"user://v012-restart-test")
	var args := OS.get_cmdline_user_args()
	var phase := args[0] if args.size() == 1 else ""
	var ok := false
	if phase == "write":
		var game := SectSimulation.new(data)
		game.start_new()
		game.calendar.change_speed(0)
		ok = store.write(game).is_empty() and game.trade("sell_herb",2) and store.write(game,SectSave.AUTO).is_empty()
	elif phase == "read":
		var manual := store.load_slot(SectSave.MANUAL[0])
		var automatic := store.load_slot(SectSave.AUTO)
		ok = manual.has("game") and automatic.has("game") \
			and manual["game"].ledger.stock["spirit"] == 500 and automatic["game"].ledger.stock["spirit"] == 540
		if ok:
			DirAccess.remove_absolute(store.primary)
			DirAccess.remove_absolute(store.slot_path(SectSave.AUTO))
			DirAccess.remove_absolute(store.directory)
	print("PERSISTENCE ",phase," ",ok)
	quit(0 if ok else 1)
