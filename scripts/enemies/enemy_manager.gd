class_name EnemyManager
extends Node3D
## Steuert alle Gegner gemeinsam (KONZEPT §6 Schritt 2, §9): Objekt-Pool, Verfolgen, Abstand halten.
##
## So läuft ein Physik-Takt (60-mal pro Sekunde):
## 1. Wunsch-Richtung: Rekruten laufen auf den Spieler zu, Magier halten 10–14 m Abstand
##    und weichen der Menge aus (stehen dahinter, nicht mittendrin).
## 2. Abstoßung: Gegner, die sich zu nahe kommen, schieben sich sanft auseinander.
##    Damit nicht jeder Gegner alle anderen prüfen muss, liegen sie in einem Raster.
##    Geprüft werden nur die 9 Nachbarfelder (räumliches Raster).
## 3. Überlappungen werden hart aufgelöst: untereinander, mit dem Spieler, den Säulen
##    und der Mauer. So gibt es keine Klumpen.
## Die Gegner haben keine Physik-Körper. Das spart bei 60–100 Gegnern viel Rechenzeit.
## Der Pool erzeugt alle Gegner einmal beim Start und blendet sie nur ein und aus.
##
## Treffer (ab M2): Das Schwert fragt hier nach, wer getroffen wird (find_...), und ruft dann hit() auf.
## Achtung: Stirbt ein Gegner, rückt der letzte Gegner an seine Stelle, die Indizes ändern sich.
## Wer sich Gegner über mehrere Takte merken muss, nimmt deshalb die feste id (get_ids()).
##
## Angriffe (ab M3, KONZEPT §3): Ein Rekrut in Reichweite braucht ein Angriffs-Token (höchstens 4
## gleichzeitig), dann holt er aus (WINDUP), blitzt kurz vor dem Treffer golden und schlägt zu.
## Ob der Schlag pariert wird, entscheidet der "defender" (das Schwert, try_parry). Pariert:
## Der Angreifer ist betäubt (STUNNED) und fliegt zurück. Danach erholt er sich (RECOVER) und gibt
## das Token wieder frei. Steht er beim Ausholen außerhalb des Sichtfelds, holt er länger aus und
## meldet sich per attack_warned (Bildrand-Pfeil und Warnton). Treffer werden nicht unterbrochen:
## Wer nur draufschlägt, wird trotzdem getroffen (KONZEPT: zerbrechlich, aber tödlich).
## Salve oder Lücke (Fabi 2026-12-03): Zwei Schläge kommen entweder im selben Takt an (eine Parade
## wehrt alle ab) oder mindestens strike_gap Sekunden auseinander (Zeit für die nächste Parade).
## Wie viele gleichzeitig angreifen dürfen und wie viel ein Schlag abzieht, hängt von der
## Test-Spielphase ab (Settings.phase). Während des Konters ist der Spieler unverwundbar
## (defender.is_invulnerable()). roar(): Rage-Schrei wirft nahe Gegner zurück und betäubt sie.
##
## Hofmagier zaubern (Experiment, Fabi 2026-12-03, KONZEPT §12 #18): Jeder Magier bleibt alle paar
## Sekunden stehen und lässt vor sich eine Kugel wachsen (_update_mages). Ist sie fertig, zählt die
## Nahkampf-Regel (is_melee_engaged): Hat der Spieler gerade Gegner in seiner Nähe getroffen, segnet
## der Magier die Rekruten um den Spieler (Buff: fury, haste oder armor, blauer Ring um die Brust).
## Sonst verflucht er den Spieler (player_cursed, die Flüche wirken in scripts/player/curses.gd).
## Ein Treffer am Magier oder der Rage-Schrei bricht den Zauber ab.
##
## Schildträger (M4): wie Rekruten, aber langsamer, härter und seltener (Werte pro Typ in _windups,
## _recovers, _damages). Sein Frontschild halbiert den Linksklick von vorne (hit(..., shield_applies)).
## Er dreht sich nur langsam zum Spieler (_facings), Rückstoß wirkt auf ihn nur halb.
## Speerkämpfer (M4, _update_spears): hält 8–12 m Abstand. Steht er dabei im Sichtfeld, senkt er den
## Speer (CHARGE_WINDUP, golden), stürmt los (CHARGING, verfolgt den Spieler bis zu einem Rechtsklick-
## Ausweichen, läuft durch die eigenen Leute) und trifft, pariert oder läuft vorbei (CHARGE_RECOVER). Danach kämpft er wie ein
## Rekrut. Bereite Speerkämpfer nah beieinander stürmen gemeinsam (Phalanx, gleiche Gruppe in _groups):
## Eine Parade stoppt alle, ein Treffer zählt nur einmal.
## Bogenschützen (2026-12-28): stehen hinter der Menge, zielen (AIMING) und schießen Pfeile (Archers).

## CHAMPION (Fabi 2026-12-28, dritter Playtest: "neue Sachen, die es nochmal schwerer machen"): Elite in
## schwarzer Rüstung. Treffer unterbrechen ihn nicht beim Ausholen und betäuben ihn sonst nur kurz.
## Parade, Tornado, Rage und Ultis wirken. Nach einer Parade ist seine Rüstung offen (parry_exposure).
enum Type { RECRUIT, MAGE, SHIELD, SPEAR, GIANT, ARCHER, CHAMPION }
enum AttackState { IDLE, WINDUP, RECOVER, STUNNED, CHARGE_WINDUP, CHARGE_RECOVER, CHARGING, AIMING }
## Segen der Magier auf Rekruten. NONE = kein Segen.
## SPRINT (Fabi 2026-12-09) gibt es nur aus der Ferne (Fernzauber), nicht als zufälligen Segen im Nahkampf.
enum Buff { NONE = -1, FURY, HASTE, ARMOR, SPRINT }
const BUFF_KEYS: Array[String] = ["fury", "haste", "armor"]

## Ein Gegner ist gestorben (für später: XP-Kugeln, Kill-Heal, Gunst).
signal enemy_killed(type: int, world_pos: Vector3)
## Der Spieler hat "count" Gegner mit einem Angriff getroffen (für die Gunst des Publikums).
signal enemies_hit(count: int)
## Ein Gegner hat den Spieler getroffen. from_position = wo der Angreifer stand (für den Treffer-Bogen).
signal player_hit(damage: float, from_type: int, from_position: Vector3)
## Ein Gegner holt außerhalb des Sichtfelds aus (Warnton aus seiner Richtung).
signal attack_warned(world_pos: Vector3, parryable: bool)
## Ein Schlag wurde pariert, der Angreifer ist betäubt.
signal attack_parried(world_pos: Vector3)
## Ein Magier hat den Spieler verflucht (kind = Curses.Kind). Nicht ausweichbar.
signal player_cursed(kind: int, from_position: Vector3)
## Ein Magier hat einen Zauber fertig: blessing = Segen auf die Menge, sonst Fluch auf den Spieler.
signal spell_cast(blessing: bool, from_position: Vector3)
## Ein Speer-Ansturm hat den Spieler getroffen: Er fliegt "distance" Meter in "direction".
signal player_knocked(direction: Vector3, distance: float, stun: float)
## Ein Gegner wurde getroffen (für Blut, Funken, Töne). blocked = der Schild hat etwas abgefangen.
signal enemy_struck(world_pos: Vector3, direction: Vector3, type: int, killed: bool, blocked: bool)
## Ein Gegner hat zugeschlagen, egal ob er trifft (für Töne).
signal enemy_swung(world_pos: Vector3, type: int)
## Der Riese tut etwas (für Effekte und Töne): "step", "roar", "enrage", "grunt", "swing", "stomp", "throw",
## "rock_hit", "stagger", "fall".
signal boss_event(kind: String, world_pos: Vector3)
signal boss_died(world_pos: Vector3)
## Ein weggeschleuderter Toter schlägt auf dem Boden auf (Wucht 0 bis 1, für Staub und Ton).
signal enemy_dropped(world_pos: Vector3, force: float)
## Ein Bogenschütze hat geschossen bzw. sein Pfeil wurde mit der Parade zurückgeschlagen.
signal arrow_shot(world_pos: Vector3)
## Ein Bogenschütze leuchtet golden (gleich schießt er), ein Speerkämpfer stürmt los: Alarm.
signal archer_ready(world_pos: Vector3)
signal spear_charging(world_pos: Vector3)
## Ein Ansturm ist am unverwundbaren Gladiator abgeprallt.
signal charge_bounced(world_pos: Vector3)
signal arrow_reflected(world_pos: Vector3)

var player: Node3D
## Entscheidet, ob ein Schlag pariert wird: braucht try_parry(from: Vector2) -> bool (das Schwert).
var defender: Object
## Für "steht der Angreifer im Sichtfeld?" (KONZEPT §9: nur über das Kamera-Modul).
var view: CameraRig
## Wie lange die Gegner-Logik im letzten Physik-Takt gebraucht hat (Millisekunden).
var last_update_ms := 0.0
## Für Tests: Gegner laufen nicht (Rückstoß und Angriffe wirken trotzdem).
var frozen := false
## Für Tests: Wie oft ein Gegner außerhalb des Sichtfelds ausgeholt hat (= Warnungen).
var warnings_sent := 0
## Für Tests: Wie oft ein Spieler einem Speer-Ansturm mit Rechtsklick ausgewichen ist.
var charges_dodged := 0
## HP, die der letzte Aufruf von hit() tatsächlich abgezogen hat (für den Lebensraub im Rage).
## Überschüssiger Schaden an einem fast toten Gegner zählt nicht.
var last_damage_dealt := 0.0
## Für Tests: nächster Segen bzw. Fluch fest statt zufällig (-1 = zufällig).
var forced_buff := -1
var forced_curse := -1
## Für Tests: Fernzauber fest ("ward", "sprint" oder "curse"), "" = nach Zufall (mage_spells.ward/sprint).
var forced_ranged_spell := ""
## Für den nächsten Aufruf von hit(): So stark fliegen die Toten nach oben (1 = normal, negativ = sie
## werden zu Boden geschmettert). Danach wieder 1.
var death_lift := 1.0

# Zustand aller aktiven Gegner. Index i gehört überall zum selben Gegner.
var _visuals: Array[EnemyFigure] = []
var _positions := PackedVector2Array() # x und z auf dem Boden
var _velocities := PackedVector2Array()
var _types := PackedInt32Array()
var _healths := PackedFloat32Array()
var _knockbacks := PackedVector2Array() # noch ausstehender Rückstoß in Metern
var _attack_states := PackedInt32Array() # AttackState
var _attack_timers := PackedFloat32Array() # Restzeit im Zustand (IDLE: Wartezeit, negativ = wartet schon so lange)
var _attack_lengths := PackedFloat32Array() # Gesamtdauer des Ausholens (außerhalb des Sichtfelds länger)
var _flashing := PackedByteArray() # 1 = blitzt gerade golden
var _ids := PackedInt32Array()
var _bars: Array[GeometryInstance3D] = [] # HP-Leiste über dem Kopf
var _ghosts := PackedFloat32Array() # HP-Stand, bis zu dem der weiße Schadens-Streifen reicht
var _ghost_timers := PackedFloat32Array() # so lange bleibt der weiße Streifen noch stehen
var _cast_left := PackedFloat32Array() # Magier: Restzeit des Zaubers (> 0 = zaubert gerade)
var _cast_wait := PackedFloat32Array() # Magier: Wartezeit bis zum nächsten Zauber
var _buffs := PackedInt32Array() # Buff (Segen) des Rekruten
var _buff_left := PackedFloat32Array() # Restzeit des Segens
var _orbs: Array[GeometryInstance3D] = [] # Zauber-Kugel vor dem Magier (sonst null)
var _rings: Array[GeometryInstance3D] = [] # Segen-Ring um die Brust des Rekruten (sonst null)
var _facings := PackedFloat32Array() # Blickrichtung (Drehung um die Hochachse, Bogenmaß)
var _charge_dirs := PackedVector2Array() # Speerkämpfer: Richtung des Ansturms (fest ab dem Losstürmen)
var _charge_left := PackedFloat32Array() # Speerkämpfer: Meter, die der Ansturm noch läuft
var _charge_wait := PackedFloat32Array() # Speerkämpfer: Sekunden bis zum nächsten Ansturm
var _groups := PackedInt32Array() # Speerkämpfer: Nummer des gemeinsamen Ansturms (Phalanx), 0 = keiner
var _charged := PackedByteArray() # Speerkämpfer: 1 = ist schon gestürmt und kämpft jetzt wie ein Rekrut
var _charge_homing := PackedByteArray() # Speerkämpfer: 1 = Ansturm verfolgt den Spieler (bis er ausweicht)
var _wards := PackedFloat32Array() # Magier: Restzeit des Schutzschilds (0 = keiner)
var _ward_hits := PackedInt32Array() # Magier: so viele Fern-Treffer hält der Schild noch
var _ward_nodes: Array[GeometryInstance3D] = [] # Magier: Blase des Schutzschilds (sonst null)
## Gegner in der Luft (Himmelsfall des Hammers): id -> {"height", "goal", "left", "fall"}. Nur Optik,
## am Boden gelten ihre Positionen weiter.
var _lifted := {}
## Wen der Tornado gerade über den Sand zerrt (id -> {"until", "from"}) und wer darin mehr Schaden nimmt.
var _dragged := {}
var _exposed := {}
var _poise := {} # Champion: id -> bis dahin (Uhr) bringen ihn Treffer nicht aus dem Tritt
var _champion_extra := 0.0
var _champion_reach := 0.0
## So lange stürzt sich die Meute auf den Spieler (der Riese hat ihn betäubt): mehr Angreifer, schneller.
var frenzy_left := 0.0
## Der nächste Riese ist so wild (EndlessMode: 0 = der erste, 1 = der zweite ...).
var giant_fury := 0
var _death_push := Vector2.ZERO # Wurf der Toten dieses Treffers: x = waagerecht, y = nach oben (m/s)
## Uhr der Gegner-Logik und wann der Spieler zuletzt einen Gegner in seiner Nähe getroffen hat.
var _clock := 0.0
var _last_melee_hit := -1000.0
var _next_id := 1
var _next_group := 1
## Tote Gegner, die gerade umkippen. Sie zählen nicht mehr als Gegner (kein Treffer, kein Schaden),
## ihr Modell geht erst nach dem Umkippen zurück in den Pool.
## Einträge: {"visual", "type", "time", "from": Vector3, "dir": Vector3, "axis": Vector3}
var _dying: Array[Dictionary] = []
## Kulanz der Parade (Fabi 2026-12-28): Treffer, die schon angekommen sind, aber noch parry.late_grace
## Sekunden lang pariert werden können. Einträge: {"id", "type", "from": Vector2, "damage", "left",
## "dir": Vector2, "push", "stun", "parry_stun"} (push 0 = kein Rückstoß).
var _late: Array[Dictionary] = []

var _pool := {} # Type -> Array der ausgeblendeten Gegner
var _grid := {} # Vector2i (Rasterfeld) -> Array der Gegner-Indizes

# Werte aus balance.json
var _radius: float
var _player_radius: float
var _speeds := {} # Type -> m/s
var _mage_min: float
var _mage_max: float
var _mage_avoid_radius: float
var _mage_avoid_strength: float
var _acceleration: float
var _stop_distance: float
var _slow_down_distance: float
var _separation_distance: float
var _separation_strength: float
var _blocking_cos: float
var _blocked_slide_factor: float
var _push_iterations: int
var _spawn_jitter: float
var _wall_half_size: Vector2
var _pillar_centers := PackedVector2Array()
var _pillar_radii := PackedFloat32Array()
var _max_hp := {} # Type -> HP
var _knockback_speed: float
var _hit_height: float
var _damages := {} # Type -> Schaden pro Schlag (Nahkampf)
var _windups := {} # Type -> Ausholen bis zum Schlag
var _recovers := {} # Type -> Erholung nach dem Schlag
var _start_range: float
var _hit_range: float
var _first_attack_delay: float
var _warn_time: float
var _outside_view_extra: float
var _strike_gap: float
var _max_salvo: int
var _view_margin: float
var _stun_time: float
var _late_grace: float
var _parry_reach: float
var _approach_time: float
var _approach_max: float
var _parry_knockback: float
var _stun_lean: float
var _shield_front_cos: float
var _shield_tap_factor: float
var _shield_push_factor: float
var _shield_turn_speed: float
var _spear_min: float
var _spear_max: float
var _charge_band_margin: float
var _charge_first_wait: float
var _charge_windup: float
var _charge_speed: float
var _charge_distance: float
var _charge_overrun: float
var _charge_hit_range: float
var _charge_parry_range: float # knapp vorbei zählt für die Parade noch (Fabi 2026-12-08)
var _charge_damage: float
var _charge_push: float
var _spear_parry_stun: float
var _charge_miss_recover: float
var _charge_cooldown: float
var _charge_retry_wait: float
var _phalanx_radius: float
var _ghost_hold: float
var _ghost_shrink: float
var _death_fall: float
var _death_slide: float
var _death_lie: float
var _death_sink: float
var _sink_depth: float
var _melee_radius: float
var _melee_window: float
var _cast_time: float
var _first_cast_wait: float
var _cast_wait_min: float
var _cast_wait_max: float
var _interrupt_wait: float
var _buff_radius: float
var _buff_duration: float
var _fury_factor: float
var _haste_recover: float
var _haste_speed: float
var _armor_factor: float
var _orb_start_scale: float
var _ward_chance: float
var _ward_duration: float
var _ward_factor: float
var _ward_break_hits: int
var _sprint_chance: float
var _sprint_count: int
var _sprint_duration: float
var _sprint_speed: float
var _sprint_min_distance: float
var _spear_player_stun: float
var _charge_gap: float
var _spear_gap_left := 0.0 # Pause bis zum nächsten Ansturm (nach dem Ende des letzten)
var _empower_chance: float
var _empower_count: int
var _empower_duration: float
var _ward_material: StandardMaterial3D
var _bless_material: StandardMaterial3D
var _curse_material: StandardMaterial3D
var _ring_material: StandardMaterial3D
## Gehirn des Riesen (Endgegner), wird beim ersten Mal gebaut.
var _giant: GiantBrain
## Nach dem Tod des Spielers: jubeln statt angreifen (setzt main.gd).
var celebrating := false
## Ab so vielen Gegnern wird gespart: jeder denkt nur jeden zweiten Takt nach (Endlos-Modus).
const CROWD := 140
const DEATH_GRAVITY := 15.0 # so schnell fallen weggeschleuderte Tote (m/s²)
const DEATH_CENTER := 0.85 # Körpermitte, um die sie sich dabei drehen
const COUNTER_BONUS := 2.0 # so viele Meter weiter reicht der Konter (und sein Ausfallschritt) beim Riesen
## Zielen und Pfeile der Bogenschützen.
var archers := Archers.new()
var _archer_min: float
var _archer_max: float
var _last_player_pos := Vector2.INF
var _giant_extra := 0.0 # so viel dicker als ein normaler Gegner ist der Riese (Meter)


func _ready() -> void:
	_radius = Balance.get_float("enemy_size.body_radius")
	_player_radius = Balance.get_float("player.body_radius")
	_speeds[Type.RECRUIT] = Balance.get_float("enemies.recruit.speed")
	_speeds[Type.MAGE] = Balance.get_float("enemies.mage.speed")
	_speeds[Type.SHIELD] = Balance.get_float("enemies.shield.speed")
	_speeds[Type.SPEAR] = Balance.get_float("enemies.spear.speed")
	_mage_min = Balance.get_float("enemies.mage.keep_distance_min")
	_mage_max = Balance.get_float("enemies.mage.keep_distance_max")
	_mage_avoid_radius = Balance.get_float("enemies.mage.crowd_avoid_radius")
	_mage_avoid_strength = Balance.get_float("enemies.mage.crowd_avoid_strength")
	_acceleration = Balance.get_float("steering.acceleration")
	_stop_distance = _radius + _player_radius + Balance.get_float("steering.contact_gap")
	_slow_down_distance = Balance.get_float("steering.slow_down_distance")
	_separation_distance = _radius * 2.0 + Balance.get_float("steering.separation_gap")
	_separation_strength = Balance.get_float("steering.separation_strength")
	_blocking_cos = cos(deg_to_rad(Balance.get_float("steering.blocking_angle_deg")))
	_blocked_slide_factor = Balance.get_float("steering.blocked_slide_factor")
	_push_iterations = Balance.get_int("steering.push_iterations")
	_spawn_jitter = Balance.get_float("steering.spawn_jitter")
	_max_hp[Type.RECRUIT] = Balance.get_float("enemies.recruit.hp")
	_max_hp[Type.MAGE] = Balance.get_float("enemies.mage.hp")
	_max_hp[Type.SHIELD] = Balance.get_float("enemies.shield.hp")
	_max_hp[Type.SPEAR] = Balance.get_float("enemies.spear.hp")
	_max_hp[Type.GIANT] = Balance.get_float("giant.hp")
	_speeds[Type.GIANT] = Balance.get_float("giant.speed")
	_speeds[Type.ARCHER] = Balance.get_float("enemies.archer.speed")
	_max_hp[Type.ARCHER] = Balance.get_float("enemies.archer.hp")
	_speeds[Type.CHAMPION] = Balance.get_float("enemies.champion.speed")
	_max_hp[Type.CHAMPION] = Balance.get_float("enemies.champion.hp")
	_champion_extra = Balance.get_float("enemies.champion.radius") - _radius
	_champion_reach = Balance.get_float("enemies.champion.reach")
	_archer_min = Balance.get_float("enemies.archer.keep_distance_min")
	_archer_max = Balance.get_float("enemies.archer.keep_distance_max")
	_giant_extra = Balance.get_float("giant.radius") - _radius
	_knockback_speed = Balance.get_float("enemies.knockback_speed")
	_hit_height = Balance.get_float("enemies.hit_height")
	_damages[Type.RECRUIT] = Balance.get_float("enemies.recruit.damage")
	_windups[Type.RECRUIT] = Balance.get_float("enemy_attacks.windup")
	_recovers[Type.RECRUIT] = Balance.get_float("enemy_attacks.recover")
	for type: int in [Type.SHIELD, Type.SPEAR, Type.CHAMPION]:
		var key: String = {Type.SHIELD: "shield", Type.SPEAR: "spear", Type.CHAMPION: "champion"}[type]
		_damages[type] = Balance.get_float("enemies.%s.damage" % key)
		_windups[type] = Balance.get_float("enemies.%s.windup" % key)
		_recovers[type] = Balance.get_float("enemies.%s.recover" % key)
	_start_range = _stop_distance + Balance.get_float("enemy_attacks.start_gap")
	_hit_range = _stop_distance + Balance.get_float("enemy_attacks.hit_gap")
	_first_attack_delay = Balance.get_float("enemy_attacks.first_attack_delay")
	_warn_time = Balance.get_float("enemy_attacks.warn_time")
	_outside_view_extra = Balance.get_float("enemy_attacks.outside_view_extra")
	_strike_gap = Balance.get_float("enemy_attacks.strike_gap")
	_max_salvo = Balance.get_int("enemy_attacks.max_salvo")
	_view_margin = Balance.get_float("enemy_attacks.view_margin_deg")
	_stun_time = Balance.get_float("parry.stun_time")
	_late_grace = Balance.get_float("parry.late_grace")
	# Wer auf den Spieler zuläuft, holt schon von weiter weg aus (approach_time). Auch der muss sofort
	# parierbar sein, sobald er leuchtet: Golden heißt immer "jetzt drücken".
	_parry_reach = maxf(_hit_range + Balance.get_float("parry.glow_margin"), _start_range + Balance.get_float("enemy_attacks.approach_max") * Balance.get_float("enemy_attacks.approach_time") + 0.2)
	_approach_time = Balance.get_float("enemy_attacks.approach_time")
	_approach_max = Balance.get_float("enemy_attacks.approach_max")
	_parry_knockback = Balance.get_float("parry.knockback")
	_stun_lean = deg_to_rad(Balance.get_float("look.stun_lean_deg"))
	_shield_front_cos = cos(deg_to_rad(Balance.get_float("enemies.shield.front_arc_deg")) * 0.5)
	_shield_tap_factor = Balance.get_float("enemies.shield.front_lmb_factor")
	_shield_push_factor = Balance.get_float("enemies.shield.knockback_factor")
	_shield_turn_speed = deg_to_rad(Balance.get_float("enemies.shield.turn_speed_deg"))
	_spear_min = Balance.get_float("enemies.spear.keep_distance_min")
	_spear_max = Balance.get_float("enemies.spear.keep_distance_max")
	_charge_band_margin = Balance.get_float("enemies.spear.charge.band_margin")
	_charge_first_wait = Balance.get_float("enemies.spear.charge.first_wait")
	_charge_windup = Balance.get_float("enemies.spear.charge.windup")
	_charge_speed = Balance.get_float("enemies.spear.charge.speed")
	_charge_distance = Balance.get_float("enemies.spear.charge.distance")
	_charge_overrun = Balance.get_float("enemies.spear.charge.dodge_overrun")
	_charge_hit_range = _stop_distance + Balance.get_float("enemies.spear.charge.hit_gap")
	_charge_parry_range = _charge_hit_range + Balance.get_float("enemies.spear.charge.parry_margin")
	_charge_damage = Balance.get_float("enemies.spear.charge.damage")
	_charge_push = Balance.get_float("enemies.spear.charge.push")
	_spear_parry_stun = Balance.get_float("enemies.spear.charge.parry_stun")
	_charge_miss_recover = Balance.get_float("enemies.spear.charge.miss_recover")
	_charge_cooldown = Balance.get_float("enemies.spear.charge.cooldown")
	_charge_retry_wait = Balance.get_float("enemies.spear.charge.retry_wait")
	_phalanx_radius = Balance.get_float("enemies.spear.charge.phalanx_radius")
	_ghost_hold = Balance.get_float("enemy_bars.ghost_hold")
	_ghost_shrink = Balance.get_float("enemy_bars.ghost_shrink_per_second")
	_death_fall = Balance.get_float("enemies.death.fall_time")
	_death_slide = Balance.get_float("enemies.death.slide")
	_death_lie = Balance.get_float("enemies.death.lie_time")
	_death_sink = Balance.get_float("enemies.death.sink_time")
	# Liegend ist der Körper so dick wie der Kopf: so tief sinkt er, bis er ganz verschwunden ist.
	_sink_depth = Balance.get_float("enemy_size.head_radius") * 2.0 + _radius
	_melee_radius = Balance.get_float("mage_spells.melee_radius")
	_melee_window = Balance.get_float("mage_spells.melee_window")
	_cast_time = Balance.get_float("mage_spells.cast_time")
	_first_cast_wait = Balance.get_float("mage_spells.first_cooldown")
	_cast_wait_min = Balance.get_float("mage_spells.cooldown_min")
	_cast_wait_max = Balance.get_float("mage_spells.cooldown_max")
	_interrupt_wait = Balance.get_float("mage_spells.interrupt_cooldown")
	_buff_radius = Balance.get_float("mage_spells.buff_radius")
	_buff_duration = Balance.get_float("mage_spells.buff_duration")
	_fury_factor = Balance.get_float("mage_spells.fury.damage_factor")
	_haste_recover = Balance.get_float("mage_spells.haste.recover_factor")
	_haste_speed = Balance.get_float("mage_spells.haste.speed_factor")
	_armor_factor = Balance.get_float("mage_spells.armor.damage_taken_factor")
	_orb_start_scale = Balance.get_float("look.orb_start_scale")
	_ward_chance = Balance.get_float("mage_spells.ward.chance")
	_ward_duration = Balance.get_float("mage_spells.ward.duration")
	_ward_factor = Balance.get_float("mage_spells.ward.damage_taken_factor")
	_ward_break_hits = Balance.get_int("mage_spells.ward.break_hits")
	_sprint_chance = Balance.get_float("mage_spells.sprint.chance")
	_sprint_count = Balance.get_int("mage_spells.sprint.count")
	_sprint_duration = Balance.get_float("mage_spells.sprint.duration")
	_sprint_speed = Balance.get_float("mage_spells.sprint.speed_factor")
	_sprint_min_distance = Balance.get_float("mage_spells.sprint.min_player_distance")
	_spear_player_stun = Balance.get_float("enemies.spear.charge.player_stun")
	_charge_gap = Balance.get_float("enemies.spear.charge.charge_gap")
	_empower_chance = Balance.get_float("mage_spells.empower.chance")
	_empower_count = Balance.get_int("mage_spells.empower.count")
	_empower_duration = Balance.get_float("mage_spells.empower.duration")
	_create_pool()
	add_child(archers)
	archers.setup(self)


## Verbindet den Manager mit Spieler und Arena (ruft main.gd beim Start auf).
func setup(p_player: Node3D, arena: Node) -> void:
	player = p_player
	_wall_half_size = arena.get_half_size() - Vector2(_radius, _radius)
	for circle: Vector3 in arena.get_pillar_circles():
		_pillar_centers.append(Vector2(circle.x, circle.y))
		_pillar_radii.append(circle.z + _radius)


## Verbindet die Angriffe mit Parade (Schwert) und Sichtfeld (Kamera). Ruft main.gd beim Start auf.
func set_combat(p_defender: Object, p_view: CameraRig) -> void:
	defender = p_defender
	view = p_view


## Holt einen Gegner aus dem Pool und stellt ihn an "world_pos".
## Gibt seine feste id zurück, oder 0, wenn der Pool leer ist.
## exact = true: ohne Zufallsversatz (für Tests).
## emerge = so weit versetzt erscheint er zuerst (er läuft sichtbar aus dem Tor), nur Optik.
func spawn(type: Type, world_pos: Vector3, exact: bool = false, emerge := Vector3.ZERO) -> int:
	var free: Array = _pool[type]
	if free.is_empty():
		_recycle_dead(type)
	if free.is_empty():
		push_warning("Gegner-Pool leer für Typ %d. Pool-Größe in balance.json erhöhen." % type)
		return 0
	var visual: EnemyFigure = free.pop_back()
	var pos := Vector2(world_pos.x, world_pos.z)
	if not exact:
		# Kleiner Zufallsversatz, damit zwei Gegner nie exakt auf demselben Punkt stehen.
		pos += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _spawn_jitter
	visual.rotation = Vector3.ZERO
	_reset_look(visual)
	visual.emerge = emerge
	visual.position = Vector3(pos.x, 0.0, pos.y) + emerge
	visual.visible = true
	visual.reset_physics_interpolation()
	_visuals.append(visual)
	_positions.append(pos)
	_velocities.append(Vector2.ZERO)
	_types.append(type)
	_healths.append(_max_hp[type])
	_knockbacks.append(Vector2.ZERO)
	_attack_states.append(AttackState.IDLE)
	_attack_timers.append(_first_attack_delay)
	_attack_lengths.append(0.0)
	_flashing.append(0)
	_ids.append(_next_id)
	_next_id += 1
	# HP-Leiste erst nach dem ersten Treffer zeigen.
	var bar: GeometryInstance3D = visual.get_node("HealthBar")
	bar.visible = false
	bar.set_instance_shader_parameter(&"health", 1.0)
	bar.set_instance_shader_parameter(&"ghost", 1.0)
	_bars.append(bar)
	_ghosts.append(_max_hp[type])
	_ghost_timers.append(0.0)
	_cast_left.append(0.0)
	_cast_wait.append(_first_cast_wait)
	_buffs.append(Buff.NONE)
	_buff_left.append(0.0)
	_orbs.append(visual.get_node_or_null("Orb"))
	_rings.append(visual.get_node_or_null("BuffRing"))
	# Neue Gegner schauen gleich zum Spieler (wichtig für den Schild).
	var to_player := Vector2(player.global_position.x, player.global_position.z) - pos if player != null else Vector2.ZERO
	_facings.append(atan2(-to_player.x, -to_player.y) if to_player.length_squared() > 0.0001 else 0.0)
	visual.rotation.y = _facings[_facings.size() - 1]
	_charge_dirs.append(Vector2.ZERO)
	_charge_left.append(0.0)
	_charge_wait.append(_charge_first_wait if type != Type.ARCHER else Balance.get_float("enemies.archer.first_wait") * randf_range(0.7, 1.4))
	_groups.append(0)
	_charged.append(0)
	_charge_homing.append(0)
	_wards.append(0.0)
	_ward_hits.append(0)
	_ward_nodes.append(visual.get_node_or_null("Ward"))
	if type == Type.GIANT:
		if _giant == null:
			_giant = GiantBrain.new(self)
		_giant.fury = giant_fury
		giant_fury = 0
		_giant.begin(_ids.size() - 1)
	return _ids[_ids.size() - 1]


## Nimmt Gegner Nummer "index" aus dem Spiel. Ohne fall_direction verschwindet er sofort und
## sein Modell geht zurück in den Pool. Mit fall_direction (er wurde getötet) kippt er erst in
## diese Richtung um und sinkt in den Boden (siehe _update_dying).
func despawn(index: int, fall_direction := Vector2.ZERO) -> void:
	var visual := _visuals[index]
	if _types[index] == Type.GIANT:
		_giant.end()
	if fall_direction == Vector2.ZERO:
		_return_to_pool(visual, _types[index])
	else:
		_start_dying(visual, _types[index], fall_direction)
	# Den letzten Gegner an die freie Stelle setzen, dann das Ende abschneiden (schnell).
	var last := _visuals.size() - 1
	_visuals[index] = _visuals[last]
	_positions[index] = _positions[last]
	_velocities[index] = _velocities[last]
	_types[index] = _types[last]
	_healths[index] = _healths[last]
	_knockbacks[index] = _knockbacks[last]
	_attack_states[index] = _attack_states[last]
	_attack_timers[index] = _attack_timers[last]
	_attack_lengths[index] = _attack_lengths[last]
	_flashing[index] = _flashing[last]
	_ids[index] = _ids[last]
	_bars[index] = _bars[last]
	_ghosts[index] = _ghosts[last]
	_ghost_timers[index] = _ghost_timers[last]
	_cast_left[index] = _cast_left[last]
	_cast_wait[index] = _cast_wait[last]
	_buffs[index] = _buffs[last]
	_buff_left[index] = _buff_left[last]
	_orbs[index] = _orbs[last]
	_rings[index] = _rings[last]
	_facings[index] = _facings[last]
	_charge_dirs[index] = _charge_dirs[last]
	_charge_left[index] = _charge_left[last]
	_charge_wait[index] = _charge_wait[last]
	_groups[index] = _groups[last]
	_charged[index] = _charged[last]
	_charge_homing[index] = _charge_homing[last]
	_wards[index] = _wards[last]
	_ward_hits[index] = _ward_hits[last]
	_ward_nodes[index] = _ward_nodes[last]
	_wards.remove_at(last)
	_ward_hits.remove_at(last)
	_ward_nodes.remove_at(last)
	_facings.remove_at(last)
	_charge_dirs.remove_at(last)
	_charge_left.remove_at(last)
	_charge_wait.remove_at(last)
	_groups.remove_at(last)
	_charged.remove_at(last)
	_charge_homing.remove_at(last)
	_cast_left.remove_at(last)
	_cast_wait.remove_at(last)
	_buffs.remove_at(last)
	_buff_left.remove_at(last)
	_orbs.remove_at(last)
	_rings.remove_at(last)
	_bars.remove_at(last)
	_ghosts.remove_at(last)
	_ghost_timers.remove_at(last)
	_visuals.remove_at(last)
	_positions.remove_at(last)
	_velocities.remove_at(last)
	_types.remove_at(last)
	_healths.remove_at(last)
	_knockbacks.remove_at(last)
	_attack_states.remove_at(last)
	_attack_timers.remove_at(last)
	_attack_lengths.remove_at(last)
	_flashing.remove_at(last)
	_ids.remove_at(last)


func clear() -> void:
	for i in range(_visuals.size() - 1, -1, -1):
		despawn(i)
	for entry in _dying:
		_return_to_pool(entry["visual"], entry["type"])
	_dying.clear()
	_late.clear()
	_lifted.clear()
	_dragged.clear()
	_exposed.clear()
	_poise.clear()
	frenzy_left = 0.0
	archers.clear()
	_last_melee_hit = -1000.0 # neuer Run: noch kein Nahkampf
	_spear_gap_left = 0.0


## Für Tests: Wie viele tote Gegner kippen gerade noch um?
func get_dying_count() -> int:
	return _dying.size()


## Anzahl aktiver Gegner, optional nur von einem Typ.
func get_count(type: int = -1) -> int:
	if type < 0:
		return _positions.size()
	return _types.count(type)


func get_positions() -> PackedVector2Array:
	return _positions


func get_types() -> PackedInt32Array:
	return _types


func get_radius(index := -1) -> float:
	return _radius + (_extra(index) if index >= 0 else 0.0)


## So viel dicker als ein normaler Gegner ist dieser hier (Riese und Champion).
func _extra(i: int) -> float:
	match _types[i]:
		Type.GIANT:
			return _giant_extra
		Type.CHAMPION:
			return _champion_extra
	return 0.0


## So viele Sekunden wirkt eine Betäubung bei Gegner i wirklich (0 = gar nicht). In späten Stufen des
## Endlos-Modus erholen sich alle schneller (Settings.stun_time). Einen Champion bringt beim Ausholen
## nichts aus dem Tritt, sonst wankt er nur kurz und ist danach eine Weile standfest.
func _resist(i: int, seconds: float, strong := false) -> float:
	if _types[i] != Type.CHAMPION:
		return seconds * Settings.stun_time
	var id := _ids[i]
	if not strong and (_attack_states[i] == AttackState.WINDUP or _poise.get(id, 0.0) > _clock):
		return 0.0
	var short := seconds * Balance.get_float("enemies.champion.stun_factor")
	_poise[id] = _clock + short + Balance.get_float("enemies.champion.poise_time")
	return short


## Winkel zwischen Blick und Gegner. Ein breiter Körper zählt schon, wenn nur sein Rand im Bogen steht.
func _angle_to(i: int, forward: Vector2, offset: Vector2) -> float:
	var angle := absf(forward.angle_to(offset))
	if _types[i] == Type.GIANT:
		angle = maxf(0.0, angle - atan2(_giant_extra + _radius, maxf(0.1, offset.length())))
	return angle


func has_type(type: int) -> bool:
	return _types.has(type)


## Index des Riesen, -1 = keiner da.
func get_boss_index() -> int:
	return _types.find(Type.GIANT)


## Dorthin schaut der Riese (für die Druckwelle seines Schreis).
func get_boss_forward() -> Vector3:
	return _giant.get_forward()


## {} = kein Riese da, sonst {"health": 0..1, "enraged": bool, "index": int}.
func get_boss_info() -> Dictionary:
	var index := get_boss_index()
	if index < 0:
		return {}
	return {
		"health": maxf(0.0, _healths[index]) / float(_max_hp[Type.GIANT]), "enraged": _giant.enraged, "index": index,
		"stance": _giant.stance / _giant.get_stance_max(), "broken": _giant.broken, "execute": _giant.can_execute(), "down_left": _attack_timers[index] if _giant.broken else 0.0,
	}


## Kniet der Riese und wartet auf den Gnadenstoß?
func can_execute_boss() -> bool:
	return _giant != null and get_boss_index() >= 0 and _giant.can_execute()


## Gnadenstoß des Gladiators (LMB, solange er kniet). extra = Schaden aus Karten und Rage.
func execute_boss(extra: float) -> void:
	var index := get_boss_index()
	if index >= 0:
		_giant.execute(index, extra)


## Rüttelt an der Haltung des Riesen (Konter, Tornado).
func shake_boss(amount: float) -> void:
	if _giant != null and get_boss_index() >= 0:
		_giant.add_stance(amount)


## Der Riese ist tot: Alle anderen geben auf und sinken zu Boden (zählen nicht als Kills).
func rout() -> void:
	for i in range(_positions.size() - 1, -1, -1):
		if _types[i] != Type.GIANT:
			despawn(i, Vector2.RIGHT.rotated(randf() * TAU))


## Pool leer: das Modell des ältesten Toten dieser Art wieder benutzen.
func _recycle_dead(type: int) -> void:
	for k in _dying.size():
		if _dying[k]["type"] == type:
			var visual: EnemyFigure = _dying[k]["visual"]
			_dying.remove_at(k)
			_return_to_pool(visual, type)
			return


func get_healths() -> PackedFloat32Array:
	return _healths


func get_ids() -> PackedInt32Array:
	return _ids


## Für Tests und Anzeigen: {"visible": HP-Leiste sichtbar?, "health": 0..1, "ghost": 0..1 (Ende des weißen Streifens)}.
func get_bar_state(index: int) -> Dictionary:
	var max_hp: float = _max_hp[_types[index]]
	return {
		"visible": _bars[index].visible,
		"health": maxf(0.0, _healths[index]) / max_hp,
		"ghost": _ghosts[index] / max_hp,
	}


## Aktueller Index des Gegners mit dieser id, oder -1 (tot oder nie gespawnt).
func index_of_id(id: int) -> int:
	return _ids.find(id)


## Für Tests und Anzeigen: {"state": AttackState, "time_left": Sekunden im Zustand, "flashing": blitzt golden?}.
func get_attack_info(index: int) -> Dictionary:
	return {
		"state": _attack_states[index],
		"time_left": _attack_timers[index],
		"flashing": _flashing[index] == 1,
	}


## Alle Gegner, die gerade ausholen: [{"position": Vector3 (Brusthöhe), "parryable": bool, "time_left": s}].
## Die Bildrand-Pfeile zeigen davon die, die außerhalb des Sichtfelds stehen.
func get_threats() -> Array[Dictionary]:
	var threats: Array[Dictionary] = []
	for i in _positions.size():
		var state := _attack_states[i]
		if state != AttackState.WINDUP and state != AttackState.CHARGE_WINDUP and state != AttackState.CHARGING:
			continue
		var time_left := _attack_timers[i] if state == AttackState.WINDUP else 0.0
		if state != AttackState.WINDUP:
			# Speer-Ansturm: bis zum Losstürmen plus die Laufzeit bis zum Spieler (grob).
			var player_pos := Vector2(player.global_position.x, player.global_position.z) if player != null else _positions[i]
			var run := maxf(0.0, _positions[i].distance_to(player_pos) - _charge_hit_range) / _charge_speed
			time_left = run + (_attack_timers[i] if state == AttackState.CHARGE_WINDUP else 0.0)
		threats.append({
			"position": Vector3(_positions[i].x, _hit_height * 0.7, _positions[i].y),
			"parryable": true, # Rekruten, Schildträger und Speerkämpfer sind parierbar.
			"time_left": time_left,
		})
	if player != null:
		threats.append_array(archers.threats(Vector2(player.global_position.x, player.global_position.z)))
	var boss := get_boss_index()
	if boss >= 0 and not _giant.get_threat(boss).is_empty():
		threats.append(_giant.get_threat(boss))
	return threats


## Für Tests: Drehung der Waffe (Bogenmaß, + = nach oben gehoben). 0 bei Gegnern ohne Waffe.
func get_weapon_angle(index: int) -> float:
	return _visuals[index].get_weapon_angle()


## Blickrichtung des Gegners auf dem Boden (Länge 1).
func get_facing(index: int) -> Vector2:
	return Vector2(-sin(_facings[index]), -cos(_facings[index]))


## Für Tests: Gegner sofort in diese Richtung drehen (z. B. Schildträger mit dem Rücken zum Spieler).
func set_facing(index: int, direction: Vector2) -> void:
	_facings[index] = atan2(-direction.x, -direction.y)
	_visuals[index].rotation.y = _facings[index]


## Für Tests und Anzeigen (Speerkämpfer): {"state": AttackState, "charge_left": Meter, "wait": Sekunden bis
## zum nächsten Ansturm, "group": Nummer des gemeinsamen Ansturms (0 = keiner), "charged": schon gestürmt?,
## "direction": Richtung des Ansturms}.
func get_spear_info(index: int) -> Dictionary:
	return {
		"state": _attack_states[index],
		"charge_left": _charge_left[index],
		"wait": _charge_wait[index],
		"group": _groups[index],
		"charged": _charged[index] == 1,
		"direction": _charge_dirs[index],
	}


func is_stunned(index: int) -> bool:
	return _attack_states[index] == AttackState.STUNNED


## Nahkampf-Regel der Magier: Hat der Spieler in den letzten melee_window Sekunden einen Gegner im
## Umkreis von melee_radius Metern getroffen? Dann segnen die Magier die Menge, sonst verfluchen sie ihn.
func is_melee_engaged() -> bool:
	return _clock - _last_melee_hit <= _melee_window


## Für Tests und Anzeigen (nur Magier): {"casting": zaubert gerade?, "progress": 0..1, "wait": Sekunden
## bis zum nächsten Zauber, "orb_visible": Kugel zu sehen?, "blessing": Kugel blau (Segen)?}.
func get_mage_info(index: int) -> Dictionary:
	var orb := _orbs[index]
	return {
		"casting": _cast_left[index] > 0.0,
		"progress": 1.0 - _cast_left[index] / _cast_time if _cast_left[index] > 0.0 else 0.0,
		"wait": _cast_wait[index],
		"orb_visible": orb != null and orb.visible,
		"blessing": orb != null and orb.material_override == _bless_material,
	}


## Für Tests: Segen des Gegners (Buff, NONE = keiner) und ob sein blauer Ring zu sehen ist.
func get_buff(index: int) -> int:
	return _buffs[index]


func is_buff_ring_visible(index: int) -> bool:
	return _rings[index] != null and _rings[index].visible


## Für Tests: Zauber dieses Magiers sofort beginnen lassen.
func start_cast(index: int) -> void:
	_cast_wait[index] = 0.0
	_begin_cast(index)


## Segnet einen Rekruten oder Speerkämpfer (Magier und Schildträger nicht). Ein neuer Segen ersetzt
## den alten. Sprint bekommen nur Rekruten. duration < 0 = Standard-Dauer des Segens.
func apply_buff(index: int, kind: int, duration := -1.0) -> void:
	if not _can_be_blessed(index) or (kind == Buff.SPRINT and _types[index] != Type.RECRUIT):
		return
	_buffs[index] = kind
	if duration < 0.0:
		duration = _sprint_duration if kind == Buff.SPRINT else _buff_duration
	_buff_left[index] = duration
	_rings[index].visible = true


# --- Treffer-Abfragen (vom Schwert benutzt). Alles auf dem Boden (x, z) gerechnet. ---

## Bester Gegner für einen Einzelziel-Schlag: in Reichweite, im Bogen vor dem Spieler,
## möglichst nah an der Blickrichtung. -1 = keiner.
func find_best_in_front(center: Vector2, forward: Vector2, reach: float, arc_deg: float) -> int:
	var best := -1
	var best_angle := deg_to_rad(arc_deg) * 0.5
	for i in _positions.size():
		var offset := _positions[i] - center
		var far := reach + _extra(i)
		if offset.length_squared() > far * far:
			continue
		var angle := _angle_to(i, forward, offset)
		if angle <= best_angle:
			best_angle = angle
			best = i
	return best


## Nächster betäubter Gegner im Bogen vor dem Spieler (Ziel des Konters). -1 = keiner.
func find_stunned_in_front(center: Vector2, forward: Vector2, reach: float, arc_deg: float) -> int:
	var best := -1
	var best_sq := reach * reach
	var half_arc := deg_to_rad(arc_deg) * 0.5 + 0.001 # bei 360 Grad zählt auch genau hinten
	for i in _positions.size():
		if _attack_states[i] != AttackState.STUNNED:
			continue
		var offset := _positions[i] - center
		var distance_sq := offset.length_squared()
		if _types[i] == Type.GIANT:
			# Seine Keule reicht weit, darum darf auch der Konter von weiter weg kommen.
			distance_sq = pow(maxf(0.0, offset.length() - _giant_extra - COUNTER_BONUS), 2.0)
		if distance_sq <= best_sq and _angle_to(i, forward, offset) <= half_arc:
			best_sq = distance_sq
			best = i
	return best


## Alle Gegner im Kreisbogen vor dem Spieler (Cleave).
func find_in_arc(center: Vector2, forward: Vector2, radius: float, arc_deg: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var half_arc := deg_to_rad(arc_deg) * 0.5 + 0.001 # bei 360 Grad zählt auch genau hinten
	for i in _positions.size():
		var offset := _positions[i] - center
		var far := radius + _extra(i)
		if offset.length_squared() <= far * far and _angle_to(i, forward, offset) <= half_arc:
			found.append(i)
	return found


## Alle Gegner, deren Körper den Kreis berührt (Einschlag des Wurfs).
func find_in_circle(center: Vector2, radius: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var limit := radius + _radius
	for i in _positions.size():
		var far := limit + _extra(i)
		if _positions[i].distance_squared_to(center) <= far * far:
			found.append(i)
	return found


## Alle Gegner, deren Körper die Strecke a→b berührt (Rückzug des Wurfs). "width" = halbe Breite.
func find_near_segment(a: Vector2, b: Vector2, width: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var limit := width + _radius
	for i in _positions.size():
		var closest := Geometry2D.get_closest_point_to_segment(_positions[i], a, b)
		var far := limit + _extra(i)
		if _positions[i].distance_squared_to(closest) <= far * far:
			found.append(i)
	return found


## Strahl gegen alle Gegner (stehende Zylinder bis hit_height).
## Gibt {"index": i, "distance": d} des ersten Treffers zurück, oder {} wenn keiner.
func raycast(origin: Vector3, direction: Vector3, max_distance: float) -> Dictionary:
	var o := Vector2(origin.x, origin.z)
	var d := Vector2(direction.x, direction.z)
	var a := d.length_squared()
	if a < 0.000001:
		return {}
	var best_distance := max_distance
	var best := -1
	for i in _positions.size():
		var f := o - _positions[i]
		var b := 2.0 * f.dot(d)
		var body := _radius + _extra(i)
		var c := f.length_squared() - body * body
		var discriminant := b * b - 4.0 * a * c
		if discriminant < 0.0:
			continue
		var t := (-b - sqrt(discriminant)) / (2.0 * a)
		if t < 0.0:
			continue
		var y := origin.y + direction.y * t
		if t < best_distance and y >= 0.0 and y <= (_hit_height if _types[i] != Type.GIANT else 4.8):
			best_distance = t
			best = i
	if best < 0:
		return {}
	return {"index": best, "distance": best_distance}


## Trifft die Gegner in "indices": Schaden und Rückstoß.
## push_origins: ein Punkt für alle oder ein Punkt pro Gegner. Der Rückstoß zeigt von dort weg.
## shield_applies = true (nur der Linksklick des Schwerts): Kommt der Treffer von vorne, halbiert der Schild des
## Schildträgers den Schaden. Tote Gegner werden danach entfernt. Gibt die Zahl der Kills zurück.
func hit(indices: PackedInt32Array, damage: float, knockback: float, push_origins: PackedVector2Array, shield_applies: bool = false) -> int:
	var dead := PackedInt32Array()
	var fall_directions := {} # Index -> Richtung, in die der Tote umkippt (vom Treffer weg)
	last_damage_dealt = 0.0
	var player_pos := Vector2(player.global_position.x, player.global_position.z) if player != null else Vector2.ZERO
	for k in indices.size():
		var i := indices[k]
		var origin := push_origins[0] if push_origins.size() == 1 else push_origins[k]
		var away := _positions[i] - origin
		# Ein stürmender Speerkämpfer lässt sich nicht aufhalten (nur parieren oder töten).
		if away.length_squared() > 0.000001 and _attack_states[i] != AttackState.CHARGING:
			_knockbacks[i] += away.normalized() * knockback * _push_factor(i) * (1.0 - Settings.grit)
		if _types[i] != Type.CHAMPION: # der läuft einfach weiter
			_velocities[i] *= Settings.grit
		# Nahkampf-Regel: Treffer an einem Gegner in der Nähe des Spielers.
		if player != null and _positions[i].distance_squared_to(player_pos) <= _melee_radius * _melee_radius:
			_last_melee_hit = _clock
		# Ein Treffer bricht den Zauber eines Magiers ab.
		if _cast_left[i] > 0.0:
			_cancel_cast(i, _interrupt_wait)
		if _attack_states[i] == AttackState.AIMING:
			archers.interrupt(i)
		# Segen "armor": Der Rekrut nimmt weniger Schaden.
		var taken := damage * (_armor_factor if _buffs[i] == Buff.ARMOR else 1.0) / Settings.toughness * get_exposure(i)
		# Schutzschild eines Magiers: aus der Ferne wenig Schaden, nach break_hits Treffern platzt er.
		# Aus der Nähe (Nahkampf-Regel, melee_radius) geht der Treffer voll durch und er platzt sofort.
		if _wards[i] > 0.0:
			if player != null and _positions[i].distance_squared_to(player_pos) <= _melee_radius * _melee_radius:
				_break_ward(i)
			else:
				taken *= _ward_factor
				_ward_hits[i] -= 1
				if _ward_hits[i] <= 0:
					_break_ward(i)
		if _types[i] == Type.GIANT:
			taken = _giant.take(taken)
		var blocked := shield_applies and is_shield_facing(i, origin)
		if blocked:
			taken *= _shield_tap_factor
		last_damage_dealt += clampf(taken, 0.0, maxf(0.0, _healths[i]))
		_healths[i] -= taken
		if _healths[i] <= 0.0:
			dead.append(i)
			fall_directions[i] = away.normalized() if away.length_squared() > 0.000001 else Vector2.RIGHT.rotated(float(i))
		else:
			_show_damage(i)
			_visuals[i].flash_hit()
		var push := away.normalized() if away.length_squared() > 0.000001 else Vector2.RIGHT
		enemy_struck.emit(Vector3(_positions[i].x, 0.0, _positions[i].y), Vector3(push.x, 0.0, push.y), _types[i], _healths[i] <= 0.0, blocked)
	if not indices.is_empty():
		enemies_hit.emit(indices.size())
	# Von hinten nach vorne entfernen, damit die übrigen Indizes gültig bleiben.
	dead.sort()
	# Wer stirbt, fliegt: je mehr Rückstoß der Treffer hat, desto weiter (in den alten Checks aus).
	_death_push = Vector2(clampf(1.4 + knockback * 1.5, 0.0, 9.5), clampf(1.6 + knockback * 1.1, 0.0, 6.5) * death_lift) if Settings.extras else Vector2.ZERO
	death_lift = 1.0
	for k in range(dead.size() - 1, -1, -1):
		var i := dead[k]
		var died_at := Vector3(_positions[i].x, 0.0, _positions[i].y)
		var was_boss := _types[i] == Type.GIANT
		enemy_killed.emit(_types[i], died_at)
		despawn(i, fall_directions[i])
		if was_boss:
			boss_died.emit.call_deferred(died_at) # erst wenn dieser Treffer fertig gerechnet ist
	_death_push = Vector2.ZERO
	return dead.size()


## Hält der Schildträger seinen Schild in Richtung "from" (im Bogen front_arc_deg vor ihm)?
func is_shield_facing(index: int, from: Vector2) -> bool:
	if _types[index] != Type.SHIELD:
		return false
	var offset := from - _positions[index]
	if offset.length_squared() < 0.000001:
		return true
	return get_facing(index).dot(offset.normalized()) >= _shield_front_cos


## Rückstoß auf den Schildträger wirkt nur zur Hälfte.
func _push_factor(i: int) -> float:
	if _types[i] == Type.GIANT:
		return 0.0
	if _types[i] == Type.CHAMPION:
		return Balance.get_float("enemies.champion.knockback_factor")
	return _shield_push_factor if _types[i] == Type.SHIELD else 1.0


func _physics_process(delta: float) -> void:
	var start_usec := Time.get_ticks_usec()
	_update(delta)
	_update_bars(delta)
	_update_dying(delta)
	last_update_ms = (Time.get_ticks_usec() - start_usec) / 1000.0


## Der Gladiator liegt am Boden: Alle bleiben stehen und recken die Waffen in die Luft.
func _celebrate(delta: float, player_pos: Vector2) -> void:
	for i in _positions.size():
		_velocities[i] = Vector2.ZERO
		_set_flash(i, false)
		var wave := 0.55 + 0.45 * sin(_clock * 9.0 + _ids[i] * 1.7)
		_visuals[i].set_pose("rest", "raised", wave)
		_visuals[i].set_arms_up(wave)
		var to_player := player_pos - _positions[i]
		_visuals[i].rotation = Vector3(-0.08 * wave, lerp_angle(_visuals[i].rotation.y, atan2(-to_player.x, -to_player.y), minf(1.0, delta * 6.0)), 0.0)
		_visuals[i].position = Vector3(_positions[i].x, 0.12 * maxf(0.0, wave - 0.6) * _visuals[i].scale.x, _positions[i].y) + _visuals[i].step_emerge(delta)


func _return_to_pool(visual: EnemyFigure, type: int) -> void:
	visual.visible = false
	visual.rotation = Vector3.ZERO
	_reset_look(visual)
	_pool[type].append(visual)


## Kein Aufblitzen, keine Zauber-Zeichen, Waffe in Ruhehaltung.
func _reset_look(visual: EnemyFigure) -> void:
	visual.reset()
	_hide_spell_look(visual)


func _start_dying(visual: EnemyFigure, type: int, fall_direction: Vector2) -> void:
	visual.set_gold(false)
	visual.flash_hit()
	_hide_spell_look(visual)
	(visual.get_node("HealthBar") as Node3D).visible = false
	var dir := Vector3(fall_direction.x, 0.0, fall_direction.y).normalized()
	var entry := {
		"visual": visual,
		"type": type,
		"time": 0.0,
		"from": visual.position,
		"basis": Basis(Vector3.UP, visual.rotation.y).scaled(visual.scale),
		"dir": dir,
		# Um diese waagerechte Achse an den Füßen kippt er, sodass der Kopf in Richtung "dir" fällt.
		"axis": Vector3.UP.cross(dir).normalized(),
	}
	if type != Type.GIANT and (_death_push != Vector2.ZERO or visual.position.y > 0.1):
		var push := maxf(0.8, _death_push.x) * randf_range(0.75, 1.25)
		var up := _death_push.y * randf_range(0.8, 1.2)
		var height := maxf(0.0, visual.position.y)
		var flight := (up + sqrt(up * up + 2.0 * DEATH_GRAVITY * height)) / DEATH_GRAVITY
		entry["pos"] = visual.position
		entry["velocity"] = dir * push + Vector3.UP * up
		entry["flight"] = maxf(0.05, flight)
		entry["air"] = 0.0
		# Lange Flüge: Er überschlägt sich einmal ganz.
		entry["turn"] = PI * 0.5 + (TAU if flight > 0.62 else 0.0)
	_dying.append(entry)


## Umkippen wie ein gefällter Baum (erst langsam, dann schneller), dabei ein Stück vom Treffer
## wegrutschen, kurz liegen bleiben, dann in den Boden sinken. Danach zurück in den Pool.
func _update_dying(delta: float) -> void:
	for k in range(_dying.size() - 1, -1, -1):
		var entry: Dictionary = _dying[k]
		if entry.has("pos") and not entry.has("landed"):
			_fly_dead(entry, delta)
			continue
		entry["time"] += delta
		var time: float = entry["time"]
		var visual: EnemyFigure = entry["visual"]
		var giant: bool = entry["type"] == Type.GIANT
		var fall_time := _death_fall if not giant else 1.25
		var fall := clampf(time / fall_time, 0.0, 1.0)
		# Der Riese bleibt liegen, bis ein neuer Run beginnt.
		var sink := clampf((time - _death_fall - _death_lie) / _death_sink, 0.0, 1.0) if not giant else 0.0
		if giant and fall >= 1.0 and not entry.has("down"):
			entry["down"] = true
			boss_event.emit("fall", visual.position + entry["dir"] * 2.0)
		# Er behält seine Blickrichtung und kippt dabei um.
		if entry.has("landed"):
			# Wer liegt, kostet fast nichts mehr: In großen Schlachten liegen hier 200 Tote gleichzeitig.
			if time < _death_fall + 0.25:
				visual.go_limp(1.0, delta) # das weiße Aufblitzen klingt noch aus
			if sink > 0.0:
				visual.position = entry["from"] + Vector3.DOWN * (_sink_depth * sink)
			if sink >= 1.0:
				_dying.remove_at(k)
				_return_to_pool(visual, entry["type"])
			continue
		visual.basis = Basis(entry["axis"], fall * fall * PI * 0.5) * (entry["basis"] as Basis)
		visual.go_limp(fall, delta)
		visual.position = entry["from"] + entry["dir"] * (_death_slide * fall)
		if fall >= 1.0 and not giant:
			entry["landed"] = true
			entry["from"] = visual.position


## Ein Toter im Flug: weg vom Treffer durch die Luft, kippt dabei um (oder überschlägt sich), prallt
## einmal leicht auf und bleibt liegen.
func _fly_dead(entry: Dictionary, delta: float) -> void:
	var visual: EnemyFigure = entry["visual"]
	var velocity: Vector3 = entry["velocity"]
	var pos: Vector3 = entry["pos"]
	velocity.y -= DEATH_GRAVITY * delta
	pos += velocity * delta
	var flat := _resolve_walls(Vector2(pos.x, pos.z))
	pos = Vector3(flat.x, pos.y, flat.y)
	entry["air"] += delta
	if pos.y <= 0.0:
		pos.y = 0.0
		if velocity.y < -4.0 and not entry.has("bounced"):
			entry["bounced"] = true
			enemy_dropped.emit(pos, minf(1.0, -velocity.y / 9.0))
			velocity = Vector3(velocity.x * 0.45, -velocity.y * 0.22, velocity.z * 0.45)
		else:
			entry["landed"] = true
			entry["time"] = _death_fall
	entry["velocity"] = velocity
	entry["pos"] = pos
	var progress := minf(1.0, entry["air"] / float(entry["flight"]))
	var turn := Basis(entry["axis"], float(entry["turn"]) * progress)
	visual.basis = turn * (entry["basis"] as Basis)
	# Er dreht sich um seine Mitte, nicht um die Füße.
	visual.position = pos + Vector3.UP * lerpf(DEATH_CENTER, 0.0, progress) - turn * Vector3.UP * DEATH_CENTER * (1.0 - progress)
	entry["from"] = visual.position
	visual.go_limp(progress, delta)


# --- In der Luft (Himmelsfall des Hammers) ---

## Reißt Gegner i "height" Meter in die Luft. Er zappelt dort "seconds" Sekunden betäubt und fällt dann.
func lift(i: int, height: float, seconds: float) -> void:
	if i < 0 or i >= _positions.size() or _types[i] == Type.GIANT:
		return
	stun(i, seconds + 0.4, _positions[i])
	_lifted[_ids[i]] = {"height": 0.0, "goal": height * randf_range(0.7, 1.25), "left": seconds, "fall": 0.0}


## Alle in der Luft stürzen sofort ab.
func is_lifted(i: int) -> bool:
	return i >= 0 and i < _ids.size() and _lifted.has(_ids[i])


func drop_lifted() -> void:
	for id: int in _lifted:
		_lifted[id]["left"] = 0.0
		_lifted[id]["fall"] = 16.0


## Höhe von Gegner i über dem Boden (0 = steht), einen Takt weiter gerechnet.
func _step_lift(i: int, delta: float) -> float:
	var id := _ids[i]
	if not _lifted.has(id):
		return 0.0
	var entry: Dictionary = _lifted[id]
	entry["left"] -= delta
	if entry["left"] > 0.0:
		entry["height"] = lerpf(entry["height"], entry["goal"] + sin(_clock * 3.0 + id) * 0.12, 1.0 - exp(-delta * 7.0))
		return entry["height"]
	entry["fall"] += DEATH_GRAVITY * delta
	entry["height"] -= entry["fall"] * delta
	if entry["height"] <= 0.0:
		_lifted.erase(id)
		return 0.0
	return entry["height"]


## Treffer anzeigen: HP-Leiste einblenden. Der weiße Streifen bleibt auf dem alten Stand stehen
## (bei schnellen Treffern hintereinander wächst er), bis ghost_hold Sekunden ohne Treffer vergangen sind.
func _show_damage(i: int) -> void:
	var max_hp: float = _max_hp[_types[i]]
	_ghost_timers[i] = _ghost_hold
	_bars[i].visible = true
	_bars[i].set_instance_shader_parameter(&"health", _healths[i] / max_hp)
	_bars[i].set_instance_shader_parameter(&"ghost", _ghosts[i] / max_hp)


## Weißen Schadens-Streifen nach der Wartezeit zügig auf den aktuellen HP-Stand schrumpfen lassen.
func _update_bars(delta: float) -> void:
	for i in _positions.size():
		if _ghosts[i] <= _healths[i]:
			continue
		if _ghost_timers[i] > 0.0:
			_ghost_timers[i] -= delta
			continue
		var max_hp: float = _max_hp[_types[i]]
		_ghosts[i] = maxf(_healths[i], _ghosts[i] - _ghost_shrink * max_hp * delta)
		_bars[i].set_instance_shader_parameter(&"ghost", _ghosts[i] / max_hp)


func _update(delta: float) -> void:
	_clock += delta
	if player == null:
		return
	var player_pos := Vector2(player.global_position.x, player.global_position.z)
	var player_velocity := (player_pos - _last_player_pos) / delta if _last_player_pos != Vector2.INF else Vector2.ZERO
	_last_player_pos = player_pos
	if _positions.is_empty():
		_late.clear()
		archers.update(delta, player_pos, player_velocity) # fliegende Pfeile
		archers.flush()
		return
	if celebrating:
		_celebrate(delta, player_pos)
		return
	_rebuild_grid()

	var knockback_step := minf(1.0, _knockback_speed * delta)
	var crowded := _positions.size() > CROWD
	var tick := Engine.get_physics_frames()
	for i in _positions.size():
		if _types[i] == Type.GIANT:
			continue # läuft und schlägt nach eigenen Regeln (GiantBrain)
		if _knockbacks[i].length_squared() > 0.0001:
			# Rückstoß: In jedem Takt einen Teil der restlichen Strecke fliegen. Solange taumelt er.
			var step := _knockbacks[i] * knockback_step
			_positions[i] += step
			_knockbacks[i] -= step
			continue
		var state := _attack_states[i]
		if state == AttackState.CHARGE_WINDUP or state == AttackState.CHARGE_RECOVER or state == AttackState.CHARGING or state == AttackState.AIMING:
			_velocities[i] = Vector2.ZERO # Speer senken, stürmen (_update_spears) oder verschnaufen
			continue
		if frozen or state == AttackState.STUNNED:
			continue
		# Bei Riesenmengen (Endlos-Modus) denkt jeder nur jeden zweiten Takt nach, das spart viel Zeit.
		if not crowded or (i + tick) % 2 == 0:
			_velocities[i] = _velocities[i].move_toward(_steer(i, player_pos), _acceleration * delta * (2.0 if crowded else 1.0))
		_positions[i] += _velocities[i] * delta

	_update_late(delta, player_pos)
	_update_attacks(delta, player_pos, player_velocity)
	_update_spears(delta, player_pos)
	_update_mages(delta, player_pos)
	archers.update(delta, player_pos, player_velocity.limit_length(9.0))
	_update_buffs(delta)
	var boss := get_boss_index()
	if boss >= 0:
		_giant.update(boss, delta, player_pos)

	for _iteration in (1 if crowded else _push_iterations):
		_resolve_enemy_overlaps()
	# Fliegt der Gladiator (Hammersprung), schiebt sein Körper unten niemanden weg.
	var airborne := defender != null and defender.has_method("is_airborne") and bool(defender.is_airborne())
	for i in _positions.size():
		if _types[i] == Type.GIANT:
			_positions[i] = _resolve_giant(_positions[i])
			continue
		if boss >= 0:
			_positions[i] = _push_out_of_circle(_positions[i], _positions[boss], _radius * 2.0 + _giant_extra)
		if airborne:
			_positions[i] = _resolve_walls(_positions[i])
		elif _types[i] == Type.CHAMPION: # hält mehr Abstand, sonst sieht man nur noch seinen Helm
			_positions[i] = _resolve_walls(_push_out_of_circle(_positions[i], player_pos, _player_radius + _radius + _champion_extra * 2.0))
		else:
			_positions[i] = _resolve_static(_positions[i], player_pos)
		_update_pose(i, player_pos, delta, 0.0 if _lifted.is_empty() else _step_lift(i, delta))
	archers.flush()
	if boss >= 0:
		_giant.flush()


## Nahkampf-Angriffe (KONZEPT §3) von Rekruten, Schildträgern und Speerkämpfern (Stich):
## Token vergeben, ausholen, zuschlagen, erholen, betäubt sein. Den Speer-Ansturm regelt _update_spears.
## Rennt der Spieler auf einen Gegner zu, holt der schon ein Stück früher aus (approach_time): Er leuchtet
## golden, wenn man ankommt, und man kann sofort parieren (Fabi 2026-12-28).
func _update_attacks(delta: float, player_pos: Vector2, player_velocity := Vector2.ZERO) -> void:
	var max_tokens := Settings.phase_int("max_tokens") + Settings.extra_tokens
	frenzy_left = maxf(0.0, frenzy_left - delta)
	if frenzy_left > 0.0:
		max_tokens += Balance.get_int("giant.bellow.frenzy_tokens")
	var tokens_used := 0
	var candidates: Array[int] = []
	var start_sq := _start_range * _start_range
	var running := player_velocity.length()
	if running > 40.0:
		running = 0.0 # umgesetzt (neuer Run, Test), nicht gelaufen
	var far_range := _start_range + minf(running, _approach_max) * _approach_time
	var far_sq := far_range * far_range
	for i in _positions.size():
		if _types[i] == Type.GIANT and _attack_states[i] != AttackState.STUNNED:
			continue
		match _attack_states[i]:
			AttackState.WINDUP:
				tokens_used += 1
				_attack_timers[i] -= delta
				_set_flash(i, _attack_timers[i] <= _warn_time)
				if _attack_timers[i] <= 0.0:
					_set_flash(i, false)
					_attack_states[i] = AttackState.RECOVER
					# Segen "haste": schneller wieder bereit (Ausholen bleibt gleich lang, die Parade bleibt lesbar).
					_attack_timers[i] = _recovers[_types[i]] * (_haste_recover if _buffs[i] == Buff.HASTE else 1.0)
					_attack_lengths[i] = _attack_timers[i]
					_strike(i, player_pos)
			AttackState.RECOVER:
				tokens_used += 1
				_attack_timers[i] -= delta
				if _attack_timers[i] <= 0.0:
					_attack_states[i] = AttackState.IDLE
					_attack_timers[i] = 0.0
			AttackState.STUNNED:
				_attack_timers[i] -= delta
				if _attack_timers[i] <= 0.0:
					_attack_states[i] = AttackState.IDLE
					_attack_timers[i] = _first_attack_delay
			AttackState.IDLE:
				if _types[i] == Type.MAGE or _types[i] == Type.ARCHER:
					continue
				var distance_sq := _positions[i].distance_squared_to(player_pos)
				if _types[i] == Type.CHAMPION:
					distance_sq = pow(maxf(0.0, sqrt(distance_sq) - _champion_reach), 2.0)
				if distance_sq > start_sq:
					var rushed := false
					if running > 1.0 and distance_sq <= far_sq:
						var closing := minf(player_velocity.dot((_positions[i] - player_pos) / sqrt(distance_sq)), _approach_max)
						rushed = closing > 1.0 and sqrt(distance_sq) <= _start_range + closing * _approach_time
					if not rushed:
						_attack_timers[i] = _first_attack_delay # außer Reichweite: Wartezeit beginnt von vorn
						continue
				_attack_timers[i] -= delta
				if _attack_timers[i] <= 0.0:
					candidates.append(i)
	if candidates.is_empty() or tokens_used >= max_tokens:
		return
	# Freie Token bekommt, wer am längsten wartet (am weitesten unter 0). So kommt jeder mal dran.
	candidates.sort_custom(func(a: int, b: int) -> bool: return _attack_timers[a] < _attack_timers[b])
	for i in candidates:
		if tokens_used >= max_tokens:
			break
		_start_windup(i)
		tokens_used += 1


## Ausholen. Außerhalb des Sichtfelds dauert es länger, und Bildrand-Pfeil und Warnton melden es.
func _start_windup(i: int) -> void:
	var length: float = _windups[_types[i]]
	var chest := Vector3(_positions[i].x, _hit_height * 0.7, _positions[i].y)
	if view != null and not view.is_in_view(chest, _view_margin):
		length += _outside_view_extra
		warnings_sent += 1
		attack_warned.emit(chest, true)
	length = _fit_strike_time(length)
	_attack_states[i] = AttackState.WINDUP
	_attack_timers[i] = length
	_attack_lengths[i] = length


## Salve oder Lücke: Wann darf ein neuer Schlag frühestens ankommen ("wanted" Sekunden ab jetzt)?
## Entweder genau gleichzeitig mit einem schon geplanten Schlag (eine Parade wehrt beide ab) oder
## mindestens strike_gap Sekunden neben allen anderen. Gewählt wird der früheste erlaubte Zeitpunkt.
## Die Restzeiten laufen für alle gleich ab, gleiche Werte treffen deshalb im selben Takt.
## Fabi 2026-12-10: Höchstens max_salvo Schläge in einer Salve. Sonst addieren sich viele kleine
## Treffer wieder zu einem großen Stück, und man fällt von über 20 % auf 0, ohne Rage zünden zu können.
func _fit_strike_time(wanted: float) -> float:
	var planned := PackedFloat32Array()
	for j in _positions.size():
		if _attack_states[j] == AttackState.WINDUP:
			planned.append(_attack_timers[j])
	if planned.is_empty():
		return wanted
	var options := PackedFloat32Array([wanted])
	for time in planned:
		if time >= wanted:
			options.append(time) # in die Salve einreihen
		if time + _strike_gap >= wanted:
			options.append(time + _strike_gap) # mit Lücke dahinter
	options.sort()
	for option in options:
		var fits := true
		var same := 0
		for time in planned:
			if option == time:
				same += 1
			elif absf(option - time) < _strike_gap - 0.0001:
				fits = false
				break
		if fits and same < _max_salvo + Settings.extra_tokens / 3:
			return option
	return options[options.size() - 1]


## Der Schlag kommt an. Steht der Spieler zu weit weg (zurückgewichen, Angreifer weggestoßen), geht er
## ins Leere. Sonst fragt der Manager den defender: pariert (Angreifer betäubt, taumelt ein Stück
## zurück) oder unverwundbar (Konter, Ulti, kurz nach einer Parade)? Sonst sitzt der Treffer (land_blow).
func _strike(i: int, player_pos: Vector2) -> void:
	enemy_swung.emit(Vector3(_positions[i].x, 0.0, _positions[i].y), _types[i])
	var reach := _hit_range + (_champion_reach if _types[i] == Type.CHAMPION else 0.0)
	if _positions[i].distance_squared_to(player_pos) > reach * reach:
		return
	if defender != null and defender.try_parry(_positions[i]):
		_parried(i, _stun_time, player_pos)
		return
	if is_player_safe():
		return
	var damage: float = _damages[_types[i]] * Settings.enemy_damage_factor()
	if _buffs[i] == Buff.FURY:
		damage *= _fury_factor # Segen "fury"
	land_blow(i, damage, _stun_time)


## Schlag abgewehrt: Der Angreifer ist betäubt.
func _parried(i: int, seconds: float, player_pos: Vector2) -> void:
	var from := Vector3(_positions[i].x, 0.0, _positions[i].y)
	if _types[i] == Type.GIANT:
		_giant.stagger(i)
	elif _types[i] == Type.CHAMPION:
		# Rüstung offen: lange betäubt und verwundbar, der Moment für den Konter.
		var open := Balance.get_float("enemies.champion.parry_stun")
		_stun(i, open, player_pos)
		_exposed[_ids[i]] = {"until": _clock + open, "factor": Balance.get_float("enemies.champion.parry_exposure")}
	else:
		_stun(i, seconds, player_pos)
	attack_parried.emit(from)


## Leertaste gedrückt (ruft das Schwert, das Parierfenster ist schon offen): Alles, was gerade golden
## leuchtet und nah genug ist, gilt sofort als pariert, nicht erst wenn der Schlag ankommt (Fabi 2026-12-28).
## Gibt zurück, wie viele Angriffe es waren.
func parry_glowing(player_pos: Vector2) -> int:
	if defender == null:
		return 0
	var count := 0
	for i in _positions.size():
		if _flashing[i] == 0:
			continue
		var distance := _positions[i].distance_to(player_pos)
		match _attack_states[i]:
			AttackState.WINDUP:
				if _types[i] == Type.GIANT:
					if _giant.can_be_parried(i, player_pos) and defender.try_parry(_positions[i]):
						_parried(i, 0.0, player_pos)
						count += 1
				elif distance <= _parry_reach and defender.try_parry(_positions[i]):
					_parried(i, _stun_time, player_pos)
					count += 1
			AttackState.CHARGING:
				if distance <= Balance.get_float("parry.charge_reach") and (player_pos - _positions[i]).dot(_charge_dirs[i]) > 0.0:
					_charge_contact(i, player_pos)
					count += 1
	if get_boss_index() >= 0:
		count += _giant.parry_near(player_pos)
	return count + archers.parry_near(player_pos)


## Wie lange (Sekunden) dauert es noch, bis der letzte Angriff ankommt, der schon golden leuchtet, aber
## noch weit weg ist (stürmender Speer, fliegender oder gespannter Pfeil)? 0 = keiner unterwegs.
## So lange hält das Schwert die Parade offen.
func get_incoming_time(player_pos: Vector2) -> float:
	var longest := archers.incoming_time(player_pos)
	if get_boss_index() >= 0:
		longest = maxf(longest, _giant.incoming_time(player_pos))
	for i in _positions.size():
		if _attack_states[i] == AttackState.CHARGING and _charge_homing[i] == 1:
			longest = maxf(longest, _positions[i].distance_to(player_pos) / _charge_speed)
	return longest


## Gerade unverwundbar (Konter, Ulti, die Sekundenbruchteile nach einer Parade)?
func is_player_safe() -> bool:
	return defender != null and defender.has_method("is_invulnerable") and defender.is_invulnerable()


## Ein Treffer sitzt, zählt aber erst nach late_grace Sekunden: So lange rettet eine knapp zu späte
## Parade noch (Fabi 2026-12-28: "Das muss perfekt funktionieren"). parry_stun = so lange ist der
## Angreifer betäubt, wenn sie kommt. push > 0: Der Spieler fliegt so weit in Richtung dir.
func land_blow(i: int, damage: float, parry_stun: float, dir := Vector2.ZERO, push := 0.0, stun_player := 0.0) -> void:
	var blow := {"id": _ids[i], "type": _types[i], "from": _positions[i], "damage": damage, "left": _late_grace, "dir": dir, "push": push, "stun": stun_player, "parry_stun": parry_stun}
	if _late_grace <= 0.0:
		_deliver(blow)
	else:
		_late.append(blow)


## Wartende Treffer: doch noch pariert, oder die Kulanz ist um. Stirbt der Angreifer vorher, verfällt er.
func _update_late(delta: float, player_pos: Vector2) -> void:
	for k in range(_late.size() - 1, -1, -1):
		var blow := _late[k]
		var index := index_of_id(blow["id"])
		if index < 0:
			_late.remove_at(k)
		elif defender != null and defender.try_parry(blow["from"]):
			_late.remove_at(k)
			_parried(index, blow["parry_stun"], player_pos)
		elif is_player_safe():
			_late.remove_at(k)
		else:
			blow["left"] -= delta
			if blow["left"] <= 0.0:
				_late.remove_at(k)
				_deliver(blow)


func _deliver(blow: Dictionary) -> void:
	var from: Vector2 = blow["from"]
	player_hit.emit(blow["damage"], blow["type"], Vector3(from.x, 0.0, from.y))
	if blow["push"] > 0.0:
		var dir: Vector2 = blow["dir"]
		player_knocked.emit(Vector3(dir.x, 0.0, dir.y), blow["push"], blow["stun"])


## Pariert: Der Angreifer ist "seconds" betäubt und taumelt ein Stück zurück.
func _stun(i: int, seconds: float, player_pos: Vector2) -> void:
	_attack_states[i] = AttackState.STUNNED
	_attack_timers[i] = seconds
	_velocities[i] = Vector2.ZERO
	_set_flash(i, false)
	var away := _positions[i] - player_pos
	if away.length_squared() > 0.000001:
		_knockbacks[i] += away.normalized() * _parry_knockback * _push_factor(i)


## Betäubt Gegner i für "seconds" (Schildansturm). Ein Ansturm des Speerkämpfers endet dabei, ein
## Zauber bricht ab. Er taumelt ein kleines Stück von "from" weg (wie nach einer Parade).
func stun(i: int, seconds: float, from: Vector2) -> void:
	if i < 0 or i >= _positions.size() or seconds <= 0.0 or _types[i] == Type.GIANT:
		return
	seconds = _resist(i, seconds)
	if seconds <= 0.0:
		return
	if _attack_states[i] == AttackState.CHARGING or _attack_states[i] == AttackState.CHARGE_WINDUP:
		_finish_charge(i)
	if _attack_states[i] == AttackState.AIMING:
		archers.interrupt(i)
	if _cast_left[i] > 0.0:
		_cancel_cast(i, _interrupt_wait)
	_stun(i, maxf(seconds, _attack_timers[i] if _attack_states[i] == AttackState.STUNNED else 0.0), from)


## Setzt Gegner i genau an "pos" (der Schild-Bulldozer schiebt ihn vor sich her): kein Rückstoß,
## kein eigenes Laufen in diesem Takt.
func carry(i: int, pos: Vector2) -> void:
	if i < 0 or i >= _positions.size() or _types[i] == Type.GIANT:
		return
	_positions[i] = pos
	_knockbacks[i] = Vector2.ZERO
	_velocities[i] = Vector2.ZERO


## Sog (Klingensturm mit der Karte Vortex): Zieht jeden Gegner im Umkreis "radius" um höchstens "step"
## Meter zu "center", nie näher als "min_distance" (Körper des Spielers).
func pull(center: Vector2, radius: float, step: float, min_distance: float) -> void:
	for i in _positions.size():
		var offset := center - _positions[i]
		var distance := offset.length()
		if distance > radius or distance <= min_distance or _types[i] == Type.GIANT:
			continue
		_positions[i] += offset / distance * minf(step, distance - min_distance)


## Wo der Gegner i gerade steht, mit Höhe (0 = Boden). Für Anzeigen und Tests.
func get_figure_position(i: int) -> Vector3:
	return _visuals[i].global_position


## Tornado: Zerrt alle im Umkreis "radius" einen Takt weiter zur Mitte (pull_step Meter, von weit außen
## schneller) und in einem leichten Bogen (turn Meter) um sie herum. Jeder bekommt seinen eigenen Platz auf
## dem Haufen (Radius "pile"), alle bleiben am Boden. Sie sind betäubt, auch noch "hold" Sekunden danach.
## prey > 1 (Karte Easy Prey): So viel mehr Schaden nehmen sie, solange sie festhängen. Der Riese ist zu
## schwer. Gibt zurück, wie viele darin stecken.
func gather(center: Vector2, radius: float, pull_step: float, turn: float, pile: float, hold: float, prey := 1.0) -> int:
	var count := 0
	for i in _positions.size():
		var offset := _positions[i] - center
		var distance := offset.length()
		if distance > radius or _types[i] == Type.GIANT:
			continue
		count += 1
		var id := _ids[i]
		var place := pile * sqrt(fmod(id * 0.618, 1.0))
		if distance > place + 0.05:
			var next := move_toward(distance, place, pull_step * (0.55 + 0.8 * distance / radius))
			var angle := offset.angle() + turn / maxf(next, 1.2)
			_positions[i] = _resolve_walls(center + Vector2.from_angle(angle) * next)
			_dragged[id] = {"until": _clock + 0.12, "from": center}
		_knockbacks[i] = Vector2.ZERO
		_velocities[i] = Vector2.ZERO
		if prey > 1.0:
			_exposed[id] = {"until": _clock + hold, "factor": prey}
		if _attack_states[i] != AttackState.STUNNED:
			_interrupt(i)
			_attack_states[i] = AttackState.STUNNED
			_attack_timers[i] = hold
		else:
			_attack_timers[i] = maxf(_attack_timers[i], hold)
	return count


## So viel mal Schaden nimmt Gegner i gerade (Karte Easy Prey), sonst 1.
func get_exposure(i: int) -> float:
	if _exposed.is_empty() or not _exposed.has(_ids[i]):
		return 1.0
	var entry: Dictionary = _exposed[_ids[i]]
	if entry["until"] < _clock:
		_exposed.erase(_ids[i])
		return 1.0
	return entry["factor"]


## Bricht ab, was Gegner i gerade tut (Ausholen, Ansturm, Zaubern, Zielen), bevor er betäubt wird.
func _interrupt(i: int) -> void:
	_set_flash(i, false)
	if _types[i] == Type.SPEAR and _groups[i] != 0:
		_finish_charge(i)
	if _cast_left[i] > 0.0:
		_cancel_cast(i, _interrupt_wait)


## Für die Ausrufezeichen im Bild: Schützen, die gleich schießen, und Speerkämpfer im Ansturm.
## [{"position": Vector3 über dem Kopf, "share": 0 = gerade erst, 1 = jetzt}]
func get_alarms() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in _positions.size():
		var state := _attack_states[i]
		var share := 0.0
		if state == AttackState.AIMING and _flashing[i] == 1:
			share = 1.0 - _attack_timers[i] / Balance.get_float("enemies.archer.flash_time")
		elif state == AttackState.CHARGING:
			share = 1.0
		elif state != AttackState.CHARGE_WINDUP:
			continue
		result.append({"position": Vector3(_positions[i].x, 2.75, _positions[i].y), "share": clampf(share, 0.0, 1.0)})
	return result


## Rage-Schrei und Schockwelle des Schilds: Alle Gegner im Umkreis "radius" fliegen "push" Meter vom
## Spieler weg und sind "stun" Sekunden betäubt (wer schon länger betäubt ist, bleibt es). Wer gerade
## ausholt oder zaubert, bricht ab. Kein Schaden. Gibt zurück, wie viele es waren.
func roar(center: Vector2, radius: float, push: float, stun: float) -> int:
	var count := 0
	for i in _positions.size():
		var away := _positions[i] - center
		if away.length_squared() > radius * radius:
			continue
		count += 1
		if _types[i] == Type.GIANT:
			continue # den Riesen beeindruckt kein Schrei
		var seconds := _resist(i, stun, true)
		var still_stunned := _attack_timers[i] if _attack_states[i] == AttackState.STUNNED else 0.0
		var direction := away.normalized() if away.length_squared() > 0.000001 else Vector2.RIGHT.rotated(float(i))
		_knockbacks[i] += direction * push * _push_factor(i)
		_velocities[i] = Vector2.ZERO
		_set_flash(i, false)
		if _types[i] == Type.SPEAR and _groups[i] != 0:
			_finish_charge(i) # der Schrei stoppt auch einen Ansturm
		if _cast_left[i] > 0.0:
			_cancel_cast(i, _interrupt_wait)
		_attack_states[i] = AttackState.STUNNED
		_attack_timers[i] = maxf(seconds, still_stunned)
	return count


func _set_flash(i: int, on: bool) -> void:
	var value := 1 if on else 0
	if _flashing[i] == value:
		return
	_flashing[i] = value
	_visuals[i].set_gold(on)


## Gegner schauen zum Spieler (der Schildträger dreht sich nur langsam, der stürmende Speerkämpfer
## schaut in seine Laufrichtung). Beim Ausholen heben sie die Waffe, schlagen zu und senken sie wieder.
## Der Speerkämpfer senkt vor dem Ansturm den Speer waagerecht. Betäubte lehnen sich zurück und
## lassen die Waffe hängen.
func _update_pose(i: int, player_pos: Vector2, delta: float, height: float) -> void:
	var state := _attack_states[i]
	var to_player := player_pos - _positions[i]
	var target := atan2(-to_player.x, -to_player.y) if to_player.length_squared() > 0.0001 else _facings[i]
	if state == AttackState.CHARGING or state == AttackState.CHARGE_RECOVER:
		target = atan2(-_charge_dirs[i].x, -_charge_dirs[i].y)
		_facings[i] = target
	elif _types[i] == Type.SHIELD:
		if state != AttackState.STUNNED:
			var turn := wrapf(target - _facings[i], -PI, PI)
			_facings[i] += clampf(turn, -_shield_turn_speed * delta, _shield_turn_speed * delta)
	else:
		_facings[i] = target
	# Vorbeugen beim Ansturm, zurück beim Ausholen, in den Schlag hinein, taumeln wenn betäubt.
	var lean := 0.0
	match state:
		AttackState.STUNNED:
			lean = _stun_lean
		AttackState.WINDUP:
			lean = 0.1
		AttackState.RECOVER:
			lean = -0.16
		AttackState.CHARGING:
			lean = -0.24
	var sway := sin(_clock * 9.0 + _ids[i]) * 0.09 if state == AttackState.STUNNED else 0.0
	if not _lifted.is_empty() and _lifted.has(_ids[i]):
		lean = 0.55 # zappelt in der Luft
		sway *= 4.0
	var figure := _visuals[i]
	if not _dragged.is_empty() and _dragged.has(_ids[i]):
		var drag: Dictionary = _dragged[_ids[i]]
		if drag["until"] < _clock:
			_dragged.erase(_ids[i])
		else:
			# Der Tornado zerrt ihn über den Sand: Er stemmt sich mit den Füßen voran dagegen.
			var pulled: Vector2 = drag["from"] - _positions[i]
			_facings[i] = lerp_angle(_facings[i], atan2(pulled.x, pulled.y), minf(1.0, delta * 9.0))
			lean = -0.42
			sway *= 1.6
	figure.lean = move_toward(figure.lean, lean, delta * 3.2)
	# Ort und Drehung in einem Rutsch setzen: Einzeln rechnet Godot die ganze Figur zweimal neu durch.
	var spot := Vector3(_positions[i].x, height, _positions[i].y)
	if figure.emerge != Vector3.ZERO:
		spot += figure.step_emerge(delta)
	figure.transform = Transform3D(Basis.from_euler(Vector3(figure.lean, _facings[i], sway)) * figure.size, spot)
	if _types[i] == Type.MAGE:
		figure.set_arms_up(1.0 - _cast_left[i] / _cast_time if _cast_left[i] > 0.0 else 0.0)
		return
	var progress := 1.0 - _attack_timers[i] / _attack_lengths[i] if _attack_lengths[i] > 0.0 else 1.0
	if _types[i] == Type.ARCHER:
		# Bogen hoch beim Zielen, die linke Hand zieht die Sehne. Nach dem Schuss sinkt er langsam.
		var drawn := figure.draw_amount
		drawn = move_toward(drawn, smoothstep(0.0, 0.45, progress), delta * 6.0) if state == AttackState.AIMING else move_toward(drawn, 0.0, delta * 2.5)
		figure.draw_amount = drawn
		if state != AttackState.STUNNED:
			figure.set_pose("rest", "aim", drawn)
			figure.set_arms_up(drawn * 0.82)
			return
	match state:
		AttackState.WINDUP:
			figure.set_pose("rest", "raised", smoothstep(0.0, 0.7, progress))
		AttackState.RECOVER:
			figure.set_pose("strike", "rest", smoothstep(0.45, 1.0, progress))
		AttackState.STUNNED:
			figure.set_pose("rest", "stunned", 1.0)
		AttackState.CHARGE_WINDUP:
			figure.set_pose("rest", "charge", smoothstep(0.0, 0.6, progress))
		AttackState.CHARGING:
			figure.set_pose("charge", "charge", 1.0)
		AttackState.CHARGE_RECOVER:
			figure.set_pose("charge", "rest", smoothstep(0.2, 1.0, progress))
		_:
			figure.set_pose("rest", "rest", 1.0)


## Jedes Bild (nicht nur jeden Physik-Takt): Schritte und Aufblitzen aller Figuren.
func _process(delta: float) -> void:
	var crowded := _visuals.size() > CROWD
	var frame := Engine.get_process_frames()
	# Große Mengen: Jede Figur bewegt sich etwa 50-mal pro Sekunde, nicht in jedem der 165 Bilder. Wer
	# hinter dem Spieler steht, gar nicht, den sieht niemand.
	var every := clampi(roundi(Engine.get_frames_per_second() / 50.0), 1, 4) if crowded else 1
	delta *= every
	var eye := Vector2.ZERO
	var ahead := Vector2.ZERO
	if crowded and view != null and player != null:
		var forward := view.get_view_forward()
		ahead = Vector2(forward.x, forward.z)
		eye = Vector2(player.global_position.x, player.global_position.z) - ahead * 1.5
	for i in _visuals.size():
		if crowded and ((i + frame) % every != 0 or (_positions[i] - eye).dot(ahead) < 0.0):
			continue
		var speed := _velocities[i].length()
		if _attack_states[i] == AttackState.CHARGING:
			speed = _charge_speed
		_visuals[i].animate(delta, speed)


# --- Speerkämpfer: Ansturm ---

## Ansturm der Speerkämpfer (KONZEPT §3): bereit machen, Speer senken, stürmen (verfolgt den Spieler), treffen.
func _update_spears(delta: float, player_pos: Vector2) -> void:
	# Erst alle Abklingzeiten weiterzählen, damit eine Phalanx (gleich lange gewartet) im selben Takt bereit ist.
	for i in _positions.size():
		if _types[i] == Type.SPEAR:
			_charge_wait[i] = maxf(0.0, _charge_wait[i] - delta)
	_spear_gap_left = maxf(0.0, _spear_gap_left - delta)
	# Nacheinander (Fabi 2026-12-09): Es stürmt immer nur einer (bzw. eine Phalanx), der nächste frühestens
	# charge_gap Sekunden nach dem Ende des letzten Ansturms.
	# In der Stufe "Spear Rush" (Endlos-Modus) bis zu Settings.spear_limit gleichzeitig.
	var charging := 0
	for state in _attack_states:
		if state == AttackState.CHARGE_WINDUP or state == AttackState.CHARGING:
			charging += 1
	for i in _positions.size():
		if _types[i] != Type.SPEAR:
			continue
		match _attack_states[i]:
			AttackState.IDLE:
				if charging < Settings.spear_limit and _spear_gap_left <= 0.0 and _charge_wait[i] <= 0.0 and _can_charge(i, player_pos):
					_start_charge_windup(i, player_pos)
					charging += 1
			AttackState.CHARGE_WINDUP:
				_attack_timers[i] -= delta
				if _attack_timers[i] > 0.0:
					continue
				# Er senkt den Speer nur, wenn man ihn sieht (nie von hinten). Danach stürmt er auf jeden Fall:
				# Wegschauen hilft nicht mehr (Fabi 2026-12-28), dafür zeigt ein Pfeil am Bildrand auf ihn.
				var to_player := player_pos - _positions[i]
				_charge_dirs[i] = to_player.normalized() if to_player.length_squared() > 0.0001 else get_facing(i)
				_charge_left[i] = _charge_distance
				_attack_states[i] = AttackState.CHARGING
				spear_charging.emit(Vector3(_positions[i].x, 0.0, _positions[i].y))
			AttackState.CHARGING:
				_move_charge(i, delta, player_pos)
			AttackState.CHARGE_RECOVER:
				_attack_timers[i] -= delta
				if _attack_timers[i] <= 0.0:
					_attack_states[i] = AttackState.IDLE
					_attack_timers[i] = _first_attack_delay


## Darf dieser Speerkämpfer jetzt losstürmen? Im Abstand 8–12 m (etwas Spielraum) und im Sichtfeld.
func _can_charge(i: int, player_pos: Vector2) -> bool:
	return _in_charge_band(i, player_pos) and _is_visible_to_player(i)


func _in_charge_band(i: int, player_pos: Vector2) -> bool:
	if _knockbacks[i].length_squared() > 0.0001:
		return false
	var distance := _positions[i].distance_to(player_pos)
	return distance >= _spear_min - _charge_band_margin and distance <= _spear_max + _charge_band_margin


func _is_spear_charging() -> bool:
	for i in _positions.size():
		if _attack_states[i] == AttackState.CHARGE_WINDUP or _attack_states[i] == AttackState.CHARGING:
			return true
	return false


## Speerkämpfer, die jetzt losstürmen würden, aber außerhalb des Sichtfelds stehen (sie warten, bis man
## hinschaut). Für den schmalen Pfeil am Bildrand (Fabi 2026-12-09). Positionen in Brusthöhe.
func get_ready_spears() -> Array[Vector3]:
	var result: Array[Vector3] = []
	if player == null or _spear_gap_left > 0.0 or _is_spear_charging():
		return result
	var player_pos := Vector2(player.global_position.x, player.global_position.z)
	for i in _positions.size():
		if _types[i] != Type.SPEAR or _attack_states[i] != AttackState.IDLE or _charge_wait[i] > 0.0:
			continue
		if _in_charge_band(i, player_pos) and not _is_visible_to_player(i):
			result.append(Vector3(_positions[i].x, _hit_height * 0.7, _positions[i].y))
	return result


func _is_visible_to_player(i: int) -> bool:
	return view != null and view.is_in_view(Vector3(_positions[i].x, _hit_height * 0.7, _positions[i].y), _view_margin)


## Speer senken (golden). Bereite Speerkämpfer in der Nähe machen mit: Phalanx, gleiche Gruppe.
func _start_charge_windup(i: int, player_pos: Vector2) -> void:
	var group := _next_group
	_next_group += 1
	var radius_sq := _phalanx_radius * _phalanx_radius
	for j in _positions.size():
		if j != i:
			if _phalanx_radius <= 0.0: # 0 = keine Phalanx (seit Fabi 2026-12-09)
				continue
			if _types[j] != Type.SPEAR or _attack_states[j] != AttackState.IDLE or _charge_wait[j] > 0.0:
				continue
			if _positions[j].distance_squared_to(_positions[i]) > radius_sq or not _can_charge(j, player_pos):
				continue
		_attack_states[j] = AttackState.CHARGE_WINDUP
		_charge_homing[j] = 1
		_attack_timers[j] = _charge_windup
		_attack_lengths[j] = _charge_windup
		_groups[j] = group
		_velocities[j] = Vector2.ZERO
		_set_flash(j, true)


## Ein Takt Ansturm, durch die eigenen Leute. Fabi 2026-12-10: Er verfolgt den Spieler, egal wohin der
## läuft. Nur ein Rechtsklick (Dash, Ansturm, Hammersprung) während des Ansturms schüttelt ihn ab: Dann
## läuft er geradeaus weiter und höchstens noch dodge_overrun Meter. Berührt er den Spieler, trifft er
## (oder wird pariert). Nach der vollen Strecke oder an Wand oder Säule ist der Ansturm vorbei (Erholung).
func _move_charge(i: int, delta: float, player_pos: Vector2) -> void:
	var start := _positions[i]
	if not _check_dodge(i, player_pos) and _charge_homing[i] == 1:
		var to_target := player_pos - start
		if to_target.length_squared() > 0.0001:
			_charge_dirs[i] = to_target.normalized()
	var dir := _charge_dirs[i]
	var step := minf(_charge_speed * delta, _charge_left[i])
	# Mitten im Dash oder Sprung (Rechtsklick) trifft er nie, auch nicht im Vorbeilaufen.
	var dodging: bool = defender != null and defender.has_method("is_dodging") and defender.is_dodging()
	# Wo auf diesem Stück kommt er dem Spieler nahe genug? (Strecke gegen Kreis)
	var to_player := player_pos - start
	var along := to_player.dot(dir)
	var side_sq := to_player.length_squared() - along * along
	# Erst die Parade: Läuft er knapp vorbei (bis parry_margin weiter als ein Treffer) und das
	# Parierfenster ist offen, zählt das als pariert. Sonst ärgert man sich über Vorbeiläufer.
	var parry_sq := _charge_parry_range * _charge_parry_range
	if side_sq <= parry_sq and defender != null and defender.has_method("is_parry_open") and defender.is_parry_open(start):
		var parry_contact := along - sqrt(parry_sq - side_sq)
		if parry_contact <= step and along + sqrt(parry_sq - side_sq) >= 0.0:
			_positions[i] = start + dir * maxf(0.0, parry_contact)
			_charge_contact(i, player_pos)
			return
	var range_sq := _charge_hit_range * _charge_hit_range
	if side_sq <= range_sq and not dodging:
		var contact := along - sqrt(range_sq - side_sq)
		if contact <= step and along + sqrt(range_sq - side_sq) >= 0.0:
			_positions[i] = start + dir * maxf(0.0, contact)
			_charge_contact(i, player_pos)
			return
	var end := start + dir * step
	var walled := _resolve_walls(end)
	_positions[i] = walled
	_charge_left[i] -= step
	# An einer Säule läuft er seitlich vorbei, solange er den Spieler verfolgt. Nur wer frontal gegen
	# Säule oder Mauer rennt, bleibt stecken.
	var stuck := walled.distance_squared_to(end) > 0.0001 and (_charge_homing[i] == 0 or walled.distance_to(start) < step * 0.35)
	if _charge_left[i] <= 0.001 or stuck:
		_end_charge_missed(i)


## Rechtsklick-Ausweichen (Fabi 2026-12-10, seit 2026-12-28 nur noch, während er stürmt, nicht schon beim
## Speer-Senken): Weicht der Spieler aus, verliert der Speerkämpfer ihn aus den Augen. Er stürmt dann geradeaus zu der Stelle, an der der
## Spieler beim Ausweichen stand, und noch dodge_overrun Meter weiter. true = gerade ausgewichen.
func _check_dodge(i: int, player_pos: Vector2) -> bool:
	if _charge_homing[i] != 1 or defender == null or not defender.has_method("is_dodging") or not defender.is_dodging():
		return false
	_charge_homing[i] = 0
	var to_player := player_pos - _positions[i]
	if to_player.length_squared() > 0.0001:
		_charge_dirs[i] = to_player.normalized()
	elif _charge_dirs[i].length_squared() < 0.0001:
		_charge_dirs[i] = get_facing(i)
	_charge_left[i] = to_player.length() + _charge_overrun
	charges_dodged += 1
	return true


## Der Ansturm erreicht den Spieler. Pariert: er und seine ganze Phalanx sind betäubt.
## Getroffen: Schaden und Rückstoß, die anderen der Phalanx laufen ins Leere (ein Treffer zählt einmal).
## Während des Konters (unverwundbar) läuft er ins Leere.
func _charge_contact(i: int, player_pos: Vector2) -> void:
	var group := _groups[i]
	var from := Vector3(_positions[i].x, 0.0, _positions[i].y)
	if defender != null and defender.try_parry(_positions[i]):
		for j in _positions.size():
			if j == i or (_groups[j] == group and (_attack_states[j] == AttackState.CHARGING or _attack_states[j] == AttackState.CHARGE_WINDUP)):
				_finish_charge(j)
				_stun(j, _spear_parry_stun, player_pos)
		attack_parried.emit(from)
		return
	if is_player_safe():
		# Prallt am unverwundbaren Gladiator ab (Konter, Ulti, kurz nach einer Parade): nie still durchlaufen.
		_finish_charge(i)
		_stun(i, Balance.get_float("enemies.spear.charge.bounce_stun"), player_pos)
		charge_bounced.emit(from)
		return
	var dir := _charge_dirs[i]
	_finish_charge(i)
	_attack_states[i] = AttackState.RECOVER # danach kämpft er wie ein Rekrut
	_attack_timers[i] = _recovers[Type.SPEAR]
	_attack_lengths[i] = _attack_timers[i]
	for j in _positions.size():
		if j != i and _groups[j] == group and (_attack_states[j] == AttackState.CHARGING or _attack_states[j] == AttackState.CHARGE_WINDUP):
			_end_charge_missed(j)
	var damage := _charge_damage * Settings.enemy_damage_factor()
	if _buffs[i] == Buff.FURY:
		damage *= _fury_factor # Segen "fury" gilt auch für den Ansturm
	land_blow(i, damage, _spear_parry_stun, dir, _charge_push, _spear_player_stun)


## Vorbeigelaufen (oder an Wand/Säule): kurz verschnaufen, der Rücken ist frei.
func _end_charge_missed(i: int) -> void:
	_finish_charge(i)
	_attack_states[i] = AttackState.CHARGE_RECOVER
	_attack_timers[i] = _charge_miss_recover
	_attack_lengths[i] = _charge_miss_recover


## Gemeinsames Ende jedes Ansturms: nicht mehr golden, keine Gruppe, Abklingzeit startet.
func _finish_charge(i: int) -> void:
	_set_flash(i, false)
	_groups[i] = 0
	_charge_left[i] = 0.0
	_charge_homing[i] = 0
	_charged[i] = 1
	_charge_wait[i] = _charge_cooldown * (_haste_recover if _buffs[i] == Buff.HASTE else 1.0) # Segen "haste"
	_spear_gap_left = _charge_gap
	_velocities[i] = Vector2.ZERO


# --- Hofmagier: Zauber, Segen, Flüche ---

## Magier warten, zaubern (Kugel wächst) und entscheiden beim Fertigwerden: Segen oder Fluch.
## Betäubte Magier (Rage-Schrei) warten, bis sie wieder bei sich sind.
func _update_mages(delta: float, player_pos: Vector2) -> void:
	var blessing := is_melee_engaged()
	for i in _positions.size():
		if _types[i] != Type.MAGE or _attack_states[i] == AttackState.STUNNED:
			continue
		if _cast_left[i] > 0.0:
			_cast_left[i] -= delta
			if _cast_left[i] <= 0.0:
				_finish_cast(i, blessing, player_pos)
			else:
				_show_orb(i, 1.0 - _cast_left[i] / _cast_time, blessing)
			continue
		_cast_wait[i] -= delta
		if _cast_wait[i] <= 0.0:
			_begin_cast(i)


func _begin_cast(i: int) -> void:
	_cast_left[i] = _cast_time
	_velocities[i] = Vector2.ZERO
	_show_orb(i, 0.0, is_melee_engaged())


func _cancel_cast(i: int, wait: float) -> void:
	_cast_left[i] = 0.0
	_cast_wait[i] = wait
	if _orbs[i] != null:
		_orbs[i].visible = false


## Zauber fertig: im Nahkampf ein Segen für alle Rekruten um den Spieler, sonst ein Fluch auf ihn.
func _finish_cast(i: int, blessing: bool, player_pos: Vector2) -> void:
	_cancel_cast(i, randf_range(_cast_wait_min, _cast_wait_max))
	var from := Vector3(_positions[i].x, _hit_height * 0.7, _positions[i].y)
	if blessing:
		var kind := forced_buff if forced_buff >= 0 else randi_range(0, BUFF_KEYS.size() - 1)
		var radius_sq := _buff_radius * _buff_radius
		for j in _positions.size():
			if _can_be_blessed(j) and _positions[j].distance_squared_to(player_pos) <= radius_sq:
				apply_buff(j, kind)
	else:
		_cast_ranged(i, from, player_pos)
	spell_cast.emit(blessing, from)


## Fernzauber (Spieler nicht im Nahkampf, Fabi 2026-12-09): erst vielleicht ein Schutzschild auf einen
## anderen Magier, dann vielleicht ein Segen für Speerkämpfer, dann vielleicht ein Sprint-Segen für
## Rekruten in seiner Nähe, sonst ein Fluch.
func _cast_ranged(i: int, from: Vector3, player_pos: Vector2) -> void:
	var spell := forced_ranged_spell
	if spell == "":
		spell = "curse"
		if randf() < _ward_chance and _ward_candidate(i, player_pos) >= 0:
			spell = "ward"
		elif randf() < _empower_chance and not _empower_candidates(i).is_empty():
			spell = "empower"
		elif randf() < _sprint_chance and not _sprint_candidates(i, player_pos).is_empty():
			spell = "sprint"
	if spell == "ward":
		var j := _ward_candidate(i, player_pos)
		if j >= 0:
			apply_ward(j)
			return
	elif spell == "empower":
		var spears := _empower_candidates(i)
		if not spears.is_empty():
			for j in spears:
				var kind := forced_buff if forced_buff >= 0 else randi_range(0, BUFF_KEYS.size() - 1)
				apply_buff(j, kind, _empower_duration)
			return
	elif spell == "sprint":
		var targets := _sprint_candidates(i, player_pos)
		if not targets.is_empty():
			for j in targets:
				apply_buff(j, Buff.SPRINT)
			return
	var kind := forced_curse if forced_curse >= 0 else randi_range(0, Curses.KEYS.size() - 1)
	player_cursed.emit(kind, from)


## Anderer Magier ohne Schutzschild, der am nächsten am Spieler steht (der ist am meisten in Gefahr).
## -1 = keiner.
func _ward_candidate(caster: int, player_pos: Vector2) -> int:
	var best := -1
	var best_distance := INF
	for j in _positions.size():
		if j == caster or _types[j] != Type.MAGE or _wards[j] > 0.0:
			continue
		var distance := _positions[j].distance_squared_to(player_pos)
		if distance < best_distance:
			best_distance = distance
			best = j
	return best


func _can_be_blessed(i: int) -> bool:
	return _types[i] == Type.RECRUIT or _types[i] == Type.SPEAR


## Die empower.count Speerkämpfer am nächsten am Magier, die noch keinen Segen haben.
func _empower_candidates(caster: int) -> PackedInt32Array:
	var order: Array = []
	for j in _positions.size():
		if _types[j] == Type.SPEAR and _buffs[j] == Buff.NONE:
			order.append([_positions[j].distance_squared_to(_positions[caster]), j])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var result := PackedInt32Array()
	for k in mini(_empower_count, order.size()):
		result.append(order[k][1])
	return result


## Die sprint.count Rekruten am nächsten am Magier, die noch nicht beim Spieler sind und noch nicht sprinten.
func _sprint_candidates(caster: int, player_pos: Vector2) -> PackedInt32Array:
	var order: Array = []
	var min_sq := _sprint_min_distance * _sprint_min_distance
	for j in _positions.size():
		if _types[j] != Type.RECRUIT or _buffs[j] == Buff.SPRINT:
			continue
		if _positions[j].distance_squared_to(player_pos) <= min_sq:
			continue
		order.append([_positions[j].distance_squared_to(_positions[caster]), j])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var result := PackedInt32Array()
	for k in mini(_sprint_count, order.size()):
		result.append(order[k][1])
	return result


## Legt einen Schutzschild auf Magier "index" (blaue Blase). Ein neuer Schild ersetzt den alten.
func apply_ward(index: int) -> void:
	if _types[index] != Type.MAGE:
		return
	_wards[index] = _ward_duration
	_ward_hits[index] = _ward_break_hits
	if _ward_nodes[index] != null:
		_ward_nodes[index].visible = true


func is_warded(index: int) -> bool:
	return _wards[index] > 0.0


func _break_ward(i: int) -> void:
	_wards[i] = 0.0
	_ward_hits[i] = 0
	if _ward_nodes[i] != null:
		_ward_nodes[i].visible = false


## Kugel vor dem Magier: wächst mit dem Zauber, blau = Segen, lila = Fluch (wechselt live mit der Regel).
func _show_orb(i: int, progress: float, blessing: bool) -> void:
	var orb := _orbs[i]
	if orb == null:
		return
	orb.visible = true
	orb.scale = Vector3.ONE * lerpf(_orb_start_scale, 1.0, progress)
	orb.material_override = _bless_material if blessing else _curse_material


func _update_buffs(delta: float) -> void:
	for i in _positions.size():
		if _wards[i] > 0.0:
			_wards[i] -= delta
			if _wards[i] <= 0.0:
				_break_ward(i)
		if _buffs[i] == Buff.NONE:
			continue
		_buff_left[i] -= delta
		if _buff_left[i] <= 0.0:
			_buffs[i] = Buff.NONE
			_buff_left[i] = 0.0
			_rings[i].visible = false


func _hide_spell_look(visual: EnemyFigure) -> void:
	for node_name in ["Orb", "BuffRing", "Ward"]:
		var node := visual.get_node_or_null(node_name) as Node3D
		if node != null:
			node.visible = false


## Wunsch-Geschwindigkeit: Ziel (Spieler bzw. Abstand halten) plus sanftes Wegschieben von Nachbarn.
## Steht ein Rekrut direkt hinter einem anderen (der näher am Spieler ist), drängelt er nicht,
## sondern weicht seitlich aus und kreist um die Menge. Sonst quetscht die Menge sich zusammen.
func _steer(i: int, player_pos: Vector2) -> Vector2:
	var pos := _positions[i]
	var to_player := player_pos - pos
	var distance := to_player.length()
	var direction := to_player / distance if distance > 0.001 else Vector2.ZERO
	var push := Vector2.ZERO
	var blocked := false
	var blocker_side := 0.0 # > 0: Vordermann eher links, < 0: eher rechts
	var cell := _cell_of(pos)
	var separation_sq := _separation_distance * _separation_distance
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var members: Variant = _grid.get(Vector2i(cell.x + dx, cell.y + dy))
			if members == null:
				continue
			for j: int in members:
				if j == i:
					continue
				var offset := pos - _positions[j]
				# Erst grob mit dem Quadrat vergleichen (spart die teure Wurzel bei weit entfernten Nachbarn).
				var gap_sq := offset.length_squared()
				if gap_sq >= separation_sq or gap_sq < 0.00000001:
					continue
				var gap := sqrt(gap_sq)
				var toward_neighbor := -offset / gap
				push += -toward_neighbor * (1.0 - gap / _separation_distance)
				if toward_neighbor.dot(direction) > _blocking_cos:
					blocked = true
					blocker_side += direction.cross(toward_neighbor)

	var desired := _target_velocity(i, distance, direction)
	if blocked and _is_melee_walker(i) and desired != Vector2.ZERO:
		var left := Vector2(-direction.y, direction.x)
		if is_zero_approx(blocker_side):
			blocker_side = 1.0 if i % 2 == 0 else -1.0 # genau dahinter: feste Seite pro Gegner
		var slide := -left if blocker_side > 0.0 else left
		desired = slide * desired.length() * _blocked_slide_factor
	return desired + push * _separation_strength


## Läuft dieser Gegner direkt zum Spieler? Rekruten, Schildträger und Speerkämpfer nach ihrem ersten Ansturm.
func _is_melee_walker(i: int) -> bool:
	match _types[i]:
		Type.RECRUIT, Type.SHIELD, Type.CHAMPION:
			return true
		Type.SPEAR:
			return _charged[i] == 1
	return false


## Wohin will der Gegner? Rekruten und Schildträger: zum Spieler. Magier: in 10–14 m Abstand bleiben
## und dabei der Menge ausweichen (Fabi: Magier stehen nie in der Gruppe, sondern dahinter).
## Speerkämpfer: vor dem ersten Ansturm 8–12 m Abstand halten, danach wie ein Rekrut.
func _target_velocity(i: int, distance: float, direction: Vector2) -> Vector2:
	var speed: float = _speeds[_types[i]] * Settings.enemy_speed * (1.35 if frenzy_left > 0.0 else 1.0)
	if _buffs[i] == Buff.HASTE:
		speed *= _haste_speed # Segen "haste"
	elif _buffs[i] == Buff.SPRINT:
		speed *= _sprint_speed # Fernzauber "sprint": rennt auf den Spieler zu
	if _types[i] == Type.MAGE or _types[i] == Type.ARCHER:
		var near := _mage_min if _types[i] == Type.MAGE else _archer_min
		var far := _mage_max if _types[i] == Type.MAGE else _archer_max
		if _cast_left[i] > 0.0:
			return Vector2.ZERO # Beim Zaubern bleibt er stehen (ein Ziel für den Stoß-Dash).
		var desired := Vector2.ZERO
		if distance < near:
			desired = -direction * speed
		elif distance > far:
			desired = direction * speed
		var away := _crowd_avoidance(i, direction)
		if away != Vector2.ZERO:
			desired += away * speed * _mage_avoid_strength
		return desired.limit_length(speed)
	if not _is_melee_walker(i):
		# Speerkämpfer vor dem Ansturm: Abstand halten.
		if distance < _spear_min:
			return -direction * speed
		if distance > _spear_max:
			return direction * speed
		return Vector2.ZERO
	# Nahkämpfer: läuft bis auf Kontaktabstand heran und bremst kurz davor ab.
	var factor := clampf((distance - _stop_distance - _extra(i)) / _slow_down_distance, 0.0, 1.0)
	return direction * speed * factor


## Magier weichen der Menge (allen anderen außer Magiern) im Umkreis von mage.crowd_avoid_radius aus. Zurück gibt es eine Richtung
## mit Länge 0..1 (je näher die Menge, desto stärker). Nie in Richtung Spieler, sonst würde der Magier
## vor der Menge landen. Kommt die Menge genau von hinten, weicht er zur Seite aus (feste Seite pro Magier).
func _crowd_avoidance(i: int, direction: Vector2) -> Vector2:
	var pos := _positions[i]
	var radius_sq := _mage_avoid_radius * _mage_avoid_radius
	var away := Vector2.ZERO
	for j in _positions.size():
		if _types[j] == Type.MAGE or _types[j] == Type.ARCHER:
			continue
		var offset := pos - _positions[j]
		var distance_sq := offset.length_squared()
		if distance_sq >= radius_sq or distance_sq < 0.00000001:
			continue
		var distance := sqrt(distance_sq)
		away += offset / distance * (1.0 - distance / _mage_avoid_radius)
	if away == Vector2.ZERO:
		return away
	var strength := minf(1.0, away.length())
	var toward_player := away.dot(direction)
	if toward_player > 0.0:
		away -= direction * toward_player
	if away.length_squared() < 0.01:
		away = Vector2(-direction.y, direction.x) * (1.0 if i % 2 == 0 else -1.0)
	return away.normalized() * strength


## Harte Korrektur: Zwei Gegner, die sich überlappen, werden je zur Hälfte auseinandergeschoben.
## Ein stürmender Speerkämpfer läuft durch die eigenen Leute hindurch.
func _resolve_enemy_overlaps() -> void:
	var min_distance := _radius * 2.0
	var min_sq := min_distance * min_distance
	for i in _positions.size():
		if _attack_states[i] == AttackState.CHARGING or _types[i] == Type.GIANT:
			continue
		var cell := _cell_of(_positions[i])
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var members: Variant = _grid.get(Vector2i(cell.x + dx, cell.y + dy))
				if members == null:
					continue
				for j: int in members:
					if j <= i or _attack_states[j] == AttackState.CHARGING or _types[j] == Type.GIANT:
						continue
					var offset := _positions[i] - _positions[j]
					var distance_sq := offset.length_squared()
					if distance_sq >= min_sq:
						continue
					var distance := sqrt(distance_sq)
					# Genau übereinander: in eine feste, pro Gegner andere Richtung schieben.
					var normal := offset / distance if distance > 0.0001 else Vector2.RIGHT.rotated(float(i))
					var correction := normal * (min_distance - distance) * 0.5
					_positions[i] += correction
					_positions[j] -= correction


## Spieler, Säulen und Mauer: Gegner werden aus ihnen herausgeschoben.
func _resolve_static(pos: Vector2, player_pos: Vector2) -> Vector2:
	return _resolve_walls(_push_out_of_circle(pos, player_pos, _player_radius + _radius))


## Der Riese: Säulen und Mauer mit seinem dickeren Körper. Vom Spieler lässt er sich nicht schieben.
func _resolve_giant(pos: Vector2) -> Vector2:
	for k in _pillar_centers.size():
		pos = _push_out_of_circle(pos, _pillar_centers[k], _pillar_radii[k] + _giant_extra)
	var half := _wall_half_size - Vector2.ONE * _giant_extra
	var ellipse := pow(pos.x / half.x, 2.0) + pow(pos.y / half.y, 2.0)
	return pos / sqrt(ellipse) if ellipse > 1.0 else pos


## Säulen und Mauer (ohne Spieler).
func _resolve_walls(pos: Vector2) -> Vector2:
	for k in _pillar_centers.size():
		# Erst grob prüfen: Fast niemand steht an einer Säule, und das läuft für jeden Gegner in jedem Takt.
		if absf(pos.x - _pillar_centers[k].x) < _pillar_radii[k] and absf(pos.y - _pillar_centers[k].y) < _pillar_radii[k]:
			pos = _push_out_of_circle(pos, _pillar_centers[k], _pillar_radii[k])
	var across := pos.x / _wall_half_size.x
	var along := pos.y / _wall_half_size.y
	var ellipse := across * across + along * along
	if ellipse > 1.0:
		pos /= sqrt(ellipse)
	return pos


func _push_out_of_circle(pos: Vector2, center: Vector2, min_distance: float) -> Vector2:
	var offset := pos - center
	var distance := offset.length()
	if distance >= min_distance:
		return pos
	if distance < 0.0001:
		return center + Vector2.RIGHT * min_distance
	return center + offset / distance * min_distance


func _rebuild_grid() -> void:
	_grid.clear()
	for i in _positions.size():
		var key := _cell_of(_positions[i])
		var members: Variant = _grid.get(key)
		if members == null:
			_grid[key] = [i]
		else:
			members.append(i)


func _cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / _separation_distance), floori(pos.y / _separation_distance))


## Erzeugt alle Gegner einmal beim Start (Formen: Figures, Bewegung: EnemyFigure).
## Alle Gegner einer Variante teilen sich Form und Material, das spart Speicher.
func _create_pool() -> void:
	var head_radius := Balance.get_float("enemy_size.head_radius")
	var head_height := Balance.get_float("enemy_size.head_center_height")
	var bar_mesh := QuadMesh.new()
	bar_mesh.size = Vector2(Balance.get_float("enemy_bars.width"), Balance.get_float("enemy_bars.height"))
	var bar_material := _health_bar_material()
	var bar_height := head_height + head_radius + Balance.get_float("enemy_bars.above_head")
	_bless_material = _glow_material(Balance.get_color("look.bless_color"), Balance.get_float("look.orb_energy"))
	_curse_material = _glow_material(Balance.get_color("look.curse_color"), Balance.get_float("look.orb_energy"))
	_ring_material = _glow_material(Balance.get_color("look.bless_color"), Balance.get_float("look.buff_ring_energy"))
	_ward_material = _glow_material(Balance.get_color("look.bless_color"), Balance.get_float("look.ward_energy"))
	_ward_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ward_material.albedo_color.a = Balance.get_float("look.ward_alpha")
	_ward_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ward_mesh := SphereMesh.new()
	ward_mesh.radius = Balance.get_float("look.ward_radius")
	ward_mesh.height = Balance.get_float("look.ward_height")
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = Balance.get_float("look.orb_radius")
	orb_mesh.height = orb_mesh.radius * 2.0
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = _radius + Balance.get_float("look.buff_ring_gap")
	ring_mesh.outer_radius = ring_mesh.inner_radius + Balance.get_float("look.buff_ring_thickness")

	var setup_per_type := {Type.RECRUIT: "recruit", Type.MAGE: "mage", Type.SHIELD: "shield", Type.SPEAR: "spear", Type.GIANT: "giant", Type.ARCHER: "archer", Type.CHAMPION: "champion"}
	for type: int in setup_per_type:
		var kind: String = setup_per_type[type]
		_pool[type] = []
		for n in Balance.get_int("enemies.pool_size." + kind):
			var root: EnemyFigure = GiantFigure.new() if type == Type.GIANT else EnemyFigure.new()
			root.name = "%s%d" % [kind.capitalize(), n]
			root.visible = false
			add_child(root)
			root.build(kind, n % int(Figures.VARIANTS[kind]))
			if type == Type.RECRUIT or type == Type.SPEAR:
				# Blauer Ring um die Brust, solange ein Magier ihn gesegnet hat.
				var ring := MeshInstance3D.new()
				ring.name = "BuffRing"
				ring.mesh = ring_mesh
				ring.material_override = _ring_material
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ring.position.y = Balance.get_float("look.buff_ring_height")
				ring.visible = false
				root.add_child(ring)
			if type == Type.MAGE:
				# Zauber-Kugel vor dem Magier (wächst beim Zaubern).
				var orb := MeshInstance3D.new()
				orb.name = "Orb"
				orb.mesh = orb_mesh
				orb.material_override = _curse_material
				orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				orb.position = Balance.get_vec3("look.orb_offset")
				orb.visible = false
				root.add_child(orb)
				# Blaue Blase um den Magier, solange ein anderer Magier ihn schützt (Schutzschild).
				var ward := MeshInstance3D.new()
				ward.name = "Ward"
				ward.mesh = ward_mesh
				ward.material_override = _ward_material
				ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ward.position.y = Balance.get_float("look.ward_center_height")
				ward.visible = false
				root.add_child(ward)
			var bar := MeshInstance3D.new()
			bar.name = "HealthBar"
			bar.mesh = bar_mesh
			bar.material_override = bar_material
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Der Shader dreht und vergrößert die Leiste. Ohne Rand würde Godot sie am Bildrand zu früh ausblenden.
			bar.extra_cull_margin = 3.0
			bar.position.y = bar_height
			if type == Type.GIANT:
				bar.layers = 0 # seine Leiste steht oben am Bildschirm (BossBar)
			bar.visible = false
			root.add_child(bar)
			_pool[type].append(root)


## Leuchtendes, unbeleuchtetes Material (Kugeln und Ringe der Magier sollen auch im Schatten auffallen).
func _glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


func _health_bar_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/enemy_health_bar.gdshader")
	material.set_shader_parameter(&"back_color", Balance.get_color("enemy_bars.back_color"))
	material.set_shader_parameter(&"health_color", Balance.get_color("enemy_bars.health_color"))
	material.set_shader_parameter(&"ghost_color", Balance.get_color("enemy_bars.ghost_color"))
	material.set_shader_parameter(&"ref_distance", Balance.get_float("enemy_bars.ref_distance"))
	material.set_shader_parameter(&"constant_size_until", Balance.get_float("enemy_bars.constant_size_until"))
	material.set_shader_parameter(&"aspect", Balance.get_float("enemy_bars.width") / Balance.get_float("enemy_bars.height"))
	material.set_shader_parameter(&"border", Balance.get_float("enemy_bars.border"))
	return material
