class_name Tema
extends RefCounted
## Colori, font e stili: strumenti da cantiere spaziale, angoli tagliati, arancio Lega e giada Coro.
const FONDO := Color("071013")
const PANN := Color(0.045, 0.095, 0.11, 0.94)
const PANN2 := Color("15282e")
const LINEA := Color("2f4c56")
const TESTO := Color("e2eae6")
const TENUE := Color("8fa5a8")
const LEGA := Color("ee7d28")
const CORO := Color("4fd6b4")
const ROSSO := Color("e5503f")
const GIALLO := Color("f2c14e")
static var titolo: FontFile = load("res://assets/font/Titolo.ttf")
static var testo: FontFile = load("res://assets/font/Testo.ttf")
static var forte: FontFile = load("res://assets/font/TestoForte.ttf")

static func lato(l: String) -> Color:
	return LEGA if l == "L" else CORO if l == "C" else TENUE

static func box(c: Color, bordo := LINEA, sp := 2, ang := 12, marg := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.border_color = bordo
	s.set_border_width_all(sp)
	s.set_corner_radius_all(ang)
	s.corner_detail = 1
	s.set_content_margin_all(marg)
	return s

static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = testo
	t.default_font_size = 22
	t.set_color("font_color", "Label", TESTO)
	for k in [["normal", PANN2, LINEA], ["hover", Color("1f3942"), GIALLO], ["pressed", Color("5a3110"), LEGA], ["hover_pressed", Color("6b3b13"), LEGA], ["disabled", Color("0c171b"), Color("1b2d33")]]:
		t.set_stylebox(k[0], "Button", box(k[1], k[2], 2, 9, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", forte)
	t.set_font_size("font_size", "Button", 22)
	t.set_color("font_color", "Button", TESTO)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("4e6368"))
	t.set_stylebox("panel", "PanelContainer", box(PANN))
	t.set_stylebox("normal", "LineEdit", box(Color("0a1518"), LINEA, 2, 8, 10))
	t.set_stylebox("focus", "LineEdit", box(Color("0a1518"), GIALLO, 2, 8, 10))
	t.set_font_size("font_size", "LineEdit", 26)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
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
