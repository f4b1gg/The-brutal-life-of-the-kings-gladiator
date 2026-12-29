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
## Rundschild oder Kriegshammer (WeaponSelect). In Tests bleibt die Wahl zu, dort rüstet der Test selbst aus.
## Geschenke des Publikums (M6): CrowdGifts wirft sie in die Arena, sobald die Gunst voll überladen ist.
## Hauptmenü (MainMenu) beim Start und nach "Main Menu" im Pausenmenü oder am Run-Ende. Jeder Run wird
## mitgezählt (RunStats), am Ende entstehen Narbe, Bestwerte und Run-Log (Save). Nach der letzten Welle
## kommt der Riese (BossFight), fällt er, ist der Run gewonnen.
## Verbindet die Teile beim Start, startet Runs neu und fängt die Maus ein,
## damit sie den Blick steuert (Esc gibt sie im Pausenmenü wieder frei).

@onready var _enemy_manager: EnemyManager = $EnemyManager
@onready var _player: Player = $Player
@onready var _death_screen = $DeathScreen

## Endlos-Modus (Knopf im Hauptmenü).
var endless := EndlessMode.new()
## Fähigkeiten des Spielers unten rechts.
var skill_bar := SkillBar.new()

var _run_over := false
var _run_number := 0 # damit ein alter Todessturz keinen neuen Run beendet
var _was_invulnerable := false
var _favor_was_on := true


func _ready() -> void:
	_enemy_manager.setup(_player, $Arena)
	$DayCycle.setup($Sun, $WorldEnvironment.environment, $Arena.colosseum)
	$WaveSpawner.setup(_enemy_manager, $Arena)
	$XpOrbs.setup(_enemy_manager, _player)
	$CrowdGifts.setup(_player, $Arena)
	$EndlessSpawner.setup(_enemy_manager, $Arena)
	endless.name = "EndlessMode"
	add_child(endless)
	endless.setup(_enemy_manager, _player, $Arena)
	endless.surged.connect(_on_surge)
	$BossFight.setup(_enemy_manager, $WaveSpawner, $Arena)
	$HUD/BossBar.setup(_enemy_manager)
	$BossFight.started.connect(func() -> void: Sfx.play("horn_boss"))
	_player.setup_combat(_enemy_manager)
	_enemy_manager.set_combat(_player.sword, _player.camera_rig)
	$HUD/DebugStats.enemy_manager = _enemy_manager
	$HUD/StatusBars.setup(_player.health, _player.cooldowns, _player.rage, _player.curses, _player.favor, _player)
	$HUD/AbilityBar.setup(_player, _enemy_manager)
	skill_bar.name = "SkillBar"
	$HUD.add_child(skill_bar)
	skill_bar.setup(_player)
	$PauseMenu.setup(_player.upgrades)
	$HUD/RageVignette.setup(_player.rage)
	$HUD/RagePrompt.setup(_player.rage)
	$HUD/HurtVignette.setup(_player.health)
	$CombatFx.setup(_player, _enemy_manager, $Arena.colosseum)
	$CombatFx.darkened.connect(func(amount: float) -> void: $DayCycle.gloom_goal = amount)
	$GameAudio.setup(_player, _enemy_manager, $Arena.colosseum, $WaveSpawner, $XpOrbs, $CrowdGifts)
	$HUD/CurseVignette.setup(_player.curses)
	$HUD/MageStatus.setup(_enemy_manager)
	$HUD/FavorBar.setup(_player.favor)
	$HUD/WaveDisplay.setup($WaveSpawner, endless)
	$HUD/XpBar.setup(_player.experience)
	$LevelUpScreen.setup(_player.experience, _player.upgrades)
	$WeaponSelect.setup(_player)
	_player.equip(Settings.weapon)
	$HUD/CombatIndicator.setup(_player.sword)
	$HUD/KillCounter.setup(_enemy_manager)
	$HUD/ThreatIndicator.setup(_enemy_manager, _player.camera_rig, $CrowdGifts)
	$AttackWarningSounds.setup(_enemy_manager)
	# RunStats zählt vor dem Schaden mit, sonst kennt der Todesbildschirm den letzten Treffer nicht.
	$RunStats.setup(_player, _enemy_manager, $WaveSpawner, $CrowdGifts)
	$RunStats.endless = endless
	# Narben härten gegen genau diesen Gegnertyp ab (Save.damage_factor).
	_enemy_manager.player_hit.connect(func(damage: float, from_type: int, _from: Vector3) -> void:
		var armor := Balance.get_float("shield.damage_taken") if _player.sword.weapon == "schild" else 1.0
		_player.health.take_damage(damage * armor * Save.damage_factor(XpOrbs.TYPE_KEYS.get(from_type, "")), from_type))
	_enemy_manager.player_cursed.connect(func(kind: int, _from: Vector3) -> void: _player.curses.apply(kind))
	_enemy_manager.player_knocked.connect(_player.knock_back)
	$WaveSpawner.wave_started.connect(_on_wave_started)
	$HUD/StreakDisplay.setup(_player.streak)
	$HUD/ImpactOverlay.setup(_player, _enemy_manager)
	$HUD/Hints.setup(_player, _enemy_manager, $CrowdGifts, $RunStats)
	_player.streak.tier_reached.connect(func(tier: int) -> void: $Arena.colosseum.cheer(0.15 + 0.15 * tier))
	_enemy_manager.player_hit.connect(func(_damage: float, _type: int, _from: Vector3) -> void: _check_near_death())
	_player.health.died.connect(func() -> void: _finish_run($RunStats.last_hit, ""))
	_player.favor.emptied.connect(func() -> void: _finish_run("favor", Texts.t("death_favor_title")))
	$BossFight.won.connect(func() -> void: _finish_run("victory", Texts.t("victory_title")))
	_death_screen.restart_requested.connect(start_run)
	_death_screen.menu_requested.connect(open_menu)
	var hud_parts: Array[Node] = [$HUD, _player.sword]
	$MainMenu.setup(hud_parts)
	$MainMenu.fight_requested.connect(func() -> void:
		Settings.mode = "arena"
		start_run())
	$MainMenu.endless_requested.connect(start_endless)
	# Endlos-Modus: Erst die Waffe wählen, dann gibt es die passenden Karten.
	$WeaponSelect.weapon_chosen.connect(func(_id: String) -> void:
		if Settings.mode == "endless":
			endless.begin())
	# Bei der Waffenwahl stören Leben, Fähigkeiten und Hinweise im Hintergrund nur.
	$WeaponSelect.visibility_changed.connect(func() -> void: $HUD.visible = not $WeaponSelect.visible)
	$MainMenu.settings_requested.connect($PauseMenu.open.bind(true))
	$PauseMenu.menu_requested.connect(open_menu)
	# Neue Test-Spielphase im Pausenmenü: frischer Run mit den Werten dieser Phase.
	Settings.phase_changed.connect(start_run)
	if not Settings.autotest:
		Settings.apply_window(false)
		open_menu()


## Hauptmenü: Der laufende Run wird verworfen, die Arena ist leer.
func open_menu() -> void:
	_reset_run()
	$DayCycle.jump_to(0.84)
	$MainMenu.open()


## Neuer Run: Gegner weg, Spieler zurück zum Start mit vollen Werten.
func start_run() -> void:
	_reset_run()
	# Test-Phase Mid/Late: so viele Kartenwahlen, wie man bis dahin ungefähr gehabt hätte.
	if $XpOrbs.enabled and Settings.mode == "arena":
		_player.experience.grant_level_ups(Balance.get_int("phases.%s.start_level_ups" % Settings.start_phase))
	get_tree().paused = false
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		# Waffenwahl pausiert gleich wieder. Die Start-Kartenwahlen der Test-Phase warten, bis gewählt ist.
		$WeaponSelect.open()


## Endlos-Modus (Fabi 2026-12-28): Gegner ohne Ende, immer schneller, mit Late-Game-Karten.
func start_endless() -> void:
	Settings.mode = "endless"
	start_run()
	if Settings.autotest:
		endless.begin() # Tests und Bot wählen ihre Waffe selbst


func _reset_run() -> void:
	if _run_over:
		_player.health.invulnerable = _was_invulnerable
		_player.favor.enabled = _favor_was_on
	_run_over = false
	_enemy_manager.celebrating = false
	_run_number += 1
	$HUD.visible = true
	_death_screen.close()
	_enemy_manager.clear()
	$WaveSpawner.reset()
	$BossFight.reset()
	endless.reset()
	$EndlessSpawner.reset()
	$XpOrbs.clear()
	$LevelUpScreen.reset()
	_player.reset_for_run()
	$CrowdGifts.clear() # nach dem Zurücksetzen, sonst zählt der Sprung zum Start als Weg zum Geschenk
	$HUD/KillCounter.reset()
	$HUD/AbilityBar.reset()
	$CombatFx.clear()
	$HUD/ImpactOverlay.clear()
	$GameAudio.reset()
	$HUD/WaveDisplay.reset()
	$HUD/ThreatIndicator.clear()
	$RunStats.reset()


## Ende des Runs: Narbe, Bestwerte und Run-Log speichern, dann der Bildschirm. Im echten Spiel sieht man
## vorher den Sturz (Tod) oder ein paar Sekunden Jubel (Sieg).
## cause = Gegnertyp des tödlichen Treffers, "favor" oder "victory".
func _finish_run(cause: String, title: String) -> void:
	if _run_over:
		return
	_run_over = true
	var number := _run_number
	_was_invulnerable = _player.health.invulnerable
	_favor_was_on = _player.favor.enabled
	if cause.is_empty():
		cause = "unknown"
	var result: Dictionary = $RunStats.result(cause)
	var records := Save.finish_run(result)
	var scar := cause if Settings.mode == "arena" and Save.add_scar(cause, result["wave"]) else ""
	result["new_scar"] = scar
	Save.save()
	Save.log_run(result)
	if Settings.extras:
		_player.favor.enabled = false
		if cause == "victory":
			_player.health.invulnerable = true
			await get_tree().create_timer(Balance.get_float("giant.victory_delay"), false).timeout
			Sfx.play("fanfare")
		else:
			$HUD.visible = false
			_player.collapse()
			_enemy_manager.celebrating = true
			_player.sword.hitstop(0.45, 0.3)
			await get_tree().create_timer(Balance.get_float("death.fall_time"), false).timeout
		if number != _run_number:
			return # inzwischen läuft schon ein neuer Run
	$HUD.visible = not Settings.extras
	_death_screen.open(title, result, scar, records)


## Knapp überlebt (unter 12 % Leben): Das Publikum hält den Atem an.
func _check_near_death() -> void:
	var health := _player.health
	if Settings.extras and health.current > 0.0 and health.current < health.maximum * 0.12:
		$Arena.colosseum.cheer(0.25)


## Neue Welle: Schonzeit für die Gunst, der Tag schreitet voran, der König wird unruhiger.
func _on_wave_started(number: int) -> void:
	_player.favor.start_grace()
	$XpOrbs.gather()
	var progress := float(number - 1) / maxf(1.0, $WaveSpawner.get_wave_count())
	if number == $WaveSpawner.first_wave_of_phase(Settings.start_phase):
		$DayCycle.jump_to(progress)
	else:
		$DayCycle.move_to(progress)
	var king: King = $Arena.colosseum.king
	king.mood = King.Mood.PLEASED if number <= 2 else (King.Mood.NERVOUS if number <= 6 else King.Mood.FURIOUS)
	$Arena.colosseum.cheer(0.5)


## Neue Stufe im Endlos-Modus: alle XP her, Jubel, der Tag schreitet voran.
func _on_surge(number: int) -> void:
	_player.favor.start_grace()
	$XpOrbs.gather()
	var progress := minf(1.0, (number - 1) / 8.0)
	if number == 1:
		$DayCycle.jump_to(0.0)
	else:
		$DayCycle.move_to(progress)
	$DayCycle.blood_goal = 1.0 if endless.event == "blood" else 0.0
	var king: King = $Arena.colosseum.king
	king.mood = King.Mood.PLEASED if number <= 2 else (King.Mood.NERVOUS if number <= 5 else King.Mood.FURIOUS)
	$Arena.colosseum.cheer(0.6)
	Sfx.play("horn_boss" if number > 1 and (number - 1) % Balance.get_int("endless.giant_every") == 0 else "horn")


func _unhandled_input(event: InputEvent) -> void:
	# Nach Alt+Tab: Ein Klick ins Fenster holt die Maus zurück.
	if event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
