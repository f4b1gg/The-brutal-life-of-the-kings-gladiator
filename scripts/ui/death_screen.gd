extends CanvasLayer
## Todesbildschirm (KONZEPT §3 "Tod und Neustart"): HP = 0 → Bildschirm → Taste → neuer Run in unter 3 s.
## In M2 noch schlicht. In M7 kommen Welle, Todesursache, neue Narbe, Hass und der Knopf zur Narben-Ansicht dazu.

signal restart_requested

@onready var _title: Label = %Title
@onready var _hint: Label = %Hint

var _restart_delay_ms: float
var _opened_at := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_title.text = Texts.t("death_title")
	_hint.text = Texts.t("death_hint")
	_restart_delay_ms = Balance.get_float("death.restart_delay") * 1000.0


## title = eigene Überschrift (z. B. Gunst auf 0: "The crowd grew bored"), leer = "You died".
func open(title: String = "") -> void:
	_title.text = title if not title.is_empty() else Texts.t("death_title")
	visible = true
	_opened_at = Time.get_ticks_msec()
	get_tree().paused = true
	if not Settings.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var pressed := (event is InputEventKey and event.is_pressed() and not event.is_echo()) or (event is InputEventMouseButton and event.is_pressed())
	# Kurze Sperre, damit ein Klick, der noch vom Kämpfen kommt, nicht sofort neu startet.
	if pressed and Time.get_ticks_msec() - _opened_at >= _restart_delay_ms:
		get_viewport().set_input_as_handled()
		restart_requested.emit()
