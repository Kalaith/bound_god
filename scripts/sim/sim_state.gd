extends RefCounted
## Saving and restoring a whole world. The voxel grid is regenerated from the
## seed and only edited chunks are stored; everything else is plain data
## through var_to_bytes. Saving rebuilds the navigation graph from scratch in
## the running world too, so the saved world and the one that plays on share
## the same graph and continue identically.
const Agent = preload("res://scripts/agents/agent.gd")
const Migration = preload("res://scripts/sim/save_migration.gd")
const TreeAbilities = preload("res://scripts/sim/tree_abilities.gd")
const Names = preload("res://scripts/core/names.gd")

const SCHEMA: int = 5
## Older schemas that still load, migrated on the way in.
const MIGRATES: Array[int] = [1, 2, 3, 4]


## {"sim": Dictionary, "chunks": Dictionary} for a running sim.
static func capture(sim: RefCounted) -> Dictionary:
	sim.nav.settle()
	var people: Array = []
	for agent in sim.agents:
		people.append(agent.to_dict())
	var chunks: Dictionary = {}
	var keys: Array = sim.voxels.edited_chunks.keys()
	keys.sort()
	for chunk in keys:
		chunks[chunk] = sim.voxels.chunk_bytes(chunk).compress(FileAccess.COMPRESSION_ZSTD)
	var state: Dictionary = {
		"schema_version": SCHEMA, "seed": sim.world_seed, "options": sim.options.duplicate(true),
		"rng_seed": sim.rng.seed, "rng_state": sim.rng.state, "tick": sim.calendar.tick,
		"voxel_meta": sim.voxels.meta.duplicate(), "features": sim.features.duplicate(true),
		"sites": sim.sites.to_dict(), "structures": sim.structures.to_dict(), "settlements": sim.settlements.to_dict(),
		"settlement_life": sim.settlement_life.to_dict(), "construction": sim.construction.to_dict(),
		"items": sim.items.duplicate(true), "next_item_id": sim.next_item_id, "agents": people,
		"god": sim.god.to_dict(), "chronicle": sim.chronicle.to_dict(), "faith": sim.faith.to_dict(),
		"requests": sim.requests.to_dict(), "threats": sim.threats.to_dict(), "raids": sim.raids.to_dict(),
		"command_log": sim.command_log.duplicate(true), "kindled": sim.kindled.duplicate(true), "veils": sim.veils.duplicate(true),
		"lanterns": sim.lanterns.duplicate(), "crops": sim.crops.to_dict(), "kitchens": sim.kitchens.to_dict(),
		"woods": sim.woods.to_dict(), "sects": sim.sects.to_dict(), "tribulations": sim.tribulations.to_dict(), "tree": sim.tree_growth.to_dict(), "paths": sim.paths.to_dict(), "routes": sim.routes.to_dict(),
		"outbound": sim.outbound.duplicate(true), "abroad": sim.abroad.duplicate(true), "sanctuary": sim.sanctuary.duplicate(), "traders": sim.traders.duplicate(true),
		"weather": sim.weather.to_dict(), "herbs": sim.herbs.to_dict(),
		"alchemy": sim.alchemy.to_dict(), "forges": sim.forges.to_dict(),
	}
	return {"sim": state, "chunks": chunks}


## Why a saved state cannot be loaded, or "".
static func problem(state: Variant, chunks: Variant) -> String:
	if not state is Dictionary or not chunks is Dictionary:
		return "save_damaged"
	var version: int = int(state.get("schema_version", -1))
	if version != SCHEMA and not MIGRATES.has(version):
		return "save_version"
	for key in ["seed", "options", "rng_seed", "rng_state", "tick", "voxel_meta", "sites", "structures", "settlements",
			"settlement_life", "construction", "items", "next_item_id", "agents", "god", "chronicle", "faith", "requests",
			"threats", "raids", "command_log", "kindled", "veils"]:
		if not state.has(key):
			return "save_damaged"
	if version >= 3 and not state.get("lanterns") is Dictionary:
		return "save_damaged"
	if version >= 5 and (not state.get("sects") is Dictionary or not state.get("tribulations") is Dictionary or not state.get("tree") is Dictionary):
		return "save_damaged"
	if version >= 4 and (not state.settlements.get("lots") is Dictionary or not state.settlements.get("bins") is Dictionary or not state.get("crops") is Dictionary or not state.get("kitchens") is Dictionary):
		return "save_damaged"
	for chunk in chunks:
		if not chunk is Vector3i or not chunks[chunk] is PackedByteArray:
			return "save_damaged"
	return ""


static func restore(state: Dictionary, chunks: Dictionary) -> RefCounted:
	var options: Dictionary = state.options.duplicate(true)
	options["restoring"] = true
	var sim = load("res://scripts/sim/sim.gd").create(int(state.seed), options)
	var size: int = 16 * 16 * 16
	for chunk in chunks:
		var bytes: PackedByteArray = chunks[chunk].decompress(size, FileAccess.COMPRESSION_ZSTD)
		sim.voxels.load_chunk_bytes(chunk, bytes)
	sim.voxels.meta = state.voxel_meta
	sim.voxels.take_dirty_chunks()
	sim.voxels.take_edits()
	sim.calendar.tick = int(state.tick)
	sim.sites.from_dict(state.sites)
	sim.structures.from_dict(state.structures)
	var old_stock: Dictionary = {}
	if int(state.schema_version) == 1:
		var migrated: Dictionary = Migration.settlements_from_1(sim, state.settlements)
		old_stock = migrated.stocks
		sim.settlements.from_dict(Migration.food_from_3(state, migrated))
	else:
		sim.settlements.from_dict(Migration.food_from_3(state, state.settlements))
	sim.settlements.today = sim.calendar.day()
	sim.settlement_life.from_dict(state.settlement_life)
	sim.construction.from_dict(state.construction)
	sim.items = state.items
	sim.next_item_id = int(state.next_item_id)
	sim.agents = []
	for data in state.agents:
		sim.agents.append(Agent.from_dict(Migration.cultivation(state, data)))
	if int(state.schema_version) == 1:
		state.god["hotbar"] = Migration.empty_hotbar()
	sim.god.from_dict(state.god)
	sim.chronicle.from_dict(state.chronicle)
	sim.faith.from_dict(state.faith)
	sim.requests.from_dict(state.requests)
	sim.threats.from_dict(state.threats)
	sim.raids.from_dict(state.raids)
	# Names were stored worded before they were label keys.
	Names.migrate(sim)
	sim.command_log = state.command_log
	sim.kindled = state.kindled
	sim.veils = state.veils
	sim.lanterns = Migration.lanterns(state)
	sim.crops.from_dict(Migration.crops(state))
	sim.kitchens.from_dict(Migration.kitchens(state))
	# Saplings and falling leaves came after schema 4; older worlds have none.
	sim.woods.from_dict(state.get("woods", {}))
	sim.sects.from_dict(Migration.sects(state))
	sim.tribulations.from_dict(Migration.tribulations(state))
	if int(state.schema_version) >= 5:
		sim.tree_growth.from_dict(state.tree)
	# Worn paths came with M19 (schema 5 worlds may lack them).
	sim.paths.from_dict(state.get("paths", {}))
	# Routes between settlements came with M21.
	sim.routes.from_dict(state.get("routes", {}))
	# What a region knows of the others came with M22.
	sim.outbound = state.get("outbound", [])
	sim.abroad = state.get("abroad", [])
	sim.sanctuary = state.get("sanctuary", {})
	sim.traders = state.get("traders", [])
	# The sky came with M20; older worlds start under a clear one.
	sim.weather.from_dict(sim, state.get("weather", {}))
	sim.herbs.from_dict(state.get("herbs", {}))
	sim.alchemy.from_dict(state.get("alchemy", {}))
	# An M20 world's alchemy-room pots spill as loose goods where they stood.
	var furnaces: Dictionary = state.get("furnaces", {"pots": {}, "places": {}})
	for id in furnaces.pots:
		for resource in furnaces.pots[id]:
			sim.drop_item(furnaces.places[id], resource, float(furnaces.pots[id][resource]))
	sim.forges.from_dict(state.get("forges", {"pots": {}, "places": {}}))
	# The roots reach is derived from the paths, not saved.
	TreeAbilities.refresh_roots(sim)
	sim.qi.clear_cache()
	sim.nav.build()
	Migration.store_old_stock(sim, old_stock)
	sim.rng.seed = int(state.rng_seed)
	sim.rng.state = int(state.rng_state)
	sim.after_restore()
	return sim
