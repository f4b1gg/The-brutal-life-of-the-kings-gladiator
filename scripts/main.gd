extends Node3D
## Hauptszene: Arena, Spieler, Gegner, HUD (mit Kill-Zähler, Warnungen am Bildrand, Rage-Leiste und
## rotem Rage-Bildrand, Magier-Anzeige, Flüchen und lila Fluch-Bildrand), Warntöne, Pausenmenü
## (mit Test-Spielphasen) und Todesbildschirm. Flüche der Magier gehen an Player.curses.
## Fällt die Gunst des Publikums auf 0, schockt der König den Gladiator: Todesbildschirm mit eigenem Text.
## Verbindet die Teile beim Start, startet Runs neu und fängt die Maus ein,
## damit sie den Blick steuert (Esc gibt sie im Pausenmenü wieder frei).

@onready var _enemy_manager: EnemyManager = $EnemyManager
@onready var _player: Player = $Player
@onready var _death_screen = $DeathScreen


func _ready() -> void:
	_enemy_manager.setup(_player, $Arena)
	$EndlessSpawner.setup(_enemy_manager, $Arena)
	_player.setup_combat(_enemy_manager)
	_enemy_manager.set_combat(_player.sword, _player.camera_rig)
	$HUD/DebugStats.enemy_manager = _enemy_manager
	$HUD/StatusBars.setup(_player.health, _player.stamina, _player.rage, _player.curses, _player.favor)
	$HUD/RageVignette.setup(_player.rage)
	$HUD/CurseVignette.setup(_player.curses)
	$HUD/MageStatus.setup(_enemy_manager)
	$HUD/FavorBar.setup(_player.favor)
	$HUD/CombatIndicator.setup(_player.sword)
	$HUD/KillCounter.setup(_enemy_manager)
	$HUD/ThreatIndicator.setup(_enemy_manager, _player.camera_rig)
	$AttackWarningSounds.setup(_enemy_manager)
	_enemy_manager.player_hit.connect(func(damage: float, from_type: int, _from: Vector3) -> void: _player.health.take_damage(damage, from_type))
	_enemy_manager.player_cursed.connect(func(kind: int, _from: Vector3) -> void: _player.curses.apply(kind))
	_player.health.died.connect(_death_screen.open)
	_player.favor.emptied.connect(func() -> void: _death_screen.open(Texts.t("death_favor_title")))
	_death_screen.restart_requested.connect(start_run)
	# Neue Test-Spielphase im Pausenmenü: frischer Run mit den Werten dieser Phase.
	Settings.phase_changed.connect(start_run)
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Neuer Run: Gegner weg, Spieler zurück zum Start mit vollen Werten.
func start_run() -> void:
	_death_screen.close()
	_enemy_manager.clear()
	$EndlessSpawner.reset()
	_player.reset_for_run()
	$HUD/KillCounter.reset()
	$HUD/ThreatIndicator.clear()
	get_tree().paused = false
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	# Nach Alt+Tab: Ein Klick ins Fenster holt die Maus zurück.
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
