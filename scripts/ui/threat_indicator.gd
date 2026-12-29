extends Control
## Warnungen am Bildrand (KONZEPT §3 "Warnung außerhalb des Sichtfelds", Pflicht in der Ego-Perspektive):
##  - Pfeil: Ein Gegner holt außerhalb des Sichtfelds aus. Der Pfeil zeigt in seine Richtung
##    (oben = vor dir, unten = hinter dir, rechts = rechts). Golden = parierbar: umdrehen und parieren.
##    Rot = nicht parierbar (ab M4, Magier). Er pulsiert, bis der Schlag kommt, und verschwindet,
##    sobald der Gegner im Bild ist (dann sieht man ihn golden aufblitzen).
##  - Goldenes Ausrufezeichen über dem Kopf (Fabi 2026-12-28, "wie ein Missile-Alarm"): Dieser Schütze
##    schießt gleich, dieser Speerkämpfer stürmt. Um einen Pfeil, der auf dich zufliegt, zieht sich ein
##    goldener Kreis zusammen. Dazu der Alarmton (GameAudio).
##  - Kleiner grüner Pfeil: Dort liegt ein Geschenk des Publikums außerhalb des Bilds.
##  - Roter Bogen: Von dort kam gerade ein Treffer. Verblasst in hit_show_time Sekunden.
## Den passenden Warnton spielt AttackWarningSounds (scripts/audio/attack_warning_sounds.gd).

const ARC_POINTS := 24

var _manager: EnemyManager
var _view: CameraRig
var _gifts: CrowdGifts
var _hits: Array[Dictionary] = [] # {"position": Vector3, "time": Restzeit in Sekunden}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(manager: EnemyManager, view: CameraRig, gifts: CrowdGifts) -> void:
	_manager = manager
	_view = view
	_gifts = gifts
	_manager.player_hit.connect(_on_player_hit)


## Für Tests: Bildschirm-Richtungen der Pfeile, die gerade zu sehen sind (Länge 1, y nach unten).
func get_arrows() -> Array[Vector2]:
	var arrows: Array[Vector2] = []
	if _manager == null:
		return arrows
	for threat in _manager.get_threats():
		if not _view.is_in_view(threat["position"]):
			arrows.append(_screen_direction(threat["position"]))
	return arrows


## Für Tests: Bildschirm-Richtungen der schmalen Pfeile zu wartenden Speerkämpfern.
func get_spear_arrows() -> Array[Vector2]:
	var arrows: Array[Vector2] = []
	if _manager == null:
		return arrows
	for spear_pos in _manager.get_ready_spears():
		arrows.append(_screen_direction(spear_pos))
	return arrows


## Für Tests: Bildschirm-Richtungen der grünen Pfeile zu Geschenken außerhalb des Bilds.
func get_gift_arrows() -> Array[Vector2]:
	var arrows: Array[Vector2] = []
	if _gifts == null:
		return arrows
	for spot in _gifts.get_spots():
		if not _view.is_in_view(spot):
			arrows.append(_screen_direction(spot))
	return arrows


## Für Tests: Bildschirm-Richtungen der roten Treffer-Bögen.
func get_hit_arcs() -> Array[Vector2]:
	var arcs: Array[Vector2] = []
	for hit in _hits:
		arcs.append(_screen_direction(hit["position"]))
	return arcs


func clear() -> void:
	_hits.clear()


func _on_player_hit(_damage: float, _from_type: int, from_position: Vector3) -> void:
	_hits.append({"position": from_position, "time": Balance.get_float("hud.threats.hit_show_time")})


func _process(delta: float) -> void:
	for k in range(_hits.size() - 1, -1, -1):
		_hits[k]["time"] -= delta
		if _hits[k]["time"] <= 0.0:
			_hits.remove_at(k)
	queue_redraw()


func _draw() -> void:
	if _manager == null:
		return
	var center := size * 0.5
	_draw_alarms()
	for hit in _hits:
		_draw_hit_arc(center, hit)
	# Geschenke zuerst, damit die Warnpfeile darüber liegen.
	for direction in get_gift_arrows():
		_draw_still_arrow(center, direction, Balance.get_float("hud.threats.gift_arrow_length_px"), Balance.get_float("hud.threats.gift_arrow_width_px"), Balance.get_color("hud.favor.gift_color"))
	# Speerkämpfer, der außerhalb des Bilds auf seinen Ansturm wartet (er stürmt erst, wenn man hinschaut):
	# schmaler, heller Pfeil, "dreh dich hin".
	for direction in get_spear_arrows():
		_draw_still_arrow(center, direction, Balance.get_float("hud.threats.spear_arrow_length_px"), Balance.get_float("hud.threats.spear_arrow_width_px"), Balance.get_color("hud.threats.spear_color"))
	# Hoch oben im Hammersprung trifft ihn nichts: Dort wären die Warnpfeile nur im Weg.
	if _manager.defender != null and _manager.defender.is_airborne():
		return
	for threat in _manager.get_threats():
		if not _view.is_in_view(threat["position"]):
			_draw_arrow(center, threat)


## Für Tests: Bildpunkte der Ausrufezeichen, die gerade zu sehen sind.
func get_alarm_marks() -> Array[Vector2]:
	var marks: Array[Vector2] = []
	if _manager == null:
		return marks
	var camera := _view.get_camera()
	for alarm in _manager.get_alarms():
		if not camera.is_position_behind(alarm["position"]) and _view.is_in_view(alarm["position"]):
			marks.append(camera.unproject_position(alarm["position"]))
	return marks


func _draw_alarms() -> void:
	var camera := _view.get_camera()
	var gold := Balance.get_color("hud.threats.parryable_color")
	var now := Time.get_ticks_msec() * 0.001
	for alarm in _manager.get_alarms():
		var pos: Vector3 = alarm["position"]
		if camera.is_position_behind(pos) or not _view.is_in_view(pos):
			continue
		var spot := camera.unproject_position(pos)
		# Größe: nah groß, fern noch gut zu lesen. Pulst schneller, je knapper es wird.
		var share: float = alarm["share"]
		var high := clampf(620.0 / maxf(1.0, camera.global_position.distance_to(pos)), 44.0, 110.0) * (1.0 + 0.14 * sin(now * lerpf(18.0, 46.0, share)))
		var wide := high * 0.17
		var points := PackedVector2Array([spot + Vector2(-wide, -high), spot + Vector2(wide, -high), spot + Vector2(wide * 0.5, -high * 0.34), spot + Vector2(-wide * 0.5, -high * 0.34)])
		var dark := Color(0.0, 0.0, 0.0, 0.75)
		var outline := points.duplicate()
		outline.append(points[0])
		draw_polyline(outline, dark, 9.0, true)
		draw_circle(spot + Vector2(0.0, -high * 0.12), wide * 0.72 + 4.0, dark)
		draw_colored_polygon(points, gold)
		draw_circle(spot + Vector2(0.0, -high * 0.12), wide * 0.72, gold)
	for arrow in _manager.archers.get_arrows():
		var at: Vector2 = arrow["pos"]
		var pos := Vector3(at.x, Archers.HEIGHT, at.y)
		if camera.is_position_behind(pos) or not _view.is_in_view(pos):
			continue
		var gap := camera.global_position.distance_to(pos)
		var radius := clampf(gap * 5.0, 16.0, 90.0)
		draw_circle(camera.unproject_position(pos), radius, Color(gold, clampf(1.4 - gap * 0.05, 0.35, 1.0)), false, 4.0, true)


## Richtung auf dem Bildschirm: vorne = oben, rechts = rechts (von oben auf die Arena geschaut).
func _screen_direction(world_pos: Vector3) -> Vector2:
	var flat := _view.to_view_flat(world_pos)
	var direction := Vector2(flat.x, -flat.y)
	return direction.normalized() if direction.length_squared() > 0.0001 else Vector2.DOWN


## Pfeil auf einer Ellipse nahe am Bildrand, die Spitze zeigt nach außen zum Gegner.
func _draw_arrow(center: Vector2, threat: Dictionary) -> void:
	var direction := _screen_direction(threat["position"])
	var tip := _edge_point(center, direction)
	var pulse := (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.025)) * Balance.get_float("hud.threats.arrow_pulse_px")
	var length := Balance.get_float("hud.threats.arrow_length_px") + pulse
	var half_width := Balance.get_float("hud.threats.arrow_width_px") * 0.5 + pulse * 0.5
	var base := tip - direction * length
	var side := Vector2(-direction.y, direction.x) * half_width
	var points := PackedVector2Array([tip, base + side, base - side])
	var color := Balance.get_color("hud.threats.parryable_color") if threat["parryable"] else Balance.get_color("hud.threats.unparryable_color")
	draw_colored_polygon(points, color)
	points.append(tip)
	draw_polyline(points, Balance.get_color("hud.threats.outline_color"), 2.0, true)


## Pfeil ohne Pulsieren (wartender Speerkämpfer, Geschenk).
func _draw_still_arrow(center: Vector2, direction: Vector2, length: float, width: float, color: Color) -> void:
	var tip := _edge_point(center, direction)
	var base := tip - direction * length
	var side := Vector2(-direction.y, direction.x) * width * 0.5
	var points := PackedVector2Array([tip, base + side, base - side])
	draw_colored_polygon(points, color)
	points.append(tip)
	draw_polyline(points, Balance.get_color("hud.threats.outline_color"), 2.0, true)


## Schnittpunkt des Strahls "direction" mit der Ellipse am Bildrand, damit der Pfeil genau in
## Gegner-Richtung zeigt.
func _edge_point(center: Vector2, direction: Vector2) -> Vector2:
	var radii := Vector2(size.x * 0.5 * Balance.get_float("hud.threats.edge_x"), size.y * 0.5 * Balance.get_float("hud.threats.edge_y"))
	var t := 1.0 / sqrt(pow(direction.x / radii.x, 2.0) + pow(direction.y / radii.y, 2.0))
	return center + direction * t


func _draw_hit_arc(center: Vector2, hit: Dictionary) -> void:
	var direction := _screen_direction(hit["position"])
	var angle := direction.angle()
	var half_span := deg_to_rad(Balance.get_float("hud.threats.hit_arc_span_deg")) * 0.5
	var radius := size.y * 0.5 * Balance.get_float("hud.threats.hit_arc_radius")
	var color := Balance.get_color("hud.threats.hit_color")
	color.a *= clampf(hit["time"] / Balance.get_float("hud.threats.hit_show_time"), 0.0, 1.0)
	draw_arc(center, radius, angle - half_span, angle + half_span, ARC_POINTS, color, Balance.get_float("hud.threats.hit_arc_width_px"), true)
