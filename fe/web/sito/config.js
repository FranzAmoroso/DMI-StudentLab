// Indirizzi del sito di StudentLab: si cambiano SOLO qui.
// Server che riceve i moduli «Contattaci» e «Segnala un contenuto».
window.STUDENTLAB_API = 'https://dmi-student-lab.vercel.app';

window.STUDENTLAB_DOWNLOADS = {
  // Badge ufficiale di Google Play (scaricato da https://play.google.com/intl/it/badges/).
  playBadge: '/sito/google-play-badge.png',

  // Negozi ufficiali. null = «In arrivo». Il link messo nell'Admin Panel («Aggiornamenti dell'app»)
  // vale anche qui: quando inserisci lì il link di Google Play, il sito lo usa da solo.
  stores: {
    android: { url: null /* 'https://play.google.com/store/apps/details?id=net.studentlab.app' */ },
    ios:     { url: null }
  },

  // File scaricabili dal sito. Compaiono solo se il file c'è davvero.
  //   minOs: versione minima del sistema · arch: processori supportati (arm64, arm, x64, x86)
  builds: {
    // L'APK universale (va su tutti i processori). Lo carica pubblica_sito.sh --apk, che scrive anche
    // /download/apk.json con versione, peso, impronta SHA-256 e Android minimo.
    android: { url: '/download/StudentLab.apk', info: '/download/apk.json', minOs: 7, arch: ['arm64', 'arm', 'x64', 'x86'], ext: '.apk' },
    windows: { url: null, minOs: 10, arch: ['x64'], ext: '.exe' },
    macos:   { url: null, minOs: 11, arch: ['arm64', 'x64'], ext: '.dmg' },
    linux:   { url: null, arch: ['x64'], ext: '.tar.gz' }
  }
};
