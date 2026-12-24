class_name Scansioni
extends ColorRect
## Consultazione delle pagine originali fornite dall'utente, separate dal motore di gioco.
const PAGINE := [
	["Copertina", "copertina"],
	["Mappa 1 / 8", "mappa_01"], ["Mappa 2 / 8", "mappa_02"],
	["Mappa 3 / 8", "mappa_03"], ["Mappa 4 / 8", "mappa_04"],
	["Mappa 5 / 8", "mappa_05"], ["Mappa 6 / 8", "mappa_06"],
	["Mappa 7 / 8", "mappa_07"], ["Mappa 8 / 8", "mappa_08"],
	["Scheda Viper / Cylon 1", "scheda_01"], ["Scheda Viper / Cylon 2", "scheda_02"],
	["Tavola pedine", "pedine"]
]
var pagina := 0
var immagine: TextureRect
var intestazione: Label
var precedente: Button
var successiva: Button

static func apri(genitore: Control, indice := 0) -> void:
	var v := Scansioni.new()
	v.pagina = clampi(indice, 0, PAGINE.size() - 1)
	genitore.add_child(v)

func _ready() -> void:
	color = Color("10181e")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var m := MarginContainer.new()
	add_child(m)
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for lato in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lato, 24)
	var v := VBoxContainer.new()
	m.add_child(v)
	v.add_theme_constant_override("separation", 13)
	var barra := HBoxContainer.new()
	v.add_child(barra)
	intestazione = Tema.et("", 32, Tema.TESTO, Tema.titolo)
	intestazione.size_flags_horizontal = SIZE_EXPAND_FILL
	barra.add_child(intestazione)
	barra.add_child(Tema.bott("Copertina", func(): _vai(0), 145, 52))
	barra.add_child(Tema.bott("Mappe", func(): _vai(1), 115, 52))
	barra.add_child(Tema.bott("Schede", func(): _vai(9), 115, 52))
	barra.add_child(Tema.bott("Pedine", func(): _vai(11), 115, 52))
	barra.add_child(Tema.bott("Chiudi", queue_free, 115, 52))
	immagine = TextureRect.new()
	immagine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	immagine.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	immagine.size_flags_vertical = SIZE_EXPAND_FILL
	immagine.mouse_filter = MOUSE_FILTER_STOP
	v.add_child(immagine)
	var basso := HBoxContainer.new()
	basso.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(basso)
	precedente = Tema.bott("Precedente", func(): _vai(pagina - 1), 180, 52)
	basso.add_child(precedente)
	var nota := Tema.et("Scansioni di riferimento — la partita usa il motore originale del progetto.", 20, Tema.TENUE)
	basso.add_child(nota)
	successiva = Tema.bott("Successiva", func(): _vai(pagina + 1), 180, 52)
	basso.add_child(successiva)
	_vai(pagina)

func _vai(indice: int) -> void:
	pagina = clampi(indice, 0, PAGINE.size() - 1)
	intestazione.text = "%s   •   %d/%d" % [PAGINE[pagina][0], pagina + 1, PAGINE.size()]
	immagine.texture = load("res://assets/scansioni/%s.jpg" % PAGINE[pagina][1])
	precedente.disabled = pagina == 0
	successiva.disabled = pagina == PAGINE.size() - 1
