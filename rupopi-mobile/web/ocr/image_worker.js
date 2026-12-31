// Menjernihkan foto struk sebelum dibaca. Jalan di worker supaya layarnya
// tidak macet.
//
// Pemotongan dan penjernihannya sama dengan `ReceiptBitmap` di
// lib/src/lib/receipt_bitmap.dart, yang dipakai aplikasi Android dan iPhone.
// Kalau salah satunya diubah, ubah juga yang lain. Pelurusannya hanya ada di
// sini, karena pembaca teks di browser tidak tahan foto yang miring.
'use strict';

function resized(image, newWidth, newHeight) {
  const { pixels, width, height } = image;
  const result = new Uint8Array(newWidth * newHeight);
  const stepX = width / newWidth;
  const stepY = height / newHeight;
  if (stepX > 1 && stepY > 1) {
    // Mengecilkan dengan rata-rata bidang supaya garis tipis tidak hilang.
    for (let y = 0; y < newHeight; y++) {
      const y0 = Math.floor(y * stepY);
      const y1 = Math.max(y0 + 1, Math.min(height, Math.ceil((y + 1) * stepY)));
      for (let x = 0; x < newWidth; x++) {
        const x0 = Math.floor(x * stepX);
        const x1 = Math.max(x0 + 1, Math.min(width, Math.ceil((x + 1) * stepX)));
        let sum = 0;
        for (let sy = y0; sy < y1; sy++) {
          const row = sy * width;
          for (let sx = x0; sx < x1; sx++) sum += pixels[row + sx];
        }
        result[y * newWidth + x] = sum / ((y1 - y0) * (x1 - x0));
      }
    }
    return { pixels: result, width: newWidth, height: newHeight };
  }
  for (let y = 0; y < newHeight; y++) {
    const sy = Math.min(Math.max((y + 0.5) * stepY - 0.5, 0), height - 1);
    const y0 = Math.floor(sy);
    const y1 = Math.min(y0 + 1, height - 1);
    const fy = sy - y0;
    for (let x = 0; x < newWidth; x++) {
      const sx = Math.min(Math.max((x + 0.5) * stepX - 0.5, 0), width - 1);
      const x0 = Math.floor(sx);
      const x1 = Math.min(x0 + 1, width - 1);
      const fx = sx - x0;
      const top = pixels[y0 * width + x0] * (1 - fx) + pixels[y0 * width + x1] * fx;
      const bottom = pixels[y1 * width + x0] * (1 - fx) + pixels[y1 * width + x1] * fx;
      result[y * newWidth + x] = Math.round(top * (1 - fy) + bottom * fy);
    }
  }
  return { pixels: result, width: newWidth, height: newHeight };
}

/** Rata-rata kotak, mendatar lalu menegak. Lamanya tidak bergantung radius. */
function blur(values, w, h, radius) {
  const size = radius * 2 + 1;
  const across = new Float32Array(values.length);
  for (let y = 0; y < h; y++) {
    const row = y * w;
    let sum = 0;
    for (let x = -radius; x <= radius; x++) {
      sum += values[row + Math.min(Math.max(x, 0), w - 1)];
    }
    for (let x = 0; x < w; x++) {
      across[row + x] = sum / size;
      sum += values[row + Math.min(x + radius + 1, w - 1)];
      sum -= values[row + Math.max(x - radius, 0)];
    }
  }
  const result = new Float32Array(values.length);
  const sums = new Float64Array(w);
  for (let y = -radius; y <= radius; y++) {
    const row = Math.min(Math.max(y, 0), h - 1) * w;
    for (let x = 0; x < w; x++) sums[x] += across[row + x];
  }
  for (let y = 0; y < h; y++) {
    const row = y * w;
    const incoming = Math.min(y + radius + 1, h - 1) * w;
    const outgoing = Math.max(y - radius, 0) * w;
    for (let x = 0; x < w; x++) {
      result[row + x] = sums[x] / size;
      sums[x] += across[incoming + x] - across[outgoing + x];
    }
  }
  return result;
}

function otsu(values) {
  const histogram = new Int32Array(256);
  for (const value of values) histogram[Math.min(255, Math.max(0, Math.round(value)))]++;
  let total = 0;
  for (let i = 0; i < 256; i++) total += i * histogram[i];
  let best = 0;
  let threshold = 0;
  let count = 0;
  let sum = 0;
  for (let i = 0; i < 256; i++) {
    count += histogram[i];
    sum += i * histogram[i];
    const rest = values.length - count;
    if (count === 0 || rest === 0) continue;
    const gap = sum / count - (total - sum) / rest;
    const spread = gap * gap * count * rest;
    if (spread > best) {
      best = spread;
      threshold = i;
    }
  }
  return threshold;
}

function largestRegion(values, threshold, w, h) {
  const labels = new Int32Array(values.length);
  const stack = [];
  let next = 0;
  let bestLabel = 0;
  let bestSize = 0;
  for (let start = 0; start < values.length; start++) {
    if (labels[start] !== 0 || values[start] <= threshold) continue;
    next++;
    let size = 0;
    labels[start] = next;
    stack.push(start);
    while (stack.length) {
      const at = stack.pop();
      size++;
      const x = at % w;
      const visit = (to) => {
        if (labels[to] === 0 && values[to] > threshold) {
          labels[to] = next;
          stack.push(to);
        }
      };
      if (x > 0) visit(at - 1);
      if (x < w - 1) visit(at + 1);
      if (at >= w) visit(at - w);
      if (at < w * (h - 1)) visit(at + w);
    }
    if (size > bestSize) {
      bestSize = size;
      bestLabel = next;
    }
  }
  return { labels, label: bestLabel, size: bestSize };
}

/** Rentang yang cukup terisi, ditambah sedikit jarak di tepinya. */
function solidRange(counts) {
  const limit = Math.max(...counts) * 0.18;
  const first = counts.findIndex((c) => c > limit);
  const last = counts.findLastIndex
    ? counts.findLastIndex((c) => c > limit)
    : counts.length - 1 - [...counts].reverse().findIndex((c) => c > limit);
  return [Math.max(0, first - 2), Math.min(counts.length, last + 3)];
}

/** Bidang terang terbesar di foto, atau null kalau batas kertasnya tidak jelas. */
function paperBounds(image) {
  const { width, height } = image;
  const scale = 200 / Math.max(width, height);
  if (scale >= 1) return null;
  const small = resized(
    image,
    Math.max(1, Math.round(width * scale)),
    Math.max(1, Math.round(height * scale)),
  );
  const w = small.width;
  const h = small.height;
  const blurred = blur(small.pixels, w, h, 1);
  const threshold = otsu(blurred);
  let brightCount = 0;
  let brightSum = 0;
  let darkSum = 0;
  for (const value of blurred) {
    if (value > threshold) {
      brightCount++;
      brightSum += value;
    } else {
      darkSum += value;
    }
  }
  const darkCount = blurred.length - brightCount;
  if (brightCount === 0 || darkCount === 0) return null;
  // Tangkapan layar dan foto yang seluruhnya kertas tidak perlu dipotong.
  if (brightCount > blurred.length * 0.93) return null;
  if (brightSum / brightCount - darkSum / darkCount < 38) return null;

  const region = largestRegion(blurred, threshold, w, h);
  if (region.size < blurred.length * 0.06) return null;
  const columns = new Array(w).fill(0);
  const rows = new Array(h).fill(0);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      if (region.labels[y * w + x] === region.label) {
        columns[x]++;
        rows[y]++;
      }
    }
  }
  const [x0, x1] = solidRange(columns);
  const [y0, y1] = solidRange(rows);
  if ((x1 - x0) * (y1 - y0) > blurred.length * 0.93) return null;
  const left = Math.min(Math.max(Math.floor(x0 / scale), 0), width - 1);
  const top = Math.min(Math.max(Math.floor(y0 / scale), 0), height - 1);
  return {
    left,
    top,
    width: Math.min(width, Math.ceil(x1 / scale)) - left,
    height: Math.min(height, Math.ceil(y1 / scale)) - top,
  };
}

function croppedToPaper(image) {
  const box = paperBounds(image);
  if (!box) return image;
  const pixels = new Uint8Array(box.width * box.height);
  for (let y = 0; y < box.height; y++) {
    const from = (box.top + y) * image.width + box.left;
    pixels.set(image.pixels.subarray(from, from + box.width), y * box.width);
  }
  return { pixels, width: box.width, height: box.height };
}

/** Bagian kertas yang biasanya tertutup tinta paling pekat. */
const INK_SHARE = 0.02;

/** Versi yang cahayanya rata dan tintanya jelas. Hurufnya tetap bergradasi. */
function readable(image, targetWidth) {
  const scale = Math.min(Math.max(targetWidth / image.width, 0.2), 3);
  const sized = Math.abs(scale - 1) < 0.06
    ? image
    : resized(image, Math.round(image.width * scale), Math.round(image.height * scale));
  const w = sized.width;
  const h = sized.height;
  const smooth = blur(sized.pixels, w, h, 1);

  // Warna kertas di sekitar tiap titik, dihitung tanpa piksel tintanya.
  const radius = Math.max(8, Math.floor(w / 18));
  const around = blur(smooth, w, h, radius);
  const paperOnly = new Float32Array(smooth.length);
  const isPaper = new Float32Array(smooth.length);
  for (let i = 0; i < smooth.length; i++) {
    if (smooth[i] >= around[i] * 0.985) {
      paperOnly[i] = smooth[i];
      isPaper[i] = 1;
    }
  }
  const paperSum = blur(paperOnly, w, h, radius);
  const paperShare = blur(isPaper, w, h, radius);
  const ratio = new Float32Array(smooth.length);
  let brightest = 0;
  for (let i = 0; i < smooth.length; i++) {
    const paper = Math.max(1, paperSum[i] / Math.max(paperShare[i], 0.001));
    ratio[i] = Math.min(1, smooth[i] / paper);
    if (around[i] > brightest) brightest = around[i];
  }

  // Sepekat apa tintanya. Meja gelap di sekeliling kertas tidak dihitung.
  const steps = 1024;
  const histogram = new Int32Array(steps + 1);
  let counted = 0;
  const marginY = Math.floor(h / 12);
  const marginX = Math.floor(w / 12);
  for (let y = marginY; y < h - marginY; y++) {
    for (let x = marginX; x < w - marginX; x++) {
      const i = y * w + x;
      if (around[i] < brightest * 0.6) continue;
      histogram[Math.round(ratio[i] * steps)]++;
      counted++;
    }
  }
  let seen = 0;
  let darkest = 0;
  const cutoff = counted * INK_SHARE;
  while (darkest < steps && (seen += histogram[darkest]) < cutoff) darkest++;
  const low = Math.min(darkest / steps, 0.9);

  const pixels = new Uint8ClampedArray(smooth.length);
  for (let i = 0; i < pixels.length; i++) {
    pixels[i] = (255 * (ratio[i] - low)) / (1 - low);
  }
  return { pixels, width: w, height: h };
}

/**
 * Kemiringan tulisannya dalam radian. Yang dicari sudut yang membuat baris
 * tulisan dan sela di antaranya paling jelas terpisah.
 */
function skewOf(image) {
  const { pixels, width, height } = readable(image, 480);
  const bins = new Float64Array(height * 2);
  const clarity = (angle) => {
    bins.fill(0);
    const slope = Math.tan(angle);
    const offset = height / 2 - (slope * width) / 2;
    for (let y = 0; y < height; y++) {
      const row = y * width;
      for (let x = 0; x < width; x++) {
        const ink = 255 - pixels[row + x];
        if (ink > 60) bins[Math.round(y - x * slope + offset + slope * width)] += ink;
      }
    }
    let sum = 0;
    for (let i = 1; i < bins.length; i++) sum += (bins[i] - bins[i - 1]) ** 2;
    return sum;
  };
  const degree = Math.PI / 180;
  let best = 0;
  let bestScore = clarity(0) * 1.02;
  for (const step of [1, 0.25]) {
    const middle = best;
    const reach = step === 1 ? 12 : 3;
    for (let i = -reach; i <= reach; i++) {
      const angle = middle + i * step * degree;
      const score = clarity(angle);
      if (score > bestScore) {
        best = angle;
        bestScore = score;
      }
    }
  }
  return best;
}

/** Diputar di titik tengahnya. Ukurannya tetap. */
function rotated(image, angle) {
  const { pixels, width, height } = image;
  const result = new Uint8Array(pixels.length);
  const cos = Math.cos(angle);
  const sin = Math.sin(angle);
  const cx = (width - 1) / 2;
  const cy = (height - 1) / 2;
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const sx = Math.min(Math.max(cx + (x - cx) * cos - (y - cy) * sin, 0), width - 1.001);
      const sy = Math.min(Math.max(cy + (x - cx) * sin + (y - cy) * cos, 0), height - 1.001);
      const x0 = sx | 0;
      const y0 = sy | 0;
      const fx = sx - x0;
      const at = y0 * width + x0;
      const top = pixels[at] * (1 - fx) + pixels[at + 1] * fx;
      const bottom = pixels[at + width] * (1 - fx) + pixels[at + width + 1] * fx;
      result[y * width + x] = top + (bottom - top) * (sy - y0);
    }
  }
  return { pixels: result, width, height };
}

/**
 * Benar kalau tulisannya terang di atas latar gelap, misalnya tangkapan layar
 * bermode gelap. Dilihat dari titik yang paling menonjol dibanding sekitarnya,
 * jadi foto kertas yang remang tidak ikut dianggap gelap.
 */
function isLightOnDark(image) {
  const w = Math.min(480, image.width);
  const small = resized(image, w, Math.max(1, Math.round((image.height * w) / image.width)));
  const h = small.height;
  const around = blur(small.pixels, w, h, 14);
  let balance = 0;
  for (let y = Math.floor(h * 0.1); y < h * 0.9; y++) {
    for (let x = Math.floor(w * 0.1); x < w * 0.9; x++) {
      const i = y * w + x;
      balance += (small.pixels[i] - around[i]) ** 3;
    }
  }
  return balance > 0;
}

function straightPaper(photo) {
  let crop = croppedToPaper(photo);
  if (crop === photo && isLightOnDark(photo)) {
    photo = { ...photo, pixels: photo.pixels.map((value) => 255 - value) };
    crop = photo;
  }
  const skew = skewOf(crop);
  if (Math.abs(skew) < 0.007) return crop;
  // Yang diputar foto utuhnya, supaya sudut kertasnya tidak terpotong.
  return croppedToPaper(rotated(photo, skew));
}

let paper = null;

self.onmessage = ({ data }) => {
  try {
    if (data.rgba) {
      const { rgba, width, height } = data;
      const pixels = new Uint8Array(width * height);
      for (let i = 0, p = 0; i < pixels.length; i++, p += 4) {
        pixels[i] = (rgba[p] * 77 + rgba[p + 1] * 150 + rgba[p + 2] * 29) >> 8;
      }
      paper = straightPaper({ pixels, width, height });
    }
    const result = readable(paper, data.targetWidth);
    const rgba = new Uint8ClampedArray(result.pixels.length * 4);
    for (let i = 0, p = 0; i < result.pixels.length; i++, p += 4) {
      rgba[p] = rgba[p + 1] = rgba[p + 2] = result.pixels[i];
      rgba[p + 3] = 255;
    }
    self.postMessage(
      { id: data.id, rgba, width: result.width, height: result.height },
      [rgba.buffer],
    );
  } catch (error) {
    self.postMessage({ id: data.id, error: String(error) });
  }
};
