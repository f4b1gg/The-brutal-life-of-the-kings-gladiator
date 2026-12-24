class_name SwordTrail
extends RefCounted
## Blutspur (Verwandlungs-Karte sword_bloodtrail, Fabi 2026-12-24, FRAGEN F-014): Der Stoß-Dash des
## Schwerts hinterlässt auf seinem Weg eine Spur. Wer darauf steht, bekommt alle "tick" Sekunden Schaden.
## So nutzt man sie: durch die Menge stoßen, die Gegner laufen auf dem Rückweg zu dir durch die Spur.
##
## Gehört zum Waffen-Knoten (scripts/player/sword.gd): begin() beim Start des Stoßes, extend_to() in jedem
## Takt des Dashs, update() immer (die Spur bleibt liegen, auch wenn der Gladiator schon etwas anderes tut).
## Jeder Dash ist eine gerade Strecke. Liegen mehrere Spuren übereinander, trifft ein Takt jeden Gegner
## trotzdem nur einmal (sonst wäre der Stoß ohne Abklingzeit viel zu stark).
## Zahlen in balance.json unter transforms.sword_bloodtrail.

const HEIGHT := 0.03

## Für Tests: Treffer der Spur (Summe seit dem Start).
var hits := 0

var _sword: Sword
var _trails: Array[Dictionary] = [] # {"a", "b": Vector2, "left": Sekunden, "mesh"}
var _spare: Array[MeshInstance3D] = [] # unbenutzte Modelle
var _tick_left := 0.0


func _init(sword: Sword) -> void:
	_sword = sword


## Für Tests und Anzeigen: so viele Spuren liegen gerade.
func get_count() -> int:
	return _trails.size()


## Neue Spur ab "from" (Start des Stoßes).
func begin(from: Vector3) -> void:
	if _trails.is_empty():
		_tick_left = _t("tick") # erster Schaden erst nach einem Takt, den Stoß selbst gab es schon
	var flat := Vector2(from.x, from.z)
	_trails.append({"a": flat, "b": flat, "left": _t("duration"), "mesh": _take_mesh()})
	_place(_trails.back())


## Verlängert die letzte Spur bis "to". Ihre Zeit zählt erst ab dem Ende des Stoßes.
func extend_to(to: Vector3) -> void:
	if _trails.is_empty() or not _sword._has("sword_bloodtrail"):
		return
	var trail: Dictionary = _trails.back()
	trail["b"] = Vector2(to.x, to.z)
	trail["left"] = _t("duration")
	_place(trail)


func update(delta: float) -> void:
	if _trails.is_empty():
		return
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += _t("tick")
		_hit_all()
	for k in range(_trails.size() - 1, -1, -1):
		var trail: Dictionary = _trails[k]
		trail["left"] = float(trail["left"]) - delta
		var mesh: MeshInstance3D = trail["mesh"]
		if float(trail["left"]) <= 0.0:
			mesh.visible = false
			_spare.append(mesh)
			_trails.remove_at(k)
		else:
			mesh.transparency = 1.0 - clampf(float(trail["left"]) / _t("fade_time"), 0.0, 1.0)


func reset() -> void:
	for trail in _trails:
		var mesh: MeshInstance3D = trail["mesh"]
		mesh.visible = false
		_spare.append(mesh)
	_trails.clear()


## Schaden eines Takts mit Geschenk, Rage und der Karte "Thrust Damage".
func tick_damage() -> float:
	return _sword._damage(_t("damage")) * (1.0 + _sword._card("thrust_damage"))


## Ein Takt: Jeder Gegner auf irgendeiner Spur wird einmal getroffen.
func _hit_all() -> void:
	var enemies := _sword._enemies
	var on_trail := {}
	for trail in _trails:
		for i in enemies.find_near_segment(trail["a"], trail["b"], _t("width")):
			on_trail[i] = true
	if on_trail.is_empty():
		return
	var targets := PackedInt32Array(on_trail.keys())
	enemies.hit(targets, tick_damage(), 0.0, PackedVector2Array([_sword._player_flat()]))
	_sword._rage().on_damage_dealt(enemies.last_damage_dealt, "blood_trail")
	hits += targets.size()


func _t(key: String) -> float:
	return Balance.get_float("transforms.sword_bloodtrail." + key)


## Legt das Modell als flachen Streifen auf den Boden zwischen a und b.
func _place(trail: Dictionary) -> void:
	var a: Vector2 = trail["a"]
	var b: Vector2 = trail["b"]
	var mesh: MeshInstance3D = trail["mesh"]
	var length := a.distance_to(b)
	mesh.visible = length > 0.05
	if not mesh.visible:
		return
	var middle := (a + b) * 0.5
	var along := Vector3(b.x - a.x, 0.0, b.y - a.y) / length
	var basis := Basis.looking_at(along, Vector3.UP) * Basis.from_scale(Vector3(_t("width") * 2.0, 1.0, length))
	mesh.global_transform = Transform3D(basis, Vector3(middle.x, HEIGHT, middle.y))


func _take_mesh() -> MeshInstance3D:
	if not _spare.is_empty():
		var used: MeshInstance3D = _spare.pop_back()
		used.transparency = 0.0
		return used
	var mesh := MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(1.0, 0.02, 1.0)
	mesh.mesh = strip
	var material := StandardMaterial3D.new()
	material.albedo_color = Balance.get_color("look.blood_trail_color")
	material.roughness = 1.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED # sonst spiegelt sich der Himmel, das Blut wirkt lila
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.top_level = true
	_sword.add_child(mesh)
	return mesh
