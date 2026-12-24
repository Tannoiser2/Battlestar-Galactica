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

## Materiali consultabili (repository privato)

Il menu e la partita permettono di consultare le scansioni fornite: copertina, otto pagine mappa, due schede e una tavola pedine. Le pagine sono risorse di riferimento, non la griglia giocabile. Le meccaniche e i modelli 3D di Orlo Nero rimangono invariati.

### Sfondo del tavolo 2D

Il selettore «2D: originale / mappa 1–8» mostra una pagina scansionata alla volta, ruotata e calibrata sulla griglia. La scansione è illustrativa e non rappresenta nuove celle bloccate o bersagli. La mappa procedurale rimane disponibile; zoom, pan, coordinate e regole sono invariati.

Le nuove opzioni «2D: settori A» e «2D: settori B» dispongono quattro pagine in settori indipendenti, calibrati, con corridoio centrale libero. Sono composizioni illustrative distinte, non ricostruzioni delle tavole originali; nessun elemento stampato modifica il terreno di gioco.
