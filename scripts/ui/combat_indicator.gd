extends Control
## Anzeigen direkt am Fadenkreuz (Fabis Wunsch nach dem M2-Test: "Ich will das nicht schätzen müssen").
## Seit Fabi 2026-12-09, vierte Runde gibt es kein Aufladen und keine Ausdauer mehr, darum:
##  - Bogen rechts: Abklingzeit des Rechtsklicks (RMB = rechts). Solange er abklingt, füllt sich der
##    Bogen von unten nach oben. Ist er wieder bereit, blinkt er kurz und verschwindet.
##  - Bogen links: Ulti (Q). Blinkt kurz, sobald sie bereit wird (die Abklingzeit steht unten links).
##  - Goldener Ring außen: Konterfenster nach einer Parade (M3). Er läuft in 0,8 s ab. Solange er
##    da ist, macht LMB den Konter-Stich auf den nächsten betäubten Gegner vorne.
## Bewusst keine Fähigkeiten-Leiste (KONZEPT §4 HUD): Am Fadenkreuz schaut man ohnehin hin.

const ARC_POINTS := 48

var _sword: Sword
var _flash_time: float
var _rmb_flash := 0.0
var _ult_flash := 0.0
var _rmb_was_ready := true
var _ult_was_ready := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_time = Balance.get_float("hud.indicator.flash_time")


func setup(sword: Sword) -> void:
	_sword = sword


## Für Tests: Was zeigt die Anzeige gerade?
func get_state() -> Dictionary:
	var cooldowns := _sword.cooldowns
	return {
		"rmb_visible": not cooldowns.is_ready("rmb") or _rmb_flash > 0.0,
		"rmb_cooling": not cooldowns.is_ready("rmb"),
		"rmb_fill": 1.0 - cooldowns.fraction("rmb"),
		"rmb_flash": _rmb_flash > 0.0,
		"ult_flash": _ult_flash > 0.0,
		"flashing": _rmb_flash > 0.0 or _ult_flash > 0.0,
		"counter_visible": _sword.get_counter_time() > 0.0,
	}


func _process(delta: float) -> void:
	if _sword == null or _sword.cooldowns == null:
		return
	var rmb_ready := _sword.cooldowns.is_ready("rmb")
	if rmb_ready and not _rmb_was_ready:
		_rmb_flash = _flash_time
	_rmb_was_ready = rmb_ready
	var ult_ready := _sword.cooldowns.is_ready("ult")
	if ult_ready and not _ult_was_ready:
		_ult_flash = _flash_time
	_ult_was_ready = ult_ready
	_rmb_flash = maxf(0.0, _rmb_flash - delta)
	_ult_flash = maxf(0.0, _ult_flash - delta)
	queue_redraw()


func _draw() -> void:
	if _sword == null or _sword.cooldowns == null:
		return
	var center := size * 0.5
	_draw_rmb_arc(center)
	_draw_ult_flash(center)
	_draw_counter_ring(center)


func _draw_counter_ring(center: Vector2) -> void:
	var left := _sword.get_counter_time()
	if left <= 0.0:
		return
	var radius := Balance.get_float("hud.indicator.counter_ring_radius_px")
	var fraction := clampf(left / Balance.get_float("parry.counter_window"), 0.0, 1.0)
	var top := -PI * 0.5
	draw_arc(center, radius, top, top + TAU * fraction, ARC_POINTS, Balance.get_color("hud.indicator.counter_color"), Balance.get_float("hud.indicator.counter_ring_width_px"), true)


## Bogen rechts: füllt sich von unten nach oben, während der Rechtsklick abklingt.
func _draw_rmb_arc(center: Vector2) -> void:
	var radius := Balance.get_float("hud.indicator.thrust_arc_radius_px")
	var width := Balance.get_float("hud.indicator.thrust_arc_width_px")
	var half_span := deg_to_rad(Balance.get_float("hud.indicator.thrust_arc_span_deg")) * 0.5
	# Im 2D-Bild zeigt y nach unten: +half_span ist das untere Ende, -half_span das obere.
	if not _sword.cooldowns.is_ready("rmb"):
		var fill := 1.0 - _sword.cooldowns.fraction("rmb")
		draw_arc(center, radius, -half_span, half_span, ARC_POINTS, Balance.get_color("hud.indicator.back_color"), width, true)
		if fill > 0.0:
			draw_arc(center, radius, half_span, half_span - 2.0 * half_span * fill, ARC_POINTS, Balance.get_color("hud.indicator.cooldown_color"), width, true)
	_draw_flash(center, radius, -half_span, half_span, _rmb_flash)


## Bogen links: blinkt nur, wenn die Ulti bereit wird.
func _draw_ult_flash(center: Vector2) -> void:
	if _ult_flash <= 0.0:
		return
	var radius := Balance.get_float("hud.indicator.thrust_arc_radius_px")
	var half_span := deg_to_rad(Balance.get_float("hud.indicator.thrust_arc_span_deg")) * 0.5
	draw_arc(center, radius, PI - half_span, PI + half_span, ARC_POINTS, Balance.get_color("hud.indicator.ready_color"), Balance.get_float("hud.indicator.thrust_arc_width_px"), true)
	_draw_flash(center, radius, PI - half_span, PI + half_span, _ult_flash)


## Aufblinken: ein heller Bogen, der kurz nach außen wächst und verblasst.
func _draw_flash(center: Vector2, radius: float, from_angle: float, to_angle: float, time_left: float) -> void:
	if time_left <= 0.0:
		return
	var t := time_left / _flash_time # 1 → 0
	var color := Balance.get_color("hud.indicator.flash_color")
	color.a *= t
	var grown := radius + Balance.get_float("hud.indicator.flash_grow_px") * (1.0 - t)
	draw_arc(center, grown, from_angle, to_angle, ARC_POINTS, color, Balance.get_float("hud.indicator.thrust_arc_width_px") + 1.0, true)
