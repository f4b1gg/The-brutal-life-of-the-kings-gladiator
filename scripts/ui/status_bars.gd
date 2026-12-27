extends Control
## Leisten unten links (KONZEPT §4 HUD): HP-Leiste (rot), darunter die Ulti-Leiste (Fabi 2026-12-09, vierte Runde,
## statt der Ausdauer: grau, solange die Ulti abklingt, gold mit Taste und Name, sobald sie bereit ist),
## darüber die Rage-Leiste (Experiment 2026-12-03, statt der Frustration-Leiste):
##  - bereit: voll, dunkelrot, Schrift "RAGE ready at 20% HP", darunter "RAGE! Press E" (Taste E löst aus)
##  - aktiv: leuchtend rot, läuft in 8 s ab
##  - Abklingen: grau, füllt sich wieder, Schrift zeigt die restlichen Sekunden
## In der HP-Leiste zeigt ein heller Strich die 20-%-Schwelle, ab der Rage ausbricht. Liegt das Leben
## während des Abklingens darunter, pulsiert die HP-Leiste: Rage kann nicht retten, zurückziehen!
## Darüber stehen die aktiven Flüche der Hofmagier mit Restzeit (lila), z. B. "Burning 4s", und ein
## aktives Geschenk des Publikums (grün), z. B. "Wine: cooldowns x2 faster 9s".

var _health: Health
var _cooldowns: Cooldowns
var _rage: Rage
var _curses: Curses
var _favor: Favor
var _player: Player
var _margin: float
var _width: float
var _hp_height: float
var _ult_height: float
var _spacing: float
var _hp_color: Color
var _back_color: Color


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Auch bei Pause weiterzeichnen, damit der Todesbildschirm die leere HP-Leiste zeigt.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_margin = Balance.get_float("hud.bar_margin_px")
	_width = Balance.get_float("hud.bar_width_px")
	_hp_height = Balance.get_float("hud.hp_bar_height_px")
	_ult_height = Balance.get_float("hud.ult_bar_height_px")
	_spacing = Balance.get_float("hud.bar_spacing_px")
	_hp_color = Balance.get_color("hud.hp_color")
	_back_color = Balance.get_color("hud.bar_back_color")


func setup(health: Health, cooldowns: Cooldowns, rage: Rage, curses: Curses = null, favor: Favor = null, player: Player = null) -> void:
	_player = player
	_health = health
	_cooldowns = cooldowns
	_rage = rage
	_curses = curses
	_favor = favor


## Für Tests: Zeile des aktiven Geschenks ("" = keins).
func get_gift_line() -> String:
	if _favor == null or _favor.gift == Favor.Gift.NONE:
		return ""
	return Texts.t("gift_" + Favor.GIFT_KEYS[_favor.gift]).format({"seconds": ceili(_favor.gift_left)})


## Für Tests: die Zeilen, die gerade als aktive Flüche angezeigt werden.
func get_curse_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	# Betäubt (Speer-Ansturm getroffen) steht ganz oben, in derselben Farbe wie die Flüche.
	if _player != null and _player.is_stunned():
		lines.append(Texts.t("status_stunned").format({"seconds": snappedf(_player.get_stun_left(), 0.1)}))
	if _curses == null:
		return lines
	for kind in Curses.KEYS.size():
		if _curses.is_active(kind):
			lines.append(Texts.t("curse_" + Curses.KEYS[kind]).format({"seconds": ceili(_curses.time_left(kind))}))
	return lines


## Für Tests: was die Rage-Leiste gerade zeigt ("ready", "active" oder "cooldown"), wie voll sie ist
## und ob die HP-Leiste warnend pulsiert.
func get_rage_state() -> Dictionary:
	return {"look": _rage_look(), "fill": _rage_fill(), "text": _rage_text(), "danger": _danger()}


## Für Tests: was die Ulti-Leiste zeigt (bereit?, wie voll, Text daneben).
func get_ult_state() -> Dictionary:
	return {"ready": _cooldowns != null and _cooldowns.is_ready("ult"), "fill": _ult_fill(), "text": _ult_text()}


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _health == null or _cooldowns == null:
		return
	var ult_rect := Rect2(_margin, size.y - _margin - _ult_height, _width, _ult_height)
	var hp_rect := Rect2(_margin, ult_rect.position.y - _spacing - _hp_height, _width, _hp_height)
	var hp_color := _hp_color
	if _danger():
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU * Balance.get_float("hud.rage.danger_pulse_hz"))
		hp_color = _hp_color.lerp(Balance.get_color("hud.rage.danger_color"), pulse)
	_draw_bar(hp_rect, _health.current / _health.maximum, hp_color)
	var hp_text := "%d / %d" % [ceili(_health.current), roundi(_health.maximum)]
	var hp_width := ThemeDB.fallback_font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
	var hp_pos := Vector2(hp_rect.end.x - hp_width - 8.0, hp_rect.end.y - 3.5)
	draw_string_outline(ThemeDB.fallback_font, hp_pos, hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, 4, Color(0.0, 0.0, 0.0, 0.8))
	draw_string(ThemeDB.fallback_font, hp_pos, hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(1.0, 0.95, 0.88))
	_draw_ult_bar(ult_rect)
	if _rage == null:
		return
	# Strich an der Rage-Schwelle in der HP-Leiste.
	var threshold_x := hp_rect.position.x + hp_rect.size.x * _rage.get_threshold()
	draw_line(Vector2(threshold_x, hp_rect.position.y), Vector2(threshold_x, hp_rect.end.y), Balance.get_color("hud.rage.threshold_color"), Balance.get_float("hud.rage.threshold_width_px"))
	var rage_height := Balance.get_float("hud.rage.bar_height_px")
	var rage_rect := Rect2(_margin, hp_rect.position.y - _spacing - rage_height, _width, rage_height)
	_draw_bar(rage_rect, _rage_fill(), Balance.get_color("hud.rage.%s_color" % _rage_look()))
	var font := ThemeDB.fallback_font
	var font_size := Balance.get_int("hud.rage.font_size")
	var text_pos := Vector2(rage_rect.position.x, rage_rect.position.y - Balance.get_float("hud.rage.label_gap_px"))
	draw_string_outline(font, text_pos, _rage_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_int("hud.rage.text_outline_px"), Balance.get_color("hud.rage.text_outline_color"))
	draw_string(font, text_pos, _rage_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_color("hud.rage.text_color"))
	# Flüche über der Rage-Schrift, der neueste oben.
	var curse_size := Balance.get_int("hud.spells.curse_font_size")
	var curse_pos := text_pos
	for line in get_curse_lines():
		curse_pos.y -= Balance.get_float("hud.spells.curse_gap_px")
		draw_string_outline(font, curse_pos, line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, curse_size, Balance.get_int("hud.spells.text_outline_px"), Balance.get_color("hud.spells.text_outline_color"))
		draw_string(font, curse_pos, line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, curse_size, Balance.get_color("look.curse_color"))
	var gift_line := get_gift_line()
	if not gift_line.is_empty():
		curse_pos.y -= Balance.get_float("hud.spells.curse_gap_px")
		draw_string_outline(font, curse_pos, gift_line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, curse_size, Balance.get_int("hud.spells.text_outline_px"), Balance.get_color("hud.spells.text_outline_color"))
		draw_string(font, curse_pos, gift_line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, curse_size, Balance.get_color("hud.favor.gift_color"))


## Ulti-Leiste mit Text rechts daneben: "Q  Bladestorm" (bereit) oder "Bladestorm 12s".
func _draw_ult_bar(rect: Rect2) -> void:
	var ready := _cooldowns.is_ready("ult")
	_draw_bar(rect, _ult_fill(), Balance.get_color("hud.ult_ready_color") if ready else Balance.get_color("hud.ult_cooldown_color"))
	var font := ThemeDB.fallback_font
	var font_size := Balance.get_int("hud.ult_font_size")
	var text_pos := Vector2(rect.end.x + Balance.get_float("hud.ult_label_gap_px"), rect.end.y)
	var color := Balance.get_color("hud.ult_ready_color") if ready else Balance.get_color("hud.rage.text_color")
	draw_string_outline(font, text_pos, _ult_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_int("hud.rage.text_outline_px"), Balance.get_color("hud.rage.text_outline_color"))
	draw_string(font, text_pos, _ult_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _ult_fill() -> float:
	return 1.0 - _cooldowns.fraction("ult") if _cooldowns != null else 1.0


func _ult_text() -> String:
	if _cooldowns == null or _player == null:
		return ""
	var ult_name := _player.sword.ult_name()
	if _cooldowns.is_ready("ult"):
		return Texts.t("ult_ready").format({"key": Sword.ult_key_name(), "name": ult_name})
	return Texts.t("ult_cooldown").format({"name": ult_name, "seconds": ceili(_cooldowns.time_left("ult"))})


func _rage_look() -> String:
	if _rage == null:
		return "ready"
	match _rage.state:
		Rage.State.ACTIVE:
			return "active"
		Rage.State.COOLDOWN:
			return "cooldown"
	return "ready"


func _rage_fill() -> float:
	if _rage == null:
		return 1.0
	match _rage.state:
		Rage.State.ACTIVE:
			return minf(1.0, _rage.time_left / _rage.get_duration()) # Blood Frenzy kann über die Dauer hinaus verlängern
		Rage.State.COOLDOWN:
			return 1.0 - _rage.time_left / _rage.get_cooldown()
	return 1.0


func _rage_text() -> String:
	match _rage_look():
		"active":
			return Texts.t("rage_active")
		"cooldown":
			return Texts.t("rage_cooldown").format({"seconds": ceili(_rage.time_left)})
	if _rage != null and _rage.can_activate():
		return Texts.t("rage_available").format({"key": Rage.key_name()})
	var percent := roundi((_rage.get_threshold() if _rage != null else 0.0) * 100.0)
	return Texts.t("rage_ready").format({"percent": percent})


## Leben unter der Schwelle, aber Rage klingt noch ab: Gefahr.
func _danger() -> bool:
	return _rage != null and _rage.state == Rage.State.COOLDOWN and _health.current <= _health.maximum * _rage.get_threshold()


func _draw_bar(rect: Rect2, fraction: float, color: Color) -> void:
	draw_rect(rect.grow(2.0), Color(0.05, 0.03, 0.03, 0.8))
	draw_rect(rect, _back_color)
	var filled := Rect2(rect.position, Vector2(rect.size.x * clampf(fraction, 0.0, 1.0), rect.size.y))
	draw_rect(filled, color)
	draw_rect(Rect2(filled.position, Vector2(filled.size.x, filled.size.y * 0.35)), Color(1.0, 1.0, 1.0, 0.16))
