extends Control
## Wucht im Bild (Fabi 2026-12-28: "Es muss sich anfühlen, als wäre man der MC"): Tempo-Linien beim Dash
## und Sprung, ein kurzer goldener Schein am Rand bei Parade und Konter, und große Rufe wie
## "COUNTER x7". Nur Optik. Zahlen stehen hier, weil sie keine Spielwerte sind.

const LINES := 34

var _sword: Sword
var _player: Player
var _dizzy := 0.0 # so lange noch betäubt (Schrei des Riesen)
var _speed := 0.0 # 1 = volle Tempo-Linien, klingt ab
var _glow := 0.0
var _glow_color := Color(1.0, 0.75, 0.3)
var _call := ""
var _call_color := Color.WHITE
var _call_left := 0.0
var _call_time := 1.0
var _call_size := 54
var _seed := 0
var _shuffle := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(player: Player, enemies: EnemyManager) -> void:
	_sword = player.sword
	_player = player
	player.stunned_long.connect(_on_stunned)
	player.sword.acted.connect(_on_acted)
	player.sword.countered.connect(_on_countered)
	enemies.attack_parried.connect(func(_pos: Vector3) -> void: glow(Color(1.0, 0.76, 0.3), 1.0))
	enemies.arrow_reflected.connect(func(_pos: Vector3) -> void: shout(Texts.t("callout_reflect"), Color("#ffd36b"), 0.8, 40))
	enemies.boss_event.connect(_on_boss_event)
	player.rage.started.connect(func() -> void: glow(Color(1.0, 0.2, 0.1), 1.3))
	player.kill_powers.defied.connect(func() -> void:
		shout(Texts.t("callout_defied"), Color("#fff0c8"), 1.6, 64)
		glow(Color(1.0, 0.9, 0.6), 1.5))


func clear() -> void:
	_call_left = 0.0
	_glow = 0.0
	_speed = 0.0
	_dizzy = 0.0
	queue_redraw()


## Für Tests: der Ruf, der gerade zu sehen ist ("" = keiner).
func get_shout() -> String:
	return _call if _call_left > 0.0 else ""


func shout(text: String, color: Color, seconds: float, font_size: int) -> void:
	_call = text
	_call_color = color
	_call_left = seconds
	_call_time = seconds
	_call_size = font_size


func glow(color: Color, strength: float) -> void:
	_glow_color = color
	_glow = maxf(_glow, strength)


## Lange betäubt: großer Ruf, und wer Rage bereit hat, sieht sofort, wie er herauskommt.
func _on_stunned(seconds: float) -> void:
	_dizzy = seconds
	var text := Texts.t("callout_stunned")
	if _player.rage.can_activate():
		text += "   " + Texts.t("callout_stunned_rage").format({"key": Rage.key_name()})
	shout(text, Color("#ff6a4a"), seconds, 58)
	glow(Color(1.0, 0.25, 0.12), 1.4)


func _on_acted(kind: String) -> void:
	match kind:
		"dash", "leap", "blink":
			_speed = 1.0
		"special_shield_surf":
			_speed = 1.3
		"cuts_open", "phantom_strike", "halo_burst":
			_speed = 0.7
			glow(Color(0.75, 0.88, 1.0), 1.1)
		"nova":
			glow(Color(1.0, 0.82, 0.45), 1.3)
		"legion":
			glow(Color(0.45, 0.7, 1.0), 0.6)
		"tornado":
			_speed = 0.5
		"counter_hit":
			_speed = 0.8
			glow(Color(1.0, 0.72, 0.25), 1.2)
		"storm_call", "storm_end", "thunder_land":
			glow(Color(0.75, 0.65, 1.0), 1.3)


func _on_boss_event(kind: String, _pos: Vector3) -> void:
	match kind:
		"break":
			shout(Texts.t("callout_break"), Color("#ffd36b"), 1.6, 64)
			glow(Color(1.0, 0.76, 0.3), 1.4)
		"execute":
			shout(Texts.t("callout_execute"), Color("#ff5a3a"), 1.4, 72)
			glow(Color(1.0, 0.3, 0.1), 1.4)
		"rock_back":
			shout(Texts.t("callout_rock_back"), Color("#ffd36b"), 0.9, 42)


func _on_countered(kills: int) -> void:
	if kills <= 0:
		return
	var text := Texts.t("callout_counter") if kills == 1 else Texts.t("callout_counter_kills").format({"kills": kills})
	shout(text, Color("#ffd36b") if kills < 6 else Color("#ff8a3a"), 1.1, 46 + mini(kills, 14) * 2)


func _process(delta: float) -> void:
	if _sword != null and _sword.special.surfing:
		_speed = maxf(_speed, 0.75)
	if _dizzy > 0.0:
		_dizzy -= delta
		if not _player.is_stunned(): # Rage hat ihn befreit
			_dizzy = 0.0
			_call_left = minf(_call_left, 0.15)
		else:
			_glow = maxf(_glow, 0.55 + 0.25 * sin(Time.get_ticks_msec() * 0.012))
	if _speed <= 0.0 and _glow <= 0.0 and _call_left <= 0.0:
		return
	_speed = maxf(0.0, _speed - delta * 3.4)
	_glow = maxf(0.0, _glow - delta * 3.6)
	_call_left = maxf(0.0, _call_left - delta)
	_shuffle -= delta
	if _shuffle <= 0.0:
		_shuffle = 0.035
		_seed += 1
	queue_redraw()


func _draw() -> void:
	if _speed > 0.0:
		_draw_speed_lines()
	if _glow > 0.0:
		_draw_edge_glow()
	if _call_left > 0.0:
		_draw_shout()


func _draw_speed_lines() -> void:
	var center := size * 0.5
	var random := RandomNumberGenerator.new()
	random.seed = _seed * 7919
	var outer := size.length() * 0.55
	for k in LINES:
		var angle := random.randf() * TAU
		var dir := Vector2.from_angle(angle)
		var inner := outer * random.randf_range(0.55, 0.82)
		var width := random.randf_range(2.0, 7.0)
		var side := dir.orthogonal() * width
		var color := Color(1.0, 0.97, 0.9, 0.32 * _speed * random.randf_range(0.4, 1.0))
		draw_polygon(PackedVector2Array([center + dir * inner, center + dir * outer + side, center + dir * outer - side]), PackedColorArray([Color(color, 0.0), color, color]))


## Heller Rand, zur Mitte hin durchsichtig.
func _draw_edge_glow() -> void:
	var a := Color(_glow_color, minf(0.4, 0.3 * _glow))
	var none := Color(_glow_color, 0.0)
	var deep := Vector2(size.x * 0.2, size.y * 0.26)
	var w := size.x
	var h := size.y
	for quad: Array in [
		[Vector2(0, 0), Vector2(w, 0), Vector2(w - deep.x, deep.y), Vector2(deep.x, deep.y)],
		[Vector2(0, h), Vector2(w, h), Vector2(w - deep.x, h - deep.y), Vector2(deep.x, h - deep.y)],
		[Vector2(0, 0), Vector2(0, h), Vector2(deep.x, h - deep.y), Vector2(deep.x, deep.y)],
		[Vector2(w, 0), Vector2(w, h), Vector2(w - deep.x, h - deep.y), Vector2(w - deep.x, deep.y)],
	]:
		draw_polygon(PackedVector2Array(quad), PackedColorArray([a, a, none, none]))


func _draw_shout() -> void:
	var font := ThemeDB.fallback_font
	var age := _call_time - _call_left
	# Springt groß ins Bild und setzt sich.
	var punch := 1.0 + 0.7 * exp(-age * 14.0)
	var font_size := roundi(_call_size * punch)
	var alpha := clampf(_call_left / 0.3, 0.0, 1.0)
	var width := font.get_string_size(_call, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(size.x * 0.5 - width * 0.5, size.y * 0.4)
	draw_string_outline(font, pos, _call, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 14, Color(0.0, 0.0, 0.0, alpha))
	draw_string(font, pos, _call, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(_call_color, alpha))
