# Orlo Nero

Gioco originale di combattimento spaziale su esagoni: si programma in segreto, si vola insieme, si spara insieme.
Fazioni, navi, regole, testi, suoni e grafica sono originali.

- **Modi**: Duello, Assalto, Difesa, Guerra dell'Orlo (due navi madri).
- **Comandi**: stesso schermo, computer (recluta, veterano, asso), stanza online, telefoni con QR code.
- **Viste**: tavolo 3D e tavolo 2D (per la TV); replay finale continuo.
- **Salvataggi**: nel browser e su Firebase (`orlonero/salvataggi/<uid>`); stanze in `orlonero/rooms` (regola comune della ludoteca).

## Struttura
- `scripts/regole.gd` regole senza grafica, `ia.gd` computer, `regia.gd` tempo di animazioni e replay, `mondo.gd` 3D, `tavolo.gd` 2D, `gioco.gd` partita, `menu.gd` menu e stanza.
- `web/` pagina dei telefoni e collegamento a Firebase.
- `tools/modella_navi.py` genera i modelli GLB; `tools/foto_pedine.tscn` le pedine 2D; `tools/controlla_glifi.py` controlla i font.
- `tests/sim.gd` partite automatiche, `tests/foto.tscn` schermate, `tests/browser.mjs` TV + telefono + ospite.

## Pubblicazione
`Actions > Pubblica`, oppure un commit con `[pubblica]`: il pacchetto resta su GitHub e la ludoteca lo carica sulla versione privata.

## Risorse visive fornite

La vista 2D usa due mappe complete fornite in WebP, calibrate e ruotate sul reticolo di Orlo Nero; il selettore alterna Cantiere/Guglia. Mappe, copertina e scansioni in `assets/scansioni` sono tavole originali, disegnate da `tools/tavole_originali.py`. Il reticolo operativo, i bersagli e le sagome logiche del motore non cambiano: il disegno stampato della nave non determina i blocchi di movimento. Le zone colorate indicano le celle operative delle madri. I modelli GLB forniti sono ottimizzati per il browser; la copertina viene mostrata durante il caricamento web e all'avvio Godot.
