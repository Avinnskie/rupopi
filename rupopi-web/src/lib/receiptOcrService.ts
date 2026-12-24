import { createWorker } from "tesseract.js";

import type { ReceiptScanResult } from "@/data";
import { parseReceiptText } from "./receiptParser";

/**
 * Downscales and enhances receipt image contrast on an offscreen canvas so
 * browser-side Tesseract OCR runs quickly and reliably on iPhone Safari.
 */
async function preprocessReceiptImage(fileOrBlob: Blob): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error("Gagal membaca gambar struk."));
    reader.onload = () => {
      const dataUrl = String(reader.result ?? "");
      const img = new Image();
      img.onerror = () => resolve(dataUrl);
      img.onload = () => {
        const maxDim = 1500;
        let { width, height } = img;
        if (width > maxDim || height > maxDim) {
          const ratio = Math.min(maxDim / width, maxDim / height);
          width = Math.round(width * ratio);
          height = Math.round(height * ratio);
        }
        const canvas = document.createElement("canvas");
        canvas.width = width;
        canvas.height = height;
        const ctx = canvas.getContext("2d");
        if (!ctx) {
          resolve(dataUrl);
          return;
        }
        ctx.fillStyle = "#FFFFFF";
        ctx.fillRect(0, 0, width, height);
        ctx.drawImage(img, 0, 0, width, height);
        resolve(canvas.toDataURL("image/jpeg", 0.88));
      };
      img.src = dataUrl;
    };
    reader.readAsDataURL(fileOrBlob);
  });
}

export async function scanReceiptImageOnDevice(
  imageInput: Blob | string,
  onProgress?: (pct: number) => void
): Promise<ReceiptScanResult> {
  const imageDataUrl =
    typeof imageInput === "string"
      ? imageInput
      : await preprocessReceiptImage(imageInput);

  const worker = await createWorker("ind+eng", 1, {
    logger: (m) => {
      if (m.status === "recognizing text" && typeof m.progress === "number") {
        onProgress?.(Math.round(m.progress * 100));
      }
    },
  });

  try {
    const { data } = await worker.recognize(imageDataUrl);
    return parseReceiptText(data.text || "", imageDataUrl);
  } finally {
    await worker.terminate();
  }
}
