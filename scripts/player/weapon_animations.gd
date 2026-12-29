class_name WeaponAnimations
extends RefCounted
## Bewegungen der Waffen im Ego-Bild, per Code gebaut (Fabi 2026-12-28: "dass der Spieler wirklich das
## Schwert von rechts nach links schwingt und jeder Hit animiert wird"). Sie kommen beim Start in den
## AnimationPlayer des Viewmodels, zusätzlich zu den Haltungen in scenes/player/viewmodel.tscn (Schild,
## Stoß, Parade). Gleiche Namen ersetzen die alten.
##
## Ein Schlag läuft immer gleich ab: rechts ausholen, sichtbar quer durchs Bild nach links ziehen, kurz
## nachschwingen, dann UNTEN aus dem Bild zurück nach rechts. So sieht man nie einen Schwung von links
## nach rechts.
##
## Pro Haltung: [Zeit, Ort von Pivot, Drehung von Pivot, Rolle der Klinge um ihre Achse]
##   Drehung x: 0 = Klinge zeigt nach oben, -1.55 = nach vorne, darunter = nach unten
##   Drehung y: minus = zeigt nach rechts, plus = nach links

const HALF := PI * 0.5
const SWORD_REST := [Vector3(0.18, -0.3, -0.62), Vector3(0.3, 0.26, -0.24), 0.0]
const HAMMER_REST := [Vector3(0.29, -0.53, -0.62), Vector3(0.12, 0.62, -0.34), 0.0]

## Zeiten: Länge 0,55 s, Treffer bei 0,11 s (sword.cleave.interval und hit_time), sonst gestreckt.
const SWINGS := {
	# Quer von rechts nach links.
	"cleave": [
		[0.0, Vector3(0.3, -0.22, -0.56), Vector3(-0.7, -0.95, 0.0), 0.0],
		[0.045, Vector3(0.35, -0.18, -0.54), Vector3(-1.0, -1.3, 0.0), 0.0],
		[0.08, Vector3(0.22, -0.17, -0.64), Vector3(-1.12, -1.0, 0.0), 0.0],
		[0.11, Vector3(0.05, -0.17, -0.72), Vector3(-1.18, -0.25, 0.0), 0.0],
		[0.14, Vector3(-0.1, -0.18, -0.72), Vector3(-1.18, 0.55, 0.0), 0.0],
		[0.19, Vector3(-0.26, -0.2, -0.62), Vector3(-1.15, 1.25, 0.0), 0.0],
		[0.27, Vector3(-0.32, -0.28, -0.54), Vector3(-1.2, 1.55, 0.0), 0.2],
		[0.36, Vector3(-0.12, -0.78, -0.5), Vector3(-1.1, 0.9, 0.1), 0.0],
		[0.45, Vector3(0.2, -0.66, -0.54), Vector3(-0.4, 0.1, -0.1), 0.0],
		[0.55] + SWORD_REST,
	],
	# Schräg von rechts oben nach links unten.
	"cleave2": [
		[0.0, Vector3(0.26, -0.18, -0.56), Vector3(0.0, -0.5, -0.4), 0.3],
		[0.045, Vector3(0.31, -0.1, -0.54), Vector3(-0.05, -0.75, -0.55), 0.5],
		[0.08, Vector3(0.2, -0.08, -0.64), Vector3(-0.55, -0.6, -0.35), 0.5],
		[0.11, Vector3(0.06, -0.15, -0.72), Vector3(-1.05, -0.15, 0.0), 0.5],
		[0.14, Vector3(-0.07, -0.24, -0.7), Vector3(-1.4, 0.5, 0.15), 0.5],
		[0.19, Vector3(-0.2, -0.36, -0.6), Vector3(-1.65, 1.15, 0.1), 0.5],
		[0.27, Vector3(-0.26, -0.46, -0.54), Vector3(-1.75, 1.35, 0.0), 0.3],
		[0.36, Vector3(-0.08, -0.82, -0.5), Vector3(-1.3, 0.8, 0.1), 0.0],
		[0.45, Vector3(0.2, -0.66, -0.54), Vector3(-0.4, 0.1, -0.1), 0.0],
		[0.55] + SWORD_REST,
	],
	# Abschluss: weit ausgeholt, von rechts unten nach links oben, ganz durchgezogen.
	"cleave3": [
		[0.0, Vector3(0.3, -0.36, -0.56), Vector3(-1.15, -1.05, 0.0), -0.3],
		[0.05, Vector3(0.34, -0.32, -0.56), Vector3(-1.25, -1.25, 0.0), -0.5],
		[0.08, Vector3(0.26, -0.34, -0.64), Vector3(-1.32, -1.05, 0.0), -0.5],
		[0.11, Vector3(0.06, -0.24, -0.76), Vector3(-1.15, -0.25, 0.0), -0.5],
		[0.14, Vector3(-0.12, -0.14, -0.74), Vector3(-0.95, 0.6, 0.0), -0.5],
		[0.19, Vector3(-0.27, -0.05, -0.62), Vector3(-0.75, 1.2, 0.1), -0.5],
		[0.3, Vector3(-0.33, -0.02, -0.56), Vector3(-0.65, 1.4, 0.2), -0.4],
		[0.39, Vector3(-0.2, -0.74, -0.5), Vector3(-1.0, 1.0, 0.1), 0.0],
		[0.46, Vector3(0.2, -0.68, -0.54), Vector3(-0.4, 0.1, -0.1), 0.0],
		[0.55] + SWORD_REST,
	],
	# Tausend Schnitte (Ulti): weit ausholen …
	"ult_draw": [
		[0.0] + SWORD_REST,
		[0.1, Vector3(0.3, -0.2, -0.52), Vector3(-0.6, -0.95, -0.2), 0.0],
		[0.25, Vector3(0.35, -0.2, -0.47), Vector3(-0.95, -1.35, -0.1), 0.0],
	],
	# … zwei Hiebe über Kreuz, beide von rechts nach links, immer wieder …
	"ult_flurry": [
		[0.0, Vector3(0.33, -0.05, -0.54), Vector3(-0.35, -0.95, -0.45), 0.4],
		[0.04, Vector3(0.06, -0.16, -0.74), Vector3(-1.1, -0.1, 0.0), 0.4],
		[0.08, Vector3(-0.2, -0.3, -0.64), Vector3(-1.5, 0.95, 0.1), 0.4],
		[0.115, Vector3(-0.3, -0.4, -0.56), Vector3(-1.55, 1.35, 0.0), 0.1],
		[0.155, Vector3(0.05, -0.86, -0.5), Vector3(-1.2, 0.2, 0.0), 0.0],
		[0.195, Vector3(0.33, -0.36, -0.55), Vector3(-1.25, -1.05, 0.0), -0.4],
		[0.235, Vector3(0.05, -0.2, -0.75), Vector3(-1.1, -0.1, 0.0), -0.4],
		[0.27, Vector3(-0.24, -0.08, -0.62), Vector3(-0.85, 1.05, 0.1), -0.4],
		[0.3, Vector3(-0.3, -0.05, -0.57), Vector3(-0.75, 1.3, 0.1), -0.3],
	],
	# … Stille: Die Klinge steht weit hinten rechts …
	"ult_hush": [
		[0.0, Vector3(0.24, -0.34, -0.56), Vector3(-0.9, -0.7, -0.1), 0.0],
		[0.12, Vector3(0.35, -0.21, -0.48), Vector3(-1.0, -1.4, 0.0), 0.0],
		[0.32, Vector3(0.37, -0.21, -0.46), Vector3(-1.02, -1.48, 0.0), 0.0],
	],
	# … und ein einziger Hieb quer durch alles.
	"ult_open": [
		[0.0, Vector3(0.36, -0.2, -0.48), Vector3(-1.02, -1.45, 0.0), 0.0],
		[0.035, Vector3(0.2, -0.17, -0.7), Vector3(-1.12, -0.9, 0.0), 0.0],
		[0.07, Vector3(0.0, -0.17, -0.88), Vector3(-1.15, 0.0, 0.0), 0.0],
		[0.11, Vector3(-0.22, -0.17, -0.76), Vector3(-1.1, 0.95, 0.0), 0.0],
		[0.17, Vector3(-0.35, -0.19, -0.58), Vector3(-1.05, 1.45, 0.0), 0.0],
		[0.28, Vector3(-0.38, -0.24, -0.54), Vector3(-1.05, 1.6, 0.0), 0.1],
		[0.35, Vector3(-0.1, -0.76, -0.5), Vector3(-1.1, 0.9, 0.1), 0.0],
		[0.42] + SWORD_REST,
	],
	# Schwertwurf: hinter die Schulter, dann wie einen Speer nach vorne (losgelassen bei 36 %).
	"special_throw": [
		[0.0] + SWORD_REST,
		[0.06, Vector3(0.28, -0.08, -0.5), Vector3(0.6, -0.15, -0.25), 0.0],
		[0.09, Vector3(0.3, -0.05, -0.46), Vector3(0.7, -0.2, -0.25), 0.0],
		[0.13, Vector3(0.13, -0.14, -0.9), Vector3(-1.4, 0.05, 0.0), 0.0],
		[0.19, Vector3(0.1, -0.2, -0.88), Vector3(-1.5, 0.08, 0.0), 0.0],
		[0.36, Vector3(0.24, -0.36, -0.68), Vector3(-1.25, 0.08, 0.0), 0.0],
	],
	# Hand ohne Waffe, ausgestreckt, um sie zurückzurufen.
	"empty": [
		[0.0, Vector3(0.24, -0.36, -0.68), Vector3(-1.25, 0.08, 0.0), 0.0],
	],
	# Nach dem Sprung zum Schwert: gleich mitten im Hieb.
	"special_slash": [
		[0.0, Vector3(0.34, -0.2, -0.56), Vector3(-1.1, -1.3, 0.0), 0.0],
		[0.04, Vector3(0.06, -0.18, -0.78), Vector3(-1.18, -0.25, 0.0), 0.0],
		[0.08, Vector3(-0.16, -0.18, -0.72), Vector3(-1.15, 0.8, 0.0), 0.0],
		[0.14, Vector3(-0.3, -0.2, -0.58), Vector3(-1.1, 1.4, 0.0), 0.0],
		[0.23, Vector3(-0.33, -0.26, -0.54), Vector3(-1.15, 1.55, 0.0), 0.1],
		[0.32, Vector3(0.0, -0.78, -0.52), Vector3(-1.0, 0.8, 0.1), 0.0],
		[0.42] + SWORD_REST,
	],
	# Klingenregen: die Klinge in den Himmel, dann zeigt sie, wo es einschlägt.
	"special_rain": [
		[0.0] + SWORD_REST,
		[0.1, Vector3(0.1, -0.12, -0.6), Vector3(0.12, 0.1, -0.05), 0.0],
		[0.2, Vector3(0.07, -0.03, -0.6), Vector3(0.18, 0.03, 0.0), 0.0],
		[0.26, Vector3(0.06, -0.2, -0.82), Vector3(-1.3, 0.05, 0.0), 0.0],
		[0.38, Vector3(0.06, -0.22, -0.8), Vector3(-1.36, 0.06, 0.0), 0.0],
		[0.5] + SWORD_REST,
	],
	# Klingenkranz: Klinge senkrecht vor das Gesicht, dann nach außen aufgezogen.
	"special_halo": [
		[0.0] + SWORD_REST,
		[0.1, Vector3(0.02, -0.25, -0.56), Vector3(0.0, 0.0, 0.0), 0.0],
		[0.16, Vector3(0.02, -0.21, -0.6), Vector3(0.05, 0.0, 0.0), HALF],
		[0.27, Vector3(0.28, -0.24, -0.64), Vector3(-0.6, -0.65, -0.35), HALF],
		[0.42] + SWORD_REST,
	],
	# Parade geklappt: Die Wucht drückt die Klinge kurz zurück, dann steht sie rechts bereit zum Konter.
	"parry_hit": [
		[0.0, Vector3(-0.18, -0.19, -0.52), Vector3(0.0, 0.22, -1.4), 0.0],
		[0.05, Vector3(-0.14, -0.15, -0.42), Vector3(0.1, 0.28, -1.5), 0.0],
		[0.2, Vector3(0.3, -0.2, -0.58), Vector3(-0.35, -0.75, -0.3), 0.0],
		[1.25, Vector3(0.31, -0.21, -0.57), Vector3(-0.38, -0.8, -0.3), 0.0],
		[1.5] + SWORD_REST,
	],
	# Konter: gewaltiger Hieb quer durchs ganze Bild (Länge 0,5 s, Treffer bei 0,14 s).
	"counter": [
		[0.0, Vector3(0.32, -0.18, -0.54), Vector3(-0.6, -0.95, -0.1), 0.0],
		[0.06, Vector3(0.4, -0.16, -0.48), Vector3(-1.0, -1.45, 0.0), 0.0],
		[0.1, Vector3(0.26, -0.16, -0.68), Vector3(-1.12, -1.05, 0.0), 0.0],
		[0.14, Vector3(0.02, -0.16, -0.9), Vector3(-1.15, -0.1, 0.0), 0.0],
		[0.18, Vector3(-0.2, -0.16, -0.78), Vector3(-1.12, 0.85, 0.0), 0.0],
		[0.24, Vector3(-0.34, -0.18, -0.6), Vector3(-1.05, 1.4, 0.0), 0.0],
		[0.35, Vector3(-0.38, -0.22, -0.54), Vector3(-1.05, 1.6, 0.0), 0.1],
		[0.43, Vector3(-0.1, -0.76, -0.5), Vector3(-1.1, 0.9, 0.1), 0.0],
		[0.5] + SWORD_REST,
	],
	# Sprungschlag: hoch über den Kopf, bei der Landung (70 %) senkrecht nach unten.
	"leap": [
		[0.0, Vector3(0.14, -0.2, -0.6), Vector3(0.1, 0.1, -0.1), 0.0],
		[0.18, Vector3(0.07, -0.04, -0.56), Vector3(0.3, 0.05, -0.08), 0.0],
		[0.6, Vector3(0.05, 0.02, -0.54), Vector3(0.5, 0.03, -0.04), 0.0],
		[0.7, Vector3(0.02, -0.28, -0.78), Vector3(-1.75, 0.1, 0.0), 0.0],
		[0.86, Vector3(0.02, -0.34, -0.74), Vector3(-1.85, 0.1, 0.0), 0.0],
		[1.0] + SWORD_REST,
	],
}

const HAMMER := {
	"hammer_rest": [[0.0] + HAMMER_REST],
	# Von rechts oben auf den Boden vor den Füßen (Länge 0,85 s, Treffer bei 0,26 s).
	"hammer_smash": [
		[0.0, Vector3(0.26, -0.36, -0.6), Vector3(0.15, 0.2, -0.4), 0.0],
		[0.13, Vector3(0.28, -0.2, -0.56), Vector3(0.35, -0.1, -0.4), 0.0],
		[0.18, Vector3(0.27, -0.18, -0.56), Vector3(0.32, -0.1, -0.38), 0.0],
		[0.22, Vector3(0.24, -0.18, -0.64), Vector3(-0.7, 0.2, -0.15), 0.0],
		[0.26, Vector3(0.2, -0.3, -0.66), Vector3(-1.78, 0.5, 0.0), 0.0],
		[0.31, Vector3(0.2, -0.26, -0.64), Vector3(-1.68, 0.5, 0.0), 0.0],
		[0.46, Vector3(0.2, -0.31, -0.62), Vector3(-1.76, 0.52, 0.0), 0.0],
		[0.66, Vector3(0.22, -0.56, -0.6), Vector3(-0.9, 0.6, -0.2), 0.0],
		[0.85] + HAMMER_REST,
	],
	# Gespiegelt gedacht, aber auch von rechts nach links: weiter Bogen, der links vorne einschlägt.
	"hammer_smash2": [
		[0.0, Vector3(0.3, -0.36, -0.6), Vector3(0.0, -0.2, -0.6), 0.0],
		[0.14, Vector3(0.36, -0.22, -0.54), Vector3(-0.1, -0.7, -0.75), 0.0],
		[0.18, Vector3(0.35, -0.2, -0.54), Vector3(-0.15, -0.7, -0.7), 0.0],
		[0.22, Vector3(0.26, -0.18, -0.64), Vector3(-0.9, -0.2, -0.3), 0.0],
		[0.26, Vector3(0.14, -0.32, -0.68), Vector3(-1.8, 0.65, 0.0), 0.0],
		[0.31, Vector3(0.14, -0.28, -0.66), Vector3(-1.7, 0.68, 0.0), 0.0],
		[0.46, Vector3(0.14, -0.33, -0.64), Vector3(-1.78, 0.72, 0.0), 0.0],
		[0.66, Vector3(0.2, -0.58, -0.6), Vector3(-0.9, 0.7, -0.2), 0.0],
		[0.85] + HAMMER_REST,
	],
	# Dritter Schlag: mit beiden Händen ganz hinter den Kopf, dann reißt der Boden auf.
	"hammer_smash3": [
		[0.0, Vector3(0.18, -0.3, -0.6), Vector3(0.2, 0.1, -0.25), 0.0],
		[0.14, Vector3(0.12, -0.1, -0.54), Vector3(0.45, 0.05, -0.12), 0.0],
		[0.19, Vector3(0.11, -0.08, -0.54), Vector3(0.5, 0.05, -0.1), 0.0],
		[0.225, Vector3(0.11, -0.1, -0.66), Vector3(-0.7, 0.15, 0.0), 0.0],
		[0.26, Vector3(0.14, -0.32, -0.74), Vector3(-1.82, 0.32, 0.0), 0.0],
		[0.31, Vector3(0.14, -0.26, -0.7), Vector3(-1.7, 0.32, 0.0), 0.0],
		[0.52, Vector3(0.14, -0.32, -0.68), Vector3(-1.78, 0.34, 0.0), 0.0],
		[0.7, Vector3(0.2, -0.56, -0.6), Vector3(-0.9, 0.5, -0.2), 0.0],
		[0.85] + HAMMER_REST,
	],
	# Sprung, drei Teile: kurz in die Knie und den Hammer mit hochreißen …
	"hammer_leap_up": [
		[0.0] + HAMMER_REST,
		[0.07, Vector3(0.24, -0.62, -0.58), Vector3(-0.3, 0.5, -0.3), 0.0],
		[0.24, Vector3(0.12, -0.2, -0.56), Vector3(0.2, 0.15, -0.14), 0.0],
		[0.36, Vector3(0.2, -0.06, -0.52), Vector3(0.46, -0.1, -0.34), 0.0],
	],
	# … oben schweben, der Hammer steht weit über dem Kopf und zieht langsam nach hinten …
	"hammer_leap_hang": [
		[0.0, Vector3(0.2, -0.06, -0.52), Vector3(0.46, -0.1, -0.34), 0.0],
		[0.4, Vector3(0.26, 0.0, -0.5), Vector3(0.52, -0.16, -0.46), 0.0],
		[0.9, Vector3(0.28, 0.03, -0.48), Vector3(0.6, -0.18, -0.5), 0.0],
	],
	# … und alles nach unten. Einschlag bei 42 % der Länge.
	"hammer_leap_down": [
		[0.0, Vector3(0.28, 0.03, -0.48), Vector3(0.62, -0.18, -0.5), 0.0],
		[0.12, Vector3(0.1, -0.04, -0.54), Vector3(0.6, 0.05, -0.02), 0.0],
		[0.17, Vector3(0.1, -0.12, -0.68), Vector3(-0.8, 0.2, 0.0), 0.0],
		[0.21, Vector3(0.14, -0.32, -0.76), Vector3(-1.82, 0.32, 0.0), 0.0],
		[0.26, Vector3(0.14, -0.27, -0.72), Vector3(-1.7, 0.33, 0.0), 0.0],
		[0.38, Vector3(0.14, -0.34, -0.7), Vector3(-1.78, 0.34, 0.0), 0.0],
		[0.5] + HAMMER_REST,
	],
	"hammer_parry": [
		[0.0] + HAMMER_REST,
		[0.05, Vector3(-0.16, -0.22, -0.54), Vector3(0.0, 0.2, -1.35), 0.0],
		[0.25, Vector3(-0.16, -0.22, -0.54), Vector3(0.0, 0.2, -1.35), 0.0],
	],
	"hammer_parry_hit": [
		[0.0, Vector3(-0.16, -0.22, -0.54), Vector3(0.0, 0.2, -1.35), 0.0],
		[0.05, Vector3(-0.12, -0.18, -0.44), Vector3(0.1, 0.26, -1.45), 0.0],
		[0.22, Vector3(0.32, -0.24, -0.58), Vector3(-0.3, -0.7, -0.4), 0.0],
		[1.25, Vector3(0.33, -0.25, -0.57), Vector3(-0.33, -0.75, -0.4), 0.0],
		[1.5] + HAMMER_REST,
	],
	# Konter: der Hammer fegt waagerecht durch.
	"hammer_counter": [
		[0.0, Vector3(0.34, -0.22, -0.56), Vector3(-0.5, -0.9, -0.2), 0.0],
		[0.06, Vector3(0.4, -0.2, -0.5), Vector3(-1.1, -1.4, 0.0), HALF],
		[0.1, Vector3(0.26, -0.2, -0.68), Vector3(-1.25, -1.0, 0.0), HALF],
		[0.14, Vector3(0.04, -0.2, -0.86), Vector3(-1.28, -0.1, 0.0), HALF],
		[0.18, Vector3(-0.18, -0.2, -0.76), Vector3(-1.25, 0.85, 0.0), HALF],
		[0.24, Vector3(-0.32, -0.22, -0.6), Vector3(-1.15, 1.35, 0.0), HALF],
		[0.35, Vector3(-0.36, -0.28, -0.56), Vector3(-1.15, 1.5, 0.0), HALF],
		[0.43, Vector3(-0.1, -0.8, -0.52), Vector3(-1.1, 0.9, 0.1), 0.3],
		[0.5] + HAMMER_REST,
	],
	# Hammerwurf: weit hinter die Schulter, dann schleudern (losgelassen bei 40 %).
	"hammer_throw": [
		[0.0] + HAMMER_REST,
		[0.08, Vector3(0.33, -0.22, -0.5), Vector3(0.5, -0.25, -0.5), 0.0],
		[0.125, Vector3(0.34, -0.15, -0.46), Vector3(0.65, -0.3, -0.5), 0.0],
		[0.17, Vector3(0.14, -0.16, -0.86), Vector3(-1.4, 0.1, 0.0), 0.0],
		[0.24, Vector3(0.1, -0.24, -0.86), Vector3(-1.55, 0.14, 0.0), 0.0],
		[0.42, Vector3(0.25, -0.4, -0.68), Vector3(-1.25, 0.05, -0.1), 0.0],
	],
	"hammer_empty": [
		[0.0, Vector3(0.25, -0.4, -0.68), Vector3(-1.25, 0.05, -0.1), 0.0],
	],
	# Blitzsturm und Blitzschritt: Hammer in den Himmel recken und halten …
	"hammer_lift": [
		[0.0] + HAMMER_REST,
		[0.16, Vector3(0.14, -0.5, -0.6), Vector3(-0.35, 0.1, -0.1), 0.0],
		[0.36, Vector3(0.08, -0.12, -0.66), Vector3(0.0, 0.2, 0.0), 0.0],
		[1.0, Vector3(0.08, -0.09, -0.64), Vector3(0.08, 0.3, 0.0), 0.0],
	],
	# … und alles zu Boden schmettern.
	"hammer_skyfall": [
		[0.0, Vector3(0.09, -0.06, -0.56), Vector3(0.45, 0.08, 0.0), 0.0],
		[0.05, Vector3(0.1, -0.1, -0.68), Vector3(-0.8, 0.2, 0.0), 0.0],
		[0.1, Vector3(0.14, -0.32, -0.76), Vector3(-1.82, 0.32, 0.0), 0.0],
		[0.38, Vector3(0.14, -0.34, -0.72), Vector3(-1.78, 0.34, 0.0), 0.0],
		[0.6] + HAMMER_REST,
	],
}

const SHIELD_REST := [Vector3(-0.4, -0.4, -0.64), Vector3(0.12, 0.6, 0.08), 0.0]

const SHIELD := {
	# Der Schild nach einer gelungenen Parade: kurz zurückgedrückt, dann rechts bereit.
	"shield_parry_hit": [
		[0.0, Vector3(-0.3, -0.2, -0.6), Vector3(0.0, 0.42, 0.0), 0.0],
		[0.05, Vector3(-0.24, -0.14, -0.42), Vector3(0.1, 0.5, 0.05), 0.0],
		[0.22, Vector3(0.3, -0.24, -0.42), Vector3(-0.2, -0.5, 0.3), 0.0],
		[1.25, Vector3(0.31, -0.24, -0.41), Vector3(-0.2, -0.55, 0.3), 0.0],
		[1.5, Vector3(-0.4, -0.4, -0.64), Vector3(0.12, 0.6, 0.08), 0.0],
	],
	# Konter: Der Schildrand fegt von rechts nach links durch.
	"shield_counter": [
		[0.0, Vector3(0.34, -0.22, -0.42), Vector3(-0.4, -0.7, 0.3), 0.0],
		[0.06, Vector3(0.44, -0.2, -0.36), Vector3(-0.8, -1.1, 0.3), 0.0],
		[0.14, Vector3(0.02, -0.22, -0.95), Vector3(-0.7, 0.0, 0.15), 0.0],
		[0.2, Vector3(-0.34, -0.24, -0.68), Vector3(-0.6, 1.0, 0.0), 0.0],
		[0.34, Vector3(-0.42, -0.28, -0.55), Vector3(-0.3, 1.2, 0.0), 0.0],
		[0.5] + SHIELD_REST,
	],
	# Geisterlegion: Schild hoch über den Kopf und mit der Kante in den Sand (Einschlag bei 36 %).
	"shield_legion": [
		[0.0] + SHIELD_REST,
		[0.07, Vector3(-0.08, 0.04, -0.56), Vector3(0.45, 0.12, 0.0), 0.0],
		[0.11, Vector3(-0.04, 0.1, -0.54), Vector3(0.6, 0.06, 0.0), 0.0],
		[0.15, Vector3(0.0, -0.43, -0.72), Vector3(-0.4, 0.0, 0.0), 0.0],
		[0.19, Vector3(0.0, -0.37, -0.7), Vector3(-0.32, 0.0, 0.0), 0.0],
		[0.3, Vector3(0.0, -0.42, -0.7), Vector3(-0.36, 0.04, 0.0), 0.0],
		[0.42] + SHIELD_REST,
	],
	# Phalanx: zurücknehmen und mit beiden Händen nach vorne stoßen.
	"shield_phalanx": [
		[0.0] + SHIELD_REST,
		[0.09, Vector3(-0.14, -0.27, -0.42), Vector3(0.12, 0.3, 0.0), 0.0],
		[0.16, Vector3(-0.02, -0.22, -0.92), Vector3(0.0, 0.0, 0.0), 0.0],
		[0.21, Vector3(-0.02, -0.21, -0.86), Vector3(0.05, 0.02, 0.0), 0.0],
		[0.36, Vector3(-0.06, -0.25, -0.82), Vector3(0.05, 0.1, 0.0), 0.0],
		[0.5] + SHIELD_REST,
	],
	# Aegis: Der Schild geht über den Kopf, die Kuppel klappt auf.
	"shield_aegis": [
		[0.0] + SHIELD_REST,
		[0.07, Vector3(-0.14, -0.32, -0.5), Vector3(0.3, 0.3, 0.0), 0.0],
		[0.13, Vector3(-0.04, 0.12, -0.64), Vector3(1.05, 0.05, 0.0), 0.0],
		[0.29, Vector3(-0.04, 0.14, -0.62), Vector3(1.12, 0.05, 0.0), 0.0],
		[0.4] + SHIELD_REST,
	],
	# Schild-Surfen: Arme ausgebreitet, er hält das Gleichgewicht.
	"shield_surf": [
		[0.0, Vector3(0.0, -0.5, -0.6), Vector3(-1.0, 0.0, 0.0), 0.0],
		[0.25, Vector3(0.0, -0.4, -0.66), Vector3(-1.0, 0.0, 0.12), 0.0],
		[0.9, Vector3(0.03, -0.42, -0.66), Vector3(-1.0, 0.08, -0.14), 0.0],
		[1.6, Vector3(-0.03, -0.4, -0.66), Vector3(-1.0, -0.06, 0.13), 0.0],
		[2.3, Vector3(0.02, -0.42, -0.66), Vector3(-1.0, 0.07, -0.12), 0.0],
		[3.0, Vector3(0.0, -0.4, -0.66), Vector3(-1.0, 0.0, 0.1), 0.0],
	],
}


static func install(player: AnimationPlayer) -> void:
	var library := player.get_animation_library(&"")
	for table: Dictionary in [SWINGS, HAMMER, SHIELD]:
		for animation_name: String in table:
			var node := "Pivot/Sword"
			if animation_name.begins_with("hammer_"):
				node = "Pivot/Hammer"
			elif animation_name.begins_with("shield_"):
				node = ""
			if library.has_animation(animation_name):
				library.remove_animation(animation_name)
			library.add_animation(animation_name, _build(table[animation_name], node))
	# Weiche Kurven statt gerader Stücke, auch für die alten Haltungen aus viewmodel.tscn (Fabi
	# 2026-12-29: "Guck mal wirklich, dass du es noch smoother hinbekommst").
	for animation_name in library.get_animation_list():
		var animation := library.get_animation(animation_name)
		for track in animation.get_track_count():
			if animation.track_get_type(track) == Animation.TYPE_VALUE and animation.track_get_interpolation_type(track) == Animation.INTERPOLATION_LINEAR:
				animation.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)


static func _build(keys: Array, node: String) -> Animation:
	var animation := Animation.new()
	animation.length = maxf(0.05, keys[keys.size() - 1][0])
	var paths := ["Pivot:position", "Pivot:rotation"]
	if node != "":
		paths.append(node + ":rotation")
	for column in paths.size():
		var track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track, paths[column])
		animation.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		for key: Array in keys:
			var value: Vector3 = key[column + 1] if column < 2 else Vector3(0.0, key[3], 0.0)
			animation.track_insert_key(track, key[0], value)
	return animation
