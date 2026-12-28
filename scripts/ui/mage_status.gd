extends Control
## Oben in der Mitte, unter dem Kill-Zähler: Was tun die Hofmagier gerade? (Experiment 2026-12-03,
## KONZEPT §12 #18). Nur sichtbar, solange Magier leben. So versteht man die Nahkampf-Regel:
##  - lila: "Mages are cursing you - fight up close!" (kein Nahkampf, Flüche kommen)
##  - blau: "Mages are empowering the crowd - kill them!" (Nahkampf, die Menge wird gesegnet)
## Zahlen in balance.json unter hud.spells, Farben unter look (bless_color, curse_color).

var _enemies: EnemyManager


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(enemies: EnemyManager) -> void:
	_enemies = enemies


## Für Tests: "" (keine Magier), "bless" oder "curse".
func get_mode() -> String:
	if _enemies == null or _enemies.get_count(EnemyManager.Type.MAGE) == 0:
		return ""
	return "bless" if _enemies.is_melee_engaged() else "curse"


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var mode := get_mode()
	if mode.is_empty():
		return
	var text := Texts.t("mages_" + mode)
	var font := ThemeDB.fallback_font
	var font_size := Balance.get_int("hud.spells.mode_font_size")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var pos := Vector2((size.x - width) * 0.5, _top() + font_size)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_int("hud.spells.text_outline_px"), Balance.get_color("hud.spells.text_outline_color"))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Balance.get_color("look.%s_color" % mode))


## Im Endkampf steht oben der Riese, dann rutscht der Hinweis unter dessen Leisten.
func _top() -> float:
	return Balance.get_float("hud.spells.mode_top_px" if _enemies.get_boss_index() < 0 else "hud.spells.mode_top_boss_px")
