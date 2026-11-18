extends RefCounted
## What the chronicle shows: every region's known entries merged by tick
## (regions step in lockstep, so their ticks agree), optionally only one
## region or one settlement in it. Shared by the chronicle screen and its
## export; plain data so the checks can read it.


## [tick, region id, entry] for each known entry, oldest first. With a
## campaign every region is read; without, `sim` alone (region 0).
## `region` >= 0 keeps one region; `place` (a settlement's stored name)
## keeps one settlement there.
static func entries(campaign: RefCounted, sim: RefCounted, region: int = -1, place: String = "") -> Array:
	var sources: Array = []
	if campaign != null:
		for entry in campaign.regions:
			sources.append([int(entry.id), entry.sim])
	else:
		sources.append([0, sim])
	var result: Array = []
	for source in sources:
		if region >= 0 and int(source[0]) != region:
			continue
		for entry in source[1].chronicle.entries:
			if entry.known and (place.is_empty() or str(entry.place) == place):
				result.append([int(entry.tick), int(source[0]), entry])
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	return result


## How many entries every region holds, to notice when there are new ones.
static func count(campaign: RefCounted, sim: RefCounted) -> int:
	if campaign == null:
		return sim.chronicle.entries.size()
	var total: int = 0
	for entry in campaign.regions:
		total += entry.sim.chronicle.entries.size()
	return total


## The filter choices: [label key or worded name, region, place], the first
## being everywhere. Each region heads its own settlements when there are
## several regions.
static func places(campaign: RefCounted, sim: RefCounted) -> Array:
	var result: Array = [["", -1, ""]]
	if campaign == null or campaign.regions.size() < 2:
		var only: RefCounted = sim if campaign == null else campaign.regions[0].sim
		for id in only.settlements.ids():
			result.append([str(only.settlements.entries[id].name), 0 if campaign != null else -1, str(only.settlements.entries[id].name)])
		return result
	for entry in campaign.regions:
		result.append([str(entry.name), int(entry.id), ""])
		for id in entry.sim.settlements.ids():
			result.append([str(entry.sim.settlements.entries[id].name), int(entry.id), str(entry.sim.settlements.entries[id].name)])
	return result
