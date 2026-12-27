class_name MeshKit
extends RefCounted
## Baukasten für kantige Low-Poly-Modelle, komplett per Code (keine Asset-Dateien).
## Sammelt Dreiecke mit Farbe und Körperteil-Nummer. Die Nummer landet in UV.x, der Shader
## shaders/figure.gdshader bewegt damit Beine, Arme und Waffen.

## Körperteile (UV.x), siehe figure.gdshader.
enum Part { BODY, LEG_L, LEG_R, ARM_L, ARM_R, CLOTH, WEAPON_ARM, GLOW, WEAPON }

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()


## Ein Dreieck, dessen Vorderseite von "inside" weg zeigt.
func tri(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color, part: int) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-14:
		return
	normal = normal.normalized()
	if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	for v: Vector3 in [a, b, c]:
		_verts.append(v)
		_normals.append(normal)
		_colors.append(color)
		_uvs.append(Vector2(float(part), 0.0))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, color: Color, part: int) -> void:
	tri(a, b, c, inside, color, part)
	tri(a, c, d, inside, color, part)


func box(center: Vector3, size: Vector3, color: Color, part := Part.BODY, basis := Basis()) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				p.append(center + basis * Vector3(x * h.x, y * h.y, z * h.z))
	for f: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], center, color, part)


## Übereinander gestapelte Ringe entlang "axis_basis.y": rings = [[Höhe, Radius x, Radius z, Versatz z], ...].
## Damit entstehen Rümpfe, Röcke, Helme und Roben.
func stack(origin: Vector3, rings: Array, sides: int, color: Color, part := Part.BODY, basis := Basis(), colors: Array = []) -> void:
	var previous: Array[Vector3] = []
	var previous_center := Vector3.ZERO
	for r in rings.size():
		var ring: Array = rings[r]
		var center := origin + basis * Vector3(0.0, ring[0], ring[3] if ring.size() > 3 else 0.0)
		var points: Array[Vector3] = []
		for s in sides:
			var angle := TAU * (s + 0.5) / sides
			points.append(center + basis * Vector3(cos(angle) * ring[1], 0.0, sin(angle) * ring[2]))
		var tint: Color = colors[mini(r - 1, colors.size() - 1)] if not colors.is_empty() and r > 0 else color
		if r > 0:
			var middle := (center + previous_center) * 0.5
			for s in sides:
				var n := (s + 1) % sides
				quad(previous[s], previous[n], points[n], points[s], middle, tint, part)
		if r == 0 or r == rings.size() - 1:
			var inner := center + basis.y * (0.01 if r == 0 else -0.01)
			for s in sides:
				tri(center, points[s], points[(s + 1) % sides], inner, tint, part)
		previous = points
		previous_center = center


## Glied von a nach b (Arme, Beine, Stiele), Radius ra am Anfang und rb am Ende.
func limb(a: Vector3, b: Vector3, ra: float, rb: float, color: Color, part := Part.BODY, sides := 6) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	stack(a, [[0.0, ra, ra], [a.distance_to(b), rb, rb]], sides, color, part, Basis(side, up, side.cross(up)))


func ball(center: Vector3, radii: Vector3, color: Color, part := Part.BODY, sides := 8, levels := 5) -> void:
	var rings := []
	for l in levels + 1:
		var angle := PI * l / levels
		var w := maxf(sin(angle), 0.001)
		rings.append([-cos(angle) * radii.y, w * radii.x, w * radii.z])
	stack(center, rings, sides, color, part)


## Flache Klinge entlang "to - from": breit in "wide", spitz am Ende.
func blade(from: Vector3, to: Vector3, wide: Vector3, thickness: float, color: Color, part := Part.BODY, tip := 0.18) -> void:
	var along := to - from
	var flat := along.cross(wide).normalized() * thickness * 0.5
	var neck := from + along * (1.0 - tip)
	var dark := color.darkened(0.18)
	for side: float in [1.0, -1.0]:
		var edge := wide * 0.5 * side
		for f: float in [1.0, -1.0]:
			var shade := color if f * side > 0.0 else dark
			var inside := (from + to) * 0.5 - flat * f * 4.0
			quad(from + edge, neck + edge * 0.82, neck + flat * f, from + flat * f, inside, shade, part)
			tri(neck + edge * 0.82, to, neck + flat * f, inside, shade, part)


func build(material: Material = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh
