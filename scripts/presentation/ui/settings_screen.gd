extends "res://addons/hatchery/ui/settings_panel.gd"
## Settings over the title or the valley (the toolkit's settings page): sound,
## display, graphics, accessibility, keys and pad buttons. It edits the
## SettingsStore directly and saves on every change; the world keeps running
## behind it (it never pauses the simulation). Every word comes from the text
## catalogs (M24).
signal changed

const Style = preload("res://scripts/presentation/ui/style.gd")
const Text = preload("res://scripts/core/text.gd")
const SignalsHost = preload("res://scripts/presentation/signals_host.gd")

const SECTIONS: Array = [
	{"title": "settings_sound", "sliders": ["master", "music", "effects", "look_sensitivity"]},
	{"title": "settings_display", "toggles": ["muted", "invert_look", "fullscreen", "show_guide", "share_play_data"]},
	{"title": "settings_graphics", "choices": ["quality"], "notes": ["setting_quality_help"], "toggles": ["glow", "shadows", "ink"]},
	{"title": "settings_access", "sliders": ["ui_scale"], "toggles": ["reduce_motion", "colour_safe", "high_contrast", "captions", "pseudo_language"]},
]


func _init() -> void:
	ui = Style.ui
	sections = SECTIONS
	close_action = "toggle_settings"
	text = func(key: String, english: String) -> String: return Text.label(key) if Text.has(key) else english
	describe_error = _error
	applied.connect(_on_applied)


func _on_applied(key: String) -> void:
	store.apply_all(get_tree())
	refresh()
	var analytics: Node = SignalsHost.of(self)
	if key == SignalsHost.SETTING_KEY and analytics != null:
		analytics.set_enabled(bool(store.values[key]))
	changed.emit()


## A binding error from the stores ("key|value|action"), worded.
static func _error(error: String) -> String:
	if error.is_empty():
		return ""
	var parts: PackedStringArray = error.split("|")
	if parts.size() < 3:
		return Text.label(parts[0])
	return Text.format(parts[0], {"0": parts[1], "1": Text.label("action_" + parts[2])})
