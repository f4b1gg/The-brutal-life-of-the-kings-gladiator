extends Node
## Spielt alle Geräusche ab (Autoload "Sfx"). Dateien liegen in assets/sounds/ und sind mit
## tools/make_sounds.py per Code erzeugt. Mehrere Fassungen (hit_1, hit_2 …) wechseln sich zufällig ab.
##   Sfx.play("swing")             überall gleich laut (der Gladiator selbst, Anzeigen)
##   Sfx.play_at("kill", position) aus einer Richtung in der Arena
## Damit 20 Treffer in einem Schlag nicht zu einem Knall verschmelzen, gibt es pro Geräusch einen
## Mindestabstand und eine Obergrenze gleichzeitiger Stimmen.
## In automatischen Tests ist der Ton aus (force = true schaltet ihn dort ein).

const FOLDER := "res://assets/sounds/"

## Lautstärke in dB, Mindestabstand in Sekunden, höchstens so viele gleichzeitig, Tonhöhen-Streuung.
const SOUNDS := {
	"swing": [-9.0, 0.05, 3, 0.07], "swing_heavy": [-6.0, 0.05, 2, 0.05], "enemy_swing": [-6.0, 0.06, 4, 0.1],
	"hit": [-3.0, 0.022, 6, 0.1], "kill": [0.0, 0.03, 6, 0.1], "block": [-2.0, 0.04, 4, 0.08], "parry": [-2.0, 0.05, 3, 0.04],
	"parry_fail": [-10.0, 0.1, 1, 0.05], "throw": [-6.0, 0.05, 2, 0.05], "catch": [-7.0, 0.05, 1, 0.05], "counter": [0.0, 0.1, 1, 0.03],
	"smash": [-1.0, 0.05, 2, 0.06], "lift": [-3.0, 0.3, 1, 0.0], "thunder": [-2.0, 0.09, 3, 0.1], "bow": [0.0, 0.05, 3, 0.08], "arrow_hit": [-2.0, 0.05, 3, 0.08],
	"arrow_alarm": [-3.0, 0.16, 2, 0.0], "spear_alarm": [0.0, 0.3, 2, 0.05], "tornado": [1.0, 0.3, 2, 0.04], "stance_break": [3.0, 0.5, 1, 0.0], "ready": [-9.0, 0.1, 2, 0.0],
	"body_fall": [-9.0, 0.05, 3, 0.14],
	"cut": [-9.0, 0.045, 5, 0.12], "cuts_open": [0.0, 0.3, 1, 0.0], "hush": [-6.0, 0.3, 1, 0.0], "legion": [-3.0, 0.15, 3, 0.04], "zap": [-6.0, 0.06, 4, 0.12],
	"blink": [-2.0, 0.1, 2, 0.05], "storm": [0.0, 0.5, 2, 0.03], "dome": [-6.0, 0.3, 2, 0.03], "soul": [-12.0, 0.09, 3, 0.12], "surf": [-7.0, 0.5, 1, 0.03],
	"dash": [-6.0, 0.1, 2, 0.05], "slam": [-2.0, 0.1, 2, 0.05], "hurt": [-4.0, 0.16, 2, 0.05], "death_player": [-1.0, 1.0, 1, 0.0],
	"enemy_die": [-5.0, 0.11, 4, 0.1], "enemy_shout": [-9.0, 0.9, 2, 0.1], "roar": [-1.0, 0.5, 1, 0.03], "heartbeat": [-8.0, 0.2, 1, 0.0],
	"horn": [-8.0, 1.0, 1, 0.0], "horn_boss": [-4.0, 1.0, 1, 0.0], "fanfare": [-5.0, 1.0, 1, 0.0], "gong": [-5.0, 1.0, 1, 0.0],
	"gate": [2.0, 0.3, 4, 0.05], "cheer": [-12.0, 1.2, 2, 0.06], "cheer_big": [-7.0, 2.0, 1, 0.0], "boo": [-11.0, 3.0, 1, 0.04], "gasp": [-10.0, 1.5, 1, 0.04],
	"step": [-19.0, 0.1, 2, 0.12], "giant_step": [5.0, 0.1, 2, 0.05], "giant_roar": [6.0, 0.8, 1, 0.03], "giant_grunt": [3.0, 0.7, 1, 0.06],
	"giant_inhale": [6.0, 1.0, 1, 0.03], "giant_bellow": [8.0, 1.0, 1, 0.02], "stunned": [-1.0, 0.5, 1, 0.0],
	"giant_swing": [5.0, 0.2, 1, 0.04], "giant_fall": [6.0, 1.0, 1, 0.0], "rock_hit": [4.0, 0.1, 2, 0.06], "spell": [-3.0, 0.15, 3, 0.06],
	"curse": [-4.0, 0.2, 2, 0.04], "orb": [-17.0, 0.028, 4, 0.0], "level_up": [-6.0, 0.2, 1, 0.0], "card_hover": [-15.0, 0.03, 2, 0.03],
	"card_pick": [-5.0, 0.1, 1, 0.0], "click": [-10.0, 0.05, 2, 0.02], "gift": [-6.0, 0.05, 2, 0.0], "combo": [-6.0, 0.2, 2, 0.0], "low_favor": [-6.0, 1.0, 1, 0.0],
}
## So viele Stimmen dürfen im selben Moment gleichzeitig beginnen (ein Hieb durch zehn Gegner soll
## satter klingen als einer durch einen, aber nicht zehnmal so laut). Sonst eine.
const BURST := {"hit": 3, "kill": 3, "block": 2, "enemy_die": 2}
const FLAT_VOICES := 18
const WORLD_VOICES := 30

## Für Tests: auch bei Settings.autotest abspielen.
var force := false
## Für Tests: wie oft jedes Geräusch angefangen hat.
var counts := {}

var _streams := {} # Name -> Array[AudioStream]
var _flat: Array[AudioStreamPlayer] = []
var _world: Array[AudioStreamPlayer3D] = []
var _last := {} # Name -> Zeitpunkt (Sekunden)
var _playing := {} # Player -> Name
var _burst := {} # Name -> so viele haben in diesem Moment schon begonnen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_buses()
	for sound: String in SOUNDS:
		_streams[sound] = _load_variants(sound)
	for k in FLAT_VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = &"Effects"
		add_child(player)
		_flat.append(player)
	for k in WORLD_VOICES:
		var player := AudioStreamPlayer3D.new()
		player.bus = &"Effects"
		player.unit_size = 7.0
		player.max_distance = 80.0
		player.attenuation_filter_cutoff_hz = 9000.0
		player.panning_strength = 1.2
		add_child(player)
		_world.append(player)
	apply_volumes()
	Settings.changed.connect(apply_volumes)
	get_tree().node_added.connect(_on_node_added)


## Lautstärke-Regler aus den Einstellungen auf die Tonspuren legen.
func apply_volumes() -> void:
	_set_bus("Master", Settings.volume)
	_set_bus("Music", Settings.music_volume)


func is_silent() -> bool:
	return Settings.autotest and not force


## Eine Datei als Endlosschleife (Musik, Publikum).
func looped(file: String) -> AudioStream:
	var stream := load(FOLDER + file + ".wav") as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


func play(sound: String, volume := 0.0, pitch := 1.0, variant := -1) -> void:
	if not _allowed(sound):
		return
	for player in _flat:
		if not player.playing:
			player.stream = _pick(sound, variant)
			player.volume_db = SOUNDS[sound][0] + volume
			player.pitch_scale = _pitch(sound, pitch)
			player.play()
			_playing[player] = sound
			return


func play_at(sound: String, pos: Vector3, volume := 0.0, pitch := 1.0, variant := -1) -> void:
	if not _allowed(sound):
		return
	for player in _world:
		if not player.playing:
			player.stream = _pick(sound, variant)
			player.global_position = pos
			player.volume_db = SOUNDS[sound][0] + volume
			player.pitch_scale = _pitch(sound, pitch)
			player.play()
			_playing[player] = sound
			return


func stop_all() -> void:
	for player in _flat:
		player.stop()
	for player in _world:
		player.stop()


func _allowed(sound: String) -> bool:
	# Erst nachsehen, dann erst schweigen: So fällt ein vergessener Ton auch in den stummen Tests auf.
	# Und fehlt doch einer, bleibt es nur still, statt das Spiel anzuhalten (Fabi 2026-12-29: "crasht").
	if not SOUNDS.has(sound):
		push_error("Geräusch nicht eingetragen: " + sound)
		return false
	if is_silent():
		return false
	var now := Time.get_ticks_msec() * 0.001
	var spec: Array = SOUNDS[sound]
	var again: bool = now - float(_last.get(sound, -100.0)) < spec[1]
	if again and _burst.get(sound, 0) >= BURST.get(sound, 1):
		return false
	var active := 0
	for player: Node in _playing:
		if _playing[player] == sound and player.playing:
			active += 1
	if active >= spec[2]:
		return false
	_burst[sound] = _burst.get(sound, 0) + 1 if again else 1
	if not again:
		_last[sound] = now
	counts[sound] = int(counts.get(sound, 0)) + 1
	return true


func _pick(sound: String, variant: int) -> AudioStream:
	var list: Array = _streams[sound]
	return list[clampi(variant, 0, list.size() - 1)] if variant >= 0 else list[randi() % list.size()]


func _pitch(sound: String, pitch: float) -> float:
	var spread: float = SOUNDS[sound][3]
	return pitch * randf_range(1.0 - spread, 1.0 + spread)


func _load_variants(sound: String) -> Array:
	if ResourceLoader.exists(FOLDER + sound + ".wav"):
		return [load(FOLDER + sound + ".wav")]
	var list := []
	while ResourceLoader.exists("%s%s_%d.wav" % [FOLDER, sound, list.size() + 1]):
		list.append(load("%s%s_%d.wav" % [FOLDER, sound, list.size() + 1]))
	if list.is_empty():
		push_error("Geräusch fehlt: " + sound)
	return list


func _create_buses() -> void:
	for bus: String in ["Music", "Crowd", "Effects"]:
		var index := AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, "Master")
	# Begrenzer am Ende: Auch im größten Getümmel übersteuert nichts.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.8
	AudioServer.add_bus_effect(0, limiter)
	# Drückt laute Effekt-Haufen sanft zusammen.
	var squeeze := AudioEffectCompressor.new()
	squeeze.threshold = -14.0
	squeeze.ratio = 3.0
	squeeze.attack_us = 400.0
	squeeze.release_ms = 120.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"), squeeze)


func _set_bus(bus: String, amount: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, amount <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount * amount, 0.0001)))


## Jeder Knopf im Spiel klickt von selbst.
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(play.bind("click"))
		(node as BaseButton).mouse_entered.connect(play.bind("card_hover"))
