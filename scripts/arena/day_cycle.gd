class_name DayCycle
extends Node
## Ein Run ist ein Tag in der Arena (docs/STORY.md): Morgen in Welle 1, Mittag, Abendrot in den letzten
## Wellen, Nacht mit Fackellicht beim Riesen. Die Beleuchtung gleitet in transition Sekunden weiter.

## Zeitpunkt (0..1) -> Licht. Winkel: Höhe der Sonne und Himmelsrichtung in Grad.
const KEYS := [
	{"t": 0.0, "pitch": -30.0, "yaw": 62.0, "sun": "#ffd9a8", "energy": 1.25, "top": "#6f9ccf", "horizon": "#f0cfa4", "ambient": 0.75, "fog": "#e2c39c", "torch": 0.1},
	{"t": 0.35, "pitch": -58.0, "yaw": 25.0, "sun": "#fff1da", "energy": 1.45, "top": "#4b86cc", "horizon": "#cfd6d6", "ambient": 0.8, "fog": "#d3cbb8", "torch": 0.0},
	{"t": 0.62, "pitch": -36.0, "yaw": -30.0, "sun": "#ffd198", "energy": 1.4, "top": "#5c7fb8", "horizon": "#f2c088", "ambient": 0.75, "fog": "#dcb888", "torch": 0.15},
	{"t": 0.86, "pitch": -17.0, "yaw": -52.0, "sun": "#ffa268", "energy": 1.3, "top": "#54508c", "horizon": "#f0935c", "ambient": 0.82, "fog": "#b98062", "torch": 0.55},
	{"t": 1.0, "pitch": -48.0, "yaw": -150.0, "sun": "#92aef0", "energy": 0.55, "top": "#0b1026", "horizon": "#2f2a4a", "ambient": 0.95, "fog": "#1b1b33", "torch": 1.0},
]

var time := 0.0 # aktueller Zeitpunkt (0 = Morgen, 1 = Nacht)
var goal := 0.0
## Blutmond (Stufe im Endlos-Modus): 0 = aus, 1 = alles rot. blood_goal wird langsam erreicht.
var blood := 0.0
var blood_goal := 0.0
## Gewitter (Blitzsturm des Hammers): 0 = aus, 1 = der Himmel ist dunkel, damit die Blitze knallen.
var gloom := 0.0
var gloom_goal := 0.0

var _sun: DirectionalLight3D
var _environment: Environment
var _sky: ProceduralSkyMaterial
var _colosseum: Colosseum


func setup(sun: DirectionalLight3D, environment: Environment, colosseum: Colosseum) -> void:
	_sun = sun
	_environment = environment
	_sky = environment.sky.sky_material
	_colosseum = colosseum
	jump_to(0.0)


## Sofort dieser Zeitpunkt (neuer Run).
func jump_to(value: float) -> void:
	time = value
	goal = value
	blood = 0.0
	blood_goal = 0.0
	gloom = 0.0
	gloom_goal = 0.0
	_apply()


## Langsam zu diesem Zeitpunkt gleiten.
func move_to(value: float) -> void:
	goal = clampf(value, 0.0, 1.0)


func _process(delta: float) -> void:
	if _sun == null or (is_equal_approx(time, goal) and is_equal_approx(blood, blood_goal) and is_equal_approx(gloom, gloom_goal)):
		return
	blood = move_toward(blood, blood_goal, delta * 0.6)
	gloom = move_toward(gloom, gloom_goal, delta * (2.4 if gloom_goal > gloom else 1.1))
	time = move_toward(time, goal, delta * 0.02)
	_apply()


func _apply() -> void:
	var a: Dictionary = KEYS[0]
	var b: Dictionary = KEYS[KEYS.size() - 1]
	for k in KEYS.size() - 1:
		if time >= KEYS[k]["t"] and time <= KEYS[k + 1]["t"]:
			a = KEYS[k]
			b = KEYS[k + 1]
	var w := smoothstep(0.0, 1.0, inverse_lerp(a["t"], b["t"], time))
	_sun.rotation_degrees = Vector3(lerpf(a["pitch"], b["pitch"], w), rad_to_deg(lerp_angle(deg_to_rad(a["yaw"]), deg_to_rad(b["yaw"]), w)), 0.0)
	_sun.light_color = Color(a["sun"]).lerp(Color(b["sun"]), w)
	_sun.light_energy = lerpf(a["energy"], b["energy"], w)
	_sky.sky_top_color = Color(a["top"]).lerp(Color(b["top"]), w)
	_sky.sky_horizon_color = Color(a["horizon"]).lerp(Color(b["horizon"]), w)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_environment.ambient_light_energy = lerpf(a["ambient"], b["ambient"], w)
	_environment.fog_light_color = Color(a["fog"]).lerp(Color(b["fog"]), w)
	if blood > 0.0:
		_sun.light_color = _sun.light_color.lerp(Color("#ff3a24"), blood * 0.55)
		_sky.sky_top_color = _sky.sky_top_color.lerp(Color("#2a0508"), blood * 0.85)
		_sky.sky_horizon_color = _sky.sky_horizon_color.lerp(Color("#8c1a14"), blood * 0.85)
		_sky.ground_horizon_color = _sky.sky_horizon_color
		_environment.fog_light_color = _environment.fog_light_color.lerp(Color("#5c1410"), blood * 0.8)
	if gloom > 0.0:
		_sun.light_energy *= 1.0 - 0.68 * gloom
		_environment.ambient_light_energy *= 1.0 - 0.36 * gloom
		_sky.sky_top_color = _sky.sky_top_color.lerp(Color("#15132a"), gloom * 0.9)
		_sky.sky_horizon_color = _sky.sky_horizon_color.lerp(Color("#3d3854"), gloom * 0.85)
		_sky.ground_horizon_color = _sky.sky_horizon_color
		_environment.fog_light_color = _environment.fog_light_color.lerp(Color("#322e48"), gloom * 0.8)
	_colosseum.set_torches(maxf(lerpf(a["torch"], b["torch"], w), gloom * 0.6))
