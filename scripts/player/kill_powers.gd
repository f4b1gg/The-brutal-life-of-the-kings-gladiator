class_name KillPowers
extends Node
## Karten, die bei einem Kill etwas auslösen (Fabi 2026-12-28: AOE, Massen, jede Karte soll sich lohnen).
## Gelten für alle Waffen. Zahlen in balance.json unter transforms.<id>.
##   corpse_blast  Volatile Corpses: Ein getöteter Gegner platzt mit einer gewissen Chance und reißt
##                 seine Nachbarn mit. Die können wieder platzen (Kettenreaktion).
##   jupiter       Wrath of Jupiter: Alle paar Kills schlägt ein Blitz in die Menge.
##   blood_harvest Blood Harvest: Jeder Kill heilt ein bisschen.
## Alles zählt erst im nächsten Takt: Der Kill kommt mitten aus einer Treffer-Rechnung des
## EnemyManager, dort darf sich nichts verschieben.

## Hier ist eine Leiche geplatzt (für Bild und Ton).
signal exploded(world_pos: Vector3, radius: float)

## Mehr Explosionen rechnet ein Takt nicht (der Rest folgt im nächsten, das sieht auch besser aus).
const PER_TICK := 4

## Für Tests.
var blasts := 0
var bolts := 0

var _player: Player
var _enemies: EnemyManager
var _queue: Array[Vector2] = []
var _count := 0
var _harvest_left := 0.0 # so viel darf Blood Harvest gerade noch heilen


func setup(player: Player, enemies: EnemyManager) -> void:
	_player = player
	_enemies = enemies
	enemies.enemy_killed.connect(_on_killed)


func reset() -> void:
	_queue.clear()
	_count = 0


## So viele Kills braucht der nächste Blitz (0 = Karte nicht da).
func kills_per_bolt() -> int:
	if not _player.upgrades.has("jupiter"):
		return 0
	var card := _player.upgrades.get_card("jupiter")
	return maxi(3, int(_t("jupiter.kills")) - int(card["per_level"]) * (_player.upgrades.level_of("jupiter") - 1))


func _on_killed(type: int, world_pos: Vector3) -> void:
	var cards := _player.upgrades
	if type == EnemyManager.Type.GIANT:
		return
	if type == EnemyManager.Type.CHAMPION:
		_player.health.heal(Balance.get_float("enemies.champion.kill_heal")) # Belohnung fürs Wagnis
	if cards.has("blood_harvest"):
		# Höchstens so viel pro Sekunde: Bei 40 Kills pro Sekunde konnte man vorher gar nicht sterben.
		var amount := minf(cards.bonus("blood_harvest") * Settings.healing, _harvest_left)
		_harvest_left -= amount
		_player.health.heal(amount)
	if cards.has("corpse_blast") and randf() < cards.bonus("corpse_blast") and _queue.size() < 60:
		_queue.append(Vector2(world_pos.x, world_pos.z))
	if cards.has("jupiter"):
		_count += 1


func _physics_process(delta: float) -> void:
	if _player == null or _enemies == null:
		return
	if _player.upgrades.has("blood_harvest"):
		var most := _t("blood_harvest.max_per_second") * Settings.healing
		_harvest_left = minf(most, _harvest_left + most * delta)
	for k in mini(PER_TICK, _queue.size()):
		_blast(_queue.pop_front())
	var needed := kills_per_bolt()
	if needed > 0 and _count >= needed:
		_count -= needed
		_strike_bolt()


func _blast(at: Vector2) -> void:
	blasts += 1
	var radius := _t("corpse_blast.radius")
	exploded.emit(Vector3(at.x, 0.0, at.y), radius)
	_hit(at, radius, _t("corpse_blast.damage"), _t("corpse_blast.knockback"), 0.3)


func _strike_bolt() -> void:
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	var found := _enemies.find_in_circle(here, _t("jupiter.range"))
	if found.is_empty():
		_count += kills_per_bolt() # hebt ihn auf, bis wieder jemand da ist
		return
	bolts += 1
	var at := _enemies.get_positions()[found[randi() % found.size()]]
	_player.sword.lightning.emit(Vector3(at.x, 0.0, at.y))
	_hit(at, _t("jupiter.radius"), _t("jupiter.damage"), 0.8, 0.6)


func _hit(at: Vector2, radius: float, damage: float, knockback: float, stun: float) -> void:
	var targets := _enemies.find_in_circle(at, radius)
	if targets.is_empty():
		return
	var ids: Array[int] = []
	for i in targets:
		ids.append(_enemies.get_ids()[i])
	_enemies.hit(targets, _player.sword._damage(damage), knockback, PackedVector2Array([at]))
	for id in ids:
		_enemies.stun(_enemies.index_of_id(id), stun, at)


func _t(key: String) -> float:
	return _player.upgrades.transform(key)
