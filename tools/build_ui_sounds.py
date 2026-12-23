#!/usr/bin/env python3
"""Génère la suite de sons UI brutaliste (WAV synthétique puis OGG) dans assets/audio/ui/."""
import math
import random
import struct
import subprocess
import tempfile
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "ui"
rng = random.Random(7)


def length(duration: float) -> int:
    return int(RATE * duration)


def envelope(n: int, attack: float, tau: float) -> list[float]:
    out = []
    for i in range(n):
        t = i / RATE
        a = min(1.0, t / attack) if attack > 0 else 1.0
        out.append(a * (math.exp(-t / tau) if tau > 0 else 1.0))
    return out


def noise_burst(duration: float, cutoff: float = 0.6, tau: float = 0.01) -> list[float]:
    n = length(duration)
    env = envelope(n, 0.001, tau)
    out = []
    prev_x = 0.0
    prev_y = 0.0
    for i in range(n):
        x = rng.uniform(-1, 1)
        y = cutoff * (prev_y + x - prev_x)
        prev_x, prev_y = x, y
        out.append(y * env[i])
    return out


def tone(duration: float, freq: float, tau: float, shape: str = "square",
         sweep: float = 0.0) -> list[float]:
    n = length(duration)
    env = envelope(n, 0.001, tau)
    out = []
    phase = 0.0
    for i in range(n):
        phase += 2 * math.pi * (freq + sweep * (i / n)) / RATE
        value = math.sin(phase)
        if shape == "square":
            value = 1.0 if value >= 0 else -1.0
        elif shape == "triangle":
            value = 2 / math.pi * math.asin(value)
        out.append(value * env[i])
    return out


def gain(samples: list[float], factor: float) -> list[float]:
    return [s * factor for s in samples]


def mix(*tracks: list[float]) -> list[float]:
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for track in tracks:
        for i, value in enumerate(track):
            out[i] += value
    return out


def pad(samples: list[float], duration: float) -> list[float]:
    return samples + [0.0] * (length(duration) - len(samples))


def crush(samples: list[float], bits: int = 7) -> list[float]:
    levels = 2 ** (bits - 1)
    return [round(s * levels) / levels for s in samples]


def finish(samples: list[float], peak: float) -> list[float]:
    top = max(1e-9, max(abs(s) for s in samples))
    return crush([s * peak / top for s in samples])


def write(name: str, samples: list[float]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav") as tmp:
        with wave.open(tmp.name, "wb") as handle:
            handle.setnchannels(1)
            handle.setsampwidth(2)
            handle.setframerate(RATE)
            handle.writeframes(b"".join(
                struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples))
        target = OUT / (name + ".ogg")
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", tmp.name,
             "-c:a", "libvorbis", "-q:a", "4", str(target)],
            check=True)
    print(target)


def focus_tick() -> list[float]:
    return finish(pad(mix(
        gain(noise_burst(0.012, cutoff=0.85, tau=0.004), 0.6),
        gain(tone(0.018, 1250, 0.006), 0.25)), 0.02), 0.25)


def slider_detent() -> list[float]:
    return finish(pad(mix(
        noise_burst(0.012, cutoff=0.9, tau=0.003),
        gain(tone(0.02, 1650, 0.005), 0.3)), 0.025), 0.3)


def confirm_clack() -> list[float]:
    return finish(pad(mix(
        noise_burst(0.02, cutoff=0.5, tau=0.008),
        gain(tone(0.05, 420, 0.02), 0.5),
        gain(tone(0.06, 120, 0.03, "triangle"), 0.6)), 0.07), 0.45)


def back_thud() -> list[float]:
    return finish(pad(mix(
        gain(tone(0.07, 210, 0.035, "triangle", sweep=-90), 0.7),
        gain(noise_burst(0.012, cutoff=0.25, tau=0.006), 0.5)), 0.09), 0.4)


def error_buzz() -> list[float]:
    n = length(0.12)
    env = envelope(n, 0.002, 0.12)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        phase += 2 * math.pi * 108 / RATE
        gate = 1.0 if math.sin(2 * math.pi * 32 * t) >= -0.2 else 0.25
        out.append((1.0 if math.sin(phase) >= 0 else -1.0) * gate * env[i])
    return finish(pad(out, 0.13), 0.35)


def pause_clunk() -> list[float]:
    return finish(pad(mix(
        noise_burst(0.02, cutoff=0.4, tau=0.008),
        gain(tone(0.06, 230, 0.025), 0.5),
        gain(tone(0.09, 92, 0.05, "triangle"), 0.7)), 0.10), 0.5)


def toast_blip() -> list[float]:
    first = pad(tone(0.014, 900, 0.006), 0.024)
    second = tone(0.016, 1220, 0.007)
    return finish(mix(first, [0.0] * length(0.024) + second), 0.2)


SOUNDS = {
    "ui_focus_tick": focus_tick,
    "ui_slider_detent": slider_detent,
    "ui_confirm_clack": confirm_clack,
    "ui_back_thud": back_thud,
    "ui_error_buzz": error_buzz,
    "ui_pause_clunk": pause_clunk,
    "ui_toast_blip": toast_blip,
}

if __name__ == "__main__":
    for sound_name, builder in SOUNDS.items():
        write(sound_name, builder())
