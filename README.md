# Battlestar Galactica

Versione digitale del gioco da tavolo **Battlestar Galactica, a Game of Starfighter Combat** (FASA, 1979),
con le regole originali: Viper coloniali contro Raider Cylon.

- **Giochi**: Duello tra caccia (un foglio di stelle), Attacco alla Base Stella, Difesa del Galactica,
  Campagna (tre fogli, due navi base, decolli, atterraggi, riparazioni).
- **Regole**: manovre segrete e movimento simultaneo (avanti, virate dolci e strette, turbo), carburante,
  arco di tiro su tre file, soglie con la base d'arma, distanza, turbo e bersagli multipli; la tabella dei danni
  con dado rosso e bianco, la ruota della scheda di gioco (fusoliera, motori, puntamento, rotta, abitacolo) con il
  danno che gira in senso orario; pilota ferito, svenuto, supporto vitale; i tre Cylon (pilota, mitragliere, riserva)
  disturbati, danneggiati, distrutti e sostituiti; restrizioni di sterzo, stabilizzatore, velocità bloccata, mezza
  velocità, turbo guasto; asteroidi (urti, schermo al tiro, siluri che li distruggono); torrette delle navi base
  (2 laser, gittata 8), incendi di tubi e baie, spegnimento, riparazioni, decolli e atterraggi; regole avanzate con
  tiri di abilità e piloti esperti.
- **Comandi**: stesso schermo, computer (recluta, veterano, asso), stanza online, telefoni con QR code.
- **Viste**: tavolo 2D con le mappe e le pedine originali (per la TV) e tavolo 3D con le miniature; replay continuo.
- **Salvataggi**: nel browser e su Firebase (`battlestar/salvataggi/<uid>`); stanze in `battlestar/rooms`
  (regola comune della ludoteca).

## Struttura
- `scripts/regole.gd` regole senza grafica, `ia.gd` computer, `regia.gd` tempo di animazioni e replay,
  `mondo.gd` 3D, `tavolo.gd` 2D, `scheda.gd` la scheda di gioco del pilota, `gioco.gd` partita, `menu.gd` menu e stanza.
- `assets/dati/navi_madri.json`: scafi, torrette, tubi e baie delle due navi base, letti sulle mappe stampate.
- `assets/mappe/foglio_*.webp`: i fogli stampati già registrati sul reticolo; `assets/pedine/`: le pedine originali.
- `web/` pagina dei telefoni (riceve da chi ospita i piani validi e i bersagli) e collegamento a Firebase.
- `tests/sim.gd` partite automatiche, `tests/foto.tscn` schermate, `tests/browser.mjs` TV + telefono + ospite.

## Pubblicazione
`Actions > Pubblica`, oppure un commit con `[pubblica]`: il pacchetto resta su GitHub e la ludoteca lo carica sulla versione privata.

## Materiale
Le scansioni originali (regolamento, mappe, pedine, schede Viper e Cylon) sono in `Ludoteca/Battlestar Galactica`
sul disco esterno. Il file `assets/mesh/galactica.glb` è troncato (mancano indici e texture): per ora il
Galactica nel 3D è il disegno della mappa stampata, con le torrette in rilievo.
