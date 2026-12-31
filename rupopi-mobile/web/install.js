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

  function button(label, className, onClick) {
    var element = document.createElement('button');
    element.type = 'button';
    element.className = className;
    element.textContent = label;
    element.addEventListener('click', onClick);
    return element;
  }

  function showCard() {
    if (card || isInstalled || saidLater()) return;
    card = document.createElement('section');
    card.id = 'ajakan-pasang';
    card.setAttribute('aria-label', 'Pasang Rupopi');

    var icon = document.createElement('img');
    icon.src = 'icons/Icon-192.png';
    icon.alt = '';
    var text = document.createElement('div');
    var title = document.createElement('b');
    title.textContent = 'Pasang Rupopi di HP-mu';
    var detail = document.createElement('span');
    detail.textContent = 'Buka langsung dari ikonnya, layar penuh seperti aplikasi.';
    text.append(title, detail);
    var actions = document.createElement('div');
    actions.className = 'aksi';
    actions.append(
      button('Nanti', 'nanti', function () {
        rememberLater();
        hideCard();
      }),
      button(kind === 'ios' ? 'Lihat caranya' : 'Pasang', 'pasang', open)
    );
    card.append(icon, text, actions);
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
    // setelah sempat mencoba.
    else if (kind === 'ios') offerIn(40000);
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
