# StudentLab · Calendario: festività e periodi sui giorni

Solo app (`fe/`): backend invariato, nessuna migrazione, nessuna dipendenza nuova.
Vale per **ospite, studente e docente**.

## Prima e dopo

Prima: il calendario si apriva su «Prossimi» (un elenco); il calendario didattico UniCT 2026/27 era in un riquadro **a tendina** («Calendario didattico 2026/27» da aprire); le festività non c'erano; nel mese ogni giorno aveva solo dei pallini.

Ora:
- si apre sulla vista **Mese**, con il tasto **Oggi**;
- **festività** (Capodanno, Epifania, Sant'Agata per UniCT, Pasqua e Pasquetta calcolate ogni anno, 25 aprile, 1 maggio, 2 giugno, Ferragosto, Ognissanti, Immacolata, Natale, Santo Stefano) con **numero rosso, sfondo rosato e icona**; anche la domenica ha il numero rosso;
- **periodi** del calendario didattico (lezioni, pause, sessioni d'esame, appelli straordinari, scadenze) come **bande colorate** in fondo ai giorni, con lo sfondo del giorno leggermente colorato;
- **eventi** (appelli, eventi, chiusure del server) come pallini colorati;
- su tablet e computer ogni giorno mostra anche il **nome** della festività o del primo evento;
- **oggi** ha il bordo azzurro;
- toccando un giorno: festività, periodi in corso e poi gli eventi (che si aprono come prima);
- la **tendina** è sparita: il riquadro in alto mostra il **periodo in corso** (dal server o, se non c'è, dal calendario didattico).

## Flusso

1. `CalendarHomePage` carica eventi e periodi dal server come prima (`_load`).
2. `_monthEvents()` aggiunge i periodi del calendario didattico UniCT (`academicPeriodEvents()`, da `academic_year_2026_27.dart`) **senza doppioni**: se il server ha già un periodo con lo stesso titolo e lo stesso inizio, vale quello del server.
3. `holidaysOfMonth()` (in `calendar_overlays.dart`) calcola le festività del mese.
4. `_dayCell()` disegna il giorno: numero, nome (se c'è spazio), pallini, bande.
5. I periodi aggiunti dall'app non hanno id: si vedono ma non si aprono (`_open` li ignora).

## File

| File | Stato |
|---|---|
| `fe/lib/calendar/calendar_overlays.dart` | nuovo: festività (Pasqua con l'algoritmo gregoriano) e periodi come eventi |
| `fe/lib/calendar/calendar_home_page.dart` | si apre sul mese; nuovi `_monthGrid`, `_dayCell`, `_openCalendarDay`; via la tendina |

`academic_year_2026_27.dart` resta: è la fonte dei periodi. Quando i periodi saranno tutti nel database (Admin → Istituzione → Calendario accademico), quelli del server prendono il posto di questi da soli.

## Installazione

```bash
cd ~/FranzAmoroso1/projects/DMI-StudentLab
unzip -o ~/Downloads/studentlab_update_calendario.zip
bash studentlab_update_calendario/install_studentlab.sh --prova
bash studentlab_update_calendario/install_studentlab.sh
cd fe && flutter analyze lib/calendar 2>&1 | grep -E 'error •|warning •' || echo 'Nessun errore o avviso'
flutter run -d linux
```
Annulla: `bash studentlab_update_calendario/annulla_calendario.sh`

## Prove

1. Da ospite: Calendario → si apre su novembre 2026; il 1° novembre è rosso con «Ognissanti»; i giorni di lezione hanno la banda delle lezioni.
2. Dicembre: 8 rosso; dal 17 al 23 «Appelli straordinari»; dal 24 «Pausa invernale»; 25 e 26 rossi.
3. Marzo 2027: Pasqua il 28 rossa, Pasquetta il 29.
4. Tocca un giorno con appello: compaiono festività/periodi e la card dell'appello, che si apre.
5. Restringi la finestra: su telefono restano numero, pallini e bande; su computer anche i nomi.

## Prossimo passo

**Appelli in base alla carriera**: per lo studente, in evidenza gli appelli delle materie del suo percorso ancora da sostenere (serve il collegamento tra appelli e piano di studio, lato backend).

## Palette

Nessun colore nuovo: i toni del calendario (`calendarKinds`) e del tema scelto.

| Uso | Colore | Perché |
|---|---|---|
| Festività e domeniche | `SlTone.danger` (rosso del tema), sfondo al 12% | come nei calendari di carta: il rosso dice «non si lavora» |
| Lezioni | `SlTone.info` | lo stesso tono di «Lezioni» nella legenda |
| Sessione d'esami | `SlTone.warning` | periodo impegnativo |
| Appelli | `SlTone.danger` | scadenza da non perdere |
| Straordinari | `SlTone.cyan` | come prima |
| Pausa / chiusura | `SlTone.violet` | si distingue dalle festività |
| Evento | `SlTone.success` | come prima |
| Oggi, giorno scelto | `skyBlue` (bordo, sfondo al 18%) | l'accento delle scelte in tutta l'app |
