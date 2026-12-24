extends Node3D
## The sky's weather as it is seen (M20): rain streaks and snowflakes falling
## round the camera, a sky and mist greyed by cloud, distant flashes in a
## thunderstorm, and snow that settles on the ground and roofs through a
## snowy winter and melts away after it. Reads the sim; changes nothing.

const Style = preload("res://scripts/presentation/ui/style.gd")
const Quality = preload("res://scripts/presentation/quality.gd")
const RAIN_COLOUR := Color(0.82, 0.88, 0.96, 0.7)
const SNOW_COLOUR := Color(0.97, 0.97, 1.0, 0.9)
const RAIN_COUNT: int = 1600
const SNOW_COUNT: int = 1400
## Greying of the sky by kind of weather.
const DIM: Dictionary = {"clear": 0.0, "overcast": 0.45, "rain": 0.65, "thunderstorm": 0.95, "snow": 0.55}
## Snow settling and melting, per in-game hour.

var sim: RefCounted
var camera: Camera3D
var rig: Node3D
var world_view: Node3D
## How heavily rain and snow are falling as shown (eases toward the sky's).
var rain: float = 0.0
var snow: float = 0.0
var dim: float = 0.0
## How deep the shown snow lies (0 to 1).
var cover: float = 0.0
var _flash: float = 0.0
var _next_flash: float = 3.0
## On the CPU: a GPU particle shader stops a browser for seconds to compile.
var _rain: CPUParticles3D
var _snow: CPUParticles3D
## The quality tier's share of particles now in the air.
var _share: float = 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2024
	_share = float(Quality.preset().particles)
	_rain = _particles(int(RAIN_COUNT * _share), 0.7, Vector3(0, -20.0, 0), 16.0, Vector3(22, 1, 22), _streak(), 0.0)
	_snow = _particles(int(SNOW_COUNT * _share), 9.0, Vector3(0, -0.3, 0), 1.4, Vector3(26, 1, 26), _flake(), 14.0)
	add_child(_rain)
	add_child(_snow)


func _particles(count: int, lifetime: float, gravity: Vector3, speed: float, box: Vector3, mesh: Mesh, drift: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = count
	particles.lifetime = lifetime
	# The air is already full of rain or snow when it starts to fall.
	particles.preprocess = lifetime
	particles.emitting = false
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = box
	particles.gravity = gravity
	particles.direction = Vector3(0, -1, 0)
	# Snow wanders: each flake falls a little aslant.
	particles.spread = drift
	particles.initial_velocity_min = speed * 0.85
	particles.initial_velocity_max = speed * 1.15
	particles.mesh = mesh
	return particles


static func _unlit(colour: Color, billboard: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = colour
	material.no_depth_test = false
	if billboard:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return material


func _streak() -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.04, 0.6, 0.04)
	mesh.material = _unlit(RAIN_COLOUR, false)
	return mesh


func _flake() -> Mesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.11, 0.11)
	mesh.material = _unlit(SNOW_COLOUR, true)
	return mesh


func _process(delta: float) -> void:
	if sim == null or sim.weather == null:
		return
	var kind: String = sim.weather.kind
	var blend: float = clampf(delta * 0.6, 0.0, 1.0)
	rain = lerpf(rain, 1.0 if kind in ["rain", "thunderstorm"] else 0.0, blend)
	snow = lerpf(snow, 1.0 if kind == "snow" else 0.0, blend)
	dim = lerpf(dim, float(DIM.get(kind, 0.0)), blend)
	_settle(kind)
	if camera != null:
		var at: Vector3 = camera.global_position + Vector3(0, 14.0, 0)
		_rain.global_position = at
		_snow.global_position = at
	var share: float = float(Quality.preset().particles)
	if share != _share:
		_share = share
		_rain.amount = int(RAIN_COUNT * share)
		_snow.amount = int(SNOW_COUNT * share)
	_fall(_rain, rain, RAIN_COLOUR)
	_fall(_snow, snow, SNOW_COLOUR)
	_lightning(kind, delta)
	if rig != null:
		rig.set_weather(dim, 0.0 if Style.reduce_motion else _flash)


## Starts and stops a fall; as it builds and passes its drops show or fade.
func _fall(particles: CPUParticles3D, amount: float, colour: Color) -> void:
	var falling: bool = amount > 0.05
	if falling and not particles.emitting:
		# From the top, so the air is already full (see `preprocess`).
		particles.restart()
	particles.emitting = falling
	if falling:
		(particles.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = colour.a * clampf(amount, 0.0, 1.0)


## The snow lying now, as the sky keeps it (sim/weather.gd), so a reloaded
## winter shows the snow it had.
func _settle(_kind: String) -> void:
	var was: float = cover
	cover = float(sim.weather.snow_cover)
	if world_view != null and not is_equal_approx(was, cover):
		world_view.set_snow(cover)


## Now and then a thunderstorm lights the whole sky for a moment.
func _lightning(kind: String, delta: float) -> void:
	_flash = maxf(_flash - delta * 4.0, 0.0)
	if kind != "thunderstorm":
		return
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = _rng.randf_range(3.0, 9.0)
		_flash = 1.0


## For captures: show a sky at once, without easing in.
func settle_now(snow_lying: float) -> void:
	var kind: String = sim.weather.kind
	rain = 1.0 if kind in ["rain", "thunderstorm"] else 0.0
	snow = 1.0 if kind == "snow" else 0.0
	dim = float(DIM.get(kind, 0.0))
	cover = snow_lying
	sim.weather.snow_cover = snow_lying
	sim.weather.cover_tick = sim.calendar.tick
	if world_view != null:
		world_view.set_snow(cover)
