# Note di progetto · da controllare

## File da verificare prima di decidere se eliminarli
- [ ] `StudentLabLogoTile.java` (cartella principale): cercare dove è usato (`grep -r StudentLabLogoTile BE fe`)
- [ ] `test/test.py` (cartella principale): test vecchio o ancora usato?
- [ ] `fe/setup_web_storage.sh`: serve ancora per la versione web?
- [ ] `docker-compose_example.yml`: doppione di `docker-compose.yml`?
- [ ] `BE/register_test.json`: può contenere credenziali di prova, non deve finire su git
- [ ] `dev/`: tenere solo gli script ancora usati
  - `pubblica_studentlab.sh`, `verifica_studentlab.sh`, `prepara_zip_per_claude.sh` (aggiornare le esclusioni con `'*.env*'`)
  - `configura_mega.py`, `configura_trasferimenti.py`, `scrape_dmi.py`, `avvisi_dmi.json`
  - `login_rate_limit_security_test.py`, `annulla_v27.sh` (vecchia versione)
  - `dev/BE/`: `auth_diagnostic.py`, `test_smtp_config.py`, `migrate_demo_passwords.py`,
    `estrazione_termini.py`, `genera_dizionario_da_pdf_v2.py`, `scripts/`

## Sicurezza
- [ ] Rigenerare i segreti finiti nello zip del 26/11/2026: password database (Neon), `SECRET_KEY`,
      `EMAIL_VERIFICATION_SECRET`, `CRON_SECRET`, `StudentLab_DRIVE_CRON_SECRET`, `BLOB_READ_WRITE_TOKEN`,
      Drive client secret e refresh token, `SMTP_PASSWORD`, `HOSTINGER_MAIL_API_TOKEN`, token e password MEGA
      (`STUDENTLAB_MEGA_ENCRYPTION_KEY`: chiedere prima di cambiarla)
- [ ] Se `dev/BE/diagnostic_logs` era su git, i dati restano nella storia: valutare la pulizia della storia

## Ordine di lavoro
1. Pulizia di file e cartelle inutili
2. Coerenza del design (pulsante e menu account uguali in tutte le pagine, anche da ospite)
3. Modulo «Simulazione esami» collegato alla scheda della Home (solo per l'account del proprietario)
4. Eliminazione dei moduli ripetuti nell'Admin Panel
5. «Condividi → StudentLab» (v36/v37)
6. Più account sullo stesso dispositivo
7. Google Play: id `net.studentlab.app`, firma release, permesso INTERNET, Android 16 (API 36), test chiuso

## Da controllare: manifest Android (icone dei temi)
- Lanciare: grep -n 'android:icon=' fe/android/app/src/main/AndroidManifest.xml
- Ogni alias deve avere la sua icona: launcher_icon_notte, _ardesia, _terra, … _laguna, _set_rosso, _set_blu, _set_verde.
- Se più alias hanno lo stesso @mipmap/launcher_icon, flutter_launcher_icons li ha sovrascritti: mandare l'output a Claude.
- Motivo: durante la v42 l'alias Laguna non era come atteso.

## StudentLab sul desktop Linux (dopo git clone o pull)
Una volta sola, le librerie:
  sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev libsecret-1-dev libjsoncpp-dev libsqlite3-dev
  (serve anche un portachiavi attivo, GNOME Keyring, per l'accesso salvato)

Compila e installa (ogni volta che aggiorni il codice):
  cd fe && flutter pub get && flutter build linux --release
  rm -rf ~/.local/share/studentlab && cp -r build/linux/x64/release/bundle ~/.local/share/studentlab
  cp assets/icons/app_icon.png ~/.local/share/studentlab/icon.png

Collegamento nel menu e sulla Scrivania (una volta sola):
  cat > ~/.local/share/applications/net.studentlab.app.desktop <<DESK
  [Desktop Entry]
  Type=Application
  Name=StudentLab
  Comment=Studia con StudentLab
  Exec=$HOME/.local/share/studentlab/StudentLab
  Icon=$HOME/.local/share/studentlab/icon.png
  StartupWMClass=net.studentlab.app
  Categories=Education;
  Terminal=false
  DESK
  update-desktop-database ~/.local/share/applications
  D="$(xdg-user-dir DESKTOP)"; cp ~/.local/share/applications/net.studentlab.app.desktop "$D/"
  chmod +x "$D/net.studentlab.app.desktop"; gio set "$D/net.studentlab.app.desktop" metadata::trusted true

Riferimenti:
- nome dell'eseguibile: StudentLab (BINARY_NAME in fe/linux/CMakeLists.txt)
- id: net.studentlab.app (APPLICATION_ID): collega la finestra all'icona nel dock
- per cambiare icona: fe/tool/cambia_icona.sh rosso|blu|verde|default
- se l'icona non si aggiorna: esci e rientra nella sessione, oppure tasto destro sull'icona → Consenti avvio
