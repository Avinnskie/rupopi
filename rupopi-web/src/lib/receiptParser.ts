import {
  inferCategoryFromText,
  type ReceiptLineItem,
  type ReceiptScanResult,
} from "@/data";

const KNOWN_MERCHANTS = [
  "INDOMARET",
  "ALFAMART",
  "ALFAMIDI",
  "SUPERINDO",
  "KOPI KENANGAN",
  "STARBUCKS",
  "FORE COFFEE",
  "JANJI JIWA",
  "KIMIA FARMA",
  "KFC",
  "MCDONALD",
  "HOKBEN",
  "MIXUE",
  "SOLARIA",
  "SHOPEEFOOD",
  "SHOPEEPAY",
  "GOFOOD",
  "GRABFOOD",
  "PERTAMINA",
  "SHELL",
  "GUARDIAN",
  "WATSONS",
  "TOKOPEDIA",
  "SHOPEE",
];

function parseIndoAmountToken(token: string): number {
  const cleaned = token
    .replace(/rp\.?/gi, "")
    .replace(/[^0-9.,]/g, "")
    .trim();
  if (!cleaned) return 0;

  // Indonesian thousands separator: 143.500 or 10.500 or 1.250.000
  if (/^\d{1,3}(\.\d{3})+(,\d{1,2})?$/.test(cleaned)) {
    const intPart = cleaned.split(",")[0].replace(/\./g, "");
    return Number.parseInt(intPart, 10) || 0;
  }
  if (/^\d{1,3}(,\d{3})+(\.\d{1,2})?$/.test(cleaned)) {
    const intPart = cleaned.split(".")[0].replace(/,/g, "");
    return Number.parseInt(intPart, 10) || 0;
  }
  const digits = cleaned.replace(/[.,]/g, "");
  const val = Number.parseInt(digits, 10) || 0;
  return val <= 500_000_000 ? val : 0;
}

function extractLineAmounts(line: string): number[] {
  const matches = line.match(/(?:rp\.?\s*)?-?\d{1,3}(?:[.,]\d{3})+|\brp\.?\s*\d+\b/gi);
  if (!matches) return [];
  return matches
    .map((m) => parseIndoAmountToken(m))
    .filter((v) => v >= 0 && v <= 500_000_000);
}

export function parseReceiptText(
  rawText: string,
  imageDataUrl?: string | null
): ReceiptScanResult {
  const lines = rawText
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter((l) => l.length > 0);
  const lowerAll = rawText.toLowerCase();

  // 1. Detect merchant
  let merchant = "Struk Belanja";
  const bayarKeLine = lines.find((l) => /bayar\s*ke/i.test(l));
  if (bayarKeLine) {
    const after = bayarKeLine.replace(/.*bayar\s*ke\s*:?\s*/i, "").trim();
    if (after.length >= 2) merchant = after;
  }
  if (merchant === "Struk Belanja") {
    for (const km of KNOWN_MERCHANTS) {
      const hit = lines.find((l) => l.toUpperCase().includes(km));
      if (hit) {
        merchant =
          hit.length <= 42
            ? hit.replace(/^(bayar ke|merchant|toko)\s*:?\s*/i, "").trim()
            : km
                .split(" ")
                .map((w) => w[0] + w.slice(1).toLowerCase())
                .join(" ");
        break;
      }
    }
  }
  if (merchant === "Struk Belanja" && lines.length > 0) {
    const candidate = lines.find(
      (l) =>
        l.length >= 3 &&
        l.length <= 40 &&
        !/^\d{1,2}[:/.-]\d{2}/.test(l) &&
        !/rincian|pembayaran|pesanan|struk|terima kasih/i.test(l)
    );
    if (candidate) merchant = candidate;
  }

  // 2. Detect discount / voucher savings (ShopeePay, ShopeeFood, minimarket)
  let discountAmount = 0;
  for (const line of lines) {
    if (
      /total\s*penghematan|hemat|voucher|diskon|potongan|cashback/i.test(line)
    ) {
      const amts = extractLineAmounts(line).filter((a) => a > 0);
      if (amts.length > 0) {
        const val = amts[amts.length - 1];
        if (/total\s*penghematan/i.test(line)) {
          discountAmount = val;
          break;
        }
        discountAmount += val;
      }
    }
  }

  // 3. Detect final paid total (prioritize Kamu Membayar / Paid / Grand Total / Total Bayar)
  let totalAmount = 0;
  let confidence = 0.62;

  const priorityPatterns = [
    /kamu\s*membayar/i,
    /grand\s*total/i,
    /total\s*bayar/i,
    /total\s*pembayaran/i,
    /total\s*harga/i,
    /\bpaid\b/i,
    /\btotal\b/i,
  ];

  for (const pat of priorityPatterns) {
    for (let idx = lines.length - 1; idx >= 0; idx--) {
      const line = lines[idx];
      if (/total\s*penghematan|total\s*pembelian|subtotal/i.test(line)) continue;
      if (/kembali|kembalian|tunai|cash|change/i.test(line)) continue;
      if (pat.test(line)) {
        const amts = extractLineAmounts(line).filter((a) => a > 0);
        if (amts.length > 0) {
          totalAmount = amts[amts.length - 1];
          confidence = 0.92;
          break;
        }
      }
    }
    if (totalAmount > 0) break;
  }

  // ShopeeFood fallback: line right above "Sudah termasuk pajak"
  if (totalAmount === 0) {
    const taxIdx = lines.findIndex((l) => /sudah\s*termasuk\s*pajak/i.test(l));
    if (taxIdx > 0) {
      const amts = extractLineAmounts(lines[taxIdx - 1]).filter((a) => a > 0);
      if (amts.length > 0) {
        totalAmount = amts[amts.length - 1];
        confidence = 0.88;
      }
    }
  }

  // ShopeePay top headline "-Rp2.012"
  if (totalAmount === 0) {
    const negTop = lines.find((l) => /^-\s*rp\.?\s*\d/i.test(l));
    if (negTop) {
      const amts = extractLineAmounts(negTop).filter((a) => a > 0);
      if (amts.length > 0) {
        totalAmount = amts[0];
        confidence = 0.9;
      }
    }
  }

  // Fallback: largest plausible amount not on ignored lines
  if (totalAmount === 0) {
    const candidates: number[] = [];
    for (const line of lines) {
      if (
        /kembali|tunai|penghematan|diskon|voucher|no\.\s*pesanan|order\s*sn/i.test(
          line
        )
      ) {
        continue;
      }
      for (const a of extractLineAmounts(line)) {
        if (a >= 500 && a <= 50_000_000) candidates.push(a);
      }
    }
    if (candidates.length > 0) {
      totalAmount = Math.max(...candidates);
      confidence = 0.72;
    }
  }

  // 4. Extract simple line items
  const items: ReceiptLineItem[] = [];
  for (const line of lines) {
    if (
      /subtotal|total|diskon|voucher|pajak|pb1|tunai|kembali|qris|gopay|shopeepay|biaya|penghematan|bayar/i.test(
        line
      )
    ) {
      continue;
    }
    const m = line.match(/^(\d+)\s*[xX×]\s*(.+?)\s+(?:rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+|\d+)$/i);
    if (m) {
      const qty = Math.max(1, Number.parseInt(m[1], 10) || 1);
      const name = m[2].trim().slice(0, 120);
      const price = parseIndoAmountToken(m[3]);
      if (name.length >= 2) {
        items.push({ name, quantity: qty, price });
      }
    }
  }

  // 5. Category inference
  let categoryId = inferCategoryFromText(rawText, merchant);
  if (/shopeefood|gofood|grabfood|kfc|kopi/i.test(lowerAll)) {
    categoryId = "food";
  }

  return {
    merchant,
    totalAmount,
    discountAmount,
    categoryId,
    detectedDate: new Date().toISOString(),
    items: items.slice(0, 25),
    rawText,
    confidence,
    imageDataUrl: imageDataUrl ?? null,
    isSimulated: false,
  };
}
