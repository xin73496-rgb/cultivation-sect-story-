class_name SectDepthOrder
extends RefCounted
## Orthogonal footprint constraints disambiguate entities on the flanks of tall buildings.

static func calculate(items: Array[Dictionary]) -> Array[Dictionary]:
	var count := items.size()
	var outgoing: Array[Array] = []
	var indegree := PackedInt32Array()
	indegree.resize(count)
	var buckets := {}
	for index in range(count):
		outgoing.append([])
		var item: Dictionary = items[index]
		var area: Rect2 = item["grid"]
		var image_box: Rect2 = item["box"]
		var first := Vector2i((image_box.position/128.0).floor())
		var last := Vector2i((image_box.end/128.0).floor())
		var candidates := {}
		for y in range(first.y,last.y+1):
			for x in range(first.x,last.x+1):
				var block := Vector2i(x,y)
				if not buckets.has(block):
					buckets[block] = []
				for prior in buckets[block]:
					candidates[prior] = true
				buckets[block].append(index)
		for prior in candidates:
			var other: Dictionary = items[prior]
			var other_box: Rect2 = other["box"]
			if not image_box.intersects(other_box):
				continue
			var other_area: Rect2 = other["grid"]
			var behind := area.end.x <= other_area.position.x or area.end.y <= other_area.position.y
			var ahead := other_area.end.x <= area.position.x or other_area.end.y <= area.position.y
			if behind and not ahead:
				outgoing[index].append(prior)
				indegree[prior] += 1
			elif ahead and not behind:
				outgoing[prior].append(index)
				indegree[index] += 1
	var result: Array[Dictionary] = []
	while result.size() < count:
		var candidate := -1
		for index in range(count):
			if indegree[index] == 0:
				candidate = index
				break
		if candidate == -1:
			# Diagonally separated tall sprites can produce a cyclic overlap.
			# Use the already depth-sorted feet to assign a stable tie break.
			for index in range(count):
				if indegree[index] >= 0:
					candidate = index
					break
		result.append(items[candidate])
		indegree[candidate] = -1
		for index in outgoing[candidate]:
			if indegree[index] > 0:
				indegree[index] -= 1
	return result
