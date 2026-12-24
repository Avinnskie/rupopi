import confetti from "canvas-confetti";

export function playSuccessChime(): void {
  if (typeof window === "undefined") return;
  try {
    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext?: typeof AudioContext })
        .webkitAudioContext;
    if (!AudioCtx) return;
    const ctx = new AudioCtx();
    const now = ctx.currentTime;

    // Bright two-tone fintech transfer chime (C6 -> G6)
    const notes = [
      { freq: 1046.5, start: 0, dur: 0.16, gain: 0.14 },
      { freq: 1567.98, start: 0.11, dur: 0.34, gain: 0.18 },
    ];

    for (const n of notes) {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = "sine";
      osc.frequency.setValueAtTime(n.freq, now + n.start);
      gain.gain.setValueAtTime(0.001, now + n.start);
      gain.gain.exponentialRampToValueAtTime(n.gain, now + n.start + 0.02);
      gain.gain.exponentialRampToValueAtTime(
        0.0001,
        now + n.start + n.dur
      );
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(now + n.start);
      osc.stop(now + n.start + n.dur + 0.02);
    }
  } catch {
    // Ignore autoplay restriction if user gesture expired
  }
}

export function launchSuccessConfetti(): void {
  if (typeof window === "undefined") return;
  try {
    confetti({
      particleCount: 55,
      spread: 68,
      origin: { y: 0.52 },
      colors: ["#D4F872", "#FFFFFF", "#2CF5B8", "#FFE640", "#33A8FF"],
      disableForReducedMotion: true,
    });
  } catch {
    // Ignore in headless environments
  }
}
