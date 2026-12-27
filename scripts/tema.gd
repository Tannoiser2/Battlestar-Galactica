class_name Tema
extends RefCounted
## Colori, font e stili: plancia coloniale anni Settanta, oro dei Coloniali e rosso dell'occhio Cylon.
const FONDO := Color("05070c")
const PANN := Color(0.035, 0.05, 0.085, 0.95)
const PANN2 := Color("141c2b")
const LINEA := Color("33415a")
const TESTO := Color("e8ebf2")
const TENUE := Color("97a1b5")
const COLONIALI := Color("f0b443")
const CYLON := Color("ff4a3a")
const ROSSO := Color("ff5b4a")
const GIALLO := Color("ffd166")
const AZZURRO := Color("7cc8ff")
static var titolo: FontFile = load("res://assets/font/Titolo.ttf")
static var testo: FontFile = load("res://assets/font/Testo.ttf")
static var forte: FontFile = load("res://assets/font/TestoForte.ttf")

static func lato(l: String) -> Color:
	return COLONIALI if l == "L" else CYLON if l == "C" else TENUE

static func box(c: Color, bordo := LINEA, sp := 2, ang := 6, marg := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.border_color = bordo
	s.set_border_width_all(sp)
	s.set_corner_radius_all(ang)
	s.corner_detail = 4
	s.set_content_margin_all(marg)
	return s

static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = testo
	t.default_font_size = 22
	t.set_color("font_color", "Label", TESTO)
	for k in [["normal", PANN2, LINEA], ["hover", Color("1d2a40"), GIALLO], ["pressed", Color("4a3510"), COLONIALI], ["hover_pressed", Color("5a4214"), COLONIALI], ["disabled", Color("0b101a"), Color("1b2334")]]:
		t.set_stylebox(k[0], "Button", box(k[1], k[2], 2, 5, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", forte)
	t.set_font_size("font_size", "Button", 22)
	t.set_color("font_color", "Button", TESTO)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("4a5468"))
	t.set_stylebox("panel", "PanelContainer", box(PANN))
	t.set_stylebox("normal", "LineEdit", box(Color("0a0f18"), LINEA, 2, 5, 10))
	t.set_stylebox("focus", "LineEdit", box(Color("0a0f18"), GIALLO, 2, 5, 10))
	t.set_font_size("font_size", "LineEdit", 26)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_stylebox("normal", "OptionButton", box(PANN2, LINEA, 2, 5, 10))
	return t

static func et(s: String, dim := 22, col := TESTO, f: Font = null, larga := 0.0) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	if f:
		l.add_theme_font_override("font", f)
	if larga > 0:
		l.custom_minimum_size.x = larga
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func bott(s: String, f: Callable, minx := 0.0, miny := 52.0) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(minx, miny)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Suoni.suona("clic"); f.call())
	return b
