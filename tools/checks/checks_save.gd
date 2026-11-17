extends RefCounted
## M11 acceptance: a saved world continues exactly as the one that played on,
## through the staged save files, and a season of rest fits in a minute.
const Sim = preload("res://scripts/sim/sim.gd")
const SimState = preload("res://scripts/sim/sim_state.gd")
const SaveStore = preload("res://scripts/core/save_store.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")
const CampaignState = preload("res://scripts/sim/campaign_state.gd")
const WorldIO = preload("res://scripts/presentation/world_io.gd")
const Names = preload("res://scripts/core/names.gd")
const Text = preload("res://scripts/core/text.gd")


func check_a_saved_world_continues_identically():
	var a: RefCounted = Sim.create(11)
	a.run_ticks(a.calendar.ticks_per_day + 137)
	var saved: Dictionary = SimState.capture(a)
	var state: Variant = bytes_to_var(var_to_bytes(saved.sim))
	var chunks: Variant = bytes_to_var(var_to_bytes(saved.chunks))
	var problem: String = SimState.problem(state, chunks)
	if not problem.is_empty():
		return "a fresh save does not validate: " + problem
	var b: RefCounted = SimState.restore(state, chunks)
	if a.state_hash() != b.state_hash():
		return "the restored world differs from the saved one"
	a.run_ticks(a.calendar.ticks_per_day)
	b.run_ticks(b.calendar.ticks_per_day)
	if a.state_hash() != b.state_hash():
		return "the restored world played on differently from the original"
	return ""


func check_a_save_survives_the_store_and_a_damaged_file():
	var sim: RefCounted = Sim.create(21, {"world": "flat", "size": Vector3i(48, 16, 48), "ground": 4})
	sim.run_ticks(200)
	var saved: Dictionary = SimState.capture(sim)
	var slot: String = "verification_m11"
	var payload: Dictionary = {"meta.json": SaveStore.json_bytes({"schema_version": 1, "seed": sim.world_seed, "day": sim.calendar.day()}),
		"sim.bin": var_to_bytes(saved.sim), "chunks.bin": var_to_bytes(saved.chunks), "templates.json": SaveStore.json_bytes(sim.god.offered)}
	if not SaveStore.worlds.write(slot, payload) or not SaveStore.worlds.write(slot, payload):
		return "the save could not be written: " + SaveStore.worlds.last_error
	# Readable bytes that are not a world: the store must fall back to the backup.
	var file := FileAccess.open(SaveStore.worlds.folder(slot) + "sim.bin", FileAccess.WRITE)
	file.store_buffer(var_to_bytes("damaged"))
	file.close()
	var files: Dictionary = SaveStore.worlds.read(slot, func(name: String, bytes: PackedByteArray) -> bool:
		return name.ends_with(".json") or bytes_to_var(bytes) is Dictionary)
	if files.is_empty():
		return "a damaged save did not fall back to its backup: " + SaveStore.worlds.last_error
	var restored: RefCounted = SimState.restore(bytes_to_var(files["sim.bin"]), bytes_to_var(files["chunks.bin"]))
	if restored.state_hash() != sim.state_hash():
		return "the recovered save differs from what was written"
	for name in DirAccess.get_files_at(SaveStore.worlds.folder(slot)):
		DirAccess.remove_absolute(SaveStore.worlds.folder(slot) + name)
	DirAccess.remove_absolute(SaveStore.worlds.folder(slot))
	return ""


## The lands beyond and the saga come back through the slot, not from the seed.
func check_a_campaign_survives_the_store():
	var campaign: RefCounted = Campaign.create(11, {"neighbours": 1})
	campaign.book_closed = true
	var saved: Dictionary = CampaignState.capture(campaign)
	var slot: String = "verification_campaign"
	var payload: Dictionary = {"meta.json": SaveStore.json_bytes({"schema_version": SimState.SCHEMA}),
		"sim.bin": var_to_bytes(saved.sim), "chunks.bin": var_to_bytes(saved.chunks),
		"regions.bin": var_to_bytes(saved.regions), "templates.json": SaveStore.json_bytes(campaign.regions[0].sim.god.offered)}
	if not SaveStore.worlds.write(slot, payload):
		return "the campaign could not be written: " + SaveStore.worlds.last_error
	var back: RefCounted = WorldIO.load_slot(slot)
	SaveStore.worlds.delete(slot)
	if back == null:
		return "the campaign did not load: " + SaveStore.worlds.last_error
	if back.regions.size() != campaign.regions.size() or not back.book_closed:
		return "the campaign came back as %d regions, book closed %s" % [back.regions.size(), back.book_closed]
	return ""


func long_check_a_season_of_rest_fits_in_a_minute():
	var sim: RefCounted = Sim.create(11)
	var started: int = Time.get_ticks_msec()
	sim.run_ticks(sim.calendar.ticks_per_day * sim.calendar.days_per_season)
	var seconds: float = (Time.get_ticks_msec() - started) / 1000.0
	print("      a season of rest: %.1fs, %d people" % [seconds, sim.present_count()])
	if seconds >= 60.0:
		return "resting a season took %.1fs" % seconds
	return ""


## A save made by the vertical slice (schema 2, before lanterns) loads through
## the migration path and plays on for a day; a save from a newer version is
## refused rather than half-loaded.
func check_the_slice_save_loads_through_migration():
	var file := FileAccess.open_compressed("res://tools/fixtures/save_v2_slice.zst", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return "the slice fixture save is missing"
	var saved: Variant = bytes_to_var(file.get_buffer(file.get_length()))
	if not saved is Dictionary or int(saved.sim.get("schema_version", -1)) != 2:
		return "the fixture is not a schema 2 save"
	var problem: String = SimState.problem(saved.sim, saved.chunks)
	if not problem.is_empty():
		return "the slice save is refused: " + problem
	var sim: RefCounted = SimState.restore(saved.sim, saved.chunks)
	if sim.present_count() != 8 or sim.calendar.day() != 4:
		return "the slice save restored the wrong world: %d people on day %d" % [sim.present_count(), sim.calendar.day()]
	sim.run_ticks(sim.calendar.ticks_per_day)
	if sim.present_count() < 6:
		return "the migrated world lost its people within a day"
	var again: Dictionary = SimState.capture(sim)
	if int(again.sim.schema_version) != SimState.SCHEMA or not again.sim.lanterns is Dictionary:
		return "the migrated world does not save in the current schema"
	var newer: Dictionary = again.sim.duplicate()
	newer.schema_version = SimState.SCHEMA + 1
	if SimState.problem(newer, again.chunks) != "save_version":
		return "a save from a newer version was not refused"
	return ""


## Names are stored as label keys and worded on display, so a world reads in
## the language it is shown in; a save from before keeps its places by name.
func check_names_are_keys_and_old_worded_names_migrate():
	var sim: RefCounted = Sim.create(11)
	var hollow: Dictionary = sim.settlements.entries[1]
	if str(hollow.name) != "place_tree_hollow":
		return "Tree Hollow is stored as %s, not its key" % str(hollow.name)
	for id in sim.faith.shrines:
		if not Names.is_key(str(sim.faith.shrines[id].name)):
			return "shrine %d is stored worded: %s" % [id, str(sim.faith.shrines[id].name)]
	if Names.word(Names.compose("shrine_named", "place_tree_hollow")) != Text.format("shrine_named", {"place": Text.label("place_tree_hollow")}):
		return "a raised shrine's name is not worded from its place"
	# An older save: everything worded in English.
	hollow.name = Text.label("place_tree_hollow")
	for id in sim.faith.shrines:
		sim.faith.shrines[id].name = Names.word(str(sim.faith.shrines[id].name))
	var raised: String = Text.format("shrine_named", {"place": Text.label("place_tree_hollow")})
	sim.chronicle.add(sim.calendar.tick, 1, "shrine_raised", Text.label("place_tree_hollow"), {"shrine": raised, "name": "Wenna Elmstead"}, "")
	var saved: Dictionary = SimState.capture(sim)
	var restored: RefCounted = SimState.restore(bytes_to_var(var_to_bytes(saved.sim)), bytes_to_var(var_to_bytes(saved.chunks)))
	if str(restored.settlements.entries[1].name) != "place_tree_hollow":
		return "an old worded settlement name did not become its key: %s" % str(restored.settlements.entries[1].name)
	for id in restored.faith.shrines:
		if not Names.is_key(str(restored.faith.shrines[id].name)):
			return "an old worded shrine name did not become its key: %s" % str(restored.faith.shrines[id].name)
	var entry: Dictionary = restored.chronicle.entries.back()
	if str(entry.place) != "place_tree_hollow" or str(entry.args.shrine) != "shrine_named|place_tree_hollow" or str(entry.args.name) != "Wenna Elmstead":
		return "the chronicle's old names did not migrate: %s %s" % [str(entry.place), str(entry.args)]
	if Names.key_of("Somewhere Unknown") != "Somewhere Unknown":
		return "a name matching no key was changed"
	return ""
