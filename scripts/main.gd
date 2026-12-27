extends Node
## Avvio: il mondo 3D resta sotto, l'interfaccia sopra. Sullo sfondo del menu vola una battaglia del computer.
var rete := Rete.new()
var mondo := Mondo.new()
var radice := Control.new()
var gioco: Gioco
var menu: Menu
var vetrina: Regia
var robot := false   # solo prove: ?robot=1 fa giocare da sola la parte di chi è allo schermo

func _ready() -> void:
	add_child(rete)
	add_child(mondo)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(radice)
	radice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radice.theme = Tema.tema()
	mostra_menu()
	var p := rete.parametri()
	robot = p.has("robot")
	if p.has("entra"):
		rete.entra(str(p["entra"]).to_upper(), str(p.get("nome", "Ospite")))
	if p.has("stanza"):
		menu.stanza = true
		rete.avvia()

func mostra_menu() -> void:
	if gioco:
		gioco.queue_free()
		gioco = null
	mondo.visible = true
	menu = Menu.new()
	menu.main = self
	radice.add_child(menu)
	var R := Regole.new()
	R.nuova({"modo": "attacco", "bersaglio": "C", "asteroidi": 12, "seme": 5, "navi": [{"lato": "L", "classe": "viper1"}, {"lato": "L", "classe": "viper2"}, {"lato": "L", "classe": "viper3"}, {"lato": "L", "classe": "viper2"}, {"lato": "C", "classe": "raider1"}, {"lato": "C", "classe": "raider2"}, {"lato": "C", "classe": "raider3"}]})
	vetrina = Regia.new()
	add_child(vetrina)
	vetrina.imposta(R)
	mondo.prepara(vetrina)
	mondo.incl = 26
	mondo.dist = 38

func avvia(S: Dictionary, opz := {}) -> void:
	if menu:
		menu.queue_free()
		menu = null
	if gioco:
		gioco.queue_free()
	gioco = Gioco.new()
	radice.add_child(gioco)
	gioco.robot = robot
	gioco.uscita.connect(func(): rete.chiudi(); mostra_menu(), CONNECT_DEFERRED)
	gioco.avvia(mondo, rete, S, opz)
	if vetrina:
		vetrina.queue_free()
		vetrina = null

func _process(d: float) -> void:
	if menu:
		mondo.giro += d * 1.5
