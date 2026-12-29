class_name KitView
extends Control
## Das "Kit" einer Waffe (Fabi 2026-12-28: "Wir können das wirklich wie so ein Kit verkaufen, diese
## Waffen"): pro Fähigkeit eine Zeile mit Bild, Taste, Name und einem kurzen Satz. Q trägt das Schild
## ULTIMATE. Für die Waffenwahl. weapon = "" zeigt, was jede Waffe kann (Parade, Tornado, Rage),
## nebeneinander statt untereinander. Unter der Waffe steht noch, welche drei besonderen Angriffe (R) man
## beim ersten Level-up zur Wahl hat.

const ROW := 86.0
const ICON := 28.0
const SPECIALS := 92.0 # Höhe der Zeile mit den drei besonderen Angriffen
const SHARED: Array[String] = ["parry", "tornado", "rage"]
const OWN: Array[String] = ["lmb", "rmb", "ult"]

var weapon := "":
	set(value):
		weapon = value
		queue_redraw()
var color := Color.WHITE


func _init(id := "") -> void:
	weapon = id
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, ROW * OWN.size() + SPECIALS) if id != "" else Vector2(1190.0, ROW)


## Für Tests: [{"slot", "key", "name", "text"}] in der Reihenfolge auf der Karte.
func get_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for slot in (OWN if weapon != "" else SHARED):
		var id := "kit_%s_%s" % [weapon if weapon != "" else "all", slot]
		rows.append({"slot": slot, "key": key_of(slot), "name": Texts.t(id), "text": Texts.t(id + "_text")})
	return rows


static func key_of(slot: String) -> String:
	match slot:
		"lmb":
			return "LMB"
		"parry":
			return "SPACE"
	return AbilityBar.key_of(slot)


func _draw() -> void:
	var font := get_theme_default_font()
	var rows := get_rows()
	var across := weapon == ""
	var width := size.x / rows.size() if across else size.x
	for k in rows.size():
		var row := rows[k]
		var origin := Vector2(width * k, 0.0) if across else Vector2(0.0, ROW * k)
		var ult: bool = row["slot"] == "ult"
		var tint: Color = AbilityBar.COLORS.get(row["slot"], color) if across or ult else color
		if row["slot"] == "parry":
			tint = Color("#ffd36b")
		var box := Rect2(origin + Vector2(2.0, 8.0), Vector2(ICON, ICON) * 2.0)
		draw_rect(box, Color(0.05, 0.04, 0.06, 0.85))
		draw_rect(box, Color(tint, 0.9 if ult else 0.5), false, 2.0)
		SkillIcons.draw_ability(self, row["slot"], weapon, box.get_center(), ICON * 0.8, tint)
		var x := box.end.x + 12.0
		var key: String = row["key"]
		var key_width := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12.0
		var tag := Rect2(origin.x + x - origin.x, origin.y + 8.0, key_width, 21.0)
		draw_rect(tag, Color(1.0, 1.0, 1.0, 0.12))
		draw_rect(tag, Color(1.0, 1.0, 1.0, 0.45), false, 1.0)
		draw_string(font, tag.position + Vector2(6.0, 16.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		var name_x := tag.end.x + 9.0
		draw_string(font, Vector2(name_x, tag.position.y + 17.0), row["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, tint.lightened(0.25))
		if ult:
			var mark := Texts.t("kit_ultimate")
			var mark_width := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10.0
			var plate := Rect2(origin.x + width - mark_width, tag.position.y + 1.0, mark_width, 18.0)
			draw_rect(plate, tint)
			draw_string(font, plate.position + Vector2(5.0, 13.0), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.12, 0.08, 0.02))
		draw_multiline_string(font, Vector2(x, tag.end.y + 17.0), row["text"], HORIZONTAL_ALIGNMENT_LEFT, origin.x + width - x - 6.0, 15, 2, Color(0.86, 0.83, 0.78))
	if not across:
		_draw_specials(font, ROW * rows.size())


## "R – choose one": drei Bilder mit Namen.
func _draw_specials(font: Font, top: float) -> void:
	var tint: Color = AbilityBar.COLORS["special"]
	draw_line(Vector2(0.0, top + 2.0), Vector2(size.x, top + 2.0), Color(tint, 0.35), 1.0)
	var key := AbilityBar.key_of("special")
	var tag := Rect2(2.0, top + 9.0, font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12.0, 21.0)
	draw_rect(tag, Color(1.0, 1.0, 1.0, 0.12))
	draw_rect(tag, Color(1.0, 1.0, 1.0, 0.45), false, 1.0)
	draw_string(font, tag.position + Vector2(6.0, 16.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	draw_string(font, Vector2(tag.end.x + 9.0, tag.position.y + 16.0), Texts.t("kit_special_choose"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tint.lightened(0.2))
	var ids: Array = Signature.BY_WEAPON[weapon]
	for k in ids.size():
		var middle := size.x * (k + 0.5) / ids.size()
		SkillIcons.draw_skill(self, ids[k], Vector2(middle, top + 51.0), 17.0, tint)
		var title := Texts.t("card_" + ids[k])
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, Vector2(middle - width * 0.5, top + 86.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.9, 0.88, 0.84))
