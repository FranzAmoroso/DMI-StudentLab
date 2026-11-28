// Indirizzi dei download di StudentLab: si cambiano SOLO qui.
// null = il pulsante mostra «In arrivo».
window.STUDENTLAB_DOWNLOADS = {
  // Badge ufficiale di Google Play: scaricalo da https://play.google.com/intl/it/badges/ , salvalo come
  // fe/web/sito/google-play-badge.png e togli il commento qui sotto. Finché è null si vede il badge di testo nero.
  playBadge: null /* '/sito/google-play-badge.png' */,
  android: { name: 'Android · telefono e tablet', hint: 'Scaricala da Google Play: si installa e si aggiorna da sola.',
             cta: 'Apri Google Play', label: 'Google Play',
             url: null /* 'https://play.google.com/store/apps/details?id=net.studentlab.app' */ },
  ios:     { name: 'iPhone e iPad', hint: 'La versione per iPhone e iPad arriverà dopo quella Android.',
             cta: 'Apri l’App Store', label: 'App Store', url: null },
  windows: { name: 'Windows 10 e 11', hint: 'Programma di installazione: doppio clic e segui i passaggi.',
             cta: 'Scarica per Windows', label: 'Disponibile · .exe', url: null },
  macos:   { name: 'macOS', hint: 'Apri il file .dmg e trascina StudentLab in Applicazioni.',
             cta: 'Scarica per macOS', label: 'Disponibile · .dmg', url: null },
  linux:   { name: 'Linux', hint: 'Archivio con lo script di installazione: niente sudo, icona nel menu e sulla Scrivania.',
             cta: 'Scarica per Linux', label: 'Disponibile · .tar.gz', url: null }
};
