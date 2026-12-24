extends Node3D
## Ghost blocks for every block a building site still has to place, the
## god's blueprints in a paler ghost, and loose materials lying about. Stores need no marker: they are the chests.
## Rebuilt only when the sites or items change.
const AgentView = preload("res://scripts/presentation/agent_view.gd")
const FigureRig = preload("res://scripts/presentation/figure_rig.gd")

var sim: RefCounted
var _ghosts := MultiMeshInstance3D.new()
var _items := MultiMeshInstance3D.new()
var _plans := MultiMeshInstance3D.new()
var _key: String = ""


func _ready() -> void:
	var ghost_material := StandardMaterial3D.new()
	ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.albedo_color = Color(0.95, 0.85, 0.55, 0.22)
	ghost_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghosts.multimesh = _multimesh(Vector3(0.98, 0.98, 0.98), false)
	_ghosts.material_override = ghost_material
	_ghosts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghosts)
	var plan_material: StandardMaterial3D = ghost_material.duplicate()
	plan_material.albedo_color = Color(0.6, 0.8, 1.0, 0.16)
	_plans.multimesh = _multimesh(Vector3(0.96, 0.96, 0.96), false)
	_plans.material_override = plan_material
	_plans.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_plans)
	_items.multimesh = _multimesh(Vector3(0.3, 0.2, 0.3), true)
	_items.material_override = FigureRig.dyed(Color.WHITE)
	add_child(_items)


static func _multimesh(size: Vector3, colored: bool) -> MultiMesh:
	var box := BoxMesh.new()
	box.size = size
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = colored
	multimesh.mesh = box
	return multimesh


func _process(_delta: float) -> void:
	if sim == null:
		return
	var key: String = str(sim.construction.next_id)
	for id in sim.construction.ids():
		key += ":%d/%d" % [id, sim.construction.get_site(id).cursor]
	key += "#%d" % sim.items.size()
	for entry in sim.god.blueprints:
		key += "b%d" % int(entry.id)
	if key == _key:
		return
	_key = key
	_rebuild()


func _rebuild() -> void:
	var cells: Array = []
	for id in sim.construction.ids():
		var site: Dictionary = sim.construction.get_site(id)
		for i in range(int(site.cursor), site.order.size()):
			var entry: Array = site.order[i]
			if entry[1] != 0:
				cells.append(entry[0])
	var ghosts: MultiMesh = _ghosts.multimesh
	ghosts.instance_count = cells.size()
	for i in range(cells.size()):
		ghosts.set_instance_transform(i, Transform3D(Basis(), Vector3(cells[i]) + Vector3(0.5, 0.5, 0.5)))
	var planned: Array = []
	for entry in sim.god.blueprints:
		var template: RefCounted = sim.template(str(entry.template_id))
		if template == null:
			continue
		for placed in template.placement(int(entry.rotation)):
			planned.append(entry.origin + placed[0])
	_plans.multimesh.instance_count = planned.size()
	for i in range(planned.size()):
		_plans.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(planned[i]) + Vector3(0.5, 0.5, 0.5)))
	var items: MultiMesh = _items.multimesh
	var keys: Array = sim.items.keys()
	items.instance_count = keys.size()
	for i in range(keys.size()):
		var item: Dictionary = sim.items[keys[i]]
		items.set_instance_transform(i, Transform3D(Basis(), Vector3(item.cell) + Vector3(0.5, 0.1, 0.5)))
		items.set_instance_color(i, AgentView.RESOURCE_COLORS.get(item.resource, Color.WHITE))
