class_name SkillBar
extends Control
## Deine Fähigkeiten (lila Karten) unten rechts, immer sichtbar (Fabi 2026-12-28: "Die Abilities, die wir
## freigeschaltet haben, sollen auch irgendwo sichtbar sein"). Pro Platz eine Zeile: Name, Stufe als
## Punkte, Bild. Leere Plätze sieht man als leere Kästchen. Löst eine Fähigkeit aus, blitzt ihr Bild kurz.
## Darüber in Gold die Fusionen (zwei Fähigkeiten, die zusammen etwas Neues ergeben). Sie kosten keinen Platz.

const SIZE := 40.0
const STEP := 47.0
const RIGHT := 24.0
const BOTTOM := 52.0
## Diese Ereignisse des Schwert-Knotens gehören zu einer Fähigkeit.
const EVENTS := {"crescent": ["sword_crescent"], "echo": ["sword_echo"], "tornado": ["tornado_slip", "tornado_prey"], "leap": ["hammer_gravity"], "smash": ["hammer_fissure"], "smash_heavy": ["hammer_fissure"], "storm_start": ["hammer_storm"], "crash": ["hammer_tremor", "hammer_thunderfall"], "phantoms": ["sword_phantoms"], "knives": ["knives"], "counter_hit": ["counter_art"], "throw": ["shield_ricochet", "shield_twin", "shield_burst"], "slam": ["shield_aftershock"], "dash": ["sword_bloodtrail", "shield_bulldozer", "shield_shockwave", "sword_whirl"]}

var _player: Player
var _flash := {} # id -> 1 (gerade ausgelöst) bis 0
var _new := {} # id -> so lange leuchtet der Name nach dem Nehmen noch (Sekunden)
var _bolts := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # ohne "offsets" bliebe die Größe 0 und man sähe nichts


func setup(player: Player) -> void:
	_player = player
	player.upgrades.picked.connect(func(id: String, _level: int) -> void: _new[id] = 3.0)
	player.sword.acted.connect(func(kind: String) -> void:
		for id: String in EVENTS.get(kind, []):
			flash(id))
	player.sword.parried.connect(func() -> void:
		flash("retribution")
		flash("shield_retaliation"))
	player.sword.arced.connect(func(_from: Vector3, _to: Vector3) -> void: flash("hammer_chain"))
	player.kill_powers.defied.connect(flash.bind("undying"))
	player.kill_powers.exploded.connect(func(_pos: Vector3, _radius: float) -> void:
		flash("corpse_blast")
		flash("fusion_plague"))


func flash(id: String) -> void:
	if _player.upgrades.has(id):
		_flash[id] = 1.0


## Für Tests: was gerade in den Plätzen steht ("" = leer).
func get_rows() -> Array[String]:
	var rows: Array[String] = []
	var skills := _player.upgrades.get_skills()
	for k in maxi(_player.upgrades.skill_slots(), skills.size()):
		rows.append(skills[k] if k < skills.size() else "")
	return rows


## Für Tests: die Fusionen darüber.
func get_fusions() -> PackedStringArray:
	return _player.upgrades.get_fusions()


func _process(delta: float) -> void:
	if _player == null:
		return
	if _player.kill_powers.bolts != _bolts:
		_bolts = _player.kill_powers.bolts
		flash("jupiter")
	for id: String in _flash:
		_flash[id] = maxf(0.0, _flash[id] - delta * 3.0)
	for id: String in _new:
		_new[id] = maxf(0.0, _new[id] - delta)
	queue_redraw()


func _draw() -> void:
	if _player == null:
		return
	var cards := _player.upgrades
	var purple := Balance.get_color("level_up.verhalten_color")
	var font := ThemeDB.fallback_font
	var rows := get_rows()
	var fusions := get_fusions()
	for id in fusions:
		rows.push_front(id)
	var gold := Balance.get_color("level_up.fusion_color")
	var top := size.y - BOTTOM - rows.size() * STEP
	for k in rows.size():
		var id := rows[k]
		var tint := gold if k < fusions.size() else purple
		var rect := Rect2(size.x - RIGHT - SIZE, top + k * STEP, SIZE, SIZE)
		if id.is_empty():
			draw_rect(rect, Color(0.05, 0.03, 0.05, 0.35))
			draw_rect(rect, Color(0.6, 0.55, 0.62, 0.35), false, 1.5)
			continue
		var glow: float = _flash.get(id, 0.0)
		var fresh := clampf(_new.get(id, 0.0), 0.0, 1.0)
		draw_rect(rect.grow(2.0), Color(0.04, 0.02, 0.05, 0.8))
		draw_rect(rect, tint.darkened(0.75).lerp(tint.darkened(0.25), glow))
		SkillIcons.draw_skill(self, id, rect.get_center(), SIZE * 0.44, tint.lightened(0.15 + 0.6 * glow))
		draw_rect(rect, tint.lerp(Color.WHITE, maxf(glow, fresh)), false, 2.0)
		var level := cards.level_of(id)
		var most := int(cards.get_card(id)["max_level"])
		for p in most:
			var at := Vector2(rect.position.x - 12.0 - (most - 1 - p) * 11.0, rect.end.y - 9.0)
			draw_circle(at, 4.0, Color(0.0, 0.0, 0.0, 0.8), true, -1.0, true)
			draw_circle(at, 2.9, tint.lightened(0.2) if p < level else Color(0.4, 0.38, 0.42), true, -1.0, true)
		var title := cards.get_title(id)
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var pos := Vector2(rect.position.x - 8.0 - width, rect.position.y + 17.0)
		draw_string_outline(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0.0, 0.0, 0.0, 0.9))
		draw_string(font, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.93, 0.9, 0.95).lerp(tint.lightened(0.3), maxf(fresh, glow)))
