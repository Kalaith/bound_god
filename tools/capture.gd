extends "res://addons/hatchery/testing/capture_runner.gd"
## One verification scenario through the real game (the toolkit's capture
## runner): the title opens, the scenario is arranged by capture_scenes.gd (or
## the title, for `title` and `credits`), and the frame is saved as
## docs/verification/<scenario>.png, or `--label=<name>`.
##
## Run (debug builds only; off-screen, never takes focus):
##     godot --path . --position -5000,-5000 --script res://tools/capture.gd -- --capture=<scenario> [--size=1920x1080] [--frames=N] [--seed=N] [--load=<slot>] [--label=<name>]

const Capture = preload("res://scripts/presentation/capture.gd")

## Long enough for a world to be raised before the shot.
const WAIT_SECONDS: float = 600.0

var _ready_node: Node = null


func tour() -> void:
	var request: Dictionary = Capture.request()
	if request.is_empty():
		push_error("Pass a scenario: -- --capture=<scenario>")
		return
	node_added.connect(_watch)
	var title: Node = load(str(ProjectSettings.get_setting("application/run/main_scene"))).instantiate()
	root.add_child(title)
	current_scene = title
	var waited: float = 0.0
	while _ready_node == null and waited < WAIT_SECONDS:
		await process_frame
		waited += root.get_process_delta_time()
	if _ready_node == null:
		push_error("Scenario %s never became ready to shoot" % request.scenario)
		return
	var label: String = str(request.get("label", request.scenario))
	var path: String = await shot(label)
	print("CAPTURE ", request.scenario, " -> ", path, " ", "ok" if not path.is_empty() else "failed", " fps=", Engine.get_frames_per_second())
	print("PERF process=%.1fms physics=%.1fms draws=%d objects=%d primitives=%d" % [
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _watch(node: Node) -> void:
	if node.is_in_group(Capture.GROUP) and node.has_signal("ready_to_shoot"):
		node.ready_to_shoot.connect(func() -> void: _ready_node = node, CONNECT_ONE_SHOT)
