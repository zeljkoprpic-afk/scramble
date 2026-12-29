"""Generira retro sintetizirane WAV efekte u assets/audio/.

Pokretanje: python tool/generate_audio.py
"""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def write(name: str, samples: list[float]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = 0.86 / peak
    data = b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, s * scale)) * 32767))
        for s in samples
    )
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)
    print(f"{name}: {len(samples) / RATE:.2f}s, {len(data) // 1024} kB")


def envelope(i: int, total: int, attack: float = 0.01, release: float = 0.5) -> float:
    t = i / total
    if t < attack:
        return t / attack
    return max(0.0, 1.0 - (t - attack) / (1.0 - attack)) ** (1.0 + release * 8)


def tone(
    freq_from: float,
    freq_to: float,
    duration: float,
    *,
    wave_kind: str = "square",
    volume: float = 0.5,
    release: float = 0.5,
    vibrato: float = 0.0,
) -> list[float]:
    total = int(RATE * duration)
    out: list[float] = []
    phase = 0.0
    for i in range(total):
        t = i / total
        freq = freq_from + (freq_to - freq_from) * t
        if vibrato:
            freq *= 1.0 + math.sin(2 * math.pi * 28 * i / RATE) * vibrato
        phase += 2 * math.pi * freq / RATE
        if wave_kind == "square":
            value = 1.0 if math.sin(phase) >= 0 else -1.0
        elif wave_kind == "saw":
            value = 2.0 * ((phase / (2 * math.pi)) % 1.0) - 1.0
        else:
            value = math.sin(phase)
        out.append(value * volume * envelope(i, total, release=release))
    return out


def noise(duration: float, decay: float = 3.0, volume: float = 0.6, lowpass: float = 0.35) -> list[float]:
    total = int(RATE * duration)
    out: list[float] = []
    state = 0.0
    rng = random.Random(1337)
    for i in range(total):
        t = i / total
        state += (rng.uniform(-1.0, 1.0) - state) * lowpass
        out.append(state * volume * (1.0 - t) ** decay)
    return out


def mix(*tracks: list[float]) -> list[float]:
    length = max(len(track) for track in tracks)
    out = [0.0] * length
    for track in tracks:
        for i, sample in enumerate(track):
            out[i] += sample
    return out


def concat(*tracks: list[float]) -> list[float]:
    out: list[float] = []
    for track in tracks:
        out.extend(track)
    return out


def silence(duration: float) -> list[float]:
    return [0.0] * int(RATE * duration)


def main() -> None:
    write(
        "laser.wav",
        mix(
            tone(1900, 520, 0.085, wave_kind="square", volume=0.34, release=0.15),
            tone(2600, 900, 0.06, wave_kind="sine", volume=0.12, release=0.2),
        ),
    )
    write(
        "bomb.wav",
        mix(
            tone(520, 130, 0.16, wave_kind="sine", volume=0.42, release=0.3),
            noise(0.1, decay=4.0, volume=0.16, lowpass=0.25),
        ),
    )
    write(
        "explosion.wav",
        mix(
            noise(0.3, decay=2.8, volume=0.62, lowpass=0.2),
            tone(170, 48, 0.26, wave_kind="sine", volume=0.32, release=0.6),
        ),
    )
    write(
        "player_hit.wav",
        mix(
            noise(0.6, decay=1.7, volume=0.78, lowpass=0.12),
            tone(440, 48, 0.6, wave_kind="saw", volume=0.38, release=0.4),
        ),
    )
    write(
        "pickup.wav",
        concat(
            tone(660, 660, 0.06, wave_kind="sine", volume=0.3, release=0.1),
            tone(880, 880, 0.06, wave_kind="sine", volume=0.3, release=0.1),
            tone(1320, 1320, 0.12, wave_kind="sine", volume=0.28, release=0.35),
        ),
    )
    write(
        "low_fuel.wav",
        concat(
            tone(920, 920, 0.07, wave_kind="square", volume=0.22, release=0.1),
            silence(0.06),
            tone(920, 920, 0.07, wave_kind="square", volume=0.22, release=0.1),
        ),
    )
    write(
        "stage_clear.wav",
        concat(
            tone(523.25, 523.25, 0.08, volume=0.30, release=0.1),
            tone(659.25, 659.25, 0.08, volume=0.30, release=0.1),
            tone(783.99, 783.99, 0.08, volume=0.30, release=0.1),
            tone(1046.5, 1046.5, 0.24, volume=0.30, release=0.4),
            tone(1568.0, 1568.0, 0.2, wave_kind="sine", volume=0.14, release=0.5),
        ),
    )
    write(
        "rocket.wav",
        mix(
            noise(0.85, decay=1.4, volume=0.8, lowpass=0.1),
            noise(0.7, decay=0.9, volume=0.46, lowpass=0.4),
            tone(130, 34, 0.85, wave_kind="saw", volume=0.34, release=0.4),
            concat(
                silence(0.55),
                tone(880, 1760, 0.22, wave_kind="sine", volume=0.2, release=0.3),
            ),
        ),
    )
    write(
        "extra_life.wav",
        concat(
            tone(783.99, 783.99, 0.08, wave_kind="sine", volume=0.28, release=0.1),
            tone(987.77, 987.77, 0.08, wave_kind="sine", volume=0.28, release=0.1),
            tone(1318.5, 1318.5, 0.18, wave_kind="sine", volume=0.30, release=0.35),
        ),
    )
    write(
        "game_over.wav",
        concat(
            tone(440, 440, 0.16, wave_kind="saw", volume=0.30, release=0.2),
            tone(349.23, 349.23, 0.16, wave_kind="saw", volume=0.30, release=0.2),
            tone(293.66, 293.66, 0.16, wave_kind="saw", volume=0.30, release=0.2),
            tone(220, 110, 0.55, wave_kind="saw", volume=0.32, release=0.5),
        ),
    )
    write(
        "record.wav",
        concat(
            tone(880, 880, 0.08, wave_kind="sine", volume=0.24, release=0.1),
            tone(1108.7, 1108.7, 0.08, wave_kind="sine", volume=0.24, release=0.1),
            tone(1318.5, 1318.5, 0.08, wave_kind="sine", volume=0.24, release=0.1),
            tone(1760, 1760, 0.24, wave_kind="sine", volume=0.26, release=0.4),
        ),
    )
    write(
        "ui_click.wav",
        mix(
            tone(1250, 820, 0.055, wave_kind="sine", volume=0.30, release=0.05),
            tone(2500, 1640, 0.035, wave_kind="square", volume=0.07, release=0.05),
        ),
    )


if __name__ == "__main__":
    main()
