extends Label
## Debug-Anzeige auf F4 (KONZEPT §5): Bildrate, Gegnerzahl und Rechenzeit der Physik pro Takt.

var enemy_manager: EnemyManager

var _refresh_interval: float
var _timer := 0.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh_interval = Balance.get_float("debug.stats_refresh_interval")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_stats"):
		visible = not visible
		_timer = 0.0
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = _refresh_interval
	var recruits := 0
	var shields := 0
	var spears := 0
	var mages := 0
	var archers := 0
	if enemy_manager != null:
		recruits = enemy_manager.get_count(EnemyManager.Type.RECRUIT)
		mages = enemy_manager.get_count(EnemyManager.Type.MAGE)
		shields = enemy_manager.get_count(EnemyManager.Type.SHIELD)
		spears = enemy_manager.get_count(EnemyManager.Type.SPEAR)
		archers = enemy_manager.get_count(EnemyManager.Type.ARCHER)
	text = Texts.t("debug_stats").format({
		"fps": roundi(Engine.get_frames_per_second()),
		"enemies": recruits + shields + spears + mages + archers,
		"recruits": recruits,
		"shields": shields,
		"spears": spears,
		"mages": mages,
		"archers": archers,
		"physics": "%.2f" % (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0),
	})
