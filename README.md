# Battlestar Galactica

Il gioco da tavolo *Battlestar Galactica* (FASA, 1979) giocato con le sue regole: si scrivono i movimenti in segreto, si vola insieme, si spara insieme.
Nomi, copertina, mappe, pedine e schede di volo vengono dalle scansioni in `assets/scansioni`.

- **Modi**: Duello, Assalto, Difesa, Guerra totale (due navi madri).
- **Comandi**: stesso schermo, computer (recluta, veterano, asso), stanza online, telefoni con QR code.
- **Viste**: tavolo 3D e tavolo 2D (per la TV); replay finale continuo.
- **Salvataggi**: nel browser e su Firebase (`orlonero/salvataggi/<uid>`); stanze in `orlonero/rooms` (regola comune della ludoteca).

## Struttura
- `scripts/regole.gd` regole senza grafica, `basi.gd` le due navi madri lette dalle mappe, `scheda.gd` la scheda di volo compilata, `ia.gd` computer, `regia.gd` tempo di animazioni e replay, `mondo.gd` 3D, `tavolo.gd` 2D, `gioco.gd` partita, `menu.gd` menu e stanza.
- `web/` pagina dei telefoni e collegamento a Firebase.
- `tools/modella_navi.py` genera i modelli GLB; `tools/foto_pedine.tscn` le pedine 2D; `tools/controlla_glifi.py` controlla i font.
- `tests/sim.gd` partite automatiche, `tests/foto.tscn` schermate, `tests/browser.mjs` TV + telefono + ospite.

## Pubblicazione
`Actions > Pubblica`, oppure un commit con `[pubblica]`: il pacchetto resta su GitHub e la ludoteca lo carica sulla versione privata.

## Regole: scelte dove il regolamento non basta
- Asteroidi: il testo dice sia +1 sia −1 al tiro; qui è +1 (più difficile).
- Siluri: vale la tabella (gittata 7 per MK II, 10 per MK III), non il passo che dice 8.
- Torrette a distanza 6: il «1» stampato è un refuso, qui è 10.
- Seconda fiamma temporanea nella stessa baia: diventa permanente la seconda.
- Posizioni di torrette, tubi e baie: lette a occhio dalle mappe (`scripts/basi.gd`).
- I disturbi e i blocchi durano un turno (regole base).

Non ci sono ancora: abilità di pilotaggio e mira, caccia familiare, campagna fra più partite, radio.
Le torrette sparano sempre da sole (nessun giocatore le comanda).

## Risorse visive fornite
La vista 2D mette la mappa stampata sul foglio di ciascuna nave madre; le due immagini sono registrate sugli esagoni del motore.
Il tasto **Scheda** mostra il foglio di volo scansionato, con danni, carburante, sistemi, equipaggio e movimenti segnati sopra.
Le pedine sono ritagli delle immagini fornite. `assets/mesh/galactica.glb` è il modello fornito, alleggerito per il web (da 17 MB a 2 MB, 33 mila triangoli). In 3D le navi madri occupano le stesse caselle della mappa 2D: la base stellare Cylon è il disco della sua mappa stampata, con lo spessore.
