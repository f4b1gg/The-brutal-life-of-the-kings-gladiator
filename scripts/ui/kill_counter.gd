extends Control
## Kill-Zähler oben in der Mitte (Fabi nach dem 2. M2-Test): Kills im laufenden Run.
## Kills kurz hintereinander (innerhalb burst_window, z. B. ein Cleave) zählen daneben als "+N".
## So sieht man, wie viele Gegner ein Schlag getötet hat. Test-Hilfe: Ob die Anzeige im fertigen
## Spiel bleibt, entscheidet der Playtest (KONZEPT §4 HUD).

var _total := 0
var _burst := 0
var _burst_timer := 0.0 # solange zählen neue Kills noch zum selben "+N"
var _show_timer := 0.0 # so lange bleibt "+N" noch sichtbar
var _label: Label
var _burst_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = _make_label(Balance.get_int("hud.kill_counter.font_size"), Balance.get_color("hud.kill_counter.color"))
	_burst_label = _make_label(Balance.get_int("hud.kill_counter.burst_font_size"), Balance.get_color("hud.kill_counter.burst_color"))
	_burst_label.visible = false
	_refresh()


func setup(enemies: EnemyManager) -> void:
	enemies.enemy_killed.connect(_on_enemy_killed)


## Neuer Run: wieder bei 0.
func reset() -> void:
	_total = 0
	_burst = 0
	_burst_timer = 0.0
	_show_timer = 0.0
	_refresh()


## Für Tests: {"total": Kills im Run, "burst": gerade angezeigtes "+N" (0 = keins)}
func get_state() -> Dictionary:
	return {"total": _total, "burst": _burst if _show_timer > 0.0 else 0}


func _on_enemy_killed(_type: int, _world_pos: Vector3) -> void:
	_total += 1
	if _burst_timer <= 0.0:
		_burst = 0
	_burst += 1
	_burst_timer = Balance.get_float("hud.kill_counter.burst_window")
	_show_timer = Balance.get_float("hud.kill_counter.burst_show_time")
	_refresh()


func _process(delta: float) -> void:
	_burst_timer = maxf(0.0, _burst_timer - delta)
	_show_timer = maxf(0.0, _show_timer - delta)
	_burst_label.visible = _show_timer > 0.0 and _burst > 0
	# Die letzten 0,3 s blendet "+N" aus.
	_burst_label.modulate.a = clampf(_show_timer / 0.3, 0.0, 1.0)
	var top := Balance.get_float("hud.kill_counter.top_px")
	var width := _label.get_minimum_size().x
	_label.position = Vector2((size.x - width) * 0.5, top)
	_burst_label.position = Vector2((size.x + width) * 0.5 + Balance.get_float("hud.kill_counter.burst_gap_px"), top + (_label.get_minimum_size().y - _burst_label.get_minimum_size().y) * 0.5)


func _refresh() -> void:
	_label.text = Texts.t("kill_counter").format({"kills": _total})
	_burst_label.text = Texts.t("kill_burst").format({"count": _burst})


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", Balance.get_int("hud.kill_counter.outline_px"))
	add_child(label)
	return label
