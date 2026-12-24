extends Node
## Gets the valley ready behind the title, a little each few frames, so that
## choosing a world does not have to. A browser compiles a shader when it is
## first drawn, on the one thread it has, and the scripts of the whole game
## are read when the valley's scene is first loaded: together, seconds. Each
## step here draws one of the valley's materials in a tiny hidden view lit as
## the valley is, or loads one part of its code. What is ready stays ready (the
## statics hold it), and what is not is simply done when the valley opens.
## Only browsers need it; elsewhere it does nothing.
const AgentView = preload("res://scripts/presentation/agent_view.gd")
const EnvironmentRig = preload("res://scripts/presentation/environment_rig.gd")
const FigureRig = preload("res://scripts/presentation/figure_rig.gd")
const Overlays = preload("res://scripts/presentation/overlays.gd")
const SettingsStore = preload("res://scripts/core/settings_store.gd")
const WorldView = preload("res://scripts/presentation/world_view.gd")
## The game's code in pieces, so no single step holds the title for long.
const PARTS: Array[String] = [
	"res://scripts/sim/sim.gd", "res://scripts/sim/campaign.gd", "res://scripts/presentation/ui/hud.gd",
	"res://scripts/presentation/ui/inspector.gd", "res://scripts/presentation/ui/template_library_screen.gd",
	"res://scripts/presentation/ui/settlement_panel.gd", "res://scripts/presentation/faith_controller.gd",
	"res://scripts/presentation/capture_scenes.gd", "res://scenes/main.tscn",
]
## Frames left alone before the first step and between steps, for the title.
const FIRST: int = 4
const BETWEEN: int = 2

static var _kept: Array = []
static var _done: bool = false

var _steps: Array[Callable] = []
var _wait: int = FIRST
var _view := SubViewport.new()
var _place: int = 0


static func wanted() -> bool:
	return OS.has_feature("web") and not _done


func _ready() -> void:
	_steps.append(_light_view)
	for index in range(3):
		_steps.append(func() -> void: _show(WorldView.material(index)))
	_steps.append(func() -> void: _show(FigureRig.dyed(Color.WHITE)))
	_steps.append(_words_and_edge)
	for look in _plain_looks():
		_steps.append(func() -> void: _show(look))
	for part in PARTS:
		_steps.append(func() -> void: _kept.append(load(part)))
	_steps.append(func() -> void: _done = true)


func _process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	_wait = BETWEEN
	if _steps.is_empty():
		queue_free()
		return
	_steps.pop_front().call()


## The valley's own sky, sun, shadows and quality, with a lamp in reach.
func _light_view() -> void:
	_view.size = Vector2i(64, 64)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var window: Viewport = get_viewport()
	_view.msaa_3d = window.msaa_3d
	_view.scaling_3d_mode = window.scaling_3d_mode
	_view.scaling_3d_scale = window.scaling_3d_scale
	add_child(_view)
	var rig: Node3D = EnvironmentRig.new()
	_view.add_child(rig)
	rig.attach_paper()
	var store: RefCounted = SettingsStore.new()
	store.load_settings()
	rig.apply_graphics(store.values)
	var camera := Camera3D.new()
	_view.add_child(camera)
	camera.position = Vector3(0, 0, 8)
	camera.current = true
	var lamp := OmniLight3D.new()
	lamp.omni_range = 3.0
	lamp.position = Vector3(-3, 0, 1)
	_view.add_child(lamp)


## Two boxes wearing `material`: one by the lamp, one lit by the sun alone.
func _show(material: Material) -> void:
	_kept.append(material)
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.4
	for x in [-3.0, 3.0]:
		var shown := MeshInstance3D.new()
		shown.mesh = box
		shown.material_override = material
		shown.position = Vector3(x, float(_place % 7) * 0.5 - 1.5, 0)
		_view.add_child(shown)
	_place += 1


## The signs over people's heads, and the edge of the god's presence.
func _words_and_edge() -> void:
	var sign := Label3D.new()
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true
	sign.text = str(AgentView.GLYPHS.sleeping)
	_view.add_child(sign)
	var edge: Node3D = Overlays.new()
	_view.add_child(edge)
	edge.set_zone(Vector3(0, -9, 0), 4.0)


## The unlit materials on screen as the valley opens, by the features that
## make Godot write a shader for each.
static func _plain_looks() -> Array[Material]:
	var looks: Array[Material] = []
	for features in [
		{"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA},
		{"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "cull_mode": BaseMaterial3D.CULL_DISABLED},
		{"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "vertex_color_use_as_albedo": true, "billboard_mode": BaseMaterial3D.BILLBOARD_ENABLED},
		{"transparency": BaseMaterial3D.TRANSPARENCY_ALPHA, "vertex_color_use_as_albedo": true, "billboard_mode": BaseMaterial3D.BILLBOARD_PARTICLES},
	]:
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for feature in features:
			look.set(feature, features[feature])
		looks.append(look)
	return looks
