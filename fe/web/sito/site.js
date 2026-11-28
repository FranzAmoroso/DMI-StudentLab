(function () {
  // Schede che compaiono entrando nello schermo.
  var cards = document.querySelectorAll('.card');
  if (!('IntersectionObserver' in window)) { cards.forEach(function (c) { c.classList.add('in'); }); }
  else {
    var io = new IntersectionObserver(function (es) {
      es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); } });
    }, { threshold: 0.15 });
    cards.forEach(function (c) { io.observe(c); });
  }

  // Scintille dorate.
  var box = document.querySelector('.sparks');
  if (box && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
    for (var i = 0; i < 24; i++) {
      var s = document.createElement('i');
      s.style.left = (Math.random() * 100) + '%';
      s.style.top = (55 + Math.random() * 45) + '%';
      s.style.animationDelay = (-Math.random() * 7) + 's';
      s.style.animationDuration = (5 + Math.random() * 5) + 's';
      var k = 0.5 + Math.random();
      s.style.width = s.style.height = (4 * k) + 'px';
      box.appendChild(s);
    }
  }

  // Frecce delle schermate.
  var strip = document.querySelector('.strip');
  document.querySelectorAll('[data-scroll]').forEach(function (b) {
    b.addEventListener('click', function () {
      if (strip) strip.scrollBy({ left: Number(b.getAttribute('data-scroll')) * 260, behavior: 'smooth' });
    });
  });

  // Mostra solo le immagini del dispositivo da cui si apre la pagina.
  (function () {
    var ua = navigator.userAgent || '';
    var touchMac = (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    var device = 'pc';
    if (/iPhone|iPod/i.test(ua) || (/Android/i.test(ua) && /Mobile/i.test(ua))) device = 'tel';
    else if (/iPad|Tablet/i.test(ua) || /Android/i.test(ua) || touchMac) device = 'tab';
    else if (window.innerWidth < 600) device = 'tel';
    document.querySelectorAll('.panel[data-device]').forEach(function (p) {
      p.hidden = p.getAttribute('data-device') !== device;
    });
  })();

  // Presentazioni a dissolvenza: cambiano da sole ogni 4,5 s (solo il pannello visibile).
  var still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  document.querySelectorAll('.show').forEach(function (show) {
    var imgs = show.querySelectorAll('.frames img');
    var dots = show.querySelectorAll('.dots button');
    var i = 0;
    function go(n) {
      i = (n + imgs.length) % imgs.length;
      imgs.forEach(function (im, k) { im.classList.toggle('on', k === i); });
      dots.forEach(function (d, k) { d.classList.toggle('on', k === i); });
    }
    dots.forEach(function (d, k) { d.addEventListener('click', function () { go(k); }); });
    if (!still && imgs.length > 1) {
      setInterval(function () { if (show.offsetParent !== null && !document.hidden) go(i + 1); }, 4500);
    }
  });

  // Consenso cookie, come negli altri siti: Accetta tutti / Rifiuta / Personalizza.
  // La scelta resta in questo browser e si richiede dopo 6 mesi o se cambia la versione.
  // Gli script facoltativi (oggi nessuno) devono partire solo se window.studentlabConsent.allows('stats'|'ext').
  var KEY = 'studentlab.consenso', VERSION = 1, MAX_AGE = 1000 * 60 * 60 * 24 * 182;
  var banner = document.getElementById('consent'), prefs = document.getElementById('prefs');
  function read() {
    try { var c = JSON.parse(localStorage.getItem(KEY) || 'null');
      if (c && c.v === VERSION && Date.now() - c.at < MAX_AGE) return c; } catch (e) {}
    return null;
  }
  function save(stats, ext) {
    var c = { v: VERSION, at: Date.now(), necessary: true, stats: !!stats, ext: !!ext };
    try { localStorage.setItem(KEY, JSON.stringify(c)); } catch (e) {}
    if (banner) banner.hidden = true;
    if (prefs) prefs.hidden = true;
    document.dispatchEvent(new CustomEvent('studentlab:consent', { detail: c }));
    return c;
  }
  window.studentlabConsent = {
    get: read,
    allows: function (k) { var c = read(); return !!(c && c[k]); },
    open: function () {
      var c = read() || {};
      var s = document.getElementById('c-stats'), x = document.getElementById('c-ext');
      if (s) s.checked = !!c.stats; if (x) x.checked = !!c.ext;
      if (prefs) prefs.hidden = false;
    }
  };
  document.querySelectorAll('[data-consent]').forEach(function (b) {
    b.addEventListener('click', function () {
      var a = b.getAttribute('data-consent');
      if (a === 'accept') save(true, true);
      else if (a === 'reject') save(false, false);
      else if (a === 'custom') window.studentlabConsent.open();
      else if (a === 'save') save(document.getElementById('c-stats').checked, document.getElementById('c-ext').checked);
    });
  });
  document.querySelectorAll('[data-open-consent]').forEach(function (a) {
    a.addEventListener('click', function (ev) { ev.preventDefault(); window.studentlabConsent.open(); });
  });
  if (prefs) prefs.addEventListener('click', function (ev) { if (ev.target === prefs) prefs.hidden = true; });
  document.addEventListener('keydown', function (ev) { if (ev.key === 'Escape' && prefs && !prefs.hidden) prefs.hidden = true; });
  if (location.hash === '#preferenze-cookie') window.studentlabConsent.open();
  else if (banner && !read()) banner.hidden = false;

  // Moduli «Contattaci» e «Segnala un contenuto»: arrivano per email a StudentLab.
  document.querySelectorAll('form[data-contact]').forEach(function (form) {
    var started = Date.now();
    var status = form.querySelector('.status');
    var btn = form.querySelector('button[type=submit]');
    var msg = form.querySelector('textarea');
    var count = form.querySelector('.count');
    if (msg && count) msg.addEventListener('input', function () { count.textContent = msg.value.length + ' / 4000'; });
    var params = new URLSearchParams(location.search);
    var preset = params.get('link');
    if (preset && form.elements.link) form.elements.link.value = preset.slice(0, 500);
    var topic = params.get('argomento');
    if (topic && form.elements.subject) {
      Array.prototype.forEach.call(form.elements.subject.options, function (o) {
        if (o.text.toLowerCase().indexOf(topic.toLowerCase()) === 0) form.elements.subject.value = o.value;
      });
    }
    form.addEventListener('submit', function (ev) {
      ev.preventDefault();
      if (!form.reportValidity()) return;
      var f = form.elements;
      var data = {
        kind: form.getAttribute('data-contact'),
        name: f.name.value, email: f.email.value,
        subject: f.subject ? f.subject.value : '', reason: f.reason ? f.reason.value : '',
        link: f.link ? f.link.value.trim() : '', message: f.message.value,
        consent: f.consent.checked, website: f.website.value, elapsed_ms: Date.now() - started
      };
      btn.disabled = true; status.className = 'status'; status.textContent = 'Invio in corso…';
      // Il server scarta come automatici gli invii fatti in meno di 3 secondi: chi compila
      // molto in fretta (o con il riempimento automatico) aspetta solo un attimo in più.
      var wait = Math.max(0, 3200 - (Date.now() - started));
      setTimeout(function () { send(data); }, wait);
    });
    function send(data) {
      data.elapsed_ms = Date.now() - started;
      fetch((window.STUDENTLAB_API || '') + '/site/contact', {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data)
      }).then(function (r) {
        return r.json().catch(function () { return {}; }).then(function (j) { return { ok: r.ok, j: j }; });
      }).then(function (res) {
        if (res.ok) {
          form.reset(); if (count) count.textContent = '0 / 4000';
          status.className = 'status ok';
          status.textContent = data.kind === 'segnalazione'
            ? 'Grazie: la segnalazione è arrivata. La controlliamo e, se serve, ti scriviamo.'
            : 'Grazie: il messaggio è arrivato. Ti rispondiamo all’email che hai indicato.';
        } else {
          status.className = 'status err';
          status.textContent = (res.j && typeof res.j.detail === 'string') ? res.j.detail
            : 'Non siamo riusciti a inviare il messaggio. Riprova o scrivi a studentlabdmi@gmail.com.';
        }
      }).catch(function () {
        status.className = 'status err';
        status.textContent = 'Connessione non riuscita. Riprova o scrivi a studentlabdmi@gmail.com.';
      }).then(function () { btn.disabled = false; });
    }
  });

  // Badge Google Play: se c'è l'immagine ufficiale la usa, altrimenti resta il badge di testo.
  var cfg = window.STUDENTLAB_DOWNLOADS || {};
  document.querySelectorAll('.gp').forEach(function (a) {
    var url = cfg.android && cfg.android.url;
    if (url) { a.setAttribute('href', url); a.removeAttribute('aria-disabled'); var s = a.querySelector('.soon'); if (s) s.remove(); }
    var src = cfg.playBadge;
    if (!src) return;
    var img = new Image();
    img.onload = function () {
      img.alt = 'Disponibile su Google Play';
      a.textContent = '';
      a.appendChild(img);
      a.classList.add('has-img');
      if (!url) { var t = document.createElement('span'); t.className = 'soon'; t.textContent = 'In arrivo'; a.appendChild(t); }
    };
    img.src = src;
  });

  // Pagina di download: riconosce il dispositivo.
  var rec = document.getElementById('rec');
  if (!rec) return;
  function detect() {
    var ua = navigator.userAgent || '';
    var p = (navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || '';
    if (/android/i.test(ua)) return 'android';
    if (/iPhone|iPad|iPod/i.test(ua) || (p === 'MacIntel' && navigator.maxTouchPoints > 1)) return 'ios';
    if (/Win/i.test(p) || /Windows/i.test(ua)) return 'windows';
    if (/Mac/i.test(p) || /Mac OS X/i.test(ua)) return 'macos';
    if (/Linux|X11|CrOS/i.test(p + ' ' + ua)) return 'linux';
    return 'android';
  }
  var which = detect();
  var apkEl = document.querySelector('.pl[data-os="apk"]');
  if (apkEl && cfg.apk && cfg.apk.url && window.fetch) {
    var apkUrl = cfg.apk.url; cfg.apk.url = null;
    fetch(apkUrl, { method: 'HEAD' }).then(function (r) {
      var type = (r.headers.get('content-type') || '');
      if (r.ok && type.indexOf('text/html') === -1) {
        cfg.apk.url = apkUrl;
        apkEl.setAttribute('href', apkUrl);
        var t = apkEl.querySelector('.tag'); if (t) { t.textContent = cfg.apk.label; t.classList.add('ok'); }
      }
    }).catch(function () {});
  }
  document.querySelectorAll('.pl[data-os]').forEach(function (el) {
    var os = el.getAttribute('data-os');
    var c = cfg[os] || {};
    var tag = el.querySelector('.tag');
    if (c.url) { el.setAttribute('href', c.url); if (tag) { tag.textContent = c.label || 'Disponibile'; tag.classList.add('ok'); } }
    else { el.removeAttribute('href'); if (tag) tag.textContent = 'In arrivo'; }
    if (os === which) el.classList.add('rec');
  });
  var item = cfg[which] || {};
  rec.querySelector('[data-name]').textContent = item.name || '';
  rec.querySelector('[data-hint]').textContent = item.hint || '';
  var icon = document.querySelector('.pl[data-os="' + which + '"] svg');
  if (icon) rec.querySelector('[data-icon]').replaceWith(icon.cloneNode(true));
  var act = rec.querySelector('.act');
  if (which === 'android') {
    var store = document.querySelector('.store');
    var gp = store && store.querySelector('.gp');
    if (gp) { act.replaceWith(gp); store.hidden = true; }
  } else if (item.url) {
    act.setAttribute('href', item.url);
    act.querySelector('span').textContent = item.cta;
  } else {
    act.removeAttribute('href');
    act.setAttribute('aria-disabled', 'true');
    act.querySelector('span').textContent = 'In arrivo';
  }
})();
