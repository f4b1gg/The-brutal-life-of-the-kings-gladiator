extends Control
## Anzeigen direkt am Fadenkreuz (Fabis Wunsch nach dem M2-Test: "Ich will das nicht schätzen müssen").
##  - Ring: Cleave aufladen. Füllt sich beim Halten von LMB. Die Markierung zeigt, ab wann der Cleave
##    geht (0,6 s). Dort blinkt der Ring und wird golden, bei voller Ladung (1,2 s) blinkt er noch einmal
##    und wird orange. Rot = zu wenig Ausdauer, Loslassen gibt dann nur einen Tap.
##  - Bogen rechts: Wurf-Abklingzeit (RMB = rechts). Füllt sich von unten nach oben, blinkt, sobald
##    der Wurf wieder bereit ist, und verschwindet dann. Rot = bereit, aber zu wenig Ausdauer.
## Bewusst keine Fähigkeiten-Leiste (KONZEPT §4 HUD): Am Fadenkreuz schaut man ohnehin hin.

const ARC_POINTS := 48

var _sword: Sword
var _min_hold: float
var _full_hold: float
var _flash_time: float
var _ready_flash := 0.0
var _full_flash := 0.0
var _throw_flash := 0.0
var _was_ready := false
var _was_full := false
var _was_cooling := false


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
		"throw_visible": _sword.get_throw_cooldown() > 0.0 or not _sword.can_afford_throw() or _throw_flash > 0.0,
		"flashing": _ready_flash > 0.0 or _full_flash > 0.0 or _throw_flash > 0.0,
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
	var cooling := _sword.get_throw_cooldown() > 0.0
	if _was_cooling and not cooling:
		_throw_flash = _flash_time
	_was_cooling = cooling
	_ready_flash = maxf(0.0, _ready_flash - delta)
	_full_flash = maxf(0.0, _full_flash - delta)
	_throw_flash = maxf(0.0, _throw_flash - delta)
	queue_redraw()


func _draw() -> void:
	if _sword == null:
		return
	var center := size * 0.5
	_draw_charge_ring(center)
	_draw_throw_arc(center)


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


func _draw_throw_arc(center: Vector2) -> void:
	var radius := Balance.get_float("hud.indicator.throw_arc_radius_px")
	var width := Balance.get_float("hud.indicator.throw_arc_width_px")
	var half_span := deg_to_rad(Balance.get_float("hud.indicator.throw_arc_span_deg")) * 0.5
	# Im 2D-Bild zeigt y nach unten: +half_span ist das untere Ende, -half_span das obere.
	var bottom := half_span
	var cooldown := _sword.get_throw_cooldown()
	if cooldown > 0.0:
		var done := 1.0 - cooldown / Balance.get_float("sword.throw.cooldown")
		draw_arc(center, radius, -half_span, half_span, ARC_POINTS, Balance.get_color("hud.indicator.back_color"), width, true)
		if done > 0.0:
			draw_arc(center, radius, bottom, bottom - 2.0 * half_span * done, ARC_POINTS, Balance.get_color("hud.indicator.throw_cooldown_color"), width, true)
	elif not _sword.can_afford_throw():
		draw_arc(center, radius, -half_span, half_span, ARC_POINTS, Balance.get_color("hud.indicator.no_stamina_color"), width, true)
	_draw_flash(center, radius, -half_span, half_span, _throw_flash)


## Aufblinken: ein heller Bogen, der kurz nach außen wächst und verblasst.
func _draw_flash(center: Vector2, radius: float, from_angle: float, to_angle: float, time_left: float) -> void:
	if time_left <= 0.0:
		return
	var t := time_left / _flash_time # 1 → 0
	var color := Balance.get_color("hud.indicator.flash_color")
	color.a *= t
	var grown := radius + Balance.get_float("hud.indicator.flash_grow_px") * (1.0 - t)
	draw_arc(center, grown, from_angle, to_angle, ARC_POINTS, color, Balance.get_float("hud.indicator.ring_width_px") + 1.0, true)
