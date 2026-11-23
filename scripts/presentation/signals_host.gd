extends "res://addons/hatchery/telemetry/signals_client.gd"
## Anonymous play stats for Hatchery Signals, as an autoload (`Analytics`):
## the title and the valley are separate scenes, so a client on either would
## be freed at every scene change and start a second session. It reads the
## player's opt-out from the settings file, counts active time while the
## valley is showing with no screen over it, and every few seconds turns the
## campaign's chronicle kinds and saga deeds into once-per-install milestones.
## The Bound God is one continuing world, so there are no run reports.
const SettingsStore = preload("res://scripts/core/settings_store.gd")
const Deeds = preload("res://scripts/sim/deeds.gd")
const LaunchArgs = preload("res://addons/hatchery/settings/launch_args.gd")

const CONFIG: String = "res://data/analytics.json"
## Chronicle kind (anywhere in the campaign) -> milestone sent the first time.
const KIND_MILESTONES: Dictionary = {
	"arrival_migrants": "first_mortal_arrived",
	"arrival_seekers": "first_mortal_arrived",
	"joined_sect": "first_disciple",
	"sect_founded": "sect_founded",
	"built": "first_building_raised",
	"shrine_raised": "first_shrine_raised",
	"trial_announced": "first_tribulation",
	"trial_passed": "first_tribulation_passed",
	"realm_entered": "hidden_realm_entered",
}
const POLL_SECONDS: float = 3.0

var _poll_left: float = POLL_SECONDS


func _ready() -> void:
	var preferences: RefCounted = SettingsStore.new()
	preferences.load_settings()
	is_playing = _in_valley
	# Captures (`-- --capture=<scenario>`) never report.
	var allowed: bool = SignalsConfig.allowed() and LaunchArgs.value("capture").is_empty()
	start(CONFIG, allowed, bool(preferences.values.get(SETTING_KEY, true)), false)


## The autoload, or null where it is not mounted (headless tools).
static func of(node: Node) -> Node:
	return node.get_node_or_null("/root/Analytics")


## Every milestone this game can send, for tools/analytics_check.gd.
static func milestone_names() -> Array[String]:
	var names: Array[String] = []
	for kind in KIND_MILESTONES:
		if not names.has(str(KIND_MILESTONES[kind])):
			names.append(str(KIND_MILESTONES[kind]))
	for deed in Deeds.catalog():
		names.append(deed_milestone(str(deed.id)))
	return names


static func deed_milestone(deed_id: String) -> String:
	return "saga_%s_reached" % deed_id


func _process(delta: float) -> void:
	super(delta)
	_poll_left -= delta
	if _poll_left > 0.0:
		return
	_poll_left = POLL_SECONDS
	var campaign: RefCounted = _campaign()
	if campaign == null or not is_enabled():
		return
	for kind in KIND_MILESTONES:
		if int(campaign.kinds_seen.get(kind, 0)) > 0:
			milestone_once(str(KIND_MILESTONES[kind]))
	for deed_id in campaign.deeds:
		milestone_once(deed_milestone(str(deed_id)))


func _campaign() -> RefCounted:
	var scene: Node = get_tree().current_scene
	if scene == null or not ("campaign" in scene):
		return null
	return scene.get("campaign")


func _in_valley() -> bool:
	var scene: Node = get_tree().current_scene
	return scene != null and scene.has_method("modal_open") and _campaign() != null and not scene.modal_open()
