class_name AbilityBar
extends Control
## Fähigkeiten-Leiste unten in der Mitte (Fabi 2026-12-28: In zwei ganzen Runs wurde die Ulti kein
## einziges Mal benutzt, also sah man sie nicht). Vier Felder: Rechtsklick, Tornado (F), Ulti (Q), Rage (E).
## Jedes Feld zeigt Bild, Taste und beim Abklingen die Sekunden, der Schatten läuft wie eine Uhr ab. Wird
## etwas bereit, blitzt das Feld und es klingt kurz.
## Dazu ein großer Hinweis unter dem Fadenkreuz, wenn eine starke Fähigkeit schon eine Weile bereit ist
## und genug Gegner da sind ("[Q] BLADESTORM").

const SLOTS: Array[String] = ["rmb", "tornado", "ult", "rage"]
const SIZE := 62.0
const GAP := 12.0
const BOTTOM := 40.0
const COLORS := {"rmb": Color("#e9dcc0"), "tornado": Color("#9fe0d0"), "ult": Color("#ffc84a"), "rage": Color("#ff5a3c")}

var _player: Player
var _enemies: EnemyManager
var _was_ready := {}
var _flash := {}
var _idle := {} # so lange ist die Fähigkeit schon bereit und unbenutzt
var _prompt := ""
var _prompt_alpha := 0.0
var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(player: Player, enemies: EnemyManager) -> void:
	_player = player
	_enemies = enemies
	reset()


func reset() -> void:
	for slot in SLOTS:
		_was_ready[slot] = true
		_flash[slot] = 0.0
		_idle[slot] = 0.0
	_prompt = ""


## Für Tests: {"ready", "seconds" (Restzeit), "key", "active"} eines Felds.
func get_slot(slot: String) -> Dictionary:
	return {"ready": _is_ready(slot), "seconds": _seconds(slot), "key": key_of(slot), "active": _is_active(slot)}


## Für Tests: der große Hinweis ("" = keiner, sonst "ult" oder "tornado").
func get_prompt() -> String:
	return _prompt


static func key_of(slot: String) -> String:
	match slot:
		"tornado":
			return Tornado.key_name()
		"ult":
			return Sword.ult_key_name()
		"rage":
			return Rage.key_name()
	return "RMB"


func _process(delta: float) -> void:
	if _player == null:
		return
	_pulse += delta
	for slot in SLOTS:
		var ready := _is_ready(slot)
		if ready and not _was_ready[slot]:
			_flash[slot] = 1.0
			if slot != "rmb":
				Sfx.play("ready", 0.0, {"tornado": 1.0, "ult": 1.2, "rage": 0.8}[slot])
		_was_ready[slot] = ready
		_flash[slot] = maxf(0.0, _flash[slot] - delta * 2.2)
		_idle[slot] = _idle[slot] + delta if ready else 0.0
	_prompt = _pick_prompt()
	_prompt_alpha = move_toward(_prompt_alpha, 0.0 if _prompt.is_empty() else 1.0, delta * 5.0)
	queue_redraw()


## Nur, wenn es sich gerade lohnt: genug Gegner in Reichweite und schon eine Weile ungenutzt.
func _pick_prompt() -> String:
	if not _player.health.is_alive() or _enemies.get_boss_index() >= 0:
		return ""
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	if _idle["ult"] > 5.0 and _near(here, 8.0) >= 8:
		return "ult"
	if _idle["tornado"] > 6.0 and _near(here, 13.0) >= 10:
		return "tornado"
	return ""


func _near(here: Vector2, radius: float) -> int:
	var count := 0
	for pos in _enemies.get_positions():
		if pos.distance_squared_to(here) < radius * radius:
			count += 1
	return count


func _is_active(slot: String) -> bool:
	match slot:
		"rage":
			return _player.rage.is_active()
		"tornado":
			return _player.sword.tornado.active
		"ult":
			return _player.sword.get_state() == Sword.State.ULTING
	return false


func _is_ready(slot: String) -> bool:
	return _player.rage.can_activate() if slot == "rage" else _player.cooldowns.is_ready(slot)


func _seconds(slot: String) -> float:
	if slot == "rage":
		return _player.rage.time_left if _player.rage.state != Rage.State.READY else 0.0
	return _player.cooldowns.time_left(slot)


## Anteil, der noch fehlt (1 = gerade benutzt).
func _missing(slot: String) -> float:
	if slot != "rage":
		return _player.cooldowns.fraction(slot)
	match _player.rage.state:
		Rage.State.ACTIVE:
			return 1.0 - clampf(_player.rage.time_left / _player.rage.get_duration(), 0.0, 1.0)
		Rage.State.COOLDOWN:
			return clampf(_player.rage.time_left / _player.rage.get_cooldown(), 0.0, 1.0)
	return 0.0


func _draw() -> void:
	if _player == null:
		return
	var width := SLOTS.size() * SIZE + (SLOTS.size() - 1) * GAP
	var left := (size.x - width) * 0.5
	for k in SLOTS.size():
		_draw_slot(SLOTS[k], Rect2(left + k * (SIZE + GAP), size.y - BOTTOM - SIZE, SIZE, SIZE))
	if _prompt_alpha > 0.0:
		_draw_prompt()


func _draw_slot(slot: String, rect: Rect2) -> void:
	var ready := _is_ready(slot)
	var active := _is_active(slot)
	var color: Color = COLORS[slot]
	var flash: float = _flash[slot]
	if flash > 0.0:
		rect = rect.grow(7.0 * flash)
	draw_rect(rect.grow(3.0), Color(0.04, 0.025, 0.02, 0.82))
	draw_rect(rect, Color(0.17, 0.11, 0.08, 0.92) if not active else color.darkened(0.55))
	_draw_icon(slot, rect.get_center(), rect.size.x * 0.5, color if ready or active else color.darkened(0.45).lerp(Color.GRAY, 0.3))
	var missing := _missing(slot)
	if missing > 0.0 and not active:
		_draw_clock(rect, missing)
	if active:
		draw_rect(Rect2(rect.position.x, rect.end.y - 5.0, rect.size.x * (1.0 - missing), 5.0), color)
	var frame := color if ready else Color(0.45, 0.36, 0.26)
	if ready and slot != "rmb":
		frame = color.lerp(Color.WHITE, 0.25 + 0.25 * sin(_pulse * 5.0))
	draw_rect(rect, frame, false, 3.0 if ready else 2.0)
	if flash > 0.0:
		draw_rect(rect, Color(1.0, 1.0, 1.0, flash * 0.6))
	var font := ThemeDB.fallback_font
	if missing > 0.0 and not active:
		var seconds := _seconds(slot)
		_text(font, rect.get_center() + Vector2(0.0, 9.0), str(ceili(seconds)) if seconds > 1.0 else "%.1f" % seconds, 25, Color.WHITE)
	_text(font, Vector2(rect.get_center().x, rect.end.y + 23.0), key_of(slot), 22, Color.WHITE if ready else Color(0.72, 0.68, 0.6))


func _text(font: Font, center: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := center - Vector2(width * 0.5, 0.0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0.0, 0.0, 0.0, color.a))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Schatten, der wie ein Uhrzeiger abläuft (im Quadrat).
func _draw_clock(rect: Rect2, missing: float) -> void:
	var center := rect.get_center()
	var half := rect.size.x * 0.5
	var points := PackedVector2Array([center])
	var steps := maxi(2, int(ceilf(40.0 * missing)))
	for s in steps + 1:
		var angle := -PI * 0.5 + TAU * (1.0 - missing) + TAU * missing * s / steps
		var dir := Vector2.from_angle(angle)
		points.append(center + dir * (half / maxf(absf(dir.x), absf(dir.y))))
	if missing > 0.004:
		draw_colored_polygon(points, Color(0.0, 0.0, 0.0, 0.62))


func _draw_icon(slot: String, c: Vector2, r: float, color: Color) -> void:
	match slot:
		"tornado":
			for k in 5:
				var y := lerpf(0.62, -0.62, k / 4.0) * r
				var w := lerpf(0.14, 0.72, k / 4.0) * r
				draw_line(c + Vector2(-w + 0.1 * r * sin(k * 2.0), y), c + Vector2(w + 0.1 * r * sin(k * 2.0), y - 0.06 * r), color, 5.0, true)
		"ult":
			var points := PackedVector2Array()
			for k in 16:
				points.append(c + Vector2.from_angle(TAU * k / 16.0 - PI * 0.5) * r * (0.78 if k % 2 == 0 else 0.34))
			draw_colored_polygon(points, color)
		"rage":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -0.75) * r, c + Vector2(0.3, -0.2) * r, c + Vector2(0.52, 0.05) * r, c + Vector2(0.46, 0.48) * r, c + Vector2(0.0, 0.74) * r, c + Vector2(-0.46, 0.48) * r, c + Vector2(-0.5, 0.0) * r, c + Vector2(-0.22, -0.12) * r]), color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0.02, -0.02) * r, c + Vector2(0.24, 0.4) * r, c + Vector2(0.0, 0.66) * r, c + Vector2(-0.24, 0.4) * r]), color.lightened(0.5))
		_:
			match _player.sword.weapon:
				"schild":
					draw_circle(c, r * 0.64, color, false, 6.0, true)
					draw_circle(c, r * 0.24, color, true, -1.0, true)
				"hammer":
					draw_colored_polygon(PackedVector2Array([c + Vector2(-0.24, -0.72) * r, c + Vector2(0.24, -0.72) * r, c + Vector2(0.24, 0.0) * r, c + Vector2(0.56, 0.0) * r, c + Vector2(0.0, 0.56) * r, c + Vector2(-0.56, 0.0) * r, c + Vector2(-0.24, 0.0) * r]), color)
					draw_line(c + Vector2(-0.7, 0.7) * r, c + Vector2(0.7, 0.7) * r, color, 5.0, true)
				_:
					draw_line(c + Vector2(-0.6, 0.6) * r, c + Vector2(0.3, -0.3) * r, color, 6.0, true)
					draw_colored_polygon(PackedVector2Array([c + Vector2(0.72, -0.72) * r, c + Vector2(0.5, 0.06) * r, c + Vector2(-0.06, -0.5) * r]), color)


func _draw_prompt() -> void:
	var slot := _prompt if not _prompt.is_empty() else "ult"
	var label := _player.sword.ult_name() if slot == "ult" else Texts.t("tornado_name")
	var text := "[%s]  %s" % [key_of(slot), label.to_upper()]
	var color: Color = COLORS[slot]
	color.a = _prompt_alpha * (0.75 + 0.25 * sin(_pulse * 9.0))
	_text(ThemeDB.fallback_font, Vector2(size.x * 0.5, size.y * 0.6), text, 38 + roundi(2.0 * sin(_pulse * 9.0)), color)
