class_name SkillIcons
extends RefCounted
## Kleine Bilder für Fähigkeiten, alle per Code gezeichnet: die vier Tasten der Waffe (AbilityBar,
## Waffenwahl) und die lila Fähigkeiten-Karten (SkillBar, Kartenwahl). c = Mitte, r = halbe Kantenlänge.


## Taste: "lmb", "rmb", "tornado", "ult" oder "rage" (weapon = Waffe in der Hand).
static func draw_ability(on: CanvasItem, slot: String, weapon: String, c: Vector2, r: float, color: Color) -> void:
	match slot:
		"tornado":
			for k in 5:
				var y := lerpf(0.62, -0.62, k / 4.0) * r
				var w := lerpf(0.14, 0.72, k / 4.0) * r
				on.draw_line(c + Vector2(-w + 0.1 * r * sin(k * 2.0), y), c + Vector2(w + 0.1 * r * sin(k * 2.0), y - 0.06 * r), color, 0.16 * r, true)
		"ult":
			on.draw_colored_polygon(_star(c, r * 0.78, r * 0.34, 8), color)
		"parry": # zwei gekreuzte Klingen, in der Mitte der Funke
			for side: float in [-1.0, 1.0]:
				on.draw_line(c + Vector2(-0.62 * side, 0.66) * r, c + Vector2(0.6 * side, -0.68) * r, color, 0.15 * r, true)
				on.draw_line(c + Vector2(-0.66 * side, 0.2) * r, c + Vector2(-0.2 * side, 0.62) * r, color, 0.12 * r, true)
			on.draw_colored_polygon(_star(c, r * 0.42, r * 0.15, 6), color.lightened(0.6))
		"rage":
			on.draw_colored_polygon(_points(c, r, [0.0, -0.75, 0.3, -0.2, 0.52, 0.05, 0.46, 0.48, 0.0, 0.74, -0.46, 0.48, -0.5, 0.0, -0.22, -0.12]), color)
			on.draw_colored_polygon(_points(c, r, [0.02, -0.02, 0.24, 0.4, 0.0, 0.66, -0.24, 0.4]), color.lightened(0.5))
		"lmb":
			match weapon:
				"schild":
					on.draw_circle(c, r * 0.5, color, false, 0.17 * r, true)
					on.draw_circle(c, r * 0.18, color, true, -1.0, true)
					for k in 3:
						on.draw_line(c + Vector2(-0.95, -0.3 + 0.3 * k) * r, c + Vector2(-0.68, -0.3 + 0.3 * k) * r, color, 0.1 * r, true)
				"hammer":
					on.draw_line(c + Vector2(0.55, -0.65) * r, c + Vector2(-0.1, 0.2) * r, color, 0.16 * r, true)
					on.draw_colored_polygon(_points(c, r, [-0.5, -0.02, 0.02, 0.5, -0.2, 0.7, -0.72, 0.18]), color)
					on.draw_line(c + Vector2(0.1, 0.72) * r, c + Vector2(0.75, 0.72) * r, color, 0.1 * r, true)
				_:
					on.draw_arc(c + Vector2(0.1, 0.3) * r, r * 0.75, PI * 1.02, PI * 1.85, 20, color, 0.2 * r, true)
					on.draw_arc(c + Vector2(0.1, 0.42) * r, r * 0.45, PI * 1.05, PI * 1.8, 16, color, 0.09 * r, true)
		_:
			match weapon:
				"schild":
					on.draw_circle(c, r * 0.64, color, false, 0.19 * r, true)
					on.draw_circle(c, r * 0.24, color, true, -1.0, true)
				"hammer":
					on.draw_colored_polygon(_points(c, r, [-0.24, -0.72, 0.24, -0.72, 0.24, 0.0, 0.56, 0.0, 0.0, 0.56, -0.56, 0.0, -0.24, 0.0]), color)
					on.draw_line(c + Vector2(-0.7, 0.7) * r, c + Vector2(0.7, 0.7) * r, color, 0.16 * r, true)
				_:
					on.draw_line(c + Vector2(-0.6, 0.6) * r, c + Vector2(0.3, -0.3) * r, color, 0.19 * r, true)
					on.draw_colored_polygon(_points(c, r, [0.72, -0.72, 0.5, 0.06, -0.06, -0.5]), color)


## Bild einer Fähigkeiten-Karte (id aus upgrades.csv).
static func draw_skill(on: CanvasItem, id: String, c: Vector2, r: float, color: Color) -> void:
	var thin := 0.1 * r
	var thick := 0.17 * r
	match id:
		"tornado_prey": # Fadenkreuz auf dem Haufen
			on.draw_circle(c, r * 0.52, color, false, thin, true)
			for k in 4:
				var dir := Vector2.from_angle(k * PI * 0.5)
				on.draw_line(c + dir * r * 0.32, c + dir * r * 0.82, color, thick, true)
			on.draw_circle(c, r * 0.13, color, true, -1.0, true)
		"tornado_slip", "sword_rush": # Doppelpfeil
			for k in 2:
				var x := -0.5 + 0.55 * k
				on.draw_polyline(PackedVector2Array([c + Vector2(x, -0.55) * r, c + Vector2(x + 0.5, 0.0) * r, c + Vector2(x, 0.55) * r]), color, thick, true)
			if id == "tornado_slip":
				on.draw_arc(c, r * 0.85, -0.6, 0.6, 10, color, thin, true)
		"corpse_blast": # Explosion
			on.draw_colored_polygon(_star(c, r * 0.85, r * 0.4, 9), color)
			on.draw_circle(c, r * 0.2, Color(0.1, 0.05, 0.1), true, -1.0, true)
		"jupiter": # Blitz
			on.draw_colored_polygon(_bolt(c, r), color)
		"hammer_storm": # drei Blitze
			on.draw_colored_polygon(_bolt(c + Vector2(-0.42, 0.1) * r, r * 0.62), color)
			on.draw_colored_polygon(_bolt(c + Vector2(0.42, 0.1) * r, r * 0.62), color)
			on.draw_colored_polygon(_bolt(c + Vector2(0.0, -0.18) * r, r * 0.7), color.lightened(0.35))
		"blood_harvest": # Tropfen
			on.draw_colored_polygon(_points(c, r, [0.0, -0.8, 0.28, -0.25, 0.5, 0.18, 0.42, 0.55, 0.0, 0.78, -0.42, 0.55, -0.5, 0.18, -0.28, -0.25]), color)
			on.draw_line(c + Vector2(-0.18, 0.28) * r, c + Vector2(0.18, 0.28) * r, Color(0.1, 0.05, 0.1), thin, true)
			on.draw_line(c + Vector2(0.0, 0.1) * r, c + Vector2(0.0, 0.46) * r, Color(0.1, 0.05, 0.1), thin, true)
		"blood_frenzy": # drei Krallenspuren
			for k in 3:
				var x := -0.45 + 0.45 * k
				on.draw_colored_polygon(PackedVector2Array([c + Vector2(x + 0.24, -0.75) * r, c + Vector2(x + 0.12, 0.05) * r, c + Vector2(x - 0.24, 0.75) * r, c + Vector2(x - 0.06, -0.05) * r]), color)
		"counter_art": # Welle nach allen Seiten
			on.draw_circle(c, r * 0.22, color, true, -1.0, true)
			for k in 8:
				var dir := Vector2.from_angle(k * PI * 0.25)
				on.draw_line(c + dir * r * 0.4, c + dir * r * 0.82, color, thick, true)
		"retribution": # Pfeil, der umkehrt
			on.draw_arc(c, r * 0.55, -PI * 0.35, PI * 1.15, 24, color, thick, true)
			on.draw_colored_polygon(_points(c, r, [0.02, -0.82, 0.62, -0.62, 0.2, -0.2]), color)
		"crowd_favorite": # Krone
			on.draw_colored_polygon(_points(c, r, [-0.7, -0.45, -0.32, -0.02, 0.0, -0.68, 0.32, -0.02, 0.7, -0.45, 0.55, 0.55, -0.55, 0.55]), color)
		"sword_leap": # Bogen nach unten
			on.draw_arc(c + Vector2(0.0, 0.35) * r, r * 0.62, PI, TAU - 0.35, 18, color, thick, true)
			on.draw_colored_polygon(_points(c, r, [0.28, 0.12, 0.88, 0.12, 0.58, 0.62]), color)
		"sword_whirl": # Drehung
			for k in 2:
				var from := PI * k + 0.3
				on.draw_arc(c, r * 0.6, from, from + PI * 0.68, 16, color, thick, true)
				var tip := c + Vector2.from_angle(from + PI * 0.68) * r * 0.6
				var way := Vector2.from_angle(from + PI * 1.18)
				on.draw_colored_polygon(PackedVector2Array([tip + way * r * 0.38, tip + way.orthogonal() * r * 0.28, tip - way.orthogonal() * r * 0.28]), color)
		"sword_vortex", "hammer_gravity": # Spirale nach innen
			var points := PackedVector2Array()
			for k in 34:
				points.append(c + Vector2.from_angle(k * 0.4) * r * (0.84 - 0.022 * k))
			on.draw_polyline(points, color, thick, true)
			if id == "hammer_gravity":
				on.draw_colored_polygon(_points(c, r, [-0.2, -0.2, 0.2, -0.2, 0.0, 0.18]), color.lightened(0.4))
		"sword_bloodtrail": # Spur aus Tropfen
			for k in 4:
				on.draw_circle(c + Vector2(-0.6 + 0.4 * k, 0.5 - 0.33 * k) * r, r * (0.1 + 0.055 * k), color, true, -1.0, true)
		"sword_crescent": # Mondsichel
			var moon := PackedVector2Array()
			for k in 13:
				moon.append(c + Vector2.from_angle(lerpf(-PI * 0.75, PI * 0.35, k / 12.0)) * r * 0.8)
			for k in 13:
				moon.append(c + Vector2(-0.34, 0.2) * r + Vector2.from_angle(lerpf(PI * 0.24, -PI * 0.64, k / 12.0)) * r * 0.72)
			on.draw_colored_polygon(moon, color)
		"sword_echo": # Klinge und ihr Schatten
			on.draw_line(c + Vector2(-0.6, 0.45) * r, c + Vector2(0.3, -0.65) * r, color, thick, true)
			on.draw_line(c + Vector2(-0.2, 0.62) * r, c + Vector2(0.65, -0.42) * r, Color(color, color.a * 0.5), thick, true)
		"shield_ricochet": # springt von Ziel zu Ziel
			on.draw_polyline(PackedVector2Array([c + Vector2(-0.75, 0.5) * r, c + Vector2(-0.25, -0.5) * r, c + Vector2(0.25, 0.4) * r, c + Vector2(0.7, -0.45) * r]), color, thin, true)
			for at: Vector2 in [Vector2(-0.25, -0.5), Vector2(0.25, 0.4), Vector2(0.7, -0.45)]:
				on.draw_circle(c + at * r, r * 0.17, color, true, -1.0, true)
		"shield_bulldozer": # Wand, die schiebt
			on.draw_arc(c + Vector2(-0.35, 0.0) * r, r * 0.75, -PI * 0.32, PI * 0.32, 14, color, 0.26 * r, true)
			for k in 3:
				on.draw_line(c + Vector2(-0.75, -0.35 + 0.35 * k) * r, c + Vector2(-0.1, -0.35 + 0.35 * k) * r, color, thin, true)
		"shield_aftershock", "hammer_tremor": # Ringe, die weiterlaufen
			for k in 3:
				on.draw_arc(c + Vector2(0.0, 0.45) * r, r * (0.3 + 0.32 * k), PI * 1.08, PI * 1.92, 16, Color(color, color.a * (1.0 - 0.22 * k)), thick, true)
			if id == "hammer_tremor":
				on.draw_line(c + Vector2(-0.8, 0.62) * r, c + Vector2(0.8, 0.62) * r, color, thick, true)
		"shield_shockwave": # Ring mit Stoß nach außen
			on.draw_circle(c, r * 0.4, color, false, thick, true)
			for k in 6:
				var dir := Vector2.from_angle(k * PI / 3.0)
				on.draw_line(c + dir * r * 0.6, c + dir * r * 0.88, color, thick, true)
		"shield_burst": # Scheibe in Stücken
			for k in 5:
				var mid := TAU * k / 5.0
				var out := c + Vector2.from_angle(mid) * r * 0.16
				on.draw_colored_polygon(PackedVector2Array([out, out + Vector2.from_angle(mid - 0.5) * r * 0.66, out + Vector2.from_angle(mid + 0.5) * r * 0.66]), color)
		"shield_twin": # drei Schilde
			for k in 3:
				on.draw_circle(c + Vector2(-0.52 + 0.52 * k, 0.28 * absf(k - 1.0) - 0.1) * r, r * 0.3, Color(color, color.a * (1.0 if k == 1 else 0.6)), false, thick, true)
		"hammer_fissure": # Riss im Boden
			on.draw_polyline(PackedVector2Array([c + Vector2(-0.05, 0.8) * r, c + Vector2(0.18, 0.35) * r, c + Vector2(-0.2, 0.02) * r, c + Vector2(0.15, -0.35) * r, c + Vector2(-0.02, -0.8) * r]), color, thick, true)
			on.draw_line(c + Vector2(0.18, 0.35) * r, c + Vector2(0.62, 0.16) * r, color, thin, true)
			on.draw_line(c + Vector2(-0.2, 0.02) * r, c + Vector2(-0.62, -0.16) * r, color, thin, true)
		"hammer_throw": # fliegender Hammer
			on.draw_line(c + Vector2(-0.35, 0.55) * r, c + Vector2(0.3, -0.2) * r, color, thick, true)
			on.draw_colored_polygon(_points(c, r, [-0.02, -0.4, 0.4, -0.78, 0.84, -0.3, 0.42, 0.08]), color)
			for k in 3:
				on.draw_line(c + Vector2(-0.9, -0.35 + 0.3 * k) * r, c + Vector2(-0.5 - 0.05 * k, -0.35 + 0.3 * k) * r, color, thin, true)
		"thunder_step": # Blitz mit Spur
			on.draw_colored_polygon(_bolt(c + Vector2(0.28, 0.0) * r, r * 0.85), color)
			for k in 3:
				on.draw_line(c + Vector2(-0.9, -0.3 + 0.32 * k) * r, c + Vector2(-0.3, -0.3 + 0.32 * k) * r, color, thin, true)
		"storm_rod": # Stab, von dem Blitze ausgehen
			on.draw_line(c + Vector2(0.0, 0.85) * r, c + Vector2(0.0, -0.4) * r, color, thick, true)
			on.draw_circle(c + Vector2(0.0, -0.5) * r, r * 0.2, color.lightened(0.4), true, -1.0, true)
			for side: float in [-1.0, 1.0]:
				on.draw_polyline(PackedVector2Array([c + Vector2(0.18 * side, -0.45) * r, c + Vector2(0.45 * side, -0.62) * r, c + Vector2(0.48 * side, -0.2) * r, c + Vector2(0.85 * side, -0.3) * r]), color, thin, true)
				on.draw_line(c + Vector2(0.0, 0.8) * r, c + Vector2(0.4 * side, 0.8) * r, color, thin, true)
		"sword_throw": # Schwert steckt im Boden
			on.draw_line(c + Vector2(0.32, -0.8) * r, c + Vector2(-0.12, 0.42) * r, color, thick, true)
			on.draw_line(c + Vector2(-0.12, -0.52) * r, c + Vector2(0.52, -0.3) * r, color, thick, true)
			on.draw_arc(c + Vector2(-0.12, 0.62) * r, r * 0.55, PI * 1.05, PI * 1.95, 14, color, thin, true)
			on.draw_line(c + Vector2(-0.8, 0.66) * r, c + Vector2(0.6, 0.66) * r, color, thin, true)
		"blade_rain": # Klingen von oben
			for k in 3:
				var at := Vector2(-0.52 + 0.52 * k, -0.1 + 0.25 * absf(k - 1.0))
				on.draw_line(c + (at + Vector2(0.0, -0.62)) * r, c + (at + Vector2(0.0, 0.3)) * r, color, thick, true)
				on.draw_colored_polygon(_points(c + at * r, r, [-0.14, 0.26, 0.14, 0.26, 0.0, 0.58]), color)
		"blade_halo": # Klingen im Kreis
			for k in 6:
				var dir := Vector2.from_angle(TAU * k / 6.0)
				on.draw_line(c + dir * r * 0.42 - dir.orthogonal() * r * 0.12, c + dir * r * 0.88 + dir.orthogonal() * r * 0.12, color, thick, true)
			on.draw_circle(c, r * 0.16, color, true, -1.0, true)
		"phalanx": # Schildreihe
			for k in 3:
				on.draw_circle(c + Vector2(-0.55 + 0.55 * k, 0.12) * r, r * 0.34, color, k == 1, -1.0 if k == 1 else thick, true)
			on.draw_colored_polygon(_points(c, r, [-0.22, -0.42, 0.22, -0.42, 0.0, -0.8]), color)
		"shield_surf": # auf dem Schild
			on.draw_colored_polygon(_points(c, r, [-0.75, 0.3, 0.85, 0.02, 0.6, 0.4, -0.5, 0.58]), color)
			on.draw_circle(c + Vector2(0.1, -0.62) * r, r * 0.17, color, true, -1.0, true)
			on.draw_line(c + Vector2(0.06, -0.42) * r, c + Vector2(-0.05, 0.2) * r, color, thick, true)
			on.draw_line(c + Vector2(-0.42, -0.2) * r, c + Vector2(0.5, -0.34) * r, color, thin, true)
			on.draw_line(c + Vector2(-0.95, 0.75) * r, c + Vector2(-0.35, 0.72) * r, color, thin, true)
		"aegis": # Kuppel
			on.draw_arc(c + Vector2(0.0, 0.45) * r, r * 0.85, PI, TAU, 24, color, thick, true)
			on.draw_line(c + Vector2(-0.92, 0.47) * r, c + Vector2(0.92, 0.47) * r, color, thick, true)
			on.draw_circle(c + Vector2(0.0, 0.18) * r, r * 0.17, color, true, -1.0, true)
		"sword_phantoms": # drei Klingen im Fächer
			for k in 3:
				var dir := Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.55)
				on.draw_line(c + Vector2(0.0, 0.7) * r + dir * r * 0.4, c + Vector2(0.0, 0.7) * r + dir * r * 1.45, Color(color, color.a * (1.0 if k == 1 else 0.65)), thick, true)
		"shield_retaliation": # Schild wirft Schilde
			on.draw_circle(c, r * 0.34, color, true, -1.0, true)
			for k in 4:
				on.draw_circle(c + Vector2.from_angle(PI * 0.25 + PI * 0.5 * k) * r * 0.7, r * 0.2, color, false, thin, true)
		"hammer_chain": # Blitz von Kopf zu Kopf
			on.draw_polyline(PackedVector2Array([c + Vector2(-0.75, 0.45) * r, c + Vector2(-0.3, -0.05) * r, c + Vector2(-0.12, 0.3) * r, c + Vector2(0.3, -0.3) * r, c + Vector2(0.4, 0.02) * r, c + Vector2(0.75, -0.5) * r]), color, thin * 1.3, true)
			for at: Vector2 in [Vector2(-0.75, 0.45), Vector2(0.1, 0.0), Vector2(0.75, -0.5)]:
				on.draw_circle(c + at * r, r * 0.18, color, true, -1.0, true)
		"hammer_thunderfall": # Blitze im Kreis
			for k in 3:
				on.draw_colored_polygon(_bolt(c + Vector2.from_angle(-PI * 0.5 + TAU * k / 3.0) * r * 0.46, r * 0.5), color)
			on.draw_arc(c, r * 0.9, 0.0, TAU, 28, Color(color, color.a * 0.6), thin, true)
		"souls", "fusion_plague": # Seele
			for k in (1 if id == "souls" else 3):
				var at := c
				if id != "souls":
					at += Vector2.from_angle(-PI * 0.5 + TAU * k / 3.0) * r * 0.42
				var s := r * (1.0 if id == "souls" else 0.55)
				on.draw_circle(at + Vector2(0.0, -0.3) * s, s * 0.4, color, true, -1.0, true)
				on.draw_colored_polygon(_points(at, s, [-0.4, -0.25, 0.4, -0.25, 0.28, 0.35, 0.05, 0.3, -0.25, 0.85, -0.2, 0.3]), color)
				for side: float in [-1.0, 1.0]:
					on.draw_circle(at + Vector2(0.15 * side, -0.32) * s, s * 0.08, Color(0.08, 0.05, 0.08), true, -1.0, true)
		"knives": # Messer nach allen Seiten
			for k in 5:
				var dir := Vector2.from_angle(TAU * k / 5.0 - PI * 0.5)
				var side := dir.orthogonal()
				on.draw_colored_polygon(PackedVector2Array([c + dir * r * 0.92, c + dir * r * 0.36 + side * r * 0.15, c + dir * r * 0.2, c + dir * r * 0.36 - side * r * 0.15]), color)
		"undying": # Herz mit Strahlen
			on.draw_colored_polygon(_points(c, r, [0.0, 0.62, -0.58, 0.0, -0.55, -0.36, -0.28, -0.48, 0.0, -0.22, 0.28, -0.48, 0.55, -0.36, 0.58, 0.0]), color)
			for k in 3:
				var dir := Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.6)
				on.draw_line(c + dir * r * 0.66, c + dir * r * 0.95, color, thin, true)
		"fusion_moonstorm": # Sicheln im Kreis
			for k in 3:
				on.draw_arc(c + Vector2.from_angle(TAU * k / 3.0) * r * 0.22, r * 0.62, TAU * k / 3.0 - 0.75, TAU * k / 3.0 + 0.75, 12, color, 0.22 * r, true)
		"fusion_sunshatter": # Sonne in Scherben
			on.draw_circle(c, r * 0.26, color, true, -1.0, true)
			for k in 8:
				var dir := Vector2.from_angle(TAU * k / 8.0)
				var side := dir.orthogonal() * r * 0.13
				on.draw_colored_polygon(PackedVector2Array([c + dir * r * 0.9, c + dir * r * 0.4 + side, c + dir * r * 0.4 - side]), color)
		"fusion_worldbreaker": # drei Risse und ein Blitz
			for k in 3:
				var dir := Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.62)
				var side := dir.orthogonal() * r * 0.1
				on.draw_polyline(PackedVector2Array([c + Vector2(0.0, 0.8) * r, c + Vector2(0.0, 0.8) * r + dir * r * 0.55 + side, c + Vector2(0.0, 0.8) * r + dir * r * 0.95 - side, c + Vector2(0.0, 0.8) * r + dir * r * 1.5]), color, thick, true)
		"fusion_tempest": # Trichter mit Blitz
			for k in 3:
				var w := 0.75 - 0.2 * k
				on.draw_line(c + Vector2(-w, -0.65 + 0.3 * k) * r, c + Vector2(w, -0.7 + 0.3 * k) * r, color, thick, true)
			on.draw_colored_polygon(_bolt(c + Vector2(0.0, 0.42) * r, r * 0.6), color.lightened(0.35))
		_:
			on.draw_colored_polygon(_star(c, r * 0.7, r * 0.3, 5), color)


static func _points(c: Vector2, r: float, flat: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in flat.size() / 2:
		points.append(c + Vector2(flat[k * 2], flat[k * 2 + 1]) * r)
	return points


static func _star(c: Vector2, outer: float, inner: float, spikes: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in spikes * 2:
		points.append(c + Vector2.from_angle(TAU * k / (spikes * 2.0) - PI * 0.5) * (outer if k % 2 == 0 else inner))
	return points


static func _bolt(c: Vector2, r: float) -> PackedVector2Array:
	return _points(c, r, [0.18, -0.85, -0.45, 0.12, -0.06, 0.12, -0.2, 0.85, 0.46, -0.2, 0.06, -0.2])
