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


def raised_envelope(n: int, attack: float, tau: float) -> list[float]:
    out = []
    for i in range(n):
        t = i / RATE
        if t < attack:
            out.append(0.5 - 0.5 * math.cos(math.pi * t / attack))
        else:
            out.append(math.exp(-(t - attack) / tau))
    return out


def svf(signal: list[float], freq: float, q: float, mode: str = "bp") -> list[float]:
    low = 0.0
    band = 0.0
    f = 2 * math.sin(math.pi * min(freq, RATE / 6) / RATE)
    damp = 1.0 / q
    out = []
    for x in signal:
        high = x - low - damp * band
        band += f * high
        low += f * band
        out.append({"lp": low, "bp": band, "hp": high}[mode])
    return out


def highpass(signal: list[float], cutoff: float) -> list[float]:
    dt = 1.0 / RATE
    rc = 1.0 / (2 * math.pi * cutoff)
    alpha = rc / (rc + dt)
    out = []
    prev_x = 0.0
    prev_y = 0.0
    for x in signal:
        y = alpha * (prev_y + x - prev_x)
        prev_x, prev_y = x, y
        out.append(y)
    return out


def lowpass(signal: list[float], cutoff: float) -> list[float]:
    dt = 1.0 / RATE
    rc = 1.0 / (2 * math.pi * cutoff)
    alpha = dt / (rc + dt)
    out = []
    prev = 0.0
    for x in signal:
        prev += alpha * (x - prev)
        out.append(prev)
    return out


def stamp(freq: float, q: float, duration: float, tau: float, gain: float = 1.0) -> list[float]:
    n = length(duration)
    env = raised_envelope(n, 0.0015, tau)
    noise = [rng.uniform(-1, 1) * env[i] for i in range(n)]
    return [s * gain for s in svf(noise, freq, q)]


def body(freq: float, duration: float, tau: float, gain: float = 1.0,
         drop: float = 0.0, shape: str = "sine", drive: float = 1.0) -> list[float]:
    n = length(duration)
    env = raised_envelope(n, 0.002, tau)
    out = []
    phase = 0.0
    for i in range(n):
        phase += 2 * math.pi * (freq + drop * (i / n)) / RATE
        value = math.sin(phase)
        if shape == "triangle":
            value = 2 / math.pi * math.asin(value)
        value = math.tanh(value * drive) / math.tanh(drive) if drive > 1.0 else value
        out.append(value * env[i] * gain)
    return out


def delay(samples: list[float], seconds: float) -> list[float]:
    return [0.0] * length(seconds) + samples


def mix(*tracks: list[float]) -> list[float]:
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for track in tracks:
        for i, value in enumerate(track):
            out[i] += value
    return out


def master(samples: list[float], peak: float) -> list[float]:
    shaped = lowpass(highpass(samples, 180.0), 12000.0)
    release = length(0.005)
    for i in range(min(release, len(shaped))):
        shaped[-1 - i] *= i / release
    top = max(1e-9, max(abs(s) for s in shaped))
    return [s * peak / top for s in shaped]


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
    return master(mix(
        stamp(1800, 1.4, 0.03, 0.005, 0.9),
        body(880, 0.024, 0.007, 0.25)), 0.12)


def slider_detent() -> list[float]:
    return master(mix(
        stamp(2400, 1.6, 0.03, 0.004, 0.8),
        body(660, 0.028, 0.008, 0.3)), 0.14)


def confirm_clack() -> list[float]:
    return master(mix(
        stamp(1300, 1.1, 0.025, 0.006, 0.6),
        body(440, 0.045, 0.020, 0.5, drop=20),
        delay(body(660, 0.035, 0.016, 0.4), 0.018),
        body(220, 0.05, 0.025, 0.35, shape="triangle")), 0.32)


def back_thud() -> list[float]:
    return master(mix(
        stamp(900, 0.9, 0.02, 0.006, 0.4),
        body(660, 0.03, 0.012, 0.35),
        delay(body(440, 0.05, 0.025, 0.6, shape="triangle"), 0.014)), 0.28)


def error_buzz() -> list[float]:
    return master(mix(
        body(233, 0.14, 0.09, 0.5, shape="triangle", drive=2.0),
        body(247, 0.14, 0.09, 0.5, shape="triangle", drive=2.0),
        stamp(700, 0.8, 0.02, 0.008, 0.3)), 0.26)


def pause_clunk() -> list[float]:
    return master(mix(
        stamp(600, 0.9, 0.03, 0.008, 0.7),
        body(220, 0.09, 0.05, 0.6, shape="triangle"),
        body(330, 0.07, 0.04, 0.4),
        body(110, 0.1, 0.06, 0.4, shape="triangle")), 0.30)


def toast_blip() -> list[float]:
    return master(mix(
        body(660, 0.025, 0.010, 0.5),
        delay(body(880, 0.03, 0.012, 0.45), 0.03)), 0.18)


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
