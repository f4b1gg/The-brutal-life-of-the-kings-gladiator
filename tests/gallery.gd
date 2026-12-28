extends Node3D
## Werkzeug (kein Check): fotografiert alle Gegner-Figuren in ihren Haltungen.
## Aufruf mit Fenster: res://tests/gallery.tscn -- <Ordner für die Bilder>

const POSES := ["rest", "raised", "strike", "stunned", "charge"]


func _ready() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#8d8375")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#a9b4c9")
	world.environment.ambient_light_energy = 0.6
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(60, 60)
	ground.material_override = Greybox.material(Color("#c2a87f"))
	add_child(ground)
	var camera := Camera3D.new()
	camera.fov = 40
	add_child(camera)

	var row := 0
	var kinds := ["recruit", "shield", "spear", "mage", "archer"]
	var x := -6.0
	var line_up: Array[EnemyFigure] = []
	for kind: String in kinds:
		for v in int(Figures.VARIANTS[kind]):
			var figure := _figure(kind, v, Vector3(x, 0.0, 0.0))
			line_up.append(figure)
			x += 1.0
	camera.look_at_from_position(Vector3(0.0, 1.5, -9.5), Vector3(0.0, 0.95, 0.0))
	await _shoot(folder + "/gallery_1_alle.png")
	camera.look_at_from_position(Vector3(-3.0, 1.6, -4.6), Vector3(-3.0, 1.0, 0.0))
	await _shoot(folder + "/gallery_2_rekruten.png")
	camera.look_at_from_position(Vector3(2.7, 1.6, -4.8), Vector3(2.7, 1.0, 0.0))
	await _shoot(folder + "/gallery_3_soldaten.png")
	for figure in line_up:
		figure.queue_free()
	for kind: String in ["recruit", "shield", "spear", "archer"]:
		for p in POSES.size():
			var figure := _figure(kind, 0, Vector3(-4.0 + p * 1.9, 0.0, row * 3.2))
			figure.rotation.y = 0.7
			figure.set_pose(POSES[p], POSES[p], 1.0)
			figure.set_gold(POSES[p] == "raised")
			figure._phase = p * 1.2
			figure._amount = 1.0 if p != 3 else 0.0
			figure._push()
		row += 1
	camera.look_at_from_position(Vector3(0.0, 5.6, -9.0), Vector3(0.0, 0.7, 4.0))
	await _shoot(folder + "/gallery_4_haltungen.png")
	get_tree().quit()


func _figure(kind: String, variant: int, pos: Vector3) -> EnemyFigure:
	var figure := EnemyFigure.new()
	add_child(figure)
	figure.build(kind, variant)
	figure.position = pos
	figure.reset_physics_interpolation()
	return figure


func _shoot(path: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
