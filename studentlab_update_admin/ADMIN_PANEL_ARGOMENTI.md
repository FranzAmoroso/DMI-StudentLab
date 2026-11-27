# StudentLab · Admin Panel per argomento

Solo app (`fe/`): backend invariato, nessuna migrazione, nessuna dipendenza nuova.
**Si installa dopo la Promozione a docente** (usa la sua pagina e il suo servizio). Sostituisce il pacchetto v46, che non va installato.

## Prima e dopo

Prima: 33 riquadri in 4 sezioni per *tipo di azione*, 7 «DA COLLEGARE» che non facevano niente, voci doppie.
Dopo: **Da fare** in cima e **6 riquadri per argomento**. Ogni argomento raccoglie in un punto tutte le sue azioni; le pagine che fanno il lavoro sono quelle di prima.

### Da fare (coda unica, con il numero in attesa accanto a ogni voce)
| Gruppo | Voci |
|---|---|
| Verifiche e ruoli | Promozioni a docente · Docenti · Insegnamenti dei docenti · Studenti · Tutor UNICT · Voti · Percorsi accademici · Corsi da associare |
| Contenuti da approvare | Domande proposte e segnalate · Domande della community · Recensioni |
| Segnalazioni | Utenti · Gruppi · Contenuti dei gruppi · Bacheche e messaggi · News segnalate |

### Per argomento
| Riquadro | Dentro |
|---|---|
| **Esercizi** | Banca domande e assegnazioni (quiz e piani di ripasso) · Domande proposte e segnalate · Dizionario · *Risultati e analisi (in arrivo)* · *Simulazione esami (in arrivo; oggi dal riquadro in Home)* |
| **Materiale** | apre Materiali e Storage (struttura ateneo → dipartimento → corso → anno → materia, carica, proposte, richieste, spazio) |
| **Istituzione** | News: Pubblica · Gestisci (elenco di lavoro, non il feed degli studenti) · Segnalate · *Fonti degli avvisi (in arrivo)* — Calendario accademico · Domande della community — Corsi da associare · *Atenei, dipartimenti e corsi (in arrivo)* |
| **Account** | Utenti (abilita, disabilita, elimina) · *Crea account (in arrivo)* · *Email all'utente (in arrivo)* — Verifiche (promozioni, docenti, insegnamenti, studenti, tutor, voti, percorsi) — Recensioni |
| **Sicurezza** | come prima |
| **Developer & System** | come prima |

Le voci *in arrivo* si vedono attenuate con l'etichetta «In arrivo» e non si aprono: arriveranno con i prossimi pacchetti (Istituzione/News, Crea account, Email).

**Tolti** dal pannello: Assistenza remota ed Errori segnalati (si riprendono dopo la pubblicazione), i 7 «DA COLLEGARE», i doppioni.

## Store (Google Play / App Store)
Le app con contenuti degli utenti devono poter ricevere segnalazioni, moderare, bloccare e gestire gli account: segnalazioni, recensioni e domande sono tutte nella coda **Da fare**, gli account in **Account → Utenti**.

## Flusso
1. `AdminPanelPage` verifica l'accesso come prima.
2. Un riquadro apre `AdminHubPage` con i gruppi di voci; le voci con contatore chiamano le liste «in attesa» già esistenti (`getPendingTeachers`, `getPendingReviews`, …). Se una chiamata fallisce il numero semplicemente non compare.
3. Ogni voce passa da `_openProtectedPage`, che ricontrolla i permessi sul server prima di aprire la pagina. Al ritorno i contatori si ricaricano (anche tirando giù la pagina).

## File
| File | Stato |
|---|---|
| `fe/lib/social/admin/admin_hub_page.dart` | nuovo: sezione con gruppi, contatori, «In arrivo» |
| `fe/lib/social/admin/admin_news_manage_page.dart` | nuovo: Gestisci news (da v46) |
| `fe/lib/social/admin/admin_panel_page.dart` | modificato: sezioni, riquadri; via `_showPending`, `_openNewsEditor`, «DA COLLEGARE» e gli import non più usati |

## Installazione
```bash
cd ~/FranzAmoroso1/projects/DMI-StudentLab
unzip -o ~/Downloads/studentlab_update_admin.zip
bash studentlab_update_admin/install_studentlab.sh --prova
bash studentlab_update_admin/install_studentlab.sh
cd fe && flutter analyze lib/social/admin && flutter run -d linux
```
Annulla: `bash studentlab_update_admin/annulla_admin.sh`

## Palette
Nessun colore nuovo: colori del tema scelto (`AppColors`).

| Uso | Colore | Perché |
|---|---|---|
| Fondo / barra | `darkElegance` / `brandNightBlue` + `pureWhite` | come tutte le pagine admin |
| Riquadri e voci | `eleganceMidnight`, bordo `skyBlue` al 10% | gli stessi riquadri di prima |
| Icone | `skyBlue` | azioni normali |
| Numero in attesa | `pendingAmber` | lo stesso colore delle verifiche in attesa |
| «In arrivo» | `white54`, voce al 55% | si vede che esiste ma non è ancora attiva |
| Titoletti dei gruppi | `white54`, maiuscolo | separano senza pesare |
