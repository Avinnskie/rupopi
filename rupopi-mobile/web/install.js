// Ajakan memasang Rupopi ke layar utama.
//
// Di Android, Chrome memberi kesempatan lewat `beforeinstallprompt`, jadi
// pemasangannya cukup sekali ketuk. iPhone tidak punya itu, jadi yang dibuka
// panduannya. Dipakai juga oleh menu "Pasang di HP" di Profil, lewat
// lib/src/lib/browser_page_web.dart.
(function () {
  'use strict';

  var LATER_KEY = 'rupopi_install_later';
  var LATER_MS = 7 * 24 * 60 * 60 * 1000;
  var SVG_NS = 'http://www.w3.org/2000/svg';

  var kind = 'unknown';
  var isInstalled = false;
  var showGuide = function () {};
  var nativePrompt = null;
  var hasStarted = false;
  var card = null;
  var timer = 0;

  function isPhone() {
    return kind === 'ios' || kind === 'android' || kind === 'mobile';
  }

  function saidLater() {
    try {
      return Date.now() - Number(localStorage.getItem(LATER_KEY) || 0) < LATER_MS;
    } catch (e) {
      return false;
    }
  }

  function rememberLater() {
    try {
      localStorage.setItem(LATER_KEY, String(Date.now()));
    } catch (e) {}
  }

  function hideCard() {
    clearTimeout(timer);
    if (card) card.remove();
    card = null;
  }

  function closeIcon() {
    var svg = document.createElementNS(SVG_NS, 'svg');
    svg.setAttribute('viewBox', '0 0 24 24');
    svg.setAttribute('fill', 'none');
    svg.setAttribute('stroke', 'currentColor');
    svg.setAttribute('stroke-width', '1.8');
    svg.setAttribute('stroke-linecap', 'round');
    svg.setAttribute('aria-hidden', 'true');
    var path = document.createElementNS(SVG_NS, 'path');
    path.setAttribute('d', 'M18 6 6 18M6 6l12 12');
    svg.appendChild(path);
    return svg;
  }

  async function open() {
    hideCard();
    if (!nativePrompt) {
      showGuide();
      return;
    }
    var prompt = nativePrompt;
    // Chrome hanya mengizinkan satu kali per kesempatan.
    nativePrompt = null;
    prompt.prompt();
    var choice = await prompt.userChoice;
    if (choice.outcome === 'accepted') isInstalled = true;
    else rememberLater();
  }

  function showCard() {
    if (card || isInstalled || saidLater()) return;
    card = document.createElement('section');
    card.id = 'ajakan-pasang';
    card.setAttribute('role', 'dialog');
    card.setAttribute('aria-label', 'Pasang Rupopi');

    var icon = document.createElement('img');
    icon.src = 'icons/Icon-192.png';
    icon.alt = '';

    var text = document.createElement('div');
    text.className = 'teks';
    var title = document.createElement('b');
    title.textContent = 'Pasang Rupopi';
    var detail = document.createElement('span');
    detail.className = 'uraian';
    detail.textContent = 'Buka layar penuh dari Layar Utama';
    text.append(title, detail);

    var action = document.createElement('button');
    action.type = 'button';
    action.className = 'pasang';
    action.textContent = kind === 'ios' ? 'Caranya' : 'Pasang';
    action.addEventListener('click', open);

    var closeBtn = document.createElement('button');
    closeBtn.type = 'button';
    closeBtn.className = 'tutup';
    closeBtn.setAttribute('aria-label', 'Tutup');
    closeBtn.appendChild(closeIcon());
    closeBtn.addEventListener('click', function () {
      rememberLater();
      hideCard();
    });

    card.append(icon, text, action, closeBtn);
    document.body.appendChild(card);
  }

  function offerIn(ms) {
    if (!hasStarted || !isPhone() || isInstalled || saidLater()) return;
    clearTimeout(timer);
    timer = setTimeout(showCard, ms);
  }

  window.addEventListener('beforeinstallprompt', function (event) {
    if (kind === 'desktop') return;
    event.preventDefault();
    nativePrompt = event;
    offerIn(1500);
  });
  window.addEventListener('appinstalled', function () {
    isInstalled = true;
    nativePrompt = null;
    hideCard();
  });
  window.addEventListener('flutter-first-frame', function () {
    hasStarted = true;
    if (nativePrompt) offerIn(3000);
    // Yang di iPhone baru saja memilih "Buka di browser saja", jadi diajak lagi
    // setelah sempat mencoba sebentar.
    else if (kind === 'ios') offerIn(12000);
  });

  window.rupopiInstall = {
    setup: function (options) {
      kind = options.kind;
      isInstalled = options.isInstalled;
      showGuide = options.showGuide;
    },
    canOffer: function () {
      return isPhone() && !isInstalled;
    },
    open: open,
  };
})();
