extends RefCounted
## Settlement, shrine and raid band names are stored as label keys
## ("place_tree_hollow", "shrine_named|place_ground_east", "band_crows") and
## worded on display, as sect names are, so a world made in one language reads
## in another. A stored name that is no key (an old save's worded name that
## matched none) shows as it is.
const Text = preload("res://scripts/core/text.gd")

## Names built from a place: "<head>|<place key>", worded as the head's
## pattern with {place}.
const COMPOSED: Array[String] = ["shrine_named", "shrine_cutting_named"]
## Keys a stored name may be, for wording chronicle values and migrating
## worded names back to keys.
const PREFIXES: Array[String] = ["place_", "shrine_", "band_", "region_"]
const SINGLE: Array[String] = ["somewhere"]

## Worded name -> key, built once per wording of the catalogs.
static var _reverse_cache: Dictionary = {}
static var _reverse_of: Dictionary = {}


static func compose(head: String, place: String) -> String:
	return head + "|" + place


static func word(name: String) -> String:
	var parts: PackedStringArray = name.split("|", true, 1)
	if parts.size() == 2 and COMPOSED.has(parts[0]):
		return Text.format(parts[0], {"place": word(parts[1])})
	return Text.label(name) if is_key(name) else name


## Whether a stored value is a name key (so a chronicle value is worded).
static func is_key(value: String) -> bool:
	var parts: PackedStringArray = value.split("|", true, 1)
	if parts.size() == 2:
		return COMPOSED.has(parts[0]) and is_key(parts[1])
	if not Text.has(value):
		return false
	if SINGLE.has(value):
		return true
	for prefix in PREFIXES:
		if value.begins_with(prefix):
			return true
	return false


## The key a worded name came from (saves before names were keys), or the
## name itself when it matches none.
static func key_of(worded: String) -> String:
	if worded.is_empty() or is_key(worded):
		return worded
	var labels: Dictionary = Text.catalog.labels()
	var reverse: Dictionary = _reverse(labels)
	if reverse.has(worded):
		return str(reverse[worded])
	for head in COMPOSED:
		var pattern: String = str(labels.get(head, ""))
		var at: int = pattern.find("{place}")
		if at < 0:
			continue
		var before: String = pattern.substr(0, at)
		var after: String = pattern.substr(at + "{place}".length())
		if worded.length() > before.length() + after.length() and worded.begins_with(before) and worded.ends_with(after):
			var place: String = worded.substr(before.length(), worded.length() - before.length() - after.length())
			return compose(head, key_of(place))
	return worded


## Worded name -> key; the first key in sorted order wins a shared wording.
static func _reverse(labels: Dictionary) -> Dictionary:
	if is_same(_reverse_of, labels) and not _reverse_cache.is_empty():
		return _reverse_cache
	var reverse: Dictionary = {}
	for key in _candidates(labels):
		if not reverse.has(str(labels[key])):
			reverse[str(labels[key])] = key
	_reverse_of = labels
	_reverse_cache = reverse
	return reverse


static func _candidates(labels: Dictionary) -> Array:
	var keys: Array = []
	for key in labels:
		var text: String = str(key)
		if COMPOSED.has(text) or text.begins_with("shrine_menu_") or text.begins_with("shrine_state_"):
			continue
		if SINGLE.has(text):
			keys.append(text)
			continue
		for prefix in PREFIXES:
			if text.begins_with(prefix):
				keys.append(text)
				break
	keys.sort()
	return keys


## Worded names in an older save become keys (idempotent): settlements,
## shrines, raid bands and the places and names the chronicle remembers.
static func migrate(sim: RefCounted) -> void:
	for id in sim.settlements.entries:
		var settlement: Dictionary = sim.settlements.entries[id]
		settlement["name"] = key_of(str(settlement.get("name", "")))
	for id in sim.faith.shrines:
		var shrine: Dictionary = sim.faith.shrines[id]
		shrine["name"] = key_of(str(shrine.get("name", "")))
	for id in sim.raids.bands:
		var band: Dictionary = sim.raids.bands[id]
		band["name"] = key_of(str(band.get("name", "")))
	for entry in sim.chronicle.entries:
		entry["place"] = key_of(str(entry.get("place", "")))
		for arg in ["place", "from", "to", "shrine", "band"]:
			if entry.args.get(arg) is String:
				entry.args[arg] = key_of(str(entry.args[arg]))
