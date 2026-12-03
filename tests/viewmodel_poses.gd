extends "res://tests/check_base.gd"
## Werkzeug (kein Check): fotografiert alle Schwert-Haltungen und die Anzeigen am Fadenkreuz.
## Hilft beim Bearbeiten der Keyframes in scenes/player/viewmodel.tscn.
## Start mit Fenster (im Projektordner):
##   <Godot>_console.exe --path . res://tests/viewmodel_poses.tscn -- <Zielordner> [Sichtfeld]
## Ohne Zielordner landen die Bilder in user://poses/.

## [Animation, Zeitpunkt in Sekunden, Schwert sichtbar?]
const SHOTS := [
	["rest", 0.0, true],
	["tap", 0.06, true],
	["tap", 0.1, true],
	["tap", 0.15, true],
	["charge", 0.3, true],
	["cleave", 0.05, true],
	["cleave", 0.1, true],
	["cleave", 0.16, true],
	["thrust_charge", 0.3, true],
	["thrust", 0.05, true],
	["thrust", 0.28, true],
	["parry", 0.1, true],
	["counter", 0.08, true],
	["counter", 0.14, true],
]

var _out_dir := "user://poses/"
var _saved: Array[Image] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		_out_dir = args[0].replace("\\", "/").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var main := load_main(false, true)
	if args.size() >= 2:
		Settings.set_fov(float(args[1]))
	var manager: EnemyManager = main.get_node("EnemyManager")
	var player: Player = main.get_node("Player")
	var sword: Sword = player.sword
	var rig: CameraRig = player.camera_rig
	await wait(0.3)
	manager.frozen = true
	var ids: Array[int] = []
	for k in 6:
		var direction := rig.get_view_forward().rotated(Vector3.UP, deg_to_rad(-25.0 + k * 10.0))
		var pos := player.global_position + direction * (3.0 + k * 1.2)
		ids.append(manager.spawn(EnemyManager.Type.RECRUIT, pos, true))
	# Ein paar Gegner anschlagen, damit ihre HP-Leisten zu sehen sind.
	for k in [1, 3, 4]:
		manager.hit(PackedInt32Array([manager.index_of_id(ids[k])]), 4.0 + k * 3.0, 0.0, PackedVector2Array([Vector2.ZERO]))
	await wait(0.2)
	var animation: AnimationPlayer = sword.get_node("AnimationPlayer")
	var in_hand: Node3D = sword.get_node("Pivot/Sword")
	for shot in SHOTS:
		animation.play(shot[0])
		animation.speed_scale = 1.0
		animation.seek(shot[1], true)
		animation.pause()
		in_hand.visible = shot[2]
		await frames(4)
		await _save("%s_%03d.png" % [shot[0], int(shot[1] * 1000.0)])
	in_hand.visible = true
	animation.play("rest")
	await wait(1.1) # weißer Schadens-Streifen ist geschrumpft
	await _save("bars_after.png")
	# Lade-Ring: kurz nach dem Start, bereit, voll.
	Input.action_press("attack")
	await wait(0.4)
	await _save("ring_charging.png")
	await wait(0.25)
	await _save("ring_ready.png")
	await wait(0.65)
	await _save("ring_full.png")
	Input.action_release("attack")
	await wait(0.7)
	# Stoß aufladen (Bogen rechts), dann zustoßen: Dash auf den Gegner vorne.
	Input.action_press("thrust")
	await wait(0.4)
	await _save("thrust_charging.png")
	await wait(0.5)
	await _save("thrust_full.png")
	Input.action_release("thrust")
	await wait(0.6)
	await _save("thrust_after.png")
	_save_sheet("sheet.png")
	get_tree().quit()


## Alle Bilder verkleinert auf einem Übersichtsbild (3 Spalten).
func _save_sheet(file_name: String) -> void:
	const COLUMNS := 3
	var cell := Vector2i(640, 360)
	var rows := ceili(_saved.size() / float(COLUMNS))
	var sheet := Image.create(cell.x * COLUMNS, cell.y * rows, false, Image.FORMAT_RGB8)
	for k in _saved.size():
		var image := _saved[k]
		image.convert(Image.FORMAT_RGB8)
		image.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, cell), Vector2i(k % COLUMNS * cell.x, k / COLUMNS * cell.y))
	sheet.save_png(ProjectSettings.globalize_path(_out_dir + file_name))
	print("Übersicht: ", file_name, " (Reihenfolge wie oben)")


func _save(file_name: String) -> void:
	_frame_drawn = false
	RenderingServer.frame_post_draw.connect(_on_frame_drawn, CONNECT_ONE_SHOT)
	var start := Time.get_ticks_msec()
	while not _frame_drawn and Time.get_ticks_msec() - start < SCREENSHOT_TIMEOUT_MS:
		await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(_out_dir + file_name))
	_saved.append(image)
	print("Bild: ", file_name)
