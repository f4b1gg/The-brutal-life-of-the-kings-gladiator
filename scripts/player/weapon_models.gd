class_name WeaponModels
extends RefCounted
## Formen der Waffen und Hände des Gladiators, per Code gebaut (MeshKit). Ersetzt beim Start die
## Graukasten-Quader in scenes/player/viewmodel.tscn. Knoten, Positionen und Animationen bleiben gleich,
## nur die Mesh-Ressourcen werden getauscht. Dieselbe Form fliegt auch als Schild durch
## die Arena (ShieldMoves).

const SKIN := "#b27a55"
const LEATHER := "#5f4029"
const DARK := "#3c2819"
const STEEL := "#c9ced4"
const IRON := "#7b8088"
const BRONZE := "#a5793f"

## Narben an den eigenen Armen (Rekruten hinterlassen sie dort, KONZEPT §3), in der Reihenfolge der Tode:
## [Knoten, Achse, Richtung aus der Achse heraus, Länge, Neigung in Grad]
const ARM_SCARS := [
	["RightArm", Vector3(0.0, 0.0, -0.43), Vector3(0.15, 1.0, 0.0), 0.085, 50.0],
	["Pivot/RightHand", Vector3(0.0, 0.006, 0.02), Vector3(1.0, 0.0, 0.3), 0.075, 25.0],
	["LeftArm", Vector3(0.0, 0.0, -0.43), Vector3(-0.15, 1.0, 0.0), 0.085, -40.0],
	["Pivot/LeftHand", Vector3(0.0, 0.0, 0.02), Vector3(-1.0, 0.0, 0.3), 0.07, -30.0],
	["RightArm", Vector3(0.0, 0.0, 0.02), Vector3(-0.2, 1.0, 0.0), 0.1, 20.0],
]

static var _cache := {}


## Tauscht alle Quader im Viewmodel gegen die richtigen Formen.
static func dress(viewmodel: Node3D) -> void:
	var parts := {
		"Pivot/Sword/Pommel": pommel, "Pivot/Sword/Grip": grip.bind(0.34), "Pivot/Sword/Guard": guard, "Pivot/Sword/Blade": sword_blade,
		"Pivot/Shield/Disc": shield_disc, "Pivot/Shield/Rim": shield_rim, "Pivot/Shield/Boss": shield_boss,
		"Pivot/Hammer/Shaft": hammer_shaft, "Pivot/Hammer/Head": hammer_head, "Pivot/Hammer/Runes": hammer_runes,
		"Pivot/RightHand": hand.bind(1.0), "Pivot/LeftHand": hand.bind(-1.0),
		"RightArm": forearm.bind(1.0), "LeftArm": forearm.bind(-1.0),
	}
	for path: String in parts:
		var node := viewmodel.get_node(path) as MeshInstance3D
		var material := node.get_surface_override_material(0) as StandardMaterial3D
		node.mesh = (parts[path] as Callable).call()
		material = material.duplicate()
		material.albedo_color = Color.WHITE
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		node.set_surface_override_material(0, material)


## Zeichnet die Rekruten-Narben auf Hände und Unterarme (Save.scars). Nach jedem Tod neu aufrufen.
static func show_scars(viewmodel: Node3D) -> void:
	var count := Save.scar_count("recruit")
	for k in ARM_SCARS.size():
		var place: Array = ARM_SCARS[k]
		var limb := viewmodel.get_node(String(place[0])) as MeshInstance3D
		var node := limb.get_node_or_null("Scar%d" % k) as MeshInstance3D
		if k >= count:
			if node != null:
				node.visible = false
			continue
		if node == null:
			node = MeshInstance3D.new()
			node.name = "Scar%d" % k
			limb.add_child(node)
			var hit := GladiatorModel.surface(limb.mesh.get_faces(), place[1], (place[2] as Vector3).normalized())
			var kit := MeshKit.new()
			GladiatorModel.draw_scar(kit, "recruit", hit[0], hit[1], place[3], deg_to_rad(place[4]))
			node.mesh = kit.build()
			node.material_override = limb.get_surface_override_material(0)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = true


## Material für Teile mit Eckpunkt-Farben (fliegende Waffen).
static func world_material(metallic := 0.0, roughness := 0.7) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.metallic = metallic
	material.roughness = roughness
	return material


static func _cached(key: String, builder: Callable) -> ArrayMesh:
	if not _cache.has(key):
		var kit := MeshKit.new()
		builder.call(kit)
		_cache[key] = kit.build()
	return _cache[key]


# --- Schwert (Griff entlang y, Klinge nach oben) ---

static func sword_blade() -> ArrayMesh:
	return _cached("sword_blade", func(kit: MeshKit) -> void:
		var steel := Color(STEEL)
		kit.blade(Vector3(0.0, -0.56, 0.0), Vector3(0.0, 0.6, 0.0), Vector3(0.082, 0.0, 0.0), 0.02, steel, 0, 0.14)
		for f: float in [-1.0, 1.0]: # Hohlkehle in der Mitte
			kit.box(Vector3(0.0, -0.16, 0.0085 * f), Vector3(0.014, 0.78, 0.006), steel.darkened(0.38))
		kit.box(Vector3(0.0, -0.53, 0.0), Vector3(0.05, 0.07, 0.026), Color(BRONZE)))


static func guard() -> ArrayMesh:
	return _cached("guard", func(kit: MeshKit) -> void:
		var bronze := Color(BRONZE)
		kit.box(Vector3.ZERO, Vector3(0.09, 0.05, 0.06), bronze.lightened(0.08))
		for side: float in [-1.0, 1.0]:
			kit.limb(Vector3(0.03 * side, 0.0, 0.0), Vector3(0.115 * side, 0.02, 0.0), 0.022, 0.016, bronze, 0, 7)
			kit.limb(Vector3(0.11 * side, 0.02, 0.0), Vector3(0.14 * side, 0.045, 0.0), 0.016, 0.014, bronze, 0, 7)
			kit.ball(Vector3(0.145 * side, 0.052, 0.0), Vector3(0.022, 0.022, 0.022), bronze.lightened(0.1), 0, 7, 5)
		kit.ball(Vector3(0.0, 0.0, 0.034), Vector3(0.016, 0.016, 0.01), Color("#5a2f6b"), 0, 7, 4))


static func pommel() -> ArrayMesh:
	return _cached("pommel", func(kit: MeshKit) -> void:
		kit.ball(Vector3.ZERO, Vector3(0.036, 0.04, 0.036), Color(BRONZE), 0, 9, 6)
		kit.ball(Vector3(0.0, -0.04, 0.0), Vector3(0.014, 0.014, 0.014), Color(BRONZE).darkened(0.2), 0, 6, 4))


static func grip(length: float) -> ArrayMesh:
	return _cached("grip_%.2f" % length, func(kit: MeshKit) -> void:
		var wraps := int(length / 0.022)
		for w in wraps:
			var y := -length * 0.5 + length * w / wraps
			var tint := Color(LEATHER) if w % 2 == 0 else Color(DARK)
			kit.stack(Vector3(0.0, y, 0.0), [[0.0, 0.019, 0.019], [length / wraps * 0.5, 0.0225, 0.0225], [length / wraps, 0.019, 0.019]], 7, tint))


# --- Rundschild (Achse y, im Viewmodel zeigt sie nach vorne) ---

static func shield_disc() -> ArrayMesh:
	return _cached("shield_disc", func(kit: MeshKit) -> void:
		var wood := Color("#6b4a30")
		var paint := Color("#a89a78")
		var sides := 24
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var tint := paint if int(s / 3.0) % 2 == 0 else wood
			tint = tint.darkened(0.06 * (s % 3))
			for f: float in [-1.0, 1.0]:
				var center := Vector3(0.0, 0.034 * f, 0.0)
				var p0 := Vector3(cos(a0) * 0.26, 0.012 * f, sin(a0) * 0.26)
				var p1 := Vector3(cos(a1) * 0.26, 0.012 * f, sin(a1) * 0.26)
				kit.tri(center, p0, p1, Vector3(0.0, -0.2 * f, 0.0), tint, 0)
		for s in 8: # Nieten
			var angle := TAU * (s + 0.5) / 8.0
			for f: float in [-1.0, 1.0]:
				kit.ball(Vector3(cos(angle) * 0.215, 0.018 * f, sin(angle) * 0.215), Vector3(0.012, 0.01, 0.012), Color(IRON), 0, 6, 4))


static func shield_rim() -> ArrayMesh:
	return _cached("shield_rim", func(kit: MeshKit) -> void:
		var sides := 24
		var iron := Color(IRON)
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var core := (d0 + d1) * 0.5 * 0.262
			var up := Vector3.UP * 0.018
			var tint := iron.lightened(0.06 * (s % 2))
			kit.quad(d0 * 0.28 - up, d1 * 0.28 - up, d1 * 0.28 + up, d0 * 0.28 + up, core, tint, 0)
			kit.quad(d0 * 0.28 + up, d1 * 0.28 + up, d1 * 0.244 + up, d0 * 0.244 + up, core, tint, 0)
			kit.quad(d0 * 0.28 - up, d1 * 0.28 - up, d1 * 0.244 - up, d0 * 0.244 - up, core, tint, 0))


static func shield_boss() -> ArrayMesh:
	return _cached("shield_boss", func(kit: MeshKit) -> void:
		kit.stack(Vector3.ZERO, [[-0.03, 0.085, 0.085], [-0.01, 0.08, 0.08], [0.02, 0.052, 0.052], [0.045, 0.012, 0.012]], 12, Color(BRONZE)))


## Der ganze Schild als ein Teil (zum Werfen), etwas größer als in der Hand.
static func flying_shield() -> ArrayMesh:
	return _cached("flying_shield", func(kit: MeshKit) -> void:
		var sides := 20
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var tint := Color("#a89a78") if int(s / 2.5) % 2 == 0 else Color("#6b4a30")
			var p0 := Vector3(cos(a0) * 0.33, 0.0, sin(a0) * 0.33)
			var p1 := Vector3(cos(a1) * 0.33, 0.0, sin(a1) * 0.33)
			for f: float in [-1.0, 1.0]:
				kit.tri(Vector3(0.0, 0.05 * f, 0.0), p0, p1, Vector3(0.0, -0.3 * f, 0.0), tint, 0)
				kit.quad(p0 * 1.08, p1 * 1.08, p1 * 0.9 + Vector3.UP * 0.02 * f, p0 * 0.9 + Vector3.UP * 0.02 * f, Vector3(0.0, -0.3 * f, 0.0), Color(IRON), 0)
		kit.ball(Vector3(0.0, 0.04, 0.0), Vector3(0.09, 0.06, 0.09), Color(BRONZE), 0, 10, 5))


# --- Kriegshammer (Stiel entlang y, Kopf oben, Schlagfläche nach -z) ---

const HAMMER_HEAD := Vector3(0.0, 0.62, 0.0)


static func hammer_shaft() -> ArrayMesh:
	return _cached("hammer_shaft", func(kit: MeshKit) -> void:
		var wood := Color("#4a3322")
		kit.limb(Vector3(0.0, -0.3, 0.0), Vector3(0.0, 0.56, 0.0), 0.021, 0.024, wood, 0, 8)
		for w in 16: # Lederwicklung an beiden Griffen
			var y := -0.24 + w * 0.022 + (0.1 if w > 7 else 0.0)
			kit.stack(Vector3(0.0, y, 0.0), [[0.0, 0.023, 0.023], [0.011, 0.027, 0.027], [0.022, 0.023, 0.023]], 8, Color(LEATHER) if w % 2 == 0 else Color(DARK))
		kit.ball(Vector3(0.0, -0.32, 0.0), Vector3(0.032, 0.036, 0.032), Color(BRONZE), 0, 8, 5)
		for y: float in [0.38, 0.48]:
			kit.stack(Vector3(0.0, y, 0.0), [[0.0, 0.03, 0.03], [0.02, 0.03, 0.03]], 8, Color(IRON)))


static func hammer_head() -> ArrayMesh:
	return _cached("hammer_head", func(kit: MeshKit) -> void:
		var iron := Color("#6c727c")
		var edge := Color("#a9b0ba")
		var bronze := Color(BRONZE)
		# Block mit abgesetzten Schlagflächen vorne und hinten.
		kit.box(HAMMER_HEAD, Vector3(0.17, 0.17, 0.24), iron)
		for f: float in [-1.0, 1.0]:
			kit.box(HAMMER_HEAD + Vector3(0.0, 0.0, 0.145 * f), Vector3(0.21, 0.21, 0.07), iron.lightened(0.08))
			kit.box(HAMMER_HEAD + Vector3(0.0, 0.0, 0.186 * f), Vector3(0.175, 0.175, 0.02), edge)
			kit.box(HAMMER_HEAD + Vector3(0.0, 0.0, 0.1 * f), Vector3(0.19, 0.19, 0.016), bronze)
			for x: float in [-1.0, 1.0]:
				for y: float in [-1.0, 1.0]:
					kit.ball(HAMMER_HEAD + Vector3(0.085 * x, 0.085 * y, 0.185 * f), Vector3(0.012, 0.012, 0.012), bronze, 0, 6, 4)
		# Kappe oben mit kurzem Dorn, Manschette unten.
		kit.stack(HAMMER_HEAD + Vector3(0.0, 0.085, 0.0), [[0.0, 0.06, 0.06], [0.025, 0.05, 0.05], [0.09, 0.004, 0.004]], 6, bronze)
		kit.stack(HAMMER_HEAD - Vector3(0.0, 0.13, 0.0), [[0.0, 0.032, 0.032], [0.05, 0.05, 0.05]], 8, bronze.darkened(0.15)))


## Runen auf den Seiten: glühen, wenn der Konter bereit ist oder im Rage.
static func hammer_runes() -> ArrayMesh:
	return _cached("hammer_runes", func(kit: MeshKit) -> void:
		var glow := Color("#7a5a9e")
		for side: float in [-1.0, 1.0]:
			var at := HAMMER_HEAD + Vector3(0.087 * side, 0.0, 0.0)
			kit.box(at, Vector3(0.006, 0.11, 0.016), glow)
			kit.box(at + Vector3(0.0, 0.03, 0.032), Vector3(0.006, 0.016, 0.055), glow, 0, Basis(Vector3.RIGHT, 0.7))
			kit.box(at + Vector3(0.0, -0.005, 0.032), Vector3(0.006, 0.016, 0.055), glow, 0, Basis(Vector3.RIGHT, -0.7))
			kit.box(at + Vector3(0.0, 0.012, -0.04), Vector3(0.006, 0.07, 0.014), glow, 0, Basis(Vector3.RIGHT, 0.35))
		for f: float in [-1.0, 1.0]:
			kit.box(HAMMER_HEAD + Vector3(0.0, 0.0, 0.122 * f), Vector3(0.196, 0.196, 0.008), glow)
			kit.box(HAMMER_HEAD + Vector3(0.0, 0.0, 0.198 * f), Vector3(0.07, 0.07, 0.006), glow, 0, Basis(Vector3.BACK, PI * 0.25)))


# --- Hände und Unterarme ---

## Faust um den Griff (Achse y). side = 1 rechte, -1 linke Hand.
static func hand(side: float) -> ArrayMesh:
	return _cached("hand_%d" % int(side), func(kit: MeshKit) -> void:
		var skin := Color(SKIN)
		# Handrücken und Ballen
		kit.box(Vector3(0.034 * side, 0.0, 0.012), Vector3(0.034, 0.098, 0.082), skin, 0, Basis(Vector3.UP, 0.18 * side))
		kit.box(Vector3(0.012 * side, -0.004, 0.044), Vector3(0.062, 0.088, 0.034), skin.darkened(0.05))
		for f in 4:
			var y := 0.037 - f * 0.0245
			var size := 0.0135 if f != 3 else 0.0115
			var tint := skin.lightened(0.03 * (f % 2))
			var knuckle := Vector3(0.04 * side, y, -0.034)
			var middle := Vector3(0.006 * side, y - 0.002, -0.05)
			var tip := Vector3(-0.031 * side, y - 0.004, -0.024)
			kit.ball(knuckle, Vector3(size, size, size) * 1.04, tint, 0, 6, 4)
			kit.limb(knuckle, middle, size, size, tint, 0, 6)
			kit.limb(middle, tip, size, size * 0.85, tint.darkened(0.04), 0, 6)
		# Daumen
		kit.limb(Vector3(0.018 * side, 0.03, 0.046), Vector3(-0.022 * side, 0.052, 0.022), 0.017, 0.0145, skin, 0, 6)
		kit.limb(Vector3(-0.022 * side, 0.052, 0.022), Vector3(-0.036 * side, 0.05, -0.012), 0.0145, 0.011, skin.lightened(0.04), 0, 6)
		kit.ball(Vector3(0.016 * side, -0.002, 0.058), Vector3(0.036, 0.036, 0.03), skin, 0, 7, 4))


## Unterarm: Länge 1 entlang z, die Hand liegt bei z = -0.5 (das Schwert streckt ihn auf die echte Länge).
static func forearm(side: float) -> ArrayMesh:
	return _cached("forearm_%d" % int(side), func(kit: MeshKit) -> void:
		var skin := Color(SKIN)
		var turn := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
		# stack() baut entlang der y-Achse der Basis: hier von der Hand (-0.5) zur Schulter (+0.5).
		kit.stack(Vector3(0.0, 0.0, -0.5), [[0.0, 0.034, 0.03], [0.12, 0.037, 0.034], [0.42, 0.056, 0.054], [0.62, 0.052, 0.052], [1.0, 0.062, 0.066]], 9, skin, 0, turn)
		# Lederschiene mit Riemen
		kit.stack(Vector3(0.0, 0.0, -0.5), [[0.13, 0.043, 0.04], [0.4, 0.062, 0.06]], 9, Color(LEATHER), 0, turn)
		for band in 3:
			var at := 0.15 + band * 0.1
			var r := lerpf(0.045, 0.064, (at - 0.13) / 0.27)
			kit.stack(Vector3(0.0, 0.0, -0.5), [[at, r, r * 0.96], [at + 0.022, r + 0.002, r]], 9, Color(DARK), 0, turn)
			kit.box(Vector3(0.0, r * 0.96, -0.5 + at + 0.011), Vector3(0.02, 0.008, 0.026), Color(BRONZE)))
