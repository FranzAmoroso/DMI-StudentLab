# StudentLab · Promozione a docente

Backend + app. **Migrazione**: una tabella nuova (`teacher_promotion_requests`), nessuna colonna cambiata.
Primo punto del piano (`claude/PIANO_PUBBLICAZIONE.md` → 1. Ruoli e carriera).

## Cosa vede l'utente

- **Profilo → Modifica → Disponibilità**, sotto «Tutoraggio UNICT»: **Diventa docente**.
- Si apre la pagina **Diventa docente**:
  1. **Aggiungi materia**: stesso selettore degli insegnamenti (ateneo → dipartimento → corso → anno → materia → edizione/canale), fino a 20 materie;
  2. **Email istituzionale** (facoltativa) e **nota per la verifica** (facoltativa);
  3. **Invia richiesta**.
- Finché la richiesta è in verifica resta **studente**, vede «Richiesta in verifica» e può **annullarla**. Nome, cognome, email e password restano bloccati durante la verifica (regola già presente in `verification_lock.py`).
- Se l'admin **approva**: il profilo diventa **docente verificato**, compare l'**Area docente** e le materie indicate sono già **insegnamenti verificati**.
- Se l'admin **rifiuta**: resta studente e vede il motivo; può inviare una nuova richiesta.

## Cosa vede l'admin

**Admin Panel → Promozioni a docente** (accanto a «Docenti»): filtri *In attesa / Approvate / Rifiutate / Tutte*; per ogni richiesta nome, email, data, materie con corso e anno, email istituzionale, nota; **Approva** (nota facoltativa) o **Rifiuta** (motivo obbligatorio).

## Regole (backend, `services/teacher_promotion.py`)

| Regola | Perché |
|---|---|
| Solo un account con ruolo `student` può chiederla | admin/creator/teacher non si «promuovono»: niente perdita di ruoli |
| Una sola richiesta in attesa per volta | niente doppioni nella coda |
| Non si può chiedere una materia che si sta studiando | per una materia si è docente o studente, mai entrambi |
| Un admin non può decidere la propria richiesta | separazione dei compiti |
| Approva = ruolo `teacher` + `teacher_verification_status=verified` + insegnamenti verificati, **in un'unica transazione** | o tutto o niente |
| Errori come frasi semplici | regola Play Store: niente codici o testi tecnici |

Il **tutor** resta com'è: è uno studente con il badge «Tutor UNICT verificato» (Profilo → Tutoraggio UNICT → Admin → Tutor UNICT) e compare nella lista dei tutor. Un tutor può comunque chiedere la promozione a docente.

## API

| Metodo | Percorso | Chi |
|---|---|---|
| GET | `/me/teacher_promotion` | utente: ultima richiesta (o `null`) |
| POST | `/me/teacher_promotion` | utente: `{subjects:[{subject_id, offering_id}], institutional_email, note}` |
| DELETE | `/me/teacher_promotion` | utente: annulla quella in attesa |
| GET | `/admin/teacher_promotions?status=pending\|approved\|rejected\|cancelled\|all` | admin |
| GET | `/admin/teacher_promotions/count` | admin (per la futura coda «Da fare») |
| PATCH | `/admin/teacher_promotions/{id}` | admin: `{status: approved\|rejected, note}` |

## File

| File | Stato |
|---|---|
| `BE/models/teacher_promotion_request.py` | nuovo |
| `BE/schemas/teacher_promotion.py` | nuovo |
| `BE/services/teacher_promotion.py` | nuovo |
| `BE/routes/teacher_promotion.py` | nuovo |
| `BE/alembic/versions/b941teacher_promotion.py` | nuovo, `down_revision` = la head attuale del tuo repository (letta dall'installatore) |
| `BE/main.py` | registra le rotte |
| `fe/lib/services/teacher_promotion_api_service.dart` | nuovo |
| `fe/lib/social/teacher/teacher_promotion_page.dart` | nuovo |
| `fe/lib/social/admin/admin_teacher_promotions_page.dart` | nuovo |
| `fe/lib/social/widgets/teacher_assignment_page.dart` | `selectOnly`: il selettore restituisce la materia senza salvarla |
| `fe/lib/social/widgets/edit_social_profile_page.dart` | voce «Diventa docente» |
| `fe/lib/social/admin/admin_panel_page.dart` | riquadro «Promozioni a docente» |

## Installazione

```bash
cd ~/FranzAmoroso1/projects/DMI-StudentLab
unzip -o ~/Downloads/studentlab_update_promozione.zip
bash studentlab_update_promozione/install_studentlab.sh --prova
bash studentlab_update_promozione/install_studentlab.sh
(cd BE && alembic upgrade head)
(cd fe && flutter analyze lib/social lib/services && flutter run -d linux)
```
Poi **deploy del backend su Vercel** (push), altrimenti l'app non trova le rotte nuove.

Annulla: prima `(cd BE && alembic downgrade -1)` se avevi già migrato, poi `bash studentlab_update_promozione/annulla_promozione.sh`.

## Prove

1. Con un account studente: Profilo → Modifica → Diventa docente → aggiungi due materie → Invia. Prova a cambiare il nome: deve essere bloccato.
2. Aggiungi una materia che stai già studiando → messaggio «per una materia si è docente o studente».
3. Admin → Promozioni a docente → Rifiuta senza motivo (deve chiederlo) → poi con motivo. Lo studente vede il motivo.
4. Nuova richiesta → Approva. Lo studente esce e rientra (o riapre l'app): profilo docente, Area docente visibile, materie tra gli insegnamenti verificati.
5. Con il tuo account admin prova ad approvare una tua richiesta: deve essere rifiutato.

## Palette

Nessun colore nuovo: colori del tema scelto (`AppColors`).

| Uso | Colore | Perché |
|---|---|---|
| Fondo pagina / barra | `darkElegance` / `brandNightBlue` + `pureWhite` | come le altre pagine del profilo e dell'admin |
| Riquadri | `eleganceMidnight`, bordo al 18% | gli stessi pannelli delle pagine admin |
| Icona docente, «Invia richiesta» | `teacherIndigo` | il colore già usato per il profilo docente |
| «In verifica» | `pendingAmber` | lo stesso delle altre verifiche in attesa |
| «Approva», stato approvata | `availableGreen` | conferma |
| «Rifiuta», «Annulla richiesta», errori | `adminCoral` | azioni che chiudono o negano |
| Materie, «Aggiungi materia» | `skyBlue` | azioni normali |
| Testi secondari | `white70` / `white54` | gerarchia del testo |
