extends Node3D
## Hauptszene: Arena, Spieler, Gegner, HUD (mit Kill-Zähler, Warnungen am Bildrand, Rage-Leiste und
## rotem Rage-Bildrand, Magier-Anzeige, Flüchen und lila Fluch-Bildrand), Warntöne, Pausenmenü
## (mit Test-Spielphasen) und Todesbildschirm. Flüche der Magier gehen an Player.curses.
## Fällt die Gunst des Publikums auf 0, schockt der König den Gladiator: Todesbildschirm mit eigenem Text.
## Gegner kommen in Wellen (WaveSpawner, M4). Jede neue Welle gibt der Gunst wieder Schonzeit.
## Ein Speer-Ansturm wirft den Spieler zurück (player_knocked → Player.knock_back).
## Level-ups (M5): Tote Gegner lassen XP-Kugeln fallen (XpOrbs), die XP-Leiste steht unten am Rand,
## bei jedem Level-up pausiert die Kartenwahl (LevelUpScreen) das Spiel.
## Waffenwahl (2026-12-08): Vor jedem Run (Spielstart, Neustart, neue Test-Phase) wählt man Schwert,
## Rundschild oder Kettenmesser (WeaponSelect). In Tests bleibt die Wahl zu, dort rüstet der Test selbst aus.
## Geschenke des Publikums (M6): CrowdGifts wirft sie in die Arena, sobald die Gunst voll überladen ist.
## Verbindet die Teile beim Start, startet Runs neu und fängt die Maus ein,
## damit sie den Blick steuert (Esc gibt sie im Pausenmenü wieder frei).

@onready var _enemy_manager: EnemyManager = $EnemyManager
@onready var _player: Player = $Player
@onready var _death_screen = $DeathScreen


func _ready() -> void:
	_enemy_manager.setup(_player, $Arena)
	$DayCycle.setup($Sun, $WorldEnvironment.environment, $Arena.colosseum)
	$WaveSpawner.setup(_enemy_manager, $Arena)
	$XpOrbs.setup(_enemy_manager, _player)
	$CrowdGifts.setup(_player, $Arena)
	$EndlessSpawner.setup(_enemy_manager, $Arena)
	$BossFight.setup(_enemy_manager, $WaveSpawner, $Arena)
	$HUD/BossBar.setup(_enemy_manager)
	$BossFight.started.connect(func() -> void: Sfx.play("horn_boss"))
	_player.setup_combat(_enemy_manager)
	_enemy_manager.set_combat(_player.sword, _player.camera_rig)
	$HUD/DebugStats.enemy_manager = _enemy_manager
	$HUD/StatusBars.setup(_player.health, _player.cooldowns, _player.rage, _player.curses, _player.favor, _player)
	$HUD/RageVignette.setup(_player.rage)
	$HUD/RagePrompt.setup(_player.rage)
	$HUD/HurtVignette.setup(_player.health)
	$CombatFx.setup(_player, _enemy_manager, $Arena.colosseum)
	$GameAudio.setup(_player, _enemy_manager, $Arena.colosseum, $WaveSpawner, $XpOrbs, $CrowdGifts)
	$HUD/CurseVignette.setup(_player.curses)
	$HUD/MageStatus.setup(_enemy_manager)
	$HUD/FavorBar.setup(_player.favor)
	$HUD/WaveDisplay.setup($WaveSpawner)
	$HUD/XpBar.setup(_player.experience)
	$LevelUpScreen.setup(_player.experience, _player.upgrades)
	$WeaponSelect.setup(_player)
	_player.equip(Settings.weapon)
	$HUD/CombatIndicator.setup(_player.sword)
	$HUD/KillCounter.setup(_enemy_manager)
	$HUD/ThreatIndicator.setup(_enemy_manager, _player.camera_rig, $CrowdGifts)
	$AttackWarningSounds.setup(_enemy_manager)
	_enemy_manager.player_hit.connect(func(damage: float, from_type: int, _from: Vector3) -> void: _player.health.take_damage(damage, from_type))
	_enemy_manager.player_cursed.connect(func(kind: int, _from: Vector3) -> void: _player.curses.apply(kind))
	_enemy_manager.player_knocked.connect(_player.knock_back)
	$WaveSpawner.wave_started.connect(_on_wave_started)
	_player.health.died.connect(_death_screen.open)
	_player.favor.emptied.connect(func() -> void: _death_screen.open(Texts.t("death_favor_title")))
	_death_screen.restart_requested.connect(start_run)
	# Neue Test-Spielphase im Pausenmenü: frischer Run mit den Werten dieser Phase.
	Settings.phase_changed.connect(start_run)
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		$WeaponSelect.open()


## Neuer Run: Gegner weg, Spieler zurück zum Start mit vollen Werten.
func start_run() -> void:
	_death_screen.close()
	_enemy_manager.clear()
	$WaveSpawner.reset()
	$BossFight.reset()
	$EndlessSpawner.reset()
	$XpOrbs.clear()
	$LevelUpScreen.reset()
	_player.reset_for_run()
	$CrowdGifts.clear() # nach dem Zurücksetzen, sonst zählt der Sprung zum Start als Weg zum Geschenk
	$HUD/KillCounter.reset()
	$CombatFx.clear()
	$GameAudio.reset()
	$HUD/WaveDisplay.reset()
	$HUD/ThreatIndicator.clear()
	# Test-Phase Mid/Late: so viele Kartenwahlen, wie man bis dahin ungefähr gehabt hätte.
	if $XpOrbs.enabled:
		_player.experience.grant_level_ups(Balance.get_int("phases.%s.start_level_ups" % Settings.start_phase))
	get_tree().paused = false
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		# Waffenwahl pausiert gleich wieder. Die Start-Kartenwahlen der Test-Phase warten, bis gewählt ist.
		$WeaponSelect.open()


## Neue Welle: Schonzeit für die Gunst, der Tag schreitet voran, der König wird unruhiger.
func _on_wave_started(number: int) -> void:
	_player.favor.start_grace()
	var progress := float(number - 1) / maxf(1.0, $WaveSpawner.get_wave_count())
	if number == $WaveSpawner.first_wave_of_phase(Settings.start_phase):
		$DayCycle.jump_to(progress)
	else:
		$DayCycle.move_to(progress)
	var king: King = $Arena.colosseum.king
	king.mood = King.Mood.PLEASED if number <= 2 else (King.Mood.NERVOUS if number <= 6 else King.Mood.FURIOUS)
	$Arena.colosseum.cheer(0.5)


func _unhandled_input(event: InputEvent) -> void:
	# Nach Alt+Tab: Ein Klick ins Fenster holt die Maus zurück.
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
