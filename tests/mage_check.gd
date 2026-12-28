extends "res://tests/check_base.gd"
## Check für die zaubernden Hofmagier (Experiment, Fabi 2026-12-03, KONZEPT §12 #18):
##  - Kein Nahkampf: Der Magier verflucht den Spieler (lila Kugel, nicht ausweichbar)
##  - Flüche: Brennen (Schaden über Zeit, drückt das Leben unter die Rage-Schwelle, dann geht E), Verlangsamung (der Dash bleibt schnell),
##    Erschöpfung (Ausdauer lädt nicht)
##  - Ein Treffer, der Tod des Magiers oder der Rage-Schrei bricht den Zauber ab
##  - Nahkampf: Der Magier segnet die Rekruten um den Spieler (blauer Ring): fury, haste, armor
##
## Start mit der Konsolen-Version von Godot (im Projektordner):
##   nur Logik, ohne Fenster:  <Godot>_console.exe --headless --path . res://tests/mage_check.tscn
##   mit Fenster und Bildern:  <Godot>_console.exe --path . res://tests/mage_check.tscn

var TICK := 1.0 / Engine.physics_ticks_per_second
var CAST := Balance.get_float("mage_spells.cast_time")
var FIRST := Balance.get_float("mage_spells.first_cooldown")
var WINDOW := Balance.get_float("mage_spells.melee_window")
var WALK := Balance.get_float("player.walk_speed")
var RECRUIT_DAMAGE := Balance.get_float("enemies.recruit.damage")
var CLEAVE := Balance.get_float("sword.cleave.damage")
const MAGE := EnemyManager.Type.MAGE

var _main: Node
var _manager: EnemyManager
var _player: Player
var _health: Health
var _cooldowns: Cooldowns
var _curses: Curses
var _rage: Rage
var _rig: CameraRig
var _bars: Control
var _mage_status: Control
var _curse_vignette: Control
var _hits: Array[float] = [] # Schaden jedes Gegner-Treffers am Spieler
var _hit_frames: Array[int] = [] # in welchem Physik-Takt er ankam
var _frame := 0


func _ready() -> void:
	_main = load_main(false) # kein Gegnerstrom: Der Test stellt Gegner selbst hin
	_manager = _main.get_node("EnemyManager")
	_player = _main.get_node("Player")
	_health = _player.health
	_cooldowns = _player.cooldowns
	_curses = _player.curses
	_rage = _player.rage
	_rig = _player.camera_rig
	_bars = _main.get_node("HUD/StatusBars")
	_mage_status = _main.get_node("HUD/MageStatus")
	_curse_vignette = _main.get_node("HUD/CurseVignette")
	_manager.player_hit.connect(func(damage: float, _type: int, _from: Vector3) -> void:
		_hits.append(damage)
		_hit_frames.append(_frame))
	await wait(0.3)
	await _check_curse_rule()
	await _check_curses()
	await _check_interrupts()
	await _check_blessing()
	if is_windowed():
		await _screenshots()
	else:
		print("(ohne Fenster: Screenshots übersprungen)")
	finish("MAGIER-CHECK")


func _physics_process(_delta: float) -> void:
	_frame += 1


# --- Kein Nahkampf: Fluch ---

func _check_curse_rule() -> void:
	print("--- Kein Nahkampf: Der Magier verflucht ---")
	await _reset_scene()
	_manager.forced_curse = Curses.Kind.SLOW
	check("Ohne Magier keine Anzeige oben", _mage_status.get_mode() == "")
	var mage := _spawn_polar(12.0, 0.0, MAGE)
	await get_tree().physics_frame
	check("Anzeige oben: Magier verfluchen dich (lila)", _mage_status.get_mode() == "curse")
	await wait(FIRST - 0.4)
	check("Erst %.1f s warten, noch kein Zauber" % FIRST, not _mage(mage)["casting"])
	await wait(0.6)
	var info := _mage(mage)
	check("Dann zaubert er: lila Kugel vor ihm", info["casting"] and info["orb_visible"] and not info["blessing"])
	var count := _curses.count
	await wait(CAST)
	check("Zauber fertig: Spieler verlangsamt (nicht ausweichbar)", _curses.is_active(Curses.Kind.SLOW) and _curses.count == count + 1)
	check("Kugel ist wieder weg", not _mage(mage)["orb_visible"])
	check("Lila Bildrand blitzt auf", _curse_vignette.get_strength() > 0.2, "%.2f" % _curse_vignette.get_strength())
	var lines: PackedStringArray = _bars.get_curse_lines()
	check("Anzeige über der Rage-Leiste: \"Slowed 4s\"", lines.size() == 1 and lines[0].begins_with("Slowed"), str(lines))
	Input.action_press("move_forward")
	await wait(0.3)
	var expected := WALK * Balance.get_float("mage_spells.slow.move_factor")
	check("Läuft nur %.1f m/s" % expected, absf(_flat_speed() - expected) < 0.2, "%.2f m/s" % _flat_speed())
	press_action("thrust")
	await wait(0.1)
	check("Der Stoß-Dash bleibt schnell (damit kann man fliehen)", _flat_speed() > WALK * 2.0, "%.2f m/s" % _flat_speed())
	Input.action_release("move_forward")
	await wait(Balance.get_float("mage_spells.slow.duration"))
	check("Nach 4 s ist die Verlangsamung vorbei", not _curses.is_active(Curses.Kind.SLOW) and _bars.get_curse_lines().is_empty())
	_manager.forced_curse = -1


# --- Die Flüche einzeln ---

func _check_curses() -> void:
	print("--- Brennen ---")
	await _reset_scene()
	var dps := Balance.get_float("mage_spells.burn.damage_per_second")
	var duration := Balance.get_float("mage_spells.burn.duration")
	_curses.apply(Curses.Kind.BURN)
	await wait(1.0)
	check("Brennt %.0f HP pro Sekunde" % dps, absf(100.0 - _health.current - dps) < 0.3, "%.1f HP weg" % (100.0 - _health.current))
	check("Schwacher lila Rand, solange man brennt", _curse_vignette.get_strength() >= Balance.get_float("hud.spells.burn_glow") - 0.01)
	await wait(duration)
	check("Insgesamt %.0f Schaden, dann vorbei" % (dps * duration), absf(100.0 - _health.current - dps * duration) < 0.3 and not _curses.is_active(Curses.Kind.BURN), "%.1f HP weg" % (100.0 - _health.current))
	_health.current = 22.0
	_curses.apply(Curses.Kind.BURN)
	await wait(1.0)
	# Seit Fabi 2026-12-08 bricht Rage nicht mehr von selbst aus, sie wird mit E auslösbar.
	check("Brennen drückt das Leben unter 20 %: kein Ausbruch, aber Rage per E auslösbar", _rage.state == Rage.State.READY and _rage.can_activate(), "%.1f HP" % _health.current)
	_curses.reset()

	print("--- Erschöpfung ---")
	await _reset_scene()
	var slow_rate := Balance.get_float("mage_spells.exhaust.cooldown_rate")
	_cooldowns.start("rmb", 5.0)
	_curses.apply(Curses.Kind.EXHAUST)
	await wait(1.0)
	check("Abklingzeiten laufen nur %.1fx so schnell (5 s → nach 1 s noch %.1f s)" % [slow_rate, 5.0 - slow_rate], absf(_cooldowns.time_left("rmb") - (5.0 - slow_rate)) < 0.1, "%.2f s" % _cooldowns.time_left("rmb"))
	await wait(Balance.get_float("mage_spells.exhaust.duration"))
	_cooldowns.start("rmb", 5.0)
	await wait(0.5)
	check("Danach wieder normal schnell", absf(_cooldowns.time_left("rmb") - 4.5) < 0.1, "%.2f s" % _cooldowns.time_left("rmb"))


# --- Abbrechen: Treffer, Tod, Rage-Schrei ---

func _check_interrupts() -> void:
	print("--- Treffer bricht den Zauber ab ---")
	await _reset_scene()
	var mage := _spawn_polar(1.3, 0.0, MAGE)
	_manager._healths[_manager.index_of_id(mage)] = 90.0 # ein Schwung (30) tötet sonst sofort
	_manager.start_cast(_manager.index_of_id(mage))
	await wait(0.3)
	check("Magier zaubert", _mage(mage)["casting"])
	var count := _curses.count
	await _click()
	await wait(0.25) # der Tap trifft 0,15 s nach dem Loslassen
	check("Tap trifft ihn: Zauber abgebrochen, Kugel weg, Magier lebt", not _mage(mage)["casting"] and not _mage(mage)["orb_visible"] and _hp_of(mage) > 0.0, "%.0f HP" % _hp_of(mage))
	var interrupt_wait := Balance.get_float("mage_spells.interrupt_cooldown")
	check("Wartet danach %.1f s bis zum nächsten Zauber" % interrupt_wait, _mage(mage)["wait"] > interrupt_wait - 0.25 and _mage(mage)["wait"] <= interrupt_wait, "noch %.2f s" % _mage(mage)["wait"])
	await wait(CAST)
	check("Kein Fluch kommt an", _curses.count == count)
	check("Der Tap war Nahkampf: Anzeige zeigt Segen (blau)", _mage_status.get_mode() == "bless")
	await wait(WINDOW)
	check("%.0f s ohne Treffer in der Nähe: wieder Fluch" % WINDOW, _mage_status.get_mode() == "curse")

	print("--- Tod und Rage-Schrei brechen den Zauber ab ---")
	await _reset_scene()
	mage = _spawn_polar(12.0, 0.0, MAGE)
	_manager.start_cast(_manager.index_of_id(mage))
	await wait(0.3)
	count = _curses.count
	_manager.hit(PackedInt32Array([_manager.index_of_id(mage)]), 999.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await wait(CAST)
	check("Toter Magier: kein Fluch", _curses.count == count and _manager.get_count(MAGE) == 0)
	await _reset_scene()
	mage = _spawn_polar(2.5, 0.0, MAGE)
	_manager.start_cast(_manager.index_of_id(mage))
	await wait(0.3)
	_health.current = 19.0
	press_action("rage") # Taste E
	await get_tree().physics_frame
	await get_tree().physics_frame
	check("Rage-Schrei: Magier betäubt, Zauber abgebrochen", _rage.is_active() and _manager.is_stunned(_manager.index_of_id(mage)) and not _mage(mage)["casting"])

	print("--- Beim Zaubern bleibt er stehen ---")
	await _reset_scene()
	_manager.frozen = false
	mage = _spawn_polar(12.0, 90.0, MAGE)
	_manager.start_cast(_manager.index_of_id(mage))
	var start := _manager.get_positions()[_manager.index_of_id(mage)]
	# Der Spieler läuft weg: Ohne Zauber würde der Magier folgen.
	Input.action_press("move_back")
	await wait(1.0)
	Input.action_release("move_back")
	var moved := _manager.get_positions()[_manager.index_of_id(mage)].distance_to(start)
	check("Steht still, während die Kugel wächst", moved < 0.05, "%.2f m" % moved)


# --- Nahkampf: Segen ---

func _check_blessing() -> void:
	print("--- Nahkampf: Der Magier segnet die Menge ---")
	await _reset_scene()
	_health.invulnerable = true # nur die Schadenswerte zählen, kein Rage
	_manager.forced_buff = EnemyManager.Buff.FURY
	var stop := Balance.get_float("player.body_radius") + _manager.get_radius() + Balance.get_float("steering.contact_gap")
	var near := _spawn_polar(stop + 0.3, 0.0)
	var side := _spawn_polar(3.5, 60.0)
	var far := _spawn_polar(9.0, 180.0)
	var mage := _spawn_polar(12.0, 30.0, MAGE)
	var near_spot := _manager.get_positions()[_manager.index_of_id(near)]
	await _click()
	await wait(0.25) # der Cleave trifft kurz nach dem Klick
	_manager._positions[_manager.index_of_id(near)] = near_spot # der Cleave stößt ihn weg: wieder vor den Spieler stellen
	check("Cleave in der Nähe: Anzeige zeigt Segen (blau)", _mage_status.get_mode() == "bless")
	_manager.start_cast(_manager.index_of_id(mage))
	await wait(0.2)
	check("Blaue Kugel", _mage(mage)["orb_visible"] and _mage(mage)["blessing"])
	await wait(CAST)
	check("Rekruten um den Spieler gesegnet (blauer Ring)", _buff(near) == EnemyManager.Buff.FURY and _buff(side) == EnemyManager.Buff.FURY and _ring(near) and _ring(side))
	check("Weit weg (9 m) kein Segen", _buff(far) == EnemyManager.Buff.NONE and not _ring(far))
	check("Kein Fluch auf den Spieler", not _curses.is_active(Curses.Kind.SLOW) and not _curses.is_active(Curses.Kind.BURN) and not _curses.is_active(Curses.Kind.EXHAUST))
	_manager.hit(PackedInt32Array([_manager.index_of_id(mage)]), 999.0, 0.0, PackedVector2Array([Vector2.ZERO])) # kein weiterer Segen
	_manager.forced_buff = -1

	_hits.clear()
	await _wait_hits(1)
	var fury := RECRUIT_DAMAGE * Balance.get_float("mage_spells.fury.damage_factor")
	check("fury: Schlag macht %.0f statt %.0f Schaden" % [fury, RECRUIT_DAMAGE], _hits.size() >= 1 and is_equal_approx(_hits[0], fury), str(_hits))

	_manager.apply_buff(_manager.index_of_id(near), EnemyManager.Buff.HASTE)
	_hits.clear()
	_hit_frames.clear()
	await _wait_hits(3)
	var cycle := Balance.get_float("enemy_attacks.windup") + Balance.get_float("enemy_attacks.recover") * Balance.get_float("mage_spells.haste.recover_factor")
	var measured := (_hit_frames[2] - _hit_frames[1]) * TICK if _hit_frames.size() >= 3 else -1.0
	check("haste: schlägt im %.2f-s-Takt statt %.2f s" % [cycle, Balance.get_float("enemy_attacks.windup") + Balance.get_float("enemy_attacks.recover")], absf(measured - cycle) < 0.05, "%.2f s" % measured)

	_manager.apply_buff(_manager.index_of_id(near), EnemyManager.Buff.ARMOR)
	var hp_before := _hp_of(near)
	await _click()
	await wait(0.2)
	var armor := CLEAVE * Balance.get_float("mage_spells.armor.damage_taken_factor")
	check("armor: Cleave zieht nur %.0f statt %.0f ab" % [armor, CLEAVE], is_equal_approx(hp_before - _hp_of(near), armor), "%.1f" % (hp_before - _hp_of(near)))

	await wait(Balance.get_float("mage_spells.buff_duration"))
	check("Segen läuft nach %.0f s ab, Ring weg" % Balance.get_float("mage_spells.buff_duration"), _buff(side) == EnemyManager.Buff.NONE and not _ring(side))


func _screenshots() -> void:
	print("--- Screenshots ---")
	await _reset_scene()
	_health.invulnerable = true
	var mage := _spawn_polar(8.0, 0.0, MAGE)
	_curses.apply(Curses.Kind.BURN)
	_curses.apply(Curses.Kind.SLOW)
	_manager.start_cast(_manager.index_of_id(mage))
	await wait(1.0)
	await save_screenshot("2026-12-05_exp_magier-fluch.png")

	await _reset_scene()
	_health.invulnerable = true
	for angle in [-28.0, 0.0, 28.0]:
		var recruit := _spawn_polar(3.2, angle)
		_manager.apply_buff(_manager.index_of_id(recruit), EnemyManager.Buff.FURY)
	mage = _spawn_polar(11.0, 12.0, MAGE)
	_manager._last_melee_hit = _manager._clock # wie nach einem Treffer in der Nähe
	_manager.start_cast(_manager.index_of_id(mage))
	await wait(1.0)
	await save_screenshot("2026-12-05_exp_magier-segen.png")


# --- Hilfen ---

func _reset_scene() -> void:
	_manager.clear()
	_player.reset_for_run()
	_health.invulnerable = false
	_manager.frozen = true
	await wait(0.4)


## Gegner (Standard: Rekrut) "distance" Meter vom Spieler entfernt, "angle_deg" Grad links der Blickrichtung.
func _spawn_polar(distance: float, angle_deg: float, type: int = EnemyManager.Type.RECRUIT) -> int:
	var direction := _rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(angle_deg))
	var pos := _player.global_position + direction * distance
	return _manager.spawn(type, Vector3(pos.x, 0.0, pos.z), true)


func _mage(id: int) -> Dictionary:
	return _manager.get_mage_info(_manager.index_of_id(id))


func _buff(id: int) -> int:
	return _manager.get_buff(_manager.index_of_id(id))


func _ring(id: int) -> bool:
	return _manager.is_buff_ring_visible(_manager.index_of_id(id))


## HP des Gegners mit dieser id, oder -1, wenn er tot ist.
func _hp_of(id: int) -> float:
	var index := _manager.index_of_id(id)
	return -1.0 if index < 0 else _manager.get_healths()[index]


func _flat_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


## Wartet, bis "count" Gegner-Treffer angekommen sind (höchstens 4 s).
func _wait_hits(count: int) -> void:
	for frame in int(4.0 / TICK):
		if _hits.size() >= count:
			return
		await get_tree().physics_frame
	check("(Hilfe) %d Gegner-Treffer kamen an" % count, false, "%d" % _hits.size())


## Ein Klick als Eingabe-Ereignis (wie die echte Maus). Input.action_press() aus einem Skript meldet
## "gerade gedrückt" erst einen Takt später, das zählte sonst als zweiter, gemerkter Klick.
func _click() -> void:
	press_action("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
