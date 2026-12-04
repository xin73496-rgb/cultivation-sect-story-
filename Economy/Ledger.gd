class_name SectLedger
extends RefCounted
## Validate the complete signed change before applying any balances.

var definitions: Dictionary
var stock: Dictionary = {}
var capacity: Dictionary = {}
var journal: Array = []
var journal_limit: int
var serial := 0

func _init(data: SectData) -> void:
	definitions = data.resources
	journal_limit = int(data.game["economy"]["journal_limit"])
	for key in definitions:
		stock[key] = 0
		capacity[key] = int(definitions[key]["capacity"])

func capacities(storage_levels: int) -> Dictionary:
	var result: Dictionary = {}
	for key in definitions:
		var spec: Dictionary = definitions[key]
		result[key] = int(spec["capacity"]) + storage_levels * int(spec["warehouse_bonus"])
	return result

func fits(new_caps: Dictionary) -> bool:
	for key in definitions:
		if stock[key] > new_caps[key]:
			return false
	return true

func problem(delta: Dictionary, new_caps: Dictionary = {}) -> String:
	var limits := capacity if new_caps.is_empty() else new_caps
	for key in delta:
		if not definitions.has(key) or not (delta[key] is int or delta[key] is float) \
				or not is_finite(float(delta[key])) or float(delta[key]) != int(delta[key]):
			return "资源数据无效"
	var issues := PackedStringArray()
	for key in definitions:
		var amount := int(stock[key]) + int(delta.get(key,0))
		if amount < 0:
			issues.append("%s不足 %d" % [definitions[key]["label"],-amount])
		elif amount > int(limits[key]):
			issues.append("%s仓位不足 %d" % [definitions[key]["label"],amount-int(limits[key])])
	return "、".join(issues)

func transact(delta: Dictionary, reason: String, moment: float, new_caps: Dictionary = {}) -> bool:
	if not problem(delta,new_caps).is_empty():
		return false
	if not new_caps.is_empty():
		capacity = new_caps
	if delta.is_empty():
		return true
	var applied: Dictionary = {}
	for key in delta:
		var value := int(delta[key])
		if value != 0:
			stock[key] += value
			applied[key] = value
	if applied.is_empty():
		return true
	serial += 1
	journal.append({"serial": serial, "moment": moment, "reason": reason, "delta": applied})
	if journal.size() > journal_limit:
		journal.pop_front()
	return true

func debit(cost: Dictionary, multiplier := 1) -> Dictionary:
	var delta: Dictionary = {}
	for key in cost:
		delta[key] = -int(cost[key]) * multiplier
	return delta

func snapshot() -> Dictionary:
	return {"stock": stock.duplicate(), "capacity": capacity.duplicate(),
		"journal": journal.duplicate(true), "serial": serial}

func restore(record: Dictionary, expected_caps: Dictionary) -> bool:
	if not record.get("stock") is Dictionary or not record.get("capacity") is Dictionary \
			or not record.get("journal") is Array or not (record.get("serial") is float or record.get("serial") is int):
		return false
	for key in definitions:
		var amount = record["stock"].get(key)
		if not (amount is float or amount is int) or not is_finite(float(amount)) \
				or float(amount) != int(amount) or int(amount) < 0 or int(amount) > expected_caps[key] \
				or record["capacity"].get(key) != expected_caps[key]:
			return false
		stock[key] = int(amount)
	capacity = expected_caps
	serial = int(record["serial"])
	if serial < 0 or record["journal"].size() > journal_limit:
		return false
	var previous := 0
	for transaction in record["journal"]:
		if not transaction is Dictionary or not transaction.get("delta") is Dictionary \
				or not transaction.get("reason") is String or not (transaction.get("moment") is float or transaction.get("moment") is int) \
				or not (transaction.get("serial") is float or transaction.get("serial") is int):
			return false
		var number := int(transaction["serial"])
		if number <= previous or number > serial or not is_finite(float(transaction["moment"])):
			return false
		for key in transaction["delta"]:
			var value = transaction["delta"][key]
			if not definitions.has(key) or not (value is int or value is float) \
					or not is_finite(float(value)) or float(value) != int(value):
				return false
		previous = number
	journal = record["journal"].duplicate(true)
	return true
