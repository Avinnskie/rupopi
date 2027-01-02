// Kamera langsung di browser untuk Scan Struk PWA, dipakai
// `lib/src/lib/web_camera_bridge_web.dart`.
//
// Membuka kamera belakang utama lewat getUserMedia dan mengambil foto secara
// lokal (blob:) tanpa mengirim gambar ke server mana pun.
(function () {
  'use strict';

  var stream = null;
  var videoTrack = null;
  var video = null;
  var supportsTorch = false;
  var isUserFacing = false;

  function classifyError(error) {
    var name = (error && error.name ? String(error.name) : '').toLowerCase();
    var message = (error && error.message ? String(error.message) : '').toLowerCase();
    if (
      name === 'notallowederror' ||
      name === 'permissiondeniederror' ||
      name === 'securityerror' ||
      message.indexOf('permission') !== -1 ||
      message.indexOf('denied') !== -1
    ) {
      return 'permissionDenied';
    }
    return 'unavailable';
  }

  function stopTracks() {
    if (videoTrack && supportsTorch) {
      try {
        videoTrack.applyConstraints({ advanced: [{ torch: false }] }).catch(function () {});
      } catch (_) {}
    }
    if (stream) {
      try {
        stream.getTracks().forEach(function (track) {
          track.stop();
        });
      } catch (_) {}
    }
    if (video) {
      try {
        video.pause();
        video.srcObject = null;
      } catch (_) {}
      if (video.parentNode) {
        video.parentNode.removeChild(video);
      }
    }
    stream = null;
    videoTrack = null;
    video = null;
    supportsTorch = false;
    isUserFacing = false;
  }

  async function requestRearStream() {
    var attempts = [
      {
        audio: false,
        video: {
          facingMode: { ideal: 'environment' },
          width: { ideal: 2560 },
          height: { ideal: 1440 },
        },
      },
      {
        audio: false,
        video: { facingMode: 'environment' },
      },
      {
        audio: false,
        video: true,
      },
    ];

    var lastError = null;
    for (var i = 0; i < attempts.length; i++) {
      try {
        return await navigator.mediaDevices.getUserMedia(attempts[i]);
      } catch (error) {
        lastError = error;
        if (classifyError(error) === 'permissionDenied') {
          throw error;
        }
      }
    }
    throw lastError || new Error('Camera unavailable');
  }

  function waitMetadata(el) {
    return new Promise(function (resolve) {
      if (el.readyState >= 1 && el.videoWidth > 0) {
        resolve();
        return;
      }
      var done = false;
      var finish = function () {
        if (done) return;
        done = true;
        clearTimeout(timer);
        el.removeEventListener('loadedmetadata', finish);
        el.removeEventListener('canplay', finish);
        resolve();
      };
      var timer = setTimeout(finish, 3500);
      el.addEventListener('loadedmetadata', finish);
      el.addEventListener('canplay', finish);
    });
  }

  async function open() {
    stopTracks();
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      return JSON.stringify({ status: 'unavailable', supportsTorch: false });
    }

    try {
      stream = await requestRearStream();
    } catch (error) {
      stopTracks();
      return JSON.stringify({
        status: classifyError(error),
        supportsTorch: false,
      });
    }

    var tracks = stream.getVideoTracks();
    if (!tracks || !tracks.length) {
      stopTracks();
      return JSON.stringify({ status: 'unavailable', supportsTorch: false });
    }
    videoTrack = tracks[0];

    var settings = {};
    try {
      if (videoTrack.getSettings) settings = videoTrack.getSettings() || {};
    } catch (_) {}
    isUserFacing = settings.facingMode === 'user';

    var capabilities = {};
    try {
      if (videoTrack.getCapabilities) capabilities = videoTrack.getCapabilities() || {};
    } catch (_) {}
    supportsTorch = Boolean(capabilities && capabilities.torch);

    // Aktifkan fokus otomatis terus-menerus jika didukung kamera browser.
    if (
      capabilities &&
      Array.isArray(capabilities.focusMode) &&
      capabilities.focusMode.indexOf('continuous') !== -1 &&
      videoTrack.applyConstraints
    ) {
      try {
        videoTrack.applyConstraints({
          advanced: [{ focusMode: 'continuous' }],
        }).catch(function () {});
      } catch (_) {}
    }

    video = document.createElement('video');
    video.autoplay = true;
    video.muted = true;
    video.playsInline = true;
    video.controls = false;
    video.setAttribute('autoplay', '');
    video.setAttribute('muted', '');
    video.setAttribute('playsinline', '');
    video.setAttribute('webkit-playsinline', '');
    video.style.cssText =
      'width:100%;height:100%;object-fit:cover;display:block;background:#0C0F13;pointer-events:none;' +
      (isUserFacing ? 'transform:scaleX(-1);' : '');
    video.srcObject = stream;

    await waitMetadata(video);
    try {
      await video.play();
    } catch (_) {
      // Di sebagian browser, play() baru berhasil setelah elemen menempel di DOM (attach).
    }

    return JSON.stringify({
      status: 'ready',
      supportsTorch: supportsTorch,
    });
  }

  function attach(container) {
    if (!container) return;
    container.textContent = '';
    container.style.cssText =
      'width:100%;height:100%;overflow:hidden;background:#0C0F13;pointer-events:none;';
    if (!video) return;
    container.appendChild(video);
    try {
      var p = video.play();
      if (p && p.catch) p.catch(function () {});
    } catch (_) {}
  }

  function takePhotoWithTimeout(track, ms) {
    return new Promise(function (resolve, reject) {
      var settled = false;
      var timer = setTimeout(function () {
        if (settled) return;
        settled = true;
        reject(new Error('takePhoto timeout'));
      }, ms);
      try {
        var ic = new window.ImageCapture(track);
        ic.takePhoto().then(
          function (blob) {
            if (settled) return;
            settled = true;
            clearTimeout(timer);
            resolve(blob);
          },
          function (err) {
            if (settled) return;
            settled = true;
            clearTimeout(timer);
            reject(err);
          }
        );
      } catch (err) {
        if (!settled) {
          settled = true;
          clearTimeout(timer);
          reject(err);
        }
      }
    });
  }

  async function capture() {
    if (!stream || !video) return null;

    // Di Chrome Android, ImageCapture.takePhoto() memakai sensor foto penuh
    // sehingga huruf kecil pada struk jauh lebih tajam dibanding frame video.
    if (
      typeof window.ImageCapture === 'function' &&
      videoTrack &&
      videoTrack.readyState === 'live'
    ) {
      try {
        var photoBlob = await takePhotoWithTimeout(videoTrack, 2500);
        if (photoBlob && photoBlob.size > 1024) {
          return URL.createObjectURL(photoBlob);
        }
      } catch (_) {
        // Lanjut ke tangkapan kanvas video di bawah.
      }
    }

    var width = video.videoWidth || 0;
    var height = video.videoHeight || 0;
    if (width <= 0 || height <= 0) {
      await waitMetadata(video);
      width = video.videoWidth || 0;
      height = video.videoHeight || 0;
    }
    if (width <= 0 || height <= 0) return null;

    var canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    var ctx = canvas.getContext('2d');
    if (!ctx) return null;
    ctx.drawImage(video, 0, 0, width, height);

    var blob = await new Promise(function (resolve) {
      canvas.toBlob(resolve, 'image/jpeg', 0.92);
    });
    // Safari baru melepas memori kanvas setelah ukurannya dinolkan.
    canvas.width = canvas.height = 0;
    if (!blob) return null;
    return URL.createObjectURL(blob);
  }

  async function setTorch(enabled) {
    if (!videoTrack || !supportsTorch || !videoTrack.applyConstraints) {
      return false;
    }
    try {
      await videoTrack.applyConstraints({
        advanced: [{ torch: Boolean(enabled) }],
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  window.addEventListener('pagehide', stopTracks);

  window.rupopiCamera = {
    open: open,
    attach: attach,
    capture: capture,
    setTorch: setTorch,
    stop: stopTracks,
  };
})();
