extends Node3D
## Warnton (KONZEPT §3, Pflicht in der Ego-Perspektive): Holt ein Gegner außerhalb des Sichtfelds aus,
## kommt aus seiner Richtung ein kurzer, steigender Doppelton. Als 3D-Ton hört man, ob er links,
## rechts oder hinter einem steht. Platzhalter-Ton, per Code erzeugt (keine Sound-Datei).
## Mehrere Abspieler im Wechsel, damit sich gleichzeitige Warnungen nicht abschneiden.
## Fabi 2026-12-07: In der Menge war der Ton unerträglich. Darum tief, weich und leise, und höchstens
## ein Ton pro warning_min_gap Sekunden (Warnungen dazwischen teilen sich den Ton).

## Für Tests: wie oft ein Warnton gespielt wurde, und wie viele Warnungen ankamen.
var played := 0
var requested := 0

var _since_last := 1000.0

var _players: Array[AudioStreamPlayer3D] = []
var _next := 0


func _ready() -> void:
	var stream := _make_tone()
	for k in Balance.get_int("audio.warning_players"):
		var player := AudioStreamPlayer3D.new()
		player.stream = stream
		player.volume_db = Balance.get_float("audio.warning_volume_db")
		player.unit_size = Balance.get_float("audio.warning_unit_size")
		add_child(player)
		_players.append(player)


func setup(manager: EnemyManager) -> void:
	manager.attack_warned.connect(_on_attack_warned)


func _process(delta: float) -> void:
	_since_last += delta


func _on_attack_warned(world_pos: Vector3, _parryable: bool) -> void:
	requested += 1
	if _since_last < Balance.get_float("audio.warning_min_gap"):
		return # gerade erst gewarnt: kein zweiter Ton obendrauf
	_since_last = 0.0
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.global_position = world_pos
	player.play()
	played += 1


## Zwei kurze, weiche Töne hintereinander (tief, dann etwas höher): reiner Sinus, sanfter Einsatz,
## klingt rund aus (kein schriller Oberton, kein Knacken).
func _make_tone() -> AudioStreamWAV:
	const RATE := 22050
	var duration := Balance.get_float("audio.warning_duration")
	var half := duration * 0.5
	var count := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for k in count:
		var time := float(k) / RATE
		var frequency := Balance.get_float("audio.warning_freq_start") if time < half else Balance.get_float("audio.warning_freq_end")
		var note_time := fmod(time, half)
		phase += TAU * frequency / RATE
		var fade := 1.0 - note_time / half
		var envelope := minf(1.0, note_time / Balance.get_float("audio.warning_attack")) * fade * fade
		var sample := sin(phase) * envelope
		data.encode_s16(k * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
