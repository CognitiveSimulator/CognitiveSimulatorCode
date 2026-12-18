"""Synthesize 10 clean sci-fi/crystal WAV sound effects for Cognitive Simulator.

Zero external dependencies — uses Python standard library only.
Output: assets/audio/*.wav (44.1 kHz, 16-bit mono PCM).
"""

import math
import os
import struct
import wave

SAMPLE_RATE = 44100
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")


def write_wav(filename: str, samples: list[float]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            clamped = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(bytes(frames))


def env_ad(t: float, dur: float, attack: float = 0.004) -> float:
    if t < 0 or t > dur:
        return 0.0
    if t < attack:
        return t / attack
    return math.exp(-5.5 * (t - attack) / max(0.001, dur - attack))


def synth_tone(
    dur: float,
    f0: float,
    f1: float | None = None,
    gain: float = 0.35,
    attack: float = 0.004,
    harmonic: float = 0.2,
    wave_type: str = "sine",
) -> list[float]:
    n = int(SAMPLE_RATE * dur)
    f1 = f0 if f1 is None else f1
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        frac = t / max(1e-6, dur)
        freq = f0 + (f1 - f0) * frac
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        if wave_type == "triangle":
            val = (2.0 / math.pi) * math.asin(math.sin(phase))
        else:
            val = math.sin(phase) + harmonic * math.sin(2.0 * phase)
            val /= 1.0 + harmonic
        out.append(val * env_ad(t, dur, attack) * gain)
    return out


def mix(tracks: list[tuple[float, list[float]]]) -> list[float]:
    total_len = 0
    for offset_sec, samples in tracks:
        end = int(offset_sec * SAMPLE_RATE) + len(samples)
        if end > total_len:
            total_len = end
    buf = [0.0] * total_len
    for offset_sec, samples in tracks:
        start = int(offset_sec * SAMPLE_RATE)
        for i, s in enumerate(samples):
            buf[start + i] += s
    peak = max((abs(x) for x in buf), default=1.0)
    if peak > 0.92:
        scale = 0.92 / peak
        buf = [x * scale for x in buf]
    return buf


def main() -> None:
    # 1. tap.wav — subtle crystalline UI click
    write_wav("tap.wav", synth_tone(0.048, 880, 620, gain=0.28, attack=0.002, harmonic=0.15))

    # 2. cue_go.wav — crisp green-signal alert for Reaction Time
    write_wav(
        "cue_go.wav",
        mix([
            (0.00, synth_tone(0.11, 1046.5, 1174.7, gain=0.38, attack=0.003, harmonic=0.25)),
            (0.02, synth_tone(0.14, 1568.0, 1568.0, gain=0.22, attack=0.003, harmonic=0.10)),
        ]),
    )

    # 3. hit.wav — bright positive dual-chime
    write_wav(
        "hit.wav",
        mix([
            (0.00, synth_tone(0.08, 659.25, 659.25, gain=0.30, harmonic=0.2)),
            (0.045, synth_tone(0.12, 987.77, 1046.5, gain=0.34, harmonic=0.2)),
        ]),
    )

    # 4. miss.wav — soft low downward error buzz
    write_wav(
        "miss.wav",
        mix([
            (0.00, synth_tone(0.18, 220.0, 145.0, gain=0.36, attack=0.005, wave_type="triangle")),
            (0.00, synth_tone(0.16, 165.0, 110.0, gain=0.22, attack=0.005, wave_type="sine")),
        ]),
    )

    # 5. seq_tone.wav — pure bell tone for Sequence Memory
    write_wav("seq_tone.wav", synth_tone(0.14, 783.99, 783.99, gain=0.34, attack=0.004, harmonic=0.3))

    # 6. level_up.wav — ascending triad arpeggio
    write_wav(
        "level_up.wav",
        mix([
            (0.00, synth_tone(0.11, 523.25, 523.25, gain=0.30, harmonic=0.2)),
            (0.06, synth_tone(0.12, 659.25, 659.25, gain=0.32, harmonic=0.2)),
            (0.12, synth_tone(0.20, 783.99, 1046.5, gain=0.36, harmonic=0.25)),
        ]),
    )

    # 7. personal_best.wav — celebratory neon shimmer chord
    write_wav(
        "personal_best.wav",
        mix([
            (0.00, synth_tone(0.22, 523.25, 523.25, gain=0.28, harmonic=0.2)),
            (0.05, synth_tone(0.24, 659.25, 659.25, gain=0.28, harmonic=0.2)),
            (0.10, synth_tone(0.28, 783.99, 783.99, gain=0.30, harmonic=0.25)),
            (0.16, synth_tone(0.36, 1046.5, 1046.5, gain=0.36, harmonic=0.3)),
            (0.22, synth_tone(0.32, 1318.5, 1318.5, gain=0.24, harmonic=0.2)),
        ]),
    )

    # 8. unlock.wav — golden reward unlock fanfare
    write_wav(
        "unlock.wav",
        mix([
            (0.00, synth_tone(0.10, 587.33, 587.33, gain=0.30, harmonic=0.2)),
            (0.06, synth_tone(0.12, 880.0, 880.0, gain=0.32, harmonic=0.25)),
            (0.13, synth_tone(0.28, 1174.66, 1174.66, gain=0.38, harmonic=0.3)),
        ]),
    )

    # 9. jump.wav — crisp upward blip for Dino Run
    write_wav("jump.wav", synth_tone(0.10, 340.0, 760.0, gain=0.32, attack=0.003, harmonic=0.15))

    # 10. shoot.wav — tight laser-pin launch for Coreball
    write_wav("shoot.wav", synth_tone(0.075, 1100.0, 420.0, gain=0.30, attack=0.002, harmonic=0.1))

    print(f"Generated 10 SFX WAV files in {OUT_DIR}")


if __name__ == "__main__":
    main()
