class_name Figures
extends RefCounted
## Formen der Gegner: kantige Low-Poly-Menschen, komplett per Code gebaut (MeshKit).
## Vorne ist -z, rechts +x. Farben mit Alpha 0.9 glänzen wie Metall (figure.gdshader).
## Pro Typ gibt es mehrere Varianten, damit die Horde nicht aus Klonen besteht.
## Jede Form wird nur einmal gebaut und dann von allen Gegnern geteilt.

const SKIN: Array[String] = ["#c08a63", "#9c6a48", "#7a4f35", "#d2a07a"]
const HAIR: Array[String] = ["#2c1d14", "#4a3020", "#17120f", "#6d4a2a"]
const LEATHER := "#75502f"
const DARK_LEATHER := "#4e3623"
const IRON := "#a8adb3"
const DARK_IRON := "#757a82"
const BRONZE := "#a67a4c"
const WOOD := "#6b4a2c"
const BONE := "#d8cbb0"
## Farben des Königs (Soldaten und Magier): dunkles Purpur. Rot und Gold bleiben für Warnungen frei.
const ROYAL := "#6a3f78"
const ROYAL_DARK := "#46305a"

const VARIANTS := {"recruit": 5, "shield": 2, "spear": 2, "archer": 2, "mage": 2, "giant": 1, "gladiator": 1, "champion": 2}
const SHOULDER_HEIGHT := 1.36
## Punkt der Schulter, an der der Waffenarm hängt.
const SHOULDER := Vector3(0.25, 1.36, 0.0)

static var _cache := {}
static var _material: ShaderMaterial


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/figure.gdshader")
		_material.set_shader_parameter(&"flash_color", Balance.get_color("look.attack_flash_color"))
	return _material


## Körper (ohne Waffenarm) einer Gegner-Art, z. B. body("recruit", 2).
static func body(kind: String, variant: int) -> ArrayMesh:
	return _cached("body_%s_%d" % [kind, variant], func() -> ArrayMesh: return _build_body(kind, variant))


## Waffenarm: liegt ab der Schulter entlang -z, Ellbogen und Handgelenk beugt der Shader.
static func weapon_arm(kind: String, variant: int) -> ArrayMesh:
	return _cached("arm_%s_%d" % [kind, variant], func() -> ArrayMesh: return _build_arm(kind, variant))


## Felsbrocken des Riesen (echte Größe in Metern).
static func rock() -> ArrayMesh:
	return _cached("rock", func() -> ArrayMesh:
		var kit := MeshKit.new()
		var stone := Color("#7d7468")
		for lump: Array in [[Vector3.ZERO, Vector3(0.62, 0.55, 0.58)], [Vector3(0.22, 0.2, 0.1), Vector3(0.42, 0.38, 0.4)], [Vector3(-0.24, -0.12, -0.14), Vector3(0.4, 0.42, 0.36)]]:
			kit.ball(lump[0], lump[1], stone, MeshKit.Part.BODY, 7, 4)
			stone = stone.darkened(0.08)
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.vertex_color_is_srgb = true
		plain.roughness = 0.95
		return kit.build(plain))


## Großer Schild des Schildträgers (eigenes Teil, die Checks fragen danach).
static func shield() -> ArrayMesh:
	return _cached("shield", _build_shield)


static func _cached(key: String, builder: Callable) -> ArrayMesh:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]


static func metal(hex: String) -> Color:
	var color := Color(hex)
	color.a = 0.9
	return color


static func _build_body(kind: String, variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	match kind:
		"recruit":
			_recruit(kit, variant)
		"shield":
			_shield_bearer(kit, variant)
		"spear":
			_spearman(kit, variant)
		"archer":
			_archer(kit, variant)
		"mage":
			_mage(kit, variant)
		"giant":
			_giant(kit)
		"gladiator":
			_gladiator(kit)
		"champion":
			_champion(kit, variant)
	return kit.build(material())


# --- Grundkörper ---

static func _legs(kit: MeshKit, skin: Color, boots: Color, greaves := Color(0, 0, 0, 0)) -> void:
	for side: float in [-1.0, 1.0]:
		var part := MeshKit.Part.LEG_R if side > 0.0 else MeshKit.Part.LEG_L
		var x := 0.105 * side
		kit.limb(Vector3(x, 0.88, 0.0), Vector3(x, 0.46, -0.01), 0.1, 0.07, skin, part)
		kit.limb(Vector3(x, 0.46, -0.01), Vector3(x, 0.08, 0.02), 0.075, 0.045, skin.darkened(0.06), part)
		kit.box(Vector3(x, 0.035, -0.035), Vector3(0.1, 0.07, 0.25), boots, part)
		kit.limb(Vector3(x, 0.07, 0.02), Vector3(x, 0.24, 0.02), 0.055, 0.068, boots, part)
		if greaves.a > 0.0:
			kit.stack(Vector3(x, 0.1, -0.012), [[0.0, 0.058, 0.06], [0.2, 0.082, 0.085], [0.33, 0.086, 0.09], [0.4, 0.05, 0.075]], 6, greaves, part)


static func _torso(kit: MeshKit, color: Color, bulk := 1.0) -> void:
	kit.stack(Vector3.ZERO, [
		[0.82, 0.16 * bulk, 0.115 * bulk], [0.96, 0.15 * bulk, 0.11 * bulk], [1.14, 0.19 * bulk, 0.135 * bulk],
		[1.3, 0.215 * bulk, 0.135 * bulk], [1.4, 0.17 * bulk, 0.1 * bulk], [1.45, 0.075, 0.07],
	], 8, color)


static func _skirt(kit: MeshKit, color: Color, bottom := 0.56, flare := 0.23) -> void:
	kit.stack(Vector3.ZERO, [[0.94, 0.165, 0.125], [0.78, 0.2, 0.165], [bottom, flare, flare * 0.86]], 9, color, MeshKit.Part.BODY, Basis(), [color, color.darkened(0.12)])


static func _belt(kit: MeshKit, color: Color, buckle: Color) -> void:
	kit.stack(Vector3.ZERO, [[0.9, 0.175, 0.135], [0.97, 0.172, 0.13]], 9, color)
	kit.box(Vector3(0.0, 0.935, -0.135), Vector3(0.07, 0.07, 0.02), buckle)


## Lederstreifen am Rock (Pteruges), typisch für Gladiatoren und Legionäre.
static func _straps(kit: MeshKit, color: Color) -> void:
	for s in 10:
		var angle := TAU * s / 10.0
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var basis := Basis(Vector3.UP, -angle + PI * 0.5) * Basis(Vector3.RIGHT, -0.22)
		kit.box(dir * 0.2 + Vector3(0.0, 0.76, 0.0), Vector3(0.075, 0.28, 0.02), color.darkened(0.12 * (s % 2)), MeshKit.Part.BODY, basis)


static func _head(kit: MeshKit, skin: Color, y := 1.62) -> void:
	kit.limb(Vector3(0.0, 1.4, 0.0), Vector3(0.0, y - 0.06, 0.0), 0.062, 0.055, skin.darkened(0.1))
	kit.stack(Vector3(0.0, y, 0.0), [[-0.13, 0.05, 0.06, -0.03], [-0.08, 0.082, 0.095, -0.012], [0.02, 0.098, 0.118], [0.09, 0.085, 0.105, 0.005], [0.135, 0.04, 0.055, 0.01]], 8, skin)
	kit.box(Vector3(0.0, y - 0.005, -0.125), Vector3(0.026, 0.055, 0.03), skin.lightened(0.08)) # Nase
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.04 * side, y + 0.022, -0.108), Vector3(0.034, 0.016, 0.02), Color("#161010"))
		kit.box(Vector3(0.042 * side, y + 0.048, -0.112), Vector3(0.05, 0.014, 0.02), skin.darkened(0.55))


static func _hair(kit: MeshKit, color: Color, beard: bool, y := 1.62) -> void:
	kit.stack(Vector3(0.0, y, 0.012), [[0.03, 0.105, 0.115, 0.012], [0.1, 0.098, 0.115], [0.16, 0.045, 0.06]], 8, color)
	kit.stack(Vector3(0.0, y - 0.07, 0.05), [[0.0, 0.08, 0.06], [0.12, 0.1, 0.075]], 7, color)
	if beard:
		kit.stack(Vector3(0.0, y - 0.14, -0.055), [[-0.04, 0.02, 0.02], [0.03, 0.06, 0.055], [0.075, 0.075, 0.05]], 7, color.darkened(0.1))


static func _left_arm(kit: MeshKit, upper: Color, lower: Color, hand: Color) -> void:
	kit.ball(Vector3(-0.24, 1.35, 0.0), Vector3(0.078, 0.08, 0.08), upper, MeshKit.Part.ARM_L, 7, 4)
	kit.limb(Vector3(-0.25, 1.35, 0.0), Vector3(-0.285, 1.08, 0.015), 0.062, 0.05, upper, MeshKit.Part.ARM_L)
	kit.limb(Vector3(-0.285, 1.08, 0.015), Vector3(-0.28, 0.85, -0.09), 0.054, 0.04, lower, MeshKit.Part.ARM_L)
	kit.ball(Vector3(-0.28, 0.81, -0.11), Vector3(0.042, 0.055, 0.05), hand, MeshKit.Part.ARM_L, 6, 4)


static func _right_shoulder(kit: MeshKit, color: Color) -> void:
	kit.ball(Vector3(0.24, 1.35, 0.0), Vector3(0.078, 0.08, 0.08), color, MeshKit.Part.BODY, 7, 4)


static func _shoulder_plates(kit: MeshKit, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var tilt := Basis(Vector3.BACK, -0.5 * side)
		for layer in 3:
			kit.stack(Vector3((0.2 + 0.035 * layer) * side, 1.4 - 0.05 * layer, 0.0), [[-0.025, 0.105, 0.115], [0.02, 0.085, 0.1], [0.035, 0.03, 0.05]], 7, color.darkened(0.07 * layer), MeshKit.Part.BODY, tilt)


# --- Helme ---

## Helm mit breiter Krempe und Gitter (Murmillo).
static func _helmet_brim(kit: MeshKit, color: Color, crest: Color) -> void:
	kit.stack(Vector3(0.0, 1.62, 0.0), [[-0.02, 0.125, 0.135], [0.08, 0.128, 0.138], [0.15, 0.095, 0.105], [0.19, 0.03, 0.04]], 9, color)
	kit.stack(Vector3(0.0, 1.655, -0.01), [[0.0, 0.2, 0.215], [0.018, 0.13, 0.14]], 10, color.darkened(0.15))
	kit.box(Vector3(0.0, 1.565, -0.115), Vector3(0.19, 0.15, 0.05), color.darkened(0.25))
	for s in 4:
		kit.box(Vector3(-0.06 + 0.04 * s, 1.59, -0.142), Vector3(0.018, 0.075, 0.01), Color("#120e0c"))
	kit.box(Vector3(0.0, 1.84, 0.02), Vector3(0.035, 0.1, 0.26), crest)
	kit.box(Vector3(0.0, 1.78, 0.135), Vector3(0.03, 0.16, 0.05), crest.darkened(0.15))


## Einfache Eisenkappe mit Nasenschutz.
static func _helmet_cap(kit: MeshKit, color: Color) -> void:
	kit.stack(Vector3(0.0, 1.62, 0.0), [[0.045, 0.122, 0.14], [0.09, 0.12, 0.138], [0.16, 0.08, 0.09], [0.2, 0.02, 0.025]], 8, color)
	kit.stack(Vector3(0.0, 1.62, 0.0), [[0.035, 0.13, 0.148], [0.065, 0.13, 0.148]], 8, color.darkened(0.25))
	kit.box(Vector3(0.0, 1.635, -0.146), Vector3(0.026, 0.11, 0.016), color.darkened(0.2))


## Legionärshelm mit Wangenklappen, Nackenschutz und Helmbusch quer oder längs.
static func _helmet_legion(kit: MeshKit, color: Color, crest: Color, cross: bool) -> void:
	kit.stack(Vector3(0.0, 1.62, 0.0), [[0.03, 0.125, 0.14], [0.1, 0.122, 0.138], [0.16, 0.085, 0.095], [0.2, 0.025, 0.03]], 9, color)
	kit.box(Vector3(0.0, 1.668, -0.145), Vector3(0.2, 0.03, 0.05), color.darkened(0.2))
	kit.box(Vector3(0.0, 1.56, 0.13), Vector3(0.2, 0.03, 0.1), color.darkened(0.15), MeshKit.Part.BODY, Basis(Vector3.RIGHT, 0.5))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.095 * side, 1.565, -0.05), Vector3(0.025, 0.15, 0.09), color.darkened(0.1))
	var size := Vector3(0.36, 0.13, 0.045) if cross else Vector3(0.045, 0.13, 0.32)
	kit.box(Vector3(0.0, 1.865, 0.0 if cross else 0.03), size, crest)
	kit.box(Vector3(0.0, 1.8, 0.0), Vector3(0.04, 0.06, 0.06), color.darkened(0.2))


## Spitzer Helm mit Kettenbehang.
static func _helmet_spike(kit: MeshKit, color: Color, mail: Color) -> void:
	kit.stack(Vector3(0.0, 1.62, 0.0), [[0.03, 0.128, 0.142], [0.09, 0.122, 0.135], [0.19, 0.06, 0.068], [0.3, 0.008, 0.008]], 9, color)
	kit.stack(Vector3(0.0, 1.62, 0.02), [[-0.2, 0.16, 0.15], [-0.05, 0.128, 0.125], [0.05, 0.125, 0.125]], 9, mail)
	kit.box(Vector3(0.0, 1.615, -0.135), Vector3(0.12, 0.05, 0.02), Color("#0f0c0c"))
	kit.box(Vector3(0.0, 1.61, -0.15), Vector3(0.026, 0.12, 0.016), color.darkened(0.2))


# --- Rekruten: zusammengewürfelte Gefangene und Gladiatoren ---

static func _recruit(kit: MeshKit, variant: int) -> void:
	var skin := Color(SKIN[variant % SKIN.size()])
	var hair := Color(HAIR[(variant * 3 + 1) % HAIR.size()])
	var boots := Color(DARK_LEATHER)
	match variant:
		0: # Murmillo: Helm mit Krempe, nackter Oberkörper, Schulterriemen
			_legs(kit, skin, boots, metal(BRONZE))
			_torso(kit, skin, 1.05)
			_skirt(kit, Color("#7b6a4c"))
			_belt(kit, Color(LEATHER), metal(BRONZE))
			kit.box(Vector3(-0.02, 1.2, -0.02), Vector3(0.07, 0.62, 0.3), Color(LEATHER), MeshKit.Part.BODY, Basis(Vector3.BACK, 0.65))
			_head(kit, skin)
			_helmet_brim(kit, metal(BRONZE), Color("#4d5a63"))
			_left_arm(kit, skin, Color(LEATHER), skin)
		1: # Sträfling: zerrissene Tunika, Bart
			_legs(kit, skin, boots)
			_torso(kit, Color("#8a7a60"))
			_skirt(kit, Color("#7d6d54"), 0.6, 0.22)
			_belt(kit, Color(WOOD), Color(WOOD))
			_head(kit, skin)
			_hair(kit, hair, true)
			_left_arm(kit, skin, skin, skin)
		2: # Kämpfer mit Eisenkappe und Lederpanzer
			_legs(kit, skin, boots)
			_torso(kit, Color(LEATHER), 1.06)
			_skirt(kit, Color("#5c6152"))
			_straps(kit, Color(DARK_LEATHER))
			_belt(kit, Color(DARK_LEATHER), metal(IRON))
			_head(kit, skin)
			_helmet_cap(kit, metal(DARK_IRON))
			_left_arm(kit, skin, metal(DARK_IRON), skin)
		3: # Barbar: Fellkragen, langes Haar
			_legs(kit, Color("#5d5348"), boots)
			_torso(kit, skin, 1.1)
			_skirt(kit, Color("#4f4335"), 0.62, 0.21)
			_belt(kit, Color(LEATHER), Color(BONE))
			kit.stack(Vector3.ZERO, [[1.27, 0.27, 0.2], [1.38, 0.25, 0.19], [1.47, 0.11, 0.12]], 9, Color("#6f6152"))
			_head(kit, skin)
			_hair(kit, hair, true)
			_left_arm(kit, skin, Color("#6f6152"), skin)
		_: # Kapuze und Wickeltuch
			_legs(kit, skin, boots)
			_torso(kit, Color("#6a5f57"))
			_skirt(kit, Color("#574d47"), 0.5, 0.25)
			_belt(kit, Color(LEATHER), metal(IRON))
			_head(kit, skin)
			kit.stack(Vector3(0.0, 1.62, 0.025), [[-0.2, 0.19, 0.16], [-0.09, 0.128, 0.118], [0.06, 0.128, 0.13], [0.15, 0.09, 0.1], [0.19, 0.02, 0.03]], 8, Color("#4a423d"))
			kit.box(Vector3(0.0, 1.61, -0.1), Vector3(0.15, 0.15, 0.07), Color("#1a1412"))
			_left_arm(kit, Color("#6a5f57"), skin, skin)
	_right_shoulder(kit, skin)


static func _shield_bearer(kit: MeshKit, variant: int) -> void:
	var skin := Color(SKIN[variant])
	var iron := metal(IRON)
	_legs(kit, Color(ROYAL_DARK), Color(DARK_LEATHER), metal(DARK_IRON))
	_torso(kit, iron.darkened(0.12), 1.2)
	for band in 3: # Schienenpanzer
		kit.stack(Vector3(0.0, 0.96 + 0.105 * band, 0.0), [[0.0, 0.2 + 0.022 * band, 0.158 + 0.006 * band], [0.085, 0.205 + 0.022 * band, 0.162 + 0.006 * band]], 9, iron.darkened(0.1 * (band % 2)))
	_skirt(kit, Color(ROYAL), 0.5, 0.26)
	_straps(kit, Color(DARK_LEATHER))
	_belt(kit, Color(DARK_LEATHER), metal(BRONZE))
	_shoulder_plates(kit, iron)
	_head(kit, skin)
	_helmet_legion(kit, metal(DARK_IRON), Color(ROYAL).lightened(0.12), variant == 1)
	# Linker Arm hält den Schild fest vor dem Körper.
	kit.limb(Vector3(-0.27, 1.34, 0.0), Vector3(-0.3, 1.1, -0.1), 0.07, 0.055, iron.darkened(0.2))
	kit.limb(Vector3(-0.3, 1.1, -0.1), Vector3(-0.12, 1.02, -0.3), 0.056, 0.045, skin)
	kit.stack(Vector3(0.0, 0.0, 0.0), [[0.62, 0.3, 0.05, 0.2], [1.0, 0.25, 0.045, 0.2], [1.42, 0.17, 0.035, 0.13]], 6, Color(ROYAL_DARK), MeshKit.Part.CLOTH) # kurzer Umhang


## Champion: Leibgarde des Königs. Schwarzer Panzer mit Bronzerand, Stachelschultern, langer Umhang,
## geschlossener Helm mit hohem Busch und glühenden Augen. Soll aus jeder Horde herausragen.
static func _champion(kit: MeshKit, variant: int) -> void:
	var black := metal("#34333c")
	var edge := metal(BRONZE)
	var cloth := Color(ROYAL).lightened(0.08) if variant == 0 else Color("#7c2b35")
	_legs(kit, Color("#2a2730"), Color("#1d1a1f"), black.lightened(0.05))
	_torso(kit, black, 1.34)
	kit.stack(Vector3.ZERO, [[1.0, 0.2, 0.158], [1.16, 0.262, 0.2], [1.32, 0.29, 0.196], [1.42, 0.2, 0.14]], 9, black.lightened(0.06)) # Brustpanzer
	kit.stack(Vector3.ZERO, [[0.985, 0.215, 0.17], [1.02, 0.222, 0.176]], 9, edge)
	kit.box(Vector3(0.0, 1.27, -0.2), Vector3(0.1, 0.1, 0.03), edge, MeshKit.Part.BODY, Basis(Vector3.BACK, PI * 0.25))
	_skirt(kit, cloth.darkened(0.15), 0.5, 0.28)
	_straps(kit, Color("#1f1c22"))
	_belt(kit, Color("#1f1c22"), edge)
	for side: float in [-1.0, 1.0]:
		var tilt := Basis(Vector3.BACK, -0.5 * side)
		for layer in 3:
			kit.stack(Vector3((0.25 + 0.04 * layer) * side, 1.44 - 0.055 * layer, 0.0), [[-0.03, 0.135, 0.145], [0.03, 0.11, 0.125], [0.05, 0.04, 0.06]], 8, black.lightened(0.05 * layer), MeshKit.Part.BODY, tilt)
		for spike in 3:
			var from := Vector3((0.29 + 0.03 * spike) * side, 1.5 - 0.035 * spike, -0.09 + 0.09 * spike)
			kit.limb(from, from + Vector3(0.11 * side, 0.17, 0.0), 0.028, 0.002, edge, MeshKit.Part.BODY, 5)
	_head(kit, Color(SKIN[2]))
	kit.stack(Vector3(0.0, 1.62, 0.0), [[-0.17, 0.1, 0.115, -0.02], [-0.06, 0.135, 0.15], [0.08, 0.132, 0.148], [0.16, 0.09, 0.105], [0.21, 0.03, 0.04]], 9, black)
	kit.box(Vector3(0.0, 1.642, -0.146), Vector3(0.19, 0.035, 0.02), Color("#0b090c"))
	kit.box(Vector3(0.0, 1.56, -0.15), Vector3(0.022, 0.2, 0.024), edge)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.045 * side, 1.642, -0.156), Vector3(0.04, 0.016, 0.01), Color("#ff5a2a"), MeshKit.Part.GLOW)
	for k in 7: # hoher Helmbusch von vorne nach hinten
		var angle := lerpf(-1.0, 1.75, k / 6.0)
		var dir := Vector3(0.0, cos(angle), sin(angle))
		kit.box(Vector3(0.0, 1.68, 0.0) + dir * 0.23, Vector3(0.05, 0.2, 0.085), cloth.lightened(0.1 * (k % 2)), MeshKit.Part.BODY, Basis(Vector3.RIGHT, angle))
	_left_arm(kit, black, black.lightened(0.08), Color("#1d1a1f"))
	kit.stack(Vector3.ZERO, [[0.2, 0.36, 0.06, 0.27], [0.8, 0.31, 0.055, 0.22], [1.45, 0.21, 0.045, 0.15]], 7, cloth, MeshKit.Part.CLOTH) # langer Umhang


static func _spearman(kit: MeshKit, variant: int) -> void:
	var skin := Color(SKIN[1 + variant])
	var mail := metal(DARK_IRON)
	_legs(kit, Color("#3f3a3a"), Color(DARK_LEATHER), metal(DARK_IRON))
	_torso(kit, mail, 1.06)
	_skirt(kit, mail.darkened(0.15), 0.62, 0.22)
	kit.stack(Vector3.ZERO, [[0.44, 0.2, 0.17], [0.8, 0.19, 0.155]], 9, Color(ROYAL))
	kit.box(Vector3(0.0, 0.98, -0.15), Vector3(0.17, 0.78, 0.015), Color(ROYAL)) # Wappenstreifen
	kit.box(Vector3(0.0, 1.16, -0.16), Vector3(0.07, 0.07, 0.012), Color(BONE), MeshKit.Part.BODY, Basis(Vector3.BACK, PI * 0.25))
	_belt(kit, Color(LEATHER), metal(IRON))
	_head(kit, skin)
	_helmet_spike(kit, metal(IRON), mail)
	_left_arm(kit, mail, Color(LEATHER), skin)
	kit.ball(Vector3(0.24, 1.35, 0.0), Vector3(0.082, 0.085, 0.085), mail, MeshKit.Part.BODY, 7, 4)
	if variant == 1:
		kit.stack(Vector3(0.0, 0.0, 0.0), [[0.55, 0.24, 0.045, 0.21], [1.0, 0.21, 0.04, 0.17], [1.42, 0.15, 0.03, 0.12]], 6, Color(ROYAL_DARK), MeshKit.Part.CLOTH)


## Bogenschütze: leicht gerüstet, Kapuze, Köcher mit hellen Federn auf dem Rücken.
static func _archer(kit: MeshKit, variant: int) -> void:
	var skin := Color(SKIN[(variant * 2 + 1) % SKIN.size()])
	var cloth := Color("#5b5a45") if variant == 0 else Color("#4d4a58")
	_legs(kit, Color("#4a4238"), Color(DARK_LEATHER))
	_torso(kit, cloth, 0.98)
	_skirt(kit, cloth.darkened(0.12), 0.58, 0.23)
	_belt(kit, Color(LEATHER), metal(BRONZE))
	kit.box(Vector3(0.0, 1.2, 0.0), Vector3(0.06, 0.66, 0.29), Color(LEATHER), MeshKit.Part.BODY, Basis(Vector3.BACK, -0.65))
	_head(kit, skin)
	kit.stack(Vector3(0.0, 1.62, 0.02), [[-0.2, 0.18, 0.15], [-0.09, 0.128, 0.118], [0.06, 0.13, 0.132], [0.15, 0.09, 0.1, 0.02], [0.22, 0.015, 0.02, 0.07]], 8, Color(ROYAL_DARK))
	kit.box(Vector3(0.0, 1.585, -0.105), Vector3(0.15, 0.07, 0.06), Color(ROYAL)) # Tuch vor dem Mund
	_left_arm(kit, cloth, Color(LEATHER), skin)
	_right_shoulder(kit, cloth)
	# Köcher schräg auf dem Rücken
	var tilt := Basis(Vector3.BACK, -0.45)
	kit.stack(Vector3(0.02, 1.12, 0.19), [[-0.25, 0.05, 0.045], [0.24, 0.07, 0.06], [0.27, 0.075, 0.065]], 7, Color(LEATHER), MeshKit.Part.BODY, tilt)
	for k in 5:
		var spot := tilt * Vector3(-0.036 + 0.018 * k, 0.36 + 0.02 * (k % 2), 0.02 * (k % 3) - 0.02)
		kit.box(Vector3(0.02, 1.12, 0.19) + spot, Vector3(0.012, 0.16, 0.04), Color(BONE), MeshKit.Part.BODY, tilt)


static func _mage(kit: MeshKit, variant: int) -> void:
	var robe := Color("#3d5290") if variant == 0 else Color("#574088")
	var trim := Color(BONE).darkened(0.15)
	kit.stack(Vector3.ZERO, [
		[0.03, 0.34, 0.33], [0.1, 0.33, 0.32], [0.5, 0.25, 0.23], [0.92, 0.17, 0.145], [1.16, 0.195, 0.15], [1.34, 0.21, 0.14], [1.45, 0.08, 0.08],
	], 10, robe, MeshKit.Part.CLOTH, Basis(), [trim, robe.darkened(0.1), robe, robe.lightened(0.05), robe.lightened(0.05), robe])
	for piece: Array in [[0.03, 0.332, 0.5, 0.232], [0.5, 0.232, 0.92, 0.147], [0.92, 0.147, 1.2, 0.152]]: # Streifen vorne
		var low := Vector3(0.0, piece[0], -piece[1] * 0.985 - 0.012)
		var high := Vector3(0.0, piece[2], -piece[3] * 0.985 - 0.012)
		var up := (high - low).normalized()
		kit.box((low + high) * 0.5, Vector3(0.09, low.distance_to(high), 0.02), trim, MeshKit.Part.CLOTH, Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)))
	kit.stack(Vector3.ZERO, [[0.92, 0.185, 0.16], [0.98, 0.185, 0.16]], 9, Color(LEATHER))
	kit.stack(Vector3.ZERO, [[1.28, 0.27, 0.19], [1.38, 0.24, 0.17], [1.47, 0.1, 0.1]], 9, robe.darkened(0.25)) # Kragen
	# Kapuze mit dunklem Gesicht und glühenden Augen
	kit.stack(Vector3(0.0, 1.62, 0.02), [[-0.17, 0.13, 0.12], [-0.06, 0.142, 0.14], [0.08, 0.135, 0.145], [0.18, 0.08, 0.1, 0.03], [0.27, 0.012, 0.015, 0.11]], 9, robe.darkened(0.12))
	kit.box(Vector3(0.0, 1.605, -0.105), Vector3(0.17, 0.2, 0.05), Color("#0b0910"))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.036 * side, 1.625, -0.134), Vector3(0.032, 0.014, 0.012), Color("#8fd0ff"), MeshKit.Part.GLOW)
		# Weite Ärmel, beide Arme heben sich beim Zaubern.
		var part := MeshKit.Part.ARM_R if side > 0.0 else MeshKit.Part.ARM_L
		kit.limb(Vector3(0.23 * side, 1.36, 0.0), Vector3(0.29 * side, 1.08, -0.02), 0.075, 0.07, robe, part)
		kit.limb(Vector3(0.29 * side, 1.08, -0.02), Vector3(0.27 * side, 0.84, -0.12), 0.07, 0.11, robe.darkened(0.08), part)
		kit.ball(Vector3(0.27 * side, 0.8, -0.14), Vector3(0.04, 0.055, 0.045), Color(SKIN[3]), part, 6, 4)
	if variant == 0:
		kit.box(Vector3(0.0, 1.4, -0.19), Vector3(0.07, 0.07, 0.02), Color("#8fd0ff"), MeshKit.Part.GLOW, Basis(Vector3.BACK, PI * 0.25))


## Der Riese (Maße wie ein Mensch, GiantFigure vergrößert ihn): massiger Körper, kleiner Kopf mit
## eiserner Maske, Stachelschulter, gesprengte Ketten, Schurz in den Farben des Königs.
static func _giant(kit: MeshKit) -> void:
	var skin := Color("#a98468")
	var iron := metal(DARK_IRON)
	for side: float in [-1.0, 1.0]:
		var part := MeshKit.Part.LEG_R if side > 0.0 else MeshKit.Part.LEG_L
		var x := 0.17 * side
		kit.limb(Vector3(x, 0.9, 0.0), Vector3(x * 1.1, 0.46, -0.01), 0.17, 0.12, skin.darkened(0.08), part, 8)
		kit.limb(Vector3(x * 1.1, 0.46, -0.01), Vector3(x * 1.1, 0.07, 0.02), 0.125, 0.085, skin.darkened(0.12), part, 8)
		kit.box(Vector3(x * 1.1, 0.045, -0.05), Vector3(0.18, 0.09, 0.33), Color(DARK_LEATHER), part)
		kit.stack(Vector3(x * 1.1, 0.11, 0.015), [[0.0, 0.1, 0.105], [0.09, 0.105, 0.11]], 8, iron, part) # Fußfessel
		for link in 3:
			kit.box(Vector3(x * 1.1 + 0.12 * side, 0.12 - 0.035 * link, 0.05 + 0.03 * link), Vector3(0.022, 0.05, 0.035), iron, part)
	# Rumpf: dicker Bauch, gewaltige Brust
	kit.stack(Vector3.ZERO, [
		[0.78, 0.22, 0.18], [0.92, 0.29, 0.25, -0.02], [1.06, 0.3, 0.27, -0.035], [1.2, 0.33, 0.25, -0.01], [1.36, 0.36, 0.22], [1.47, 0.25, 0.17], [1.53, 0.12, 0.11],
	], 10, skin)
	for side: float in [-1.0, 1.0]: # Brustmuskeln
		kit.ball(Vector3(0.14 * side, 1.29, -0.17), Vector3(0.16, 0.1, 0.09), skin.lightened(0.05), MeshKit.Part.BODY, 8, 4)
	for scar: Array in [[Vector3(-0.1, 1.12, -0.305), 0.6], [Vector3(0.13, 1.3, -0.262), -0.4], [Vector3(0.05, 1.0, -0.3), 1.1]]:
		kit.box(scar[0], Vector3(0.018, 0.19, 0.02), Color("#7a4a40"), MeshKit.Part.BODY, Basis(Vector3.BACK, scar[1]))
	# Gürtel, Fell und Schurz
	kit.stack(Vector3.ZERO, [[0.82, 0.285, 0.245], [0.93, 0.3, 0.262, -0.01]], 10, Color(DARK_LEATHER))
	kit.box(Vector3(0.0, 0.875, -0.265), Vector3(0.17, 0.15, 0.03), metal(BRONZE))
	kit.box(Vector3(0.0, 0.875, -0.285), Vector3(0.07, 0.07, 0.02), Color(BONE), MeshKit.Part.BODY, Basis(Vector3.BACK, PI * 0.25))
	kit.stack(Vector3.ZERO, [[0.56, 0.31, 0.27], [0.84, 0.27, 0.235]], 10, Color("#5a4a38"))
	kit.box(Vector3(0.0, 0.62, -0.285), Vector3(0.2, 0.46, 0.018), Color(ROYAL), MeshKit.Part.CLOTH)
	kit.box(Vector3(0.0, 0.62, 0.285), Vector3(0.24, 0.5, 0.018), Color(ROYAL_DARK), MeshKit.Part.CLOTH)
	# Kette quer über die Brust
	for link in 12:
		var t := link / 11.0
		var p := Vector3(lerpf(-0.3, 0.27, t), lerpf(1.44, 0.96, t), -0.19 - sin(t * PI) * 0.13)
		kit.box(p, Vector3(0.05, 0.026, 0.03) if link % 2 == 0 else Vector3(0.05, 0.05, 0.018), iron.lightened(0.08), MeshKit.Part.BODY, Basis(Vector3.BACK, -0.7))
	# Stachelschulter links, nackte Schulter rechts
	kit.ball(Vector3(-0.4, 1.4, 0.0), Vector3(0.17, 0.15, 0.17), iron, MeshKit.Part.BODY, 9, 5)
	for spike in 4:
		var dir := Vector3(-0.75, 0.55, 0.0).rotated(Vector3.UP, -0.9 + 0.6 * spike).normalized()
		kit.limb(Vector3(-0.4, 1.4, 0.0) + dir * 0.13, Vector3(-0.4, 1.4, 0.0) + dir * 0.32, 0.034, 0.003, metal(IRON), MeshKit.Part.BODY, 5)
	kit.ball(Vector3(0.38, 1.38, 0.0), Vector3(0.145, 0.14, 0.15), skin, MeshKit.Part.BODY, 8, 5)
	# Linker Arm
	kit.limb(Vector3(-0.41, 1.36, 0.0), Vector3(-0.46, 1.05, 0.015), 0.115, 0.095, skin, MeshKit.Part.ARM_L, 8)
	kit.limb(Vector3(-0.46, 1.05, 0.015), Vector3(-0.44, 0.76, -0.1), 0.1, 0.075, skin.darkened(0.05), MeshKit.Part.ARM_L, 8)
	kit.stack(Vector3(-0.443, 0.78, -0.09), [[0.0, 0.09, 0.09], [0.08, 0.095, 0.095]], 8, iron, MeshKit.Part.ARM_L)
	kit.ball(Vector3(-0.435, 0.69, -0.12), Vector3(0.085, 0.095, 0.09), skin, MeshKit.Part.ARM_L, 7, 5)
	# Kopf: Eisenmaske mit Hörnern und glühenden Augen
	kit.limb(Vector3(0.0, 1.45, 0.0), Vector3(0.0, 1.58, -0.02), 0.115, 0.1, skin.darkened(0.1), MeshKit.Part.BODY, 8)
	kit.stack(Vector3(0.0, 1.66, -0.03), [[-0.13, 0.06, 0.07, -0.03], [-0.07, 0.1, 0.11, -0.012], [0.03, 0.112, 0.125], [0.1, 0.095, 0.11], [0.15, 0.04, 0.05]], 9, skin)
	kit.stack(Vector3(0.0, 1.66, -0.035), [[-0.03, 0.12, 0.135], [0.06, 0.124, 0.138], [0.13, 0.09, 0.105], [0.17, 0.03, 0.04]], 9, iron)
	kit.box(Vector3(0.0, 1.6, -0.155), Vector3(0.15, 0.14, 0.05), iron.darkened(0.2))
	for bar in 4:
		kit.box(Vector3(-0.048 + 0.032 * bar, 1.57, -0.183), Vector3(0.012, 0.07, 0.01), Color("#0e0b0a"))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.042 * side, 1.655, -0.18), Vector3(0.04, 0.018, 0.012), Color("#ff6a2a"), MeshKit.Part.GLOW)
		kit.limb(Vector3(0.1 * side, 1.72, -0.03), Vector3(0.21 * side, 1.79, -0.04), 0.038, 0.028, Color(BONE), MeshKit.Part.BODY, 6)
		kit.limb(Vector3(0.21 * side, 1.79, -0.04), Vector3(0.24 * side, 1.93, -0.07), 0.028, 0.004, Color(BONE).darkened(0.1), MeshKit.Part.BODY, 6)


## Der Gladiator des Spielers: nackter, vernarbter Oberkörper (Platz für alle Narben), roter Rock mit
## Lederstreifen, breiter Gürtel, Beinschienen, kurzes Haar.
static func _gladiator(kit: MeshKit) -> void:
	var skin := Color("#b27a55")
	_legs(kit, skin, Color(DARK_LEATHER), metal(BRONZE))
	_torso(kit, skin, 1.16)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.09 * side, 1.29, -0.1), Vector3(0.105, 0.07, 0.065), skin.lightened(0.04), MeshKit.Part.BODY, 8, 4) # Brust
		for row in 3: # Bauchmuskeln
			kit.ball(Vector3(0.042 * side, 1.17 - 0.075 * row, -0.118 + 0.008 * row), Vector3(0.045, 0.036, 0.026), skin.lightened(0.02), MeshKit.Part.BODY, 6, 3)
	_skirt(kit, Color("#7d2620"), 0.52, 0.24)
	_straps(kit, Color(DARK_LEATHER))
	kit.stack(Vector3.ZERO, [[0.87, 0.195, 0.15], [0.99, 0.19, 0.142]], 9, Color(LEATHER))
	kit.stack(Vector3.ZERO, [[0.92, 0.2, 0.154], [0.945, 0.2, 0.154]], 9, metal(BRONZE))
	kit.box(Vector3(0.0, 0.932, -0.152), Vector3(0.1, 0.1, 0.025), metal(BRONZE))
	_head(kit, skin)
	kit.stack(Vector3(0.0, 1.62, 0.012), [[0.055, 0.101, 0.117, 0.014], [0.11, 0.094, 0.11, 0.004], [0.152, 0.045, 0.06]], 8, Color("#2c1d14"))
	kit.stack(Vector3(0.0, 1.55, 0.05), [[0.0, 0.07, 0.05], [0.12, 0.098, 0.072]], 7, Color("#2c1d14"))
	_left_arm(kit, skin, skin, skin)
	kit.ball(Vector3(0.24, 1.35, 0.0), Vector3(0.086, 0.088, 0.088), skin, MeshKit.Part.BODY, 7, 4)
	kit.ball(Vector3(-0.24, 1.35, 0.0), Vector3(0.086, 0.088, 0.088), skin, MeshKit.Part.ARM_L, 7, 4)


# --- Waffen ---

static func _build_arm(kind: String, variant: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var arm := MeshKit.Part.WEAPON_ARM
	var tool := MeshKit.Part.WEAPON
	var skin := Color(SKIN[variant % SKIN.size()])
	var upper := skin
	var lower := skin
	match kind:
		"recruit":
			upper = [skin, skin, skin, skin, Color("#6a5f57")][variant]
			lower = [metal(BRONZE), skin, Color(LEATHER), Color("#6f6152"), skin][variant]
		"shield":
			upper = metal(IRON).darkened(0.2)
			lower = Color(DARK_LEATHER)
		"spear":
			skin = Color(SKIN[1 + variant])
			upper = metal(DARK_IRON)
			lower = Color(LEATHER)
		"archer":
			skin = Color(SKIN[(variant * 2 + 1) % SKIN.size()])
			upper = Color("#5b5a45") if variant == 0 else Color("#4d4a58")
			lower = Color(LEATHER)
		"champion":
			skin = Color("#1d1a1f")
			upper = metal("#34333c")
			lower = metal("#45434e")
		"giant":
			return _build_giant_arm(kit)
		"gladiator":
			return _build_gladiator_arm(kit)
	kit.limb(Vector3.ZERO, Vector3(0.0, 0.0, -0.3), 0.064, 0.052, upper, arm)
	kit.limb(Vector3(0.0, 0.0, -0.302), Vector3(0.0, 0.0, -0.55), 0.056, 0.042, lower, arm)
	kit.ball(Vector3(0.0, 0.0, -0.59), Vector3(0.045, 0.05, 0.05), skin, arm, 6, 4)
	if kind == "archer": # Bogen quer zum Arm, mit Sehne und eingelegtem Pfeil
		var grip := Vector3(0.0, 0.0, -0.62)
		for up: float in [-1.0, 1.0]:
			var middle := Vector3(0.0, 0.36 * up, -0.66)
			var tip := Vector3(0.0, 0.7 * up, -0.44)
			kit.limb(grip, middle, 0.026, 0.021, Color(WOOD), tool, 5)
			kit.limb(middle, tip, 0.021, 0.01, Color(WOOD).lightened(0.12), tool, 5)
			kit.limb(tip, Vector3(0.0, 0.0, -0.2), 0.005, 0.005, Color(BONE), tool, 3)
		kit.limb(Vector3(0.0, 0.0, -0.18), Vector3(0.0, 0.0, -0.95), 0.012, 0.012, Color(BONE), tool, 4)
		kit.blade(Vector3(0.0, 0.0, -0.93), Vector3(0.0, 0.0, -1.06), Vector3(0.045, 0.0, 0.0), 0.02, metal(IRON), tool, 0.6)
		return kit.build(material())
	if kind == "spear":
		kit.limb(Vector3(0.0, 0.0, 0.35), Vector3(0.0, 0.0, -1.75), 0.02, 0.018, Color(WOOD), tool, 5)
		kit.blade(Vector3(0.0, 0.0, -1.72), Vector3(0.0, 0.0, -2.1), Vector3(0.11, 0.0, 0.0), 0.035, metal("#c2c7cd"), tool, 0.75)
		kit.box(Vector3(0.0, 0.0, -1.72), Vector3(0.05, 0.05, 0.05), metal(BRONZE), tool)
		kit.box(Vector3(0.0, -0.06, -1.6), Vector3(0.012, 0.13, 0.17), Color(ROYAL), tool)
		return kit.build(material())
	if kind == "champion": # Doppelaxt
		kit.limb(Vector3(0.0, 0.0, -0.3), Vector3(0.0, 0.0, -1.62), 0.024, 0.024, Color("#2b2025"), tool, 6)
		kit.limb(Vector3(0.0, 0.0, -1.6), Vector3(0.0, 0.0, -1.78), 0.026, 0.003, metal(IRON), tool, 5)
		kit.box(Vector3(0.0, 0.0, -1.4), Vector3(0.06, 0.1, 0.2), metal(BRONZE), tool)
		for up: float in [-1.0, 1.0]:
			kit.blade(Vector3(0.0, 0.03 * up, -1.4), Vector3(0.0, 0.32 * up, -1.4), Vector3(0.0, 0.0, 0.44), 0.05, metal("#aeb4bd"), tool, 0.15)
		return kit.build(material())
	match variant if kind == "recruit" else 0:
		1: # Keule mit Nägeln
			kit.limb(Vector3(0.0, 0.0, -0.5), Vector3(0.0, 0.0, -1.22), 0.022, 0.062, Color(WOOD), tool)
			for s in 6:
				var angle := TAU * s / 6.0
				var dir := Vector3(cos(angle), sin(angle), 0.0)
				kit.limb(Vector3(0.0, 0.0, -1.05 - 0.05 * (s % 3)) + dir * 0.05, Vector3(0.0, 0.0, -1.05 - 0.05 * (s % 3)) + dir * 0.1, 0.012, 0.002, metal(IRON), tool, 4)
		3: # Axt
			kit.limb(Vector3(0.0, 0.0, -0.45), Vector3(0.0, 0.0, -1.2), 0.022, 0.022, Color(WOOD), tool)
			kit.blade(Vector3(0.0, 0.0, -1.1), Vector3(0.0, 0.2, -1.1), Vector3(0.0, 0.0, 0.26), 0.045, metal(IRON), tool, 0.3)
			kit.box(Vector3(0.0, 0.0, -1.1), Vector3(0.05, 0.08, 0.1), metal(DARK_IRON), tool)
		_: # Gladius
			kit.limb(Vector3(0.0, 0.0, -0.5), Vector3(0.0, 0.0, -0.68), 0.02, 0.02, Color(DARK_LEATHER), tool, 5)
			kit.ball(Vector3(0.0, 0.0, -0.49), Vector3(0.032, 0.032, 0.032), metal(BRONZE), tool, 6, 4)
			kit.box(Vector3(0.0, 0.0, -0.685), Vector3(0.035, 0.17, 0.035), metal(BRONZE), tool)
			kit.blade(Vector3(0.0, 0.0, -0.69), Vector3(0.0, 0.0, -1.32), Vector3(0.0, 0.075, 0.0), 0.028, metal("#b9bec5"), tool)
	return kit.build(material())


## Rechter Arm des Gladiators mit dem Zweihandschwert (liegt im Menü auf der Schulter).
static func _build_gladiator_arm(kit: MeshKit) -> ArrayMesh:
	var arm := MeshKit.Part.WEAPON_ARM
	var tool := MeshKit.Part.WEAPON
	var skin := Color("#b27a55")
	kit.limb(Vector3.ZERO, Vector3(0.0, 0.0, -0.3), 0.074, 0.06, skin, arm, 8)
	kit.limb(Vector3(0.0, 0.0, -0.302), Vector3(0.0, 0.0, -0.55), 0.064, 0.046, skin.darkened(0.04), arm, 8)
	kit.limb(Vector3(0.0, 0.0, -0.36), Vector3(0.0, 0.0, -0.52), 0.066, 0.054, Color(LEATHER), arm, 8)
	kit.ball(Vector3(0.0, 0.0, -0.59), Vector3(0.05, 0.055, 0.055), skin, arm, 7, 5)
	kit.ball(Vector3(0.0, 0.0, -0.47), Vector3(0.034, 0.034, 0.034), metal(BRONZE), tool, 7, 4)
	kit.limb(Vector3(0.0, 0.0, -0.48), Vector3(0.0, 0.0, -0.74), 0.02, 0.02, Color(DARK_LEATHER), tool, 6)
	kit.box(Vector3(0.0, 0.0, -0.75), Vector3(0.05, 0.27, 0.045), metal(BRONZE), tool)
	kit.blade(Vector3(0.0, 0.0, -0.76), Vector3(0.0, 0.0, -1.86), Vector3(0.0, 0.095, 0.0), 0.03, metal("#c9ced4"), tool)
	return kit.build(material())


## Rechter Arm des Riesen mit Baumstamm-Keule (Eisenringe und Stacheln).
static func _build_giant_arm(kit: MeshKit) -> ArrayMesh:
	var arm := MeshKit.Part.WEAPON_ARM
	var tool := MeshKit.Part.WEAPON
	var skin := Color("#a98468")
	kit.limb(Vector3.ZERO, Vector3(0.0, 0.0, -0.3), 0.115, 0.1, skin, arm, 8)
	kit.limb(Vector3(0.0, 0.0, -0.302), Vector3(0.0, 0.0, -0.56), 0.102, 0.08, skin.darkened(0.05), arm, 8)
	kit.stack(Vector3(0.0, 0.0, -0.44), [[0.0, 0.1, 0.1], [0.09, 0.094, 0.094]], 8, metal(DARK_IRON), arm, Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP))
	kit.ball(Vector3(0.0, 0.0, -0.61), Vector3(0.085, 0.085, 0.095), skin, arm, 7, 5)
	kit.limb(Vector3(0.0, 0.0, -0.42), Vector3(0.0, 0.0, -1.0), 0.042, 0.06, Color("#5b4128"), tool, 8)
	kit.limb(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, -1.72), 0.07, 0.15, Color("#6a4c2f"), tool, 9)
	kit.limb(Vector3(0.0, 0.0, -1.72), Vector3(0.0, 0.0, -1.8), 0.15, 0.09, Color("#4c3521"), tool, 9)
	for ring in 3:
		var z := -1.12 - 0.23 * ring
		var r := lerpf(0.07, 0.15, (-z - 1.0) / 0.72) + 0.012
		kit.limb(Vector3(0.0, 0.0, z), Vector3(0.0, 0.0, z - 0.055), r, r, metal(DARK_IRON), tool, 9)
		for s in 6:
			var dir := Vector3(cos(TAU * s / 6.0 + ring), sin(TAU * s / 6.0 + ring), 0.0)
			kit.limb(Vector3(0.0, 0.0, z - 0.03) + dir * r * 0.9, Vector3(0.0, 0.0, z - 0.03) + dir * (r + 0.1), 0.026, 0.002, metal(IRON), tool, 5)
	return kit.build(material())


## Turmschild (Scutum): gebogene Fläche aus Streifen, Eisenrand, Buckel und Wappen.
static func _build_shield() -> ArrayMesh:
	var kit := MeshKit.new()
	var strips := 6
	var width := 0.66
	var height := 1.0
	for s in strips:
		var from := -0.5 + float(s) / strips
		var to := -0.5 + float(s + 1) / strips
		var a := Vector3(from * width, 0.0, from * from * 0.42)
		var b := Vector3(to * width, 0.0, to * to * 0.42)
		var middle := (a + b) * 0.5
		var along := (b - a).normalized()
		var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		var tint := Color(ROYAL).lightened(0.05) if s % 2 == 0 else Color(ROYAL).darkened(0.08)
		kit.box(middle, Vector3(a.distance_to(b) + 0.006, height, 0.035), tint, MeshKit.Part.BODY, basis)
		for y: float in [-1.0, 1.0]:
			kit.box(middle + Vector3(0.0, y * height * 0.5, 0.0), Vector3(a.distance_to(b) + 0.01, 0.045, 0.055), metal(DARK_IRON), MeshKit.Part.BODY, basis)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * width * 0.5, 0.0, 0.105), Vector3(0.045, height + 0.04, 0.055), metal(DARK_IRON))
		kit.box(Vector3(side * 0.15, 0.24, -0.012), Vector3(0.03, 0.3, 0.02), Color(BONE), MeshKit.Part.BODY, Basis(Vector3.BACK, side * 0.7))
		kit.box(Vector3(side * 0.15, -0.24, -0.012), Vector3(0.03, 0.3, 0.02), Color(BONE), MeshKit.Part.BODY, Basis(Vector3.BACK, -side * 0.7))
	kit.ball(Vector3(0.0, 0.0, -0.02), Vector3(0.11, 0.11, 0.09), metal(IRON), MeshKit.Part.BODY, 9, 6)
	return kit.build(material())
