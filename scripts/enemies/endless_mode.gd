class_name EndlessMode
extends Node
## Endlos-Modus (Fabi 2026-12-28: "eine kleine Sandbox im Hauptmenü", Gegner spawnen erst wenige, dann
## exponentiell schneller, dazu passende Karten, als wäre es Late Game).
##   - Rate: Gegner pro Sekunde = rate_start × 2 ^ (Zeit ÷ rate_doubling), höchstens rate_max.
##     Gleichzeitig leben höchstens alive_start × 2 ^ (Zeit ÷ alive_doubling), nie mehr als alive_max.
##   - Alle surge_time Sekunden kommt eine neue Stufe ("SURGE"): Horn, Jubel, XP fliegen zum Spieler,
##     die Gegner rennen schneller (speed_per_surge), schlagen härter zu (damage_per_surge) und mehr von
##     ihnen gleichzeitig (tokens).
##     Ab Stufe toughness_from halten sie auch jedes Mal mehr aus, sonst endet der Lauf nie.
##     Alle giant_every Stufen kommt ein Riese dazu.
##   - Start: feste Late-Game-Karten pro Waffe (loadout) und free_choices Kartenwahlen, danach Level-ups
##     wie immer. Mehr Kills = mehr XP.
## Zeit und Kills stehen als eigene Bestwerte im Speicherstand, Narben gibt es hier nicht.
## Zahlen in balance.json unter "endless".

signal surged(number: int)

var active := false
var time := 0.0
var surge := 0
## Höchste Zahl Gegner, die gleichzeitig lebte (für den Endbildschirm).
var peak := 0
## Für Tests: so viele hat der Modus geschickt, und so viele Riesen.
var spawned := 0
var giants := 0

var _manager: EnemyManager
var _player: Player
var _arena: Node
var _gates := {}
var _gate_names: Array = []
var _next_gate := 0
var _owed := 0.0


func setup(manager: EnemyManager, player: Player, arena: Node) -> void:
	_manager = manager
	_player = player
	_arena = arena
	_gates = arena.get_spawn_points_by_name(Balance.get_float("waves.spawn_inset"))
	_gate_names = _gates.keys()


func reset() -> void:
	active = false
	time = 0.0
	surge = 0
	peak = 0
	spawned = 0
	giants = 0
	_owed = 0.0
	Settings.endless_damage = 1.0
	Settings.endless_demand = 1.0
	Settings.extra_tokens = 0
	Settings.toughness = 1.0
	Settings.enemy_speed = 1.0


## Waffe ist gewählt: Karten geben, dann kommen sie.
func begin() -> void:
	reset()
	active = true
	Settings.set_run_phase("late")
	var given := 0
	for group: String in ["alle", _player.upgrades.weapon]:
		var cards: Dictionary = Balance.get_value("endless.loadout." + group)
		for id: String in cards:
			for k in int(cards[id]):
				if not _player.upgrades.is_maxed(id):
					_player.upgrades.pick(id)
					given += 1
	_player.experience.level += given
	_player.experience.grant_level_ups(int(_v("free_choices")))
	_player.health.heal(1000.0)
	_next_surge()


## Gegner pro Sekunde.
func rate() -> float:
	return minf(_v("rate_max"), _v("rate_start") * pow(2.0, time / _v("rate_doubling")))


func max_alive() -> int:
	return int(minf(_v("alive_max"), _v("alive_start") * pow(2.0, time / _v("alive_doubling"))))


func _physics_process(delta: float) -> void:
	if not active or _manager == null or _manager.celebrating:
		return
	time += delta
	if time >= surge * _v("surge_time"):
		_next_surge()
	_owed = minf(_owed + rate() * delta, 14.0)
	while _owed >= 1.0:
		_owed -= 1.0
		if _manager.get_count() < max_alive():
			_spawn(_pick_type())
	peak = maxi(peak, _manager.get_count())


func _next_surge() -> void:
	surge += 1
	Settings.endless_damage = pow(1.0 + _v("damage_per_surge"), surge - 1)
	Settings.enemy_speed = minf(_v("speed_max"), 1.0 + _v("speed_per_surge") * (surge - 1))
	Settings.toughness = pow(1.0 + _v("toughness_per_surge"), maxi(0, surge - int(_v("toughness_from"))))
	Settings.endless_demand = _v("favor_demand") * (1.0 + 0.5 * (surge - 1))
	Settings.extra_tokens = mini(int(_v("tokens_max")), int(_v("tokens_per_surge") * (surge - 1)))
	if surge > 1 and (surge - 1) % int(_v("giant_every")) == 0 and _manager.get_boss_index() < 0:
		giants += 1
		_arena.colosseum.open_gate("giant", 7.0)
		_manager.spawn(EnemyManager.Type.GIANT, Vector3(0.0, 0.0, -_arena.get_half_size().y + 1.6), true, Vector3(0.0, 0.0, -5.0))
	surged.emit(surge)


## Mischung: vor allem Rekruten. Die Besonderen haben eine Obergrenze, sonst wird es unfair statt voll.
func _pick_type() -> EnemyManager.Type:
	var roll := randf()
	for entry: Array in [["shield", EnemyManager.Type.SHIELD], ["spear", EnemyManager.Type.SPEAR], ["archer", EnemyManager.Type.ARCHER], ["mage", EnemyManager.Type.MAGE]]:
		var share := _v("share." + entry[0])
		if roll < share:
			return entry[1] if _manager.get_count(entry[1]) < int(_v("most." + entry[0])) * (0.4 + 0.15 * surge) else EnemyManager.Type.RECRUIT
		roll -= share
	return EnemyManager.Type.RECRUIT


func _spawn(type: EnemyManager.Type) -> void:
	var gate: String = _gate_names[_next_gate]
	_next_gate = (_next_gate + 1) % _gate_names.size()
	var spot: Vector3 = _gates[gate]
	var side := Vector3(-spot.z, 0.0, spot.x).normalized() * randf_range(-1.4, 1.4)
	_arena.colosseum.open_gate(gate)
	if _manager.spawn(type, spot + side, false, spot.normalized() * 2.6) != 0:
		spawned += 1


func _v(key: String) -> float:
	return Balance.get_float("endless." + key)
