extends Node
## Debug-only verification scenarios: `-- --capture=<scenario>`, run through
## tools/capture.gd (the toolkit's capture runner). The owning scene sets up
## the scenario, then this node waits a few frames and emits ready_to_shoot;
## the runner saves the frame as docs/verification/<scenario>.png (or
## `--label=<name>`) and quits. Release builds ignore the arguments.

signal ready_to_shoot

const GROUP: String = "verification_capture"

var scenario: String = ""
var frames_left: int = -1
var settle_frames: int = 60


static func request() -> Dictionary:
	if not OS.is_debug_build():
		return {}
	var result: Dictionary = {}
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			result["scenario"] = argument.trim_prefix("--capture=")
		elif argument.begins_with("--label="):
			result["label"] = argument.trim_prefix("--label=")
		elif argument.begins_with("--frames="):
			result["frames"] = int(argument.trim_prefix("--frames="))
		elif argument.begins_with("--seed="):
			result["seed"] = int(argument.trim_prefix("--seed="))
		elif argument.begins_with("--load="):
			result["load"] = argument.trim_prefix("--load=")
	return result if result.has("scenario") else {}


func configure(request_args: Dictionary) -> void:
	scenario = str(request_args.get("scenario", ""))
	settle_frames = int(request_args.get("frames", 60))
	add_to_group(GROUP)
	# Captures run in an off-screen window; never take focus from the desk.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)


## Start counting once the scene has finished arranging the shot.
func shoot_after(frames: int = -1) -> void:
	frames_left = settle_frames if frames < 0 else frames


func _process(_delta: float) -> void:
	if frames_left < 0:
		return
	frames_left -= 1
	if frames_left > 0:
		return
	frames_left = -1
	ready_to_shoot.emit()
