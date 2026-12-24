extends SceneTree
## Headless load profiler (kept out of the exported game).
## Run: Godot --headless --path . --script res://tools/profile_load.gd [-- --seed=11]
## Times each stage of opening a new valley on one thread, as a browser runs it,
## and prints the state hash so a faster load can be shown to give the same world.
const Sim = preload("res://scripts/sim/sim.gd")
const Campaign = preload("res://scripts/sim/campaign.gd")
const Mesher = preload("res://scripts/world/chunk_mesher.gd")
const VoxelWorld = preload("res://scripts/world/voxel_world.gd")
const WorldGen = preload("res://scripts/world/world_gen.gd")
const Structures = preload("res://scripts/world/structures.gd")
const NavGrid = preload("res://scripts/world/nav_grid.gd")

var _mark: int = 0


func _init() -> void:
	var seed: int = 11
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed = int(argument.trim_prefix("--seed="))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	_mark = Time.get_ticks_usec()
	var voxels: RefCounted = VoxelWorld.new()
	_lap("registry and grid")
	WorldGen.new(voxels, rng).valley()
	_lap("valley terrain")
	Structures.new().initialize(voxels)
	_lap("structures")
	var nav: RefCounted = NavGrid.new(voxels)
	nav.build()
	_lap("walk graph")
	var sim: RefCounted = Sim.create(seed)
	_lap("whole home sim")
	print("  home hash %d, points %d" % [sim.state_hash(), nav.astar.get_point_count()])
	_mark = Time.get_ticks_usec()
	var campaign: RefCounted = Campaign.create(seed)
	_lap("whole campaign")
	print("  campaign hash %d" % campaign.state_hash())
	_mark = Time.get_ticks_usec()
	Mesher.prepare()
	var digest: Array = []
	for cy in range(voxels.chunks.y):
		for cz in range(voxels.chunks.z):
			for cx in range(voxels.chunks.x):
				digest.append(Mesher.build(voxels, Vector3i(cx, cy, cz)))
	_lap("mesh all chunks")
	print("  mesh hash %d" % hash(digest))
	quit(0)


func _lap(stage: String) -> void:
	var now: int = Time.get_ticks_usec()
	print("%-20s %7.0f ms" % [stage, (now - _mark) / 1000.0])
	_mark = Time.get_ticks_usec()
