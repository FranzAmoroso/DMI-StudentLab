# StudentLab · Fonti degli avvisi come dati

Backend + script orario + app. **Migrazione**: una tabella nuova (`notice_sources`) già riempita con le 11 fonti di oggi.
Si installa **dopo** Promozione a docente e Admin Panel per argomento.

## Prima e dopo

Prima, DMI e DSBGA erano scritti nel codice in **quattro punti**: le fonti in `routes/dmi_external_notice.py`, gli indirizzi in `services/dmi_notice_scraper.py`, i corsi ammessi nello scraper e i filtri nella pagina News dell'app (sigle, nomi dei corsi, siti consentiti). Per un nuovo dipartimento bisognava cambiare backend e app.

Ora le fonti sono **righe nel database**, gestite da **Admin Panel → Istituzione → Fonti degli avvisi**. Un nuovo corso = due righe (avvisi del corso, avvisi dei docenti), senza aggiornare niente.

## Flusso

1. **Admin → Fonti degli avvisi**: elenco raggruppato per ateneo › dipartimento › corso; **Aggiungi fonte** (tipo, ateneo, sigla e nome del dipartimento, codice e nome del corso, pagina elenco https); interruttore per attivare/disattivare. Una fonte non si cancella: disattivata, gli avvisi già importati restano.
2. **Script orario** (GitHub Actions, `BE/scripts/sync_dmi_notices.py`): chiede le fonti attive a `GET /institutional-notices/sources`, legge le pagine elenco e invia gli avvisi a `/institutional-notices/sync`. Se l'elenco non risponde usa le fonti di prima.
3. **Backend** (`/institutional-notices`): a ogni richiesta carica le fonti attive (`load_source_map`); se la tabella manca o è vuota usa quelle di prima (`DEFAULT_SOURCES`). L'importazione accetta solo avvisi che vengono dai siti delle fonti attive.
4. **App, pagina News**: dipartimenti e corsi dei filtri arrivano da `/institutional-notices/sources` (sigla → nome); il filtro degli avvisi usa dipartimento e corso decisi dal server. «Apri avviso originale» accetta solo https (il sito è già stato controllato all'importazione).

## Sicurezza

- Pagine elenco solo **https**, senza credenziali, porte, parametri o frammenti; sigla del dipartimento e codice del corso controllati (`DMI`, `L-31`, `LM-18`…).
- Solo admin e creator gestiscono le fonti (`get_admin_user`).
- L'importazione degli avvisi resta protetta dal token `STUDENTLAB_NOTICE_SYNC_TOKEN` e accetta solo i siti delle fonti attive.
- Lo scraper accetta solo indirizzi dello stesso sito della fonte; per le news di ateneo, per ora, solo `www.unict.it`.

## API

| Metodo | Percorso | Chi |
|---|---|---|
| GET | `/institutional-notices/sources` | pubblico: fonti attive con nomi e pagina elenco |
| GET | `/admin/notice-sources` | admin: tutte |
| POST | `/admin/notice-sources` | admin: nuova fonte |
| PATCH | `/admin/notice-sources/{id}` | admin: nomi, attiva/disattiva |

## File

| File | Stato |
|---|---|
| `BE/models/notice_source.py`, `BE/schemas/notice_source.py`, `BE/services/notice_sources.py`, `BE/routes/notice_sources.py` | nuovi |
| `BE/alembic/versions/b942notice_sources.py` | nuovo (`down_revision` = head attuale) |
| `BE/main.py` | registra le rotte |
| `BE/routes/dmi_external_notice.py` | fonti dal database, `/sources` più completo |
| `BE/services/dmi_notice_scraper.py` | `register_sources`, controllo degli indirizzi per fonti nuove |
| `BE/scripts/sync_dmi_notices.py` | chiede le fonti all'API |
| `fe/lib/services/notice_sources_api_service.dart`, `fe/lib/social/admin/admin_notice_sources_page.dart` | nuovi |
| `fe/lib/services/public_news_api_service.dart` | `getNoticeSources` |
| `fe/lib/social/news/institutional_news_page.dart` | filtri dalle fonti |
| `fe/lib/social/admin/admin_panel_page.dart` | voce attiva in Istituzione |

## Installazione

```bash
cd ~/FranzAmoroso1/projects/DMI-StudentLab
unzip -o ~/Downloads/studentlab_update_fonti.zip
bash studentlab_update_fonti/install_studentlab.sh --prova
bash studentlab_update_fonti/install_studentlab.sh
(cd BE && alembic upgrade head)
cd fe && flutter analyze lib/social lib/services 2>&1 | grep -E 'error •|warning •' || echo 'Nessun errore o avviso'
```
Poi commit e push (deploy del backend). Lo script orario usa le fonti nuove dal giro successivo; per provarlo subito: GitHub → Actions → «Sincronizza avvisi DMI» → Run workflow.

Annulla: `(cd BE && alembic downgrade -1)` se avevi migrato, poi `bash studentlab_update_fonti/annulla_fonti.sh`.

## Prove

1. Admin → Istituzione → Fonti degli avvisi: 11 fonti (UniCT, DMI con L-31/L-35/LM-18/LM-40, DSBGA con L-13).
2. News da studente: filtri dipartimento/corso come prima; gli avvisi di L-31 compaiono solo con L-31.
3. Disattiva «Avvisi dei docenti L-31» → nelle News, filtro L-31, quelli dei docenti non arrivano più dalle sincronizzazioni successive.
4. Aggiungi una fonte con `http://` → messaggio «deve iniziare con https://».
5. Esegui il workflow a mano: nel log «Fonti dal database: 11».

## Limiti

- Le news di ateneo si leggono solo da `www.unict.it`: per un altro ateneo serve adattare lo scraper alla struttura del suo sito.
- La struttura delle pagine dei corsi deve essere come quella dei siti UniCT (`/corsi/<codice>/avvisi`).
- Atenei, dipartimenti e corsi **delle materie** (catalogo) restano un lavoro a parte: qui sono solo le fonti delle news.

## Palette

Nessun colore nuovo: colori del tema scelto (`AppColors`).

| Uso | Colore | Perché |
|---|---|---|
| Fondo / barra | `darkElegance` / `brandNightBlue` | come tutte le pagine admin |
| Righe delle fonti | `eleganceMidnight`, bordo `skyBlue` al 10% | gli stessi riquadri del pannello |
| Icona fonte attiva | `skyBlue`; disattivata `white38` | si vede subito cosa è spento |
| Interruttore attivo | `availableGreen` | acceso = in uso |
| «Aggiungi fonte» | `skyBlue` | azione principale |
| Errori nel modulo | `adminCoral` | come gli altri errori |
