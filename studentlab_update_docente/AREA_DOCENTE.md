# StudentLab · Area docente per sezioni

Solo app (`fe/`): backend invariato, nessuna migrazione, nessuna dipendenza nuova.
Stesse sezioni dell'Admin Panel, ristrette alle **materie verificate** del docente.

## Com'è adesso

| Sezione | Voci |
|---|---|
| **Da fare** | Richieste di materiale (materiale chiesto dagli studenti per le sue materie) |
| **Le mie materie** | una scheda per materia → strumenti della materia: banca domande, revisioni delle domande, esercizi, **quiz e ripassi da assegnare**, materiali, **risultati e statistiche** · **Aggiungi o richiedi una materia** (diventa sua quando l'admin la conferma) |
| **Materiale e comunicazioni** | Materiali e dispense (vanno **direttamente** nelle dispense degli studenti delle materie confermate, senza passare dall'admin) · Pubblica news · Dizionario delle mie materie |
| **In arrivo** | Gruppi · Colleghi (attenuati, non si aprono) |

Prima: due file quasi uguali (`teachear_area_page.dart`, usato, e `teacher_area_page.dart`, mai aperto), con «Richieste studenti» e «Dizionario» solo in quello inutilizzato; in fondo alla pagina una seconda copia dei materiali con la parte «Pubblicati nei gruppi».
Ora: **un solo file** con il nome giusto, tutte le funzioni che funzionano davvero, niente gruppi finché non saranno pronti.

## Flusso

1. Home o Social → Area docente → `TeacherAreaPage` chiede al server `canAccessTeacherArea()`; se non è un docente verificato mostra la pagina «accesso non consentito».
2. Carica le materie verificate (`getTeacherSubjects`).
3. Ogni voce, prima di aprirsi, **ricontrolla i permessi** sul server (`_verifyBeforeAction`); al ritorno la pagina si ricarica.
4. Una materia apre `TeacherSubjectToolsPage` con gli strumenti di quella materia.

## File

| File | Stato |
|---|---|
| `fe/lib/social/teacher/teacher_area_page.dart` | riscritto: unica Area docente |
| `fe/lib/social/teacher/teachear_area_page.dart` | tolto (copia in `backup/`) |
| `fe/lib/layers/home.dart`, `fe/lib/social/social_page.dart` | import al nome corretto |

Restano nel progetto, non più usati dall'Area docente: `lib/material/teacher/teacher_materials_section.dart` e `teacher_material_assignments_section.dart` (parte «Pubblicati nei gruppi»): si riprendono con i Gruppi. Annotali in `note.md`.

## Installazione

```bash
cd ~/FranzAmoroso1/projects/DMI-StudentLab
unzip -o ~/Downloads/studentlab_update_docente.zip
bash studentlab_update_docente/install_studentlab.sh --prova
bash studentlab_update_docente/install_studentlab.sh
cd fe && flutter analyze lib/social lib/layers 2>&1 | grep -E 'error •|warning •' || echo 'Nessun errore o avviso'
flutter run -d linux
```
Il comando di analisi mostra **solo errori e avvisi**, senza le righe «info» di stile.
Annulla: `bash studentlab_update_docente/annulla_docente.sh` (rimette anche il file `teachear_area_page.dart`).

## Prove

1. Con un docente verificato: Area docente → le quattro sezioni; Gruppi e Colleghi attenuati e non cliccabili.
2. Le mie materie → una materia → quiz, ripassi, risultati.
3. Aggiungi o richiedi una materia → nuova richiesta → compare in Admin → Da fare → Insegnamenti dei docenti.
4. Richieste di materiale e Dizionario si aprono.
5. Con uno studente: l'Area docente non si apre.

## Palette

Nessun colore nuovo: colori del tema scelto (`AppColors`).

| Uso | Colore | Perché |
|---|---|---|
| Fondo / barra | `darkElegance` / `brandNightBlue` | come prima |
| Riquadri | `eleganceMidnight`, bordo `teacherIndigo` al 15% | il colore del docente, come prima |
| Icone delle voci | `teacherIndigo` | identità dell'area docente |
| «In arrivo» | `white54`, riquadro al 55% | si vede che esiste ma non è attivo |
| «Docente verificato dal server» | `greenAccent` | conferma |
