extends Node3D
## Hauptszene: Arena, Spieler, Gegner, HUD und Pausenmenü.
## Verbindet die Teile beim Start und fängt die Maus ein, damit sie den Blick steuert
## (Esc gibt sie im Pausenmenü wieder frei).

@onready var _enemy_manager: EnemyManager = $EnemyManager


func _ready() -> void:
	_enemy_manager.setup($Player, $Arena)
	$EndlessSpawner.setup(_enemy_manager, $Arena)
	$HUD/DebugStats.enemy_manager = _enemy_manager
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	# Nach Alt+Tab: Ein Klick ins Fenster holt die Maus zurück.
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
