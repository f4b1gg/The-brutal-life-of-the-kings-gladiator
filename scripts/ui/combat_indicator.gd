extends Control
## Anzeigen direkt am Fadenkreuz (Fabis Wunsch nach dem M2-Test: "Ich will das nicht schätzen müssen").
##  - Ring: Cleave aufladen. Füllt sich beim Halten von LMB. Die Markierung zeigt, ab wann der Cleave
##    geht (0,6 s). Dort blinkt der Ring und wird golden, bei voller Ladung (1,2 s) blinkt er noch einmal
##    und wird orange. Rot = zu wenig Ausdauer, Loslassen gibt dann nur einen Tap.
##  - Bogen rechts: Stoß (RMB = rechts). Beim Halten von RMB füllt er sich von unten nach oben und
##    blinkt bei voller Ladung. Rot = zu wenig Ausdauer für einen Stoß. Keine Abklingzeit (Fabi
##    2026-12-02: alles hängt an der Ausdauer), deshalb ist der Bogen sonst unsichtbar.
##  - Goldener Ring außen: Konterfenster nach einer Parade (M3). Er läuft in 0,8 s ab. Solange er
##    da ist, macht LMB den Konter (96 Schaden) auf den nächsten betäubten Gegner vorne.
## Bewusst keine Fähigkeiten-Leiste (KONZEPT §4 HUD): Am Fadenkreuz schaut man ohnehin hin.

const ARC_POINTS := 48

var _sword: Sword
var _min_hold: float
var _full_hold: float
var _flash_time: float
var _ready_flash := 0.0
var _full_flash := 0.0
var _thrust_flash := 0.0
var _was_ready := false
var _was_full := false
var _was_thrust_full := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_min_hold = Balance.get_float("sword.cleave.min_hold")
	_full_hold = Balance.get_float("sword.cleave.full_hold")
	_flash_time = Balance.get_float("hud.indicator.flash_time")


func setup(sword: Sword) -> void:
	_sword = sword


## Für Tests: Was zeigt die Anzeige gerade?
func get_state() -> Dictionary:
	return {
		"charge_visible": _sword.get_charge_time() >= 0.0,
		"charge_ready": _was_ready,
		"charge_full": _was_full,
		"thrust_visible": _sword.get_thrust_charge() >= 0.0 or not _sword.can_afford_thrust() or _thrust_flash > 0.0,
		"thrust_charging": _sword.get_thrust_charge() >= 0.0,
		"thrust_full": _was_thrust_full,
		"flashing": _ready_flash > 0.0 or _full_flash > 0.0 or _thrust_flash > 0.0,
		"counter_visible": _sword.get_counter_time() > 0.0,
	}


func _process(delta: float) -> void:
	if _sword == null:
		return
	var hold := _sword.get_charge_time()
	var affordable := _sword.can_afford_cleave()
	var ready := hold >= _min_hold and affordable
	var full := hold >= _full_hold and affordable
	if ready and not _was_ready:
		_ready_flash = _flash_time
	if full and not _was_full:
		_full_flash = _flash_time
	_was_ready = ready
	_was_full = full
	var thrust_full := _sword.get_thrust_charge() >= 1.0
	if thrust_full and not _was_thrust_full:
		_thrust_flash = _flash_time
	_was_thrust_full = thrust_full
	_ready_flash = maxf(0.0, _ready_flash - delta)
	_full_flash = maxf(0.0, _full_flash - delta)
	_thrust_flash = maxf(0.0, _thrust_flash - delta)
	queue_redraw()


func _draw() -> void:
	if _sword == null:
		return
	var center := size * 0.5
	_draw_charge_ring(center)
	_draw_thrust_arc(center)
	_draw_counter_ring(center)


func _draw_counter_ring(center: Vector2) -> void:
	var left := _sword.get_counter_time()
	if left <= 0.0:
		return
	var radius := Balance.get_float("hud.indicator.counter_ring_radius_px")
	var fraction := clampf(left / Balance.get_float("parry.counter_window"), 0.0, 1.0)
	var top := -PI * 0.5
	draw_arc(center, radius, top, top + TAU * fraction, ARC_POINTS, Balance.get_color("hud.indicator.counter_color"), Balance.get_float("hud.indicator.counter_ring_width_px"), true)


func _draw_charge_ring(center: Vector2) -> void:
	var hold := _sword.get_charge_time()
	if hold < 0.0:
		return
	var radius := Balance.get_float("hud.indicator.ring_radius_px")
	var width := Balance.get_float("hud.indicator.ring_width_px")
	var top := -PI * 0.5 # Start oben, im Uhrzeigersinn
	draw_arc(center, radius, 0.0, TAU, ARC_POINTS, Balance.get_color("hud.indicator.back_color"), width, true)
	var color: Color
	if not _sword.can_afford_cleave():
		color = Balance.get_color("hud.indicator.no_stamina_color")
	elif hold >= _full_hold:
		color = Balance.get_color("hud.indicator.full_color")
	elif hold >= _min_hold:
		color = Balance.get_color("hud.indicator.ready_color")
	else:
		color = Balance.get_color("hud.indicator.charge_color")
	var fraction := clampf(hold / _full_hold, 0.0, 1.0)
	if fraction > 0.0:
		draw_arc(center, radius, top, top + TAU * fraction, ARC_POINTS, color, width, true)
	# Markierung: ab hier geht der Cleave.
	var tick_angle := top + TAU * (_min_hold / _full_hold)
	var tick_dir := Vector2.from_angle(tick_angle)
	draw_line(center + tick_dir * (radius - width * 1.5), center + tick_dir * (radius + width * 1.5), Balance.get_color("hud.indicator.tick_color"), 2.0, true)
	_draw_flash(center, radius, 0.0, TAU, _ready_flash)
	_draw_flash(center, radius, 0.0, TAU, _full_flash)


func _draw_thrust_arc(center: Vector2) -> void:
	var radius := Balance.get_float("hud.indicator.thrust_arc_radius_px")
	var width := Balance.get_float("hud.indicator.thrust_arc_width_px")
	var half_span := deg_to_rad(Balance.get_float("hud.indicator.thrust_arc_span_deg")) * 0.5
	# Im 2D-Bild zeigt y nach unten: +half_span ist das untere Ende, -half_span das obere.
	var bottom := half_span
	var back := Balance.get_color("hud.indicator.back_color")
	var charge := _sword.get_thrust_charge()
	if charge >= 0.0:
		var color := Balance.get_color("hud.indicator.full_color") if charge >= 1.0 else Balance.get_color("hud.indicator.charge_color")
		draw_arc(center, radius, -half_span, half_span, ARC_POINTS, back, width, true)
		if charge > 0.0:
			draw_arc(center, radius, bottom, bottom - 2.0 * half_span * charge, ARC_POINTS, color, width, true)
	elif not _sword.can_afford_thrust():
		draw_arc(center, radius, -half_span, half_span, ARC_POINTS, Balance.get_color("hud.indicator.no_stamina_color"), width, true)
	_draw_flash(center, radius, -half_span, half_span, _thrust_flash)


## Aufblinken: ein heller Bogen, der kurz nach außen wächst und verblasst.
func _draw_flash(center: Vector2, radius: float, from_angle: float, to_angle: float, time_left: float) -> void:
	if time_left <= 0.0:
		return
	var t := time_left / _flash_time # 1 → 0
	var color := Balance.get_color("hud.indicator.flash_color")
	color.a *= t
	var grown := radius + Balance.get_float("hud.indicator.flash_grow_px") * (1.0 - t)
	draw_arc(center, grown, from_angle, to_angle, ARC_POINTS, color, Balance.get_float("hud.indicator.ring_width_px") + 1.0, true)
