extends Control
## Kurze Hinweise für neue Spieler, immer nur einer und erst, wenn er gerade passt. Hat man ihn einmal
## ausgeführt, kommt er nie wieder (gemerkt in Save.hints). In Tests aus (Settings.extras).

## Ein Hinweis steht höchstens SHOW_TIME Sekunden, kommt nach PAUSE Sekunden wieder, insgesamt SHOWS Mal.
const SHOW_TIME := 9.0
const PAUSE := 25.0
const SHOWS := 3
const ORDER: Array[String] = ["counter", "gift", "move", "attack", "parry", "rmb", "special", "tornado", "ult", "bellow", "giant", "champion", "favor", "spear", "archer"]

var _player: Player
var _enemies: EnemyManager
var _gifts: CrowdGifts
var _stats: RunStats
var _current := ""
var _alpha := 0.0
var _shown_for := 0.0
var _walked := 0.0
var _was_stunned := false # der Schrei des Riesen hat ihn schon einmal erwischt
var _last := Vector3.ZERO
var _counts := {}
var _shows := {} # Hinweis → so oft stand er schon ganz da
var _quiet_until := {} # Hinweis → bis zu dieser Spielzeit schweigt er


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # auch bei Pause, um sich dann zu verstecken
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(player: Player, enemies: EnemyManager, gifts: CrowdGifts, stats: RunStats) -> void:
	_player = player
	_enemies = enemies
	_gifts = gifts
	_stats = stats
	player.sword.acted.connect(_on_acted)
	player.sword.parried.connect(_done.bind("parry", 2))
	player.stunned_long.connect(func(_seconds: float) -> void: _was_stunned = true)
	gifts.picked_up.connect(_done.bind("gift", 1))


func _on_acted(kind: String) -> void:
	if kind.begins_with("special_"):
		_done("special", 2)
	match kind:
		"swing", "throw", "smash":
			_done("attack", 6)
		"dash", "leap":
			_done("rmb", 3)
		"ult":
			_done("ult", 1)
		"tornado":
			_done("tornado", 1)
		"execute":
			_done("giant", 1)
		"counter":
			_done("counter", 1)


## Nach "times" Mal gilt der Hinweis als gelernt.
func _done(hint: String, times: int) -> void:
	_counts[hint] = int(_counts.get(hint, 0)) + 1
	if _counts[hint] >= times and Settings.extras:
		Save.learn_hint(hint)


func _process(delta: float) -> void:
	if _player == null or not Settings.extras:
		return
	visible = not get_tree().paused # hinter Kartenwahl und Pausenmenü wären sie nur Durcheinander
	if not visible:
		return
	var here := _player.global_position
	_walked += minf(1.0, here.distance_to(_last))
	_last = here
	if _walked > 9.0 and not Save.hints.has("move"):
		Save.learn_hint("move")
	var next := _pick()
	if next == _current:
		_shown_for += delta
		# Reine Hinweise ohne Taste gelten nach ein paar Sekunden als gelesen.
		if _current in ["favor", "spear", "archer", "giant", "bellow", "champion"] and _shown_for > 7.0:
			Save.learn_hint(_current)
		elif not _current.is_empty() and _shown_for > SHOW_TIME:
			_shows[_current] = int(_shows.get(_current, 0)) + 1
			_quiet_until[_current] = _stats.time + PAUSE
			if _shows[_current] >= SHOWS:
				Save.learn_hint(_current)
			next = ""
	if next != _current and _alpha <= 0.0:
		_current = next
		_shown_for = 0.0
	_alpha = move_toward(_alpha, 1.0 if next == _current and not _current.is_empty() else 0.0, delta * 5.0)
	queue_redraw()


func _pick() -> String:
	if not _player.health.is_alive() or not _enemies_active():
		return ""
	for hint in ORDER:
		if not Save.hints.has(hint) and int(_shows.get(hint, 0)) < SHOWS and _stats.time >= float(_quiet_until.get(hint, 0.0)) and _fits(hint):
			return hint
	return ""


func _fits(hint: String) -> bool:
	match hint:
		"move":
			return _stats.time < 20.0
		"attack":
			return _stats.time > 2.0
		"parry":
			return _nearest() < 4.5 and _stats.time > 14.0
		"counter":
			return _player.sword.get_counter_time() > 0.0
		"rmb":
			return _stats.time > 24.0 and _player.cooldowns.is_ready("rmb") and _enemies.get_count() > 0
		"special":
			return not _player.sword.special.current().is_empty() and _player.cooldowns.is_ready("special") and _enemies.get_count() >= 3
		"ult":
			return _stats.time > 40.0 and _player.cooldowns.is_ready("ult") and _enemies.get_count() >= 4
		"tornado":
			return _stats.time > 30.0 and _player.cooldowns.is_ready("tornado") and _enemies.get_count() >= 6
		"bellow":
			return _was_stunned and _enemies.get_boss_index() >= 0 and not _player.is_stunned()
		"champion":
			return _enemies.has_type(EnemyManager.Type.CHAMPION)
		"giant":
			return _enemies.get_boss_index() >= 0
		"favor":
			return _player.favor.enabled and _player.favor.value < 45.0
		"gift":
			return _gifts.has_landed()
		"spear":
			return _enemies.has_type(EnemyManager.Type.SPEAR)
		"archer":
			return _enemies.has_type(EnemyManager.Type.ARCHER)
	return false


## Im leeren Kampfplatz (Menü, Sieg) keine Hinweise.
func _enemies_active() -> bool:
	return not get_tree().paused


func _nearest() -> float:
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	var best := INF
	for pos in _enemies.get_positions():
		best = minf(best, here.distance_to(pos))
	return best


func _draw() -> void:
	if _alpha <= 0.0 or _current.is_empty():
		return
	var font := ThemeDB.fallback_font
	var key := Texts.t("hint_%s_key" % _current)
	var text := Texts.t("hint_%s" % _current)
	if _current == "rmb":
		text = Texts.t("hint_rmb_" + Settings.weapon)
	var key_width := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var width := key_width + text_width + (34.0 if not key.is_empty() else 0.0)
	var left := (size.x - width) * 0.5
	var y := size.y * 0.8
	draw_rect(Rect2(left - 22.0, y - 32.0, width + 44.0, 48.0), Color(0.07, 0.04, 0.03, 0.72 * _alpha))
	draw_rect(Rect2(left - 22.0, y - 32.0, width + 44.0, 48.0), Color(0.75, 0.56, 0.28, 0.8 * _alpha), false, 1.5)
	if not key.is_empty():
		draw_rect(Rect2(left - 10.0, y - 24.0, key_width + 20.0, 32.0), Color(1.0, 0.81, 0.45, 0.95 * _alpha))
		draw_string(font, Vector2(left, y), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.12, 0.07, 0.04, _alpha))
	draw_string(font, Vector2(left + (key_width + 34.0 if not key.is_empty() else 0.0), y - 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.96, 0.92, 0.84, _alpha))
