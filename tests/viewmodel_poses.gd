extends "res://tests/check_base.gd"
## Werkzeug (kein Check): fotografiert alle Haltungen einer Waffe und die Anzeigen am Fadenkreuz.
## Hilft beim Bearbeiten der Keyframes in scenes/player/viewmodel.tscn.
## Start mit Fenster (im Projektordner):
##   <Godot>_console.exe --path . res://tests/viewmodel_poses.tscn -- <Zielordner> [Sichtfeld] [Waffe]
## Waffe = schwert (Standard), schild oder hammer. Ohne Zielordner landen die Bilder in user://poses/.

## Animation -> Zeitpunkte in Sekunden, die fotografiert werden.
const SHOTS := {
	"schwert": {"rest": [0.0], "cleave": [0.0, 0.045, 0.07, 0.09, 0.11, 0.13, 0.15, 0.19, 0.27, 0.34], "cleave2": [0.0, 0.045, 0.07, 0.09, 0.11, 0.13, 0.15, 0.19, 0.27, 0.34], "cleave3": [0.0, 0.045, 0.07, 0.09, 0.11, 0.13, 0.15, 0.19, 0.27, 0.34],
		"thrust": [0.05, 0.28], "parry": [0.1], "parry_hit": [0.03, 0.12], "counter": [0.0, 0.06, 0.1, 0.12, 0.14, 0.16, 0.18, 0.22, 0.3], "leap": [0.1, 0.4, 0.65, 0.72]},
	"schild": {"shield_rest": [0.0], "shield_throw": [0.12], "shield_empty": [0.0], "shield_thrust": [0.2], "shield_tap": [0.07, 0.12], "shield_parry": [0.1],
		"shield_parry_hit": [0.03, 0.12], "shield_counter": [0.05, 0.12, 0.17, 0.3]},
	"hammer": {"hammer_rest": [0.0], "hammer_smash": [0.1, 0.2, 0.22, 0.24, 0.27], "hammer_smash2": [0.1, 0.2, 0.22, 0.24, 0.27], "hammer_smash3": [0.1, 0.2, 0.22, 0.24, 0.27],
		"hammer_leap_up": [0.07, 0.2, 0.34], "hammer_leap_hang": [0.4, 0.85], "hammer_leap_down": [0.1, 0.17, 0.21, 0.3], "hammer_parry": [0.1], "hammer_parry_hit": [0.03, 0.12], "hammer_counter": [0.05, 0.1, 0.12, 0.14, 0.16, 0.18, 0.3], "hammer_lift": [0.2, 0.7], "hammer_skyfall": [0.05, 0.12, 0.3]},
}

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
	var weapon := args[2] if args.size() >= 3 else "schwert"
	var manager: EnemyManager = main.get_node("EnemyManager")
	var player: Player = main.get_node("Player")
	var sword: Sword = player.sword
	player.equip(weapon)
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
	var in_hand: Node3D = sword.get_node("Pivot/" + String(Sword.WEAPONS[weapon]["model"]))
	for shot: String in SHOTS[weapon]:
		if not animation.has_animation(shot):
			print("FEHLT: ", shot)
			continue
		for time: float in SHOTS[weapon][shot]:
			animation.play(shot)
			animation.speed_scale = 1.0
			animation.seek(minf(time, animation.current_animation_length), true)
			animation.pause()
			in_hand.visible = shot != "shield_empty"
			await frames(4)
			await _save("%s_%03d.png" % [shot, int(time * 1000.0)])
	_save_sheet("sheet.png")
	get_tree().quit()


## Alle Bilder verkleinert auf einem Übersichtsbild (5 Spalten).
func _save_sheet(file_name: String) -> void:
	const COLUMNS := 5
	var cell := Vector2i(480, 270)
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
