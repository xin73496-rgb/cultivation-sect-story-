class_name SectMarket
extends RefCounted

var deals: Dictionary
var ledger: SectLedger

func _init(data: SectData, accounts: SectLedger) -> void:
	deals = data.game["market"]
	ledger = accounts

func max_lots(key: String) -> int:
	if not deals.has(key):
		return 0
	var result := 1000000
	var change: Dictionary = deals[key]["delta"]
	for id in change:
		var each := int(change[id])
		if each == 0:
			continue
		var limit := int(ledger.stock[id]) if each < 0 else int(ledger.capacity[id])-int(ledger.stock[id])
		@warning_ignore("integer_division")
		result = mini(result,limit/absi(each))
	return maxi(0,result)

func quote(key: String, lots: int) -> Dictionary:
	var result: Dictionary = {}
	if not deals.has(key) or lots <= 0 or lots > 1000000:
		return result
	for id in deals[key]["delta"]:
		result[id] = int(deals[key]["delta"][id])*lots
	return result

func problem(key: String, lots: int) -> String:
	var changes := quote(key,lots)
	return "交易数量无效" if changes.is_empty() else ledger.problem(changes)

func settle(key: String, lots: int, moment: float) -> bool:
	if lots <= 0 or lots > max_lots(key):
		return false
	return ledger.transact(quote(key,lots),"%s × %d" % [deals[key]["label"],lots],moment)
