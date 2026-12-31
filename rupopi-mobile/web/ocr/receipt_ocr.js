// Membaca struk di browser, dipakai `lib/src/lib/receipt_text_reader_web.dart`.
//
// Semuanya jalan di perangkat ini. Foto struknya tidak dikirim ke mana pun, dan
// mesin pembacanya diambil dari alamat Rupopi sendiri. Berkasnya sekitar 2 MB
// setelah dimampatkan, jadi baru diunduh saat struk pertama dipindai.
(function () {
  'use strict';

  var folder = new URL('.', document.currentScript.src).href;

  /** Batas sisi panjang foto yang diolah, supaya memori HP tetap aman. */
  var LONGEST_SIDE = 3200;

  /** Mesinnya dilepas setelah menganggur, karena memakai memori cukup banyak. */
  var IDLE_MS = 60000;

  var engine = null;
  var idleTimer = 0;
  var imageWorker = null;
  var imageJobs = {};
  var nextJob = 1;
  var openedUrl = null;

  function loadScript(src) {
    return new Promise(function (resolve, reject) {
      var script = document.createElement('script');
      script.src = src;
      script.onload = resolve;
      script.onerror = function () {
        script.remove();
        reject(new Error('Gagal mengunduh ' + src));
      };
      document.head.appendChild(script);
    });
  }

  /** iPhone sebelum iOS 16.4 belum mengenal instruksi SIMD. */
  function hasSimd() {
    return WebAssembly.validate(new Uint8Array([
      0, 97, 115, 109, 1, 0, 0, 0, 1, 5, 1, 96, 0, 1, 123, 3, 2, 1, 0, 10, 10, 1,
      8, 0, 65, 0, 253, 15, 253, 98, 11,
    ]));
  }

  function createWorker() {
    return new Promise(function (resolve, reject) {
      window.Tesseract.createWorker('ind', 1, {
        workerPath: folder + 'worker.min.js',
        workerBlobURL: false,
        corePath: folder + (hasSimd()
          ? 'tesseract-core-simd-lstm.wasm.js'
          : 'tesseract-core-lstm.wasm.js'),
        langPath: folder.replace(/\/$/, ''),
        logger: function () {},
        // Tanpa ini, data bahasa yang gagal diunduh membuatnya menunggu
        // selamanya: Tesseract hanya melapor ke sini, bukan lewat hasilnya.
        errorHandler: function (error) { reject(new Error(String(error))); },
      }).then(resolve, reject);
    });
  }

  async function startEngine() {
    if (!window.Tesseract) await loadScript(folder + 'tesseract.min.js');
    var worker = await createWorker();
    await worker.setParameters({
      // Seluruh kertas dianggap satu blok. Pilihan yang mencari kolom sendiri
      // membaca nama barangnya saja dan melewatkan harganya.
      tessedit_pageseg_mode: '6',
      preserve_interword_spaces: '1',
      user_defined_dpi: '200',
    });
    return worker;
  }

  function getEngine() {
    clearTimeout(idleTimer);
    if (!engine) {
      engine = startEngine();
      engine.catch(function () {
        engine = null;
      });
    }
    return engine;
  }

  function releaseLater() {
    clearTimeout(idleTimer);
    idleTimer = setTimeout(function () {
      var old = engine;
      engine = null;
      if (old) old.then(function (worker) { return worker.terminate(); });
      if (imageWorker) imageWorker.terminate();
      imageWorker = null;
      openedUrl = null;
    }, IDLE_MS);
  }

  function prepare(job, transfer) {
    if (!imageWorker) {
      imageWorker = new Worker(folder + 'image_worker.js');
      imageWorker.onmessage = function (event) {
        var waiting = imageJobs[event.data.id];
        delete imageJobs[event.data.id];
        if (!waiting) return;
        if (event.data.error) waiting.reject(new Error(event.data.error));
        else waiting.resolve(event.data);
      };
      imageWorker.onerror = function () {
        Object.keys(imageJobs).forEach(function (id) {
          imageJobs[id].reject(new Error('Fotonya tidak bisa diolah'));
        });
        imageJobs = {};
        imageWorker = null;
        openedUrl = null;
      };
    }
    return new Promise(function (resolve, reject) {
      job.id = nextJob++;
      imageJobs[job.id] = { resolve: resolve, reject: reject };
      imageWorker.postMessage(job, transfer || []);
    });
  }

  function loadImage(url) {
    return new Promise(function (resolve, reject) {
      var image = new Image();
      image.onload = function () { resolve(image); };
      image.onerror = function () { reject(new Error('Fotonya tidak bisa dibuka')); };
      image.src = url;
    });
  }

  async function photoPixels(url) {
    var image = await loadImage(url);
    var longest = Math.max(image.naturalWidth, image.naturalHeight);
    var scale = Math.min(1, LONGEST_SIDE / longest);
    var canvas = document.createElement('canvas');
    canvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
    canvas.height = Math.max(1, Math.round(image.naturalHeight * scale));
    var context = canvas.getContext('2d', { willReadFrequently: true });
    context.fillStyle = '#fff';
    context.fillRect(0, 0, canvas.width, canvas.height);
    context.drawImage(image, 0, 0, canvas.width, canvas.height);
    var data = context.getImageData(0, 0, canvas.width, canvas.height);
    // Safari baru melepas memorinya setelah kanvasnya dikecilkan.
    canvas.width = canvas.height = 0;
    return data;
  }

  /** Foto yang sudah dijernihkan, selebar `targetWidth` piksel. */
  async function clearPhoto(url, targetWidth) {
    var job = { targetWidth: targetWidth };
    var transfer = [];
    if (openedUrl !== url || !imageWorker) {
      var photo = await photoPixels(url);
      job.rgba = photo.data;
      job.width = photo.width;
      job.height = photo.height;
      transfer.push(photo.data.buffer);
    }
    var done = await prepare(job, transfer);
    openedUrl = url;
    var canvas = document.createElement('canvas');
    canvas.width = done.width;
    canvas.height = done.height;
    canvas.getContext('2d')
      .putImageData(new ImageData(done.rgba, done.width, done.height), 0, 0);
    return canvas;
  }

  /**
   * Satu baris dipecah di celah yang lebar, jadi nama barang dan harganya
   * menjadi dua potongan. `ReceiptLayout` menyusunnya lagi menjadi kolom.
   */
  function piecesOf(line) {
    var words = line.words.filter(function (word) {
      return word.text.trim() &&
        (word.confidence > 30 || /[A-Za-z0-9]/.test(word.text));
    });
    if (!words.length) return [];
    var base = line.baseline;
    var run = base.x1 - base.x0;
    var slope = run ? (base.y1 - base.y0) / run : 0;
    var heights = words.map(function (word) {
      return word.bbox.y1 - word.bbox.y0 -
        Math.abs(slope) * (word.bbox.x1 - word.bbox.x0);
    }).sort(function (a, b) { return a - b; });
    var height = Math.max(4, heights[Math.floor(heights.length / 2)]);

    var groups = [[words[0]]];
    for (var i = 1; i < words.length; i++) {
      var gap = words[i].bbox.x0 - words[i - 1].bbox.x1;
      if (gap > height * 1.6) groups.push([words[i]]);
      else groups[groups.length - 1].push(words[i]);
    }
    return groups.map(function (group) {
      var left = group[0].bbox.x0;
      var right = Math.max(left + 1, group[group.length - 1].bbox.x1);
      var at = function (x) { return base.y0 + (x - base.x0) * slope; };
      return {
        text: group.map(function (word) { return word.text; }).join(' '),
        corners: [
          [left, at(left) - height], [right, at(right) - height],
          [right, at(right)], [left, at(left)],
        ],
      };
    });
  }

  /**
   * Hasilnya JSON berisi daftar potongan teks beserta keempat sudutnya, searah
   * jarum jam dari kiri atas.
   */
  async function read(url, targetWidth) {
    clearTimeout(idleTimer);
    try {
      var ready = getEngine();
      var canvas = await clearPhoto(url, targetWidth);
      var worker = await ready;
      var result = await worker.recognize(canvas, {}, { text: false, blocks: true });
      var pieces = [];
      (result.data.blocks || []).forEach(function (block) {
        block.paragraphs.forEach(function (paragraph) {
          paragraph.lines.forEach(function (line) {
            pieces.push.apply(pieces, piecesOf(line));
          });
        });
      });
      return JSON.stringify(pieces);
    } finally {
      releaseLater();
    }
  }

  window.rupopiReceiptOcr = {
    read: read,
    /** Mulai mengunduh mesinnya lebih dulu, saat halaman pindai dibuka. */
    warmUp: function () {
      getEngine().then(releaseLater, function () {});
    },
  };
})();
