"use client";

import React, { useCallback, useEffect, useRef, useState } from "react";
import {
  ArrowLeft,
  Camera,
  Image as ImageIcon,
  Loader2,
  Zap,
  ZapOff,
} from "lucide-react";

import type {
  ReceiptScanResult,
  ScannerPrefillDraft,
  WalletModel,
} from "@/data";
import { CameraViewfinderOverlay } from "@/components/molecules";
import { parseReceiptText } from "@/lib/receiptParser";
import { scanReceiptImageOnDevice } from "@/lib/receiptOcrService";
import { ReceiptReviewView } from "./ReceiptReviewView";

interface ReceiptScannerPanelProps {
  wallets: WalletModel[];
  prefillDraft: ScannerPrefillDraft | null;
  onBack: () => void;
  onSaveReceipt: (payload: {
    walletId: string;
    title: string;
    merchant: string;
    categoryId: string;
    amount: number;
    discountAmount: number;
    occurredAt: string;
    note: string;
    items: ReceiptScanResult["items"];
    rawText: string;
  }) => Promise<void>;
}

const SAMPLE_DEMO_RECEIPT = `ShopeeFood
Nasi Ayam Sambal Matah
1x PAKET BAPUT 1 Rp0
Rp33.000
Voucher Deals Digunakan
Subtotal Pesanan Rp0
Biaya Pengiriman Rp5.500
Biaya Layanan Rp5.000
Total Pembayaran Rp10.500`;

export function ReceiptScannerPanel({
  wallets,
  prefillDraft,
  onBack,
  onSaveReceipt,
}: ReceiptScannerPanelProps) {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const galleryInputRef = useRef<HTMLInputElement | null>(null);
  const cameraFallbackInputRef = useRef<HTMLInputElement | null>(null);

  const [cameraReady, setCameraReady] = useState(false);
  const [cameraError, setCameraError] = useState<string | null>(null);
  const [torchSupported, setTorchSupported] = useState(false);
  const [torchOn, setTorchOn] = useState(false);
  const [isScanning, setIsScanning] = useState(false);
  const [scanProgress, setScanProgress] = useState(0);
  const [scanError, setScanError] = useState<string | null>(null);
  const [scanResult, setScanResult] = useState<ReceiptScanResult | null>(null);

  const stopCamera = useCallback(() => {
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    }
    setCameraReady(false);
    setTorchOn(false);
  }, []);

  const startCamera = useCallback(async () => {
    setCameraError(null);
    if (
      typeof navigator === "undefined" ||
      !navigator.mediaDevices ||
      !navigator.mediaDevices.getUserMedia
    ) {
      setCameraError(
        "Kamera langsung butuh HTTPS. Ketuk tombol Foto di bawah untuk membuka kamera iPhone atau pilih dari Galeri."
      );
      return;
    }

    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: {
          facingMode: { ideal: "environment" },
          width: { ideal: 1280 },
          height: { ideal: 1920 },
        },
        audio: false,
      });
      streamRef.current = stream;
      if (videoRef.current) {
        videoRef.current.srcObject = stream;
        await videoRef.current.play().catch(() => {});
      }
      const videoTrack = stream.getVideoTracks()[0];
      const caps = videoTrack?.getCapabilities?.() as
        | (MediaTrackCapabilities & { torch?: boolean })
        | undefined;
      setTorchSupported(Boolean(caps?.torch));
      setCameraReady(true);
    } catch {
      setCameraError(
        "Izin kamera langsung belum aktif. Ketuk tombol Foto untuk memakai kamera bawaan atau pilih foto dari Galeri."
      );
    }
  }, []);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      if (!scanResult) {
        void startCamera();
      } else {
        stopCamera();
      }
    }, 0);
    return () => {
      window.clearTimeout(timer);
      stopCamera();
    };
  }, [scanResult, startCamera, stopCamera]);

  const toggleTorch = async () => {
    const track = streamRef.current?.getVideoTracks()[0];
    if (!track || !torchSupported) return;
    const next = !torchOn;
    try {
      await track.applyConstraints({
        advanced: [{ torch: next } as MediaTrackConstraintSet],
      });
      setTorchOn(next);
    } catch {
      // Ignore unsupported device torch errors
    }
  };

  const processImageBlob = async (blobOrUrl: Blob | string) => {
    setScanError(null);
    setIsScanning(true);
    setScanProgress(8);
    try {
      const parsed = await scanReceiptImageOnDevice(blobOrUrl, (pct) => {
        setScanProgress(Math.max(10, pct));
      });
      setScanResult(parsed);
    } catch {
      setScanError("Gagal membaca gambar struk. Coba foto ulang yang lebih jelas.");
    } finally {
      setIsScanning(false);
      setScanProgress(0);
    }
  };

  const handleCapturePhoto = () => {
    const video = videoRef.current;
    if (cameraReady && video && video.videoWidth > 0 && video.videoHeight > 0) {
      const canvas = document.createElement("canvas");
      canvas.width = video.videoWidth;
      canvas.height = video.videoHeight;
      const ctx = canvas.getContext("2d");
      if (ctx) {
        ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
        const dataUrl = canvas.toDataURL("image/jpeg", 0.9);
        processImageBlob(dataUrl);
        return;
      }
    }
    // Fallback to native iOS/mobile camera picker
    cameraFallbackInputRef.current?.click();
  };

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = "";
    if (!file) return;
    processImageBlob(file);
  };

  const handleSimulateSample = () => {
    const parsed = parseReceiptText(SAMPLE_DEMO_RECEIPT, null);
    setScanResult({ ...parsed, isSimulated: true });
  };

  if (scanResult) {
    return (
      <>
        <input
          ref={galleryInputRef}
          type="file"
          accept="image/*"
          onChange={handleFileChange}
          className="hidden"
        />
        <ReceiptReviewView
          result={scanResult}
          wallets={wallets}
          initialTitle={prefillDraft?.title}
          initialCategoryId={prefillDraft?.categoryId}
          onBackToCamera={() => setScanResult(null)}
          onPickGallery={() => galleryInputRef.current?.click()}
          onSave={onSaveReceipt}
        />
      </>
    );
  }

  return (
    <div className="fixed inset-0 z-50 bg-[#0A0C0E] text-white flex flex-col overflow-hidden">
      {/* Hidden native inputs for iOS Safari camera & photo library */}
      <input
        ref={cameraFallbackInputRef}
        type="file"
        accept="image/*"
        capture="environment"
        onChange={handleFileChange}
        className="hidden"
      />
      <input
        ref={galleryInputRef}
        type="file"
        accept="image/*"
        onChange={handleFileChange}
        className="hidden"
      />

      {/* Fullscreen Video Layer */}
      <video
        ref={videoRef}
        playsInline
        muted
        autoPlay
        className={[
          "absolute inset-0 w-full h-full object-cover transition-opacity duration-300",
          cameraReady ? "opacity-100" : "opacity-0",
        ].join(" ")}
      />

      {/* Minimalist White Viewfinder Cutout (No Lime Accent Border) */}
      <CameraViewfinderOverlay
        hintText={
          prefillDraft
            ? `Scan struk untuk ${prefillDraft.title}`
            : "Arahkan struk di dalam bingkai"
        }
      />

      {/* Top Bar: Back Button beside AI Scan Struk + Flash Toggle */}
      <header className="relative z-20 px-5 pt-safe">
        <div className="h-16 flex items-center justify-between gap-3">
          <div className="flex items-center gap-3 min-w-0">
            <button
              type="button"
              onClick={onBack}
              aria-label="Kembali"
              className="w-10 h-10 rounded-full bg-white/15 backdrop-blur-md border border-white/15 flex items-center justify-center text-white active:scale-95 transition-transform cursor-pointer shrink-0"
            >
              <ArrowLeft className="w-5 h-5" />
            </button>
            <h1 className="text-[18px] font-extrabold tracking-[-0.02em] truncate">
              AI Scan Struk
            </h1>
          </div>

          {torchSupported && (
            <button
              type="button"
              onClick={toggleTorch}
              aria-label={torchOn ? "Matikan lampu kilat" : "Nyalakan lampu kilat"}
              className={[
                "w-10 h-10 rounded-full backdrop-blur-md border flex items-center justify-center active:scale-95 transition-all cursor-pointer shrink-0",
                torchOn
                  ? "bg-[#D4F872] text-[#111315] border-transparent"
                  : "bg-white/15 text-white border-white/15",
              ].join(" ")}
            >
              {torchOn ? (
                <Zap className="w-[18px] h-[18px]" />
              ) : (
                <ZapOff className="w-[18px] h-[18px]" />
              )}
            </button>
          )}
        </div>
      </header>

      {/* Center Status / Camera Fallback Notice */}
      <div className="relative z-20 flex-1 flex items-center justify-center px-8">
        {isScanning ? (
          <div className="rounded-3xl bg-black/75 backdrop-blur-xl border border-white/15 px-6 py-5 text-center max-w-[280px] w-full">
            <Loader2 className="w-8 h-8 text-[#D4F872] animate-spin mx-auto" />
            <p className="mt-3 text-sm font-extrabold">
              Membaca struk dengan AI...
            </p>
            <p className="mt-1 text-xs text-white/70">
              Mendeteksi total bayar & diskon voucher ({scanProgress}%)
            </p>
            <div className="mt-3 h-1.5 w-full rounded-full bg-white/15 overflow-hidden">
              <div
                className="h-full rounded-full bg-[#D4F872] transition-all duration-200"
                style={{ width: `${scanProgress}%` }}
              />
            </div>
          </div>
        ) : cameraError ? (
          <div className="rounded-3xl bg-black/70 backdrop-blur-xl border border-white/15 p-5 text-center max-w-[300px]">
            <p className="text-xs font-medium text-white/85 leading-relaxed">
              {cameraError}
            </p>
            <button
              type="button"
              onClick={handleSimulateSample}
              className="mt-3 inline-flex items-center justify-center rounded-full bg-white/15 hover:bg-white/25 px-3.5 py-1.5 text-[11.5px] font-bold text-[#D4F872] cursor-pointer"
            >
              Uji Contoh Struk Diskon
            </button>
          </div>
        ) : scanError ? (
          <div className="rounded-2xl bg-[#DC2626]/85 backdrop-blur-md px-4 py-3 text-center max-w-[300px]">
            <p className="text-xs font-bold text-white">{scanError}</p>
          </div>
        ) : null}
      </div>

      {/* Bottom Shutter Bar: Centered Foto Button + Right-Aligned Galeri Button */}
      <div className="relative z-20 px-7 pb-safe">
        <div className="mx-auto max-w-[380px] pb-7 pt-3 grid grid-cols-3 items-center">
          <div />

          {/* Centered Foto Shutter */}
          <div className="flex flex-col items-center gap-2">
            <button
              type="button"
              disabled={isScanning}
              onClick={handleCapturePhoto}
              aria-label="Ambil foto struk"
              className="w-[74px] h-[74px] rounded-full border-[3.5px] border-white p-1.5 flex items-center justify-center active:scale-90 transition-transform disabled:opacity-50 cursor-pointer"
            >
              <span className="w-full h-full rounded-full bg-[#D4F872] text-[#111315] flex items-center justify-center">
                <Camera className="w-7 h-7" />
              </span>
            </button>
            <span className="text-xs font-bold text-white/95">Foto</span>
          </div>

          {/* Right-Aligned Galeri Button */}
          <div className="flex flex-col items-end">
            <div className="flex flex-col items-center gap-2">
              <button
                type="button"
                disabled={isScanning}
                onClick={() => galleryInputRef.current?.click()}
                aria-label="Pilih struk dari galeri"
                className="w-14 h-14 rounded-2xl bg-white/15 backdrop-blur-md border border-white/20 text-white flex items-center justify-center hover:bg-white/25 active:scale-95 transition-all disabled:opacity-50 cursor-pointer"
              >
                <ImageIcon className="w-6 h-6" />
              </button>
              <span className="text-xs font-bold text-white/90">Galeri</span>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
