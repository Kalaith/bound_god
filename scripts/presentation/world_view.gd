extends Node3D
## Chunk meshes and collision for the voxel grid. The first build meshes every
## chunk on WorkerThreadPool tasks; afterwards dirty chunks re-mesh on the main
## thread, within a small time budget a frame, so block edits show within a frame.
const Mesher = preload("res://scripts/world/chunk_mesher.gd")
const Registry = preload("res://scripts/world/block_registry.gd")
const SOLID_SHADER = preload("res://assets/shaders/voxel_solid.gdshader")
const WATER_SHADER = preload("res://assets/shaders/voxel_water.gdshader")

const WORLD_LAYER: int = 2
## How far round the god the ground is ready before the valley first shows,
## where there are no threads to mesh it all, and how long each frame then
## spends on the rest.
const NEAR: float = 56.0
const OPENING_USEC: int = 10000

var world: RefCounted
## Dirty chunks re-mesh on the main thread (web builds may have no worker
## threads), so each frame spends at most this long on it, always at least one.
var budget_usec: int = 3000
var chunk_nodes: Dictionary = {}
var _queue: Array = []
var _queued: Dictionary = {}
## Distant chunks still to come after opening without threads.
var _far_left: int = 0
var _results: Dictionary = {}
var _mutex := Mutex.new()
var _materials: Array = []


func _ready() -> void:
	for index in range(3):
		_materials.append(material(index))


## The material of a mesh surface (0 cubes, 1 foliage, 2 water).
static func material(index: int) -> ShaderMaterial:
	var atlas: Texture2D = load("res://assets/blocks_atlas.png")
	Registry.build()
	var tiles := Vector2(Registry.atlas_size)
	# The frost lotus's growth stages sit side by side on one atlas row.
	var lotus: Array = Registry.stage_tiles.get(Registry.id("frost_lotus"), [])
	var snowless := Vector4(-1, -1, -1, -1)
	if not lotus.is_empty():
		snowless = Vector4(lotus[0].x, lotus[0].y, lotus[lotus.size() - 1].x, lotus[0].y)
	var made := ShaderMaterial.new()
	made.shader = [SOLID_SHADER, SOLID_SHADER, WATER_SHADER][index]
	made.set_shader_parameter("atlas", atlas)
	made.set_shader_parameter("atlas_tiles", tiles)
	made.set_shader_parameter("tile_pixels", float(atlas.get_width()) / tiles.x)
	made.set_shader_parameter("glow_tile_a", Vector2(Registry.tiles[Registry.id("sacred_leaves")][0]))
	made.set_shader_parameter("glow_tile_b", Vector2(Registry.tiles[Registry.id("sacred_tree")][0]))
	made.set_shader_parameter("snowless_tiles", snowless)
	if index == 1:
		made.set_shader_parameter("foliage", true)
		# Foliage varies more from block to block, like dabs of a loaded brush.
		made.set_shader_parameter("block_variation", 0.08)
	return made


## Quality tiers swap the paint wash for a cheaper one-layer version.
func set_cheap_wash(cheap: bool) -> void:
	for material in _materials:
		material.set_shader_parameter("cheap_wash", cheap)


## Opens a roofed hall to the overlook: blocks above `height` within `radius`
## of `center` are not drawn (a radius of 0 closes it again).
func set_cutaway(center: Vector3, radius: float, height: float) -> void:
	for material in _materials:
		material.set_shader_parameter("cut_center", center)
		material.set_shader_parameter("cut_radius", radius)
		material.set_shader_parameter("cut_height", height)


## Snow lying on the ground and roofs (0 to 1), for the weather view.
func set_snow(amount: float) -> void:
	for material in _materials:
		material.set_shader_parameter("snow_cover", amount)


## Mesh every chunk using worker threads; blocks until done. Without threads
## (a browser) only the chunks within NEAR of `focus` are meshed before the
## valley shows; the rest follow over the next frames, nearest first.
func build_all(target: RefCounted, focus: Vector3) -> void:
	world = target
	Mesher.prepare()
	var all: Array = []
	for cy in range(world.chunks.y):
		for cz in range(world.chunks.z):
			for cx in range(world.chunks.x):
				all.append(Vector3i(cx, cy, cz))
	if not OS.has_feature("threads"):
		_build_near(all, focus)
		return
	_results.clear()
	var task: int = WorkerThreadPool.add_group_task(func(index: int) -> void:
		var data: Dictionary = Mesher.build(world, all[index])
		_mutex.lock()
		_results[all[index]] = data
		_mutex.unlock(), all.size(), -1, true, "chunk meshing")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for chunk in all:
		_apply(chunk, _results[chunk])
	_results.clear()
	world.take_dirty_chunks()


func _build_near(all: Array, focus: Vector3) -> void:
	var ranked: Array = []
	for chunk in all:
		var middle: Vector3 = Vector3(chunk * 16) + Vector3(8, 8, 8)
		ranked.append([Vector2(middle.x - focus.x, middle.z - focus.z).length(), chunk.y, chunk.z, chunk.x, chunk])
	ranked.sort()
	world.take_dirty_chunks()
	for entry in ranked:
		if float(entry[0]) <= NEAR:
			_apply(entry[4], Mesher.build(world, entry[4]))
		else:
			_queued[entry[4]] = true
			_queue.append(entry[4])
	_far_left = _queue.size()


func _process(_delta: float) -> void:
	if world == null:
		return
	for chunk in world.take_dirty_chunks():
		if not _queued.has(chunk):
			_queued[chunk] = true
			_queue.append(chunk)
	var budget: int = OPENING_USEC if _far_left > 0 else budget_usec
	var started: int = Time.get_ticks_usec()
	while not _queue.is_empty():
		var chunk: Vector3i = _queue.pop_front()
		_queued.erase(chunk)
		_apply(chunk, Mesher.build(world, chunk))
		_far_left -= 1
		if Time.get_ticks_usec() - started > budget:
			break


## Re-mesh right now (used after the player's own edits so they feel instant).
func remesh_now() -> void:
	for chunk in world.take_dirty_chunks():
		_queued.erase(chunk)
		_queue.erase(chunk)
		_apply(chunk, Mesher.build(world, chunk))


func _apply(chunk: Vector3i, data: Dictionary) -> void:
	var holder: Node3D = chunk_nodes.get(chunk)
	if holder == null:
		holder = Node3D.new()
		holder.name = "Chunk_%d_%d_%d" % [chunk.x, chunk.y, chunk.z]
		add_child(holder)
		chunk_nodes[chunk] = holder
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	var mesh := ArrayMesh.new()
	var surfaces: Array = data.surfaces
	for index in range(surfaces.size()):
		var surface: Dictionary = surfaces[index]
		if surface.indices.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.verts
		arrays[Mesh.ARRAY_NORMAL] = surface.normals
		arrays[Mesh.ARRAY_TEX_UV] = surface.uvs
		arrays[Mesh.ARRAY_COLOR] = surface.colors
		arrays[Mesh.ARRAY_INDEX] = surface.indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _materials[index])
	if mesh.get_surface_count() > 0:
		var view := MeshInstance3D.new()
		view.mesh = mesh
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(view)
	var faces: PackedVector3Array = data.collision
	if not faces.is_empty():
		var body := StaticBody3D.new()
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var owner_shape := CollisionShape3D.new()
		owner_shape.shape = shape
		body.add_child(owner_shape)
		holder.add_child(body)
