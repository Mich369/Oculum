"""Generate the seven original Fight finish cues locally, or audit with --check.

Requires Python 3, NumPy, SciPy, and FFmpeg with libmp3lame. No samples,
network access or campaign data. Run with --replace to refresh existing cues.
"""
import argparse
from pathlib import Path
import subprocess

import numpy as np
from scipy.signal import butter, sosfilt


RATE = 32000
T = np.arange(36000) / RATE
OUTPUT = Path(__file__).resolve().parents[1] / "assets" / "fight"
NAMES = ("cut", "crush", "pierce", "ash", "fade", "frost", "lightning")


def envelope(start, attack, decay):
    age = np.maximum(0, T - start)
    return (1 - np.exp(-age / attack)) * np.exp(-age / decay)


def tone(hz):
    return np.sin(2 * np.pi * np.cumsum(np.broadcast_to(hz, T.shape)) / RATE)


def ring(hz, at, decay):
    # Slightly inharmonic modes of a struck object.
    return sum(
        gain * tone(hz * ratio) * envelope(at, .002, decay / np.sqrt(ratio))
        for ratio, gain in ((1, 1), (1.006, .47), (2.31, .29), (3.77, .14))
    )


def body(hz, at, decay):
    pitch = hz * (1 + 2.8 * np.exp(-np.maximum(0, T - at) / .026))
    return (tone(pitch) + .47 * tone(2.014 * pitch)) * envelope(at, .001, decay)


def render(name):
    rng = np.random.default_rng(8149 + NAMES.index(name))

    def band(lo, hi):
        poles = butter(3, [lo, hi], btype="bandpass", fs=RATE, output="sos")
        noise = sosfilt(poles, rng.normal(size=T.size))
        return noise / noise.std()

    def debris(start, end, count):
        return sum(
            rng.uniform(.25, 1) * envelope(at, .0007, rng.uniform(.003, .023))
            for at in rng.uniform(start, end, count)
        )

    low, air, grit = band(58, 244), band(360, 1650), band(2500, 9600)
    if name == "cut":
        edge = np.exp(-((T - .082) / .043) ** 2)
        wave = (air + .68 * grit + .5 * tone(1690 - 4800 * T)) * edge
        wave += .69 * ring(659.25, .079, .20) + .54 * ring(1318.51, .272, .29)
        for i, note in enumerate((1975.53, 2637.02, 1661.22)):
            wave += .17 * ring(note, .298 + .043 * i, .13)
        wave += .53 * body(119, .088, .09)
    elif name == "crush":
        wave = 1.1 * body(62, .006, .31) + .77 * body(93, .123, .17)
        wave += .53 * low * envelope(.021, .009, .27)
        wave += (air + .43 * grit) * (envelope(0, .001, .034) + debris(.035, .29, 13))
        wave += .43 * debris(.244, .62, 18) * band(173, 630)
    elif name == "pierce":
        wave = .59 * tone(427 + 1050 * np.exp(-T * 13)) * envelope(0, .008, .086)
        wave += (grit + air) * envelope(.05, .001, .027)
        wave += body(128, .056, .09) + .63 * ring(2027, .055, .129)
        wave += .34 * ring(493.88, .18, .24) + .27 * body(67, .196, .14)
    elif name == "ash":
        wave = .73 * body(82, 0, .182) + low * envelope(0, .055, .248)
        wave += .48 * air * envelope(.028, .072, .21)
        wave += .48 * grit * debris(.019, .726, 53) * np.exp(-T * 2.7)
        wave += .21 * band(1850, 3490) * envelope(.151, .067, .263)
    elif name == "fade":
        wave = .7 * ring(440, 0, .29) + .43 * ring(329.63, .138, .31)
        wave += .54 * ring(220, .294, .26)
        wave += .56 * tone(146.83 + 80 * np.exp(-T * 5)) * envelope(0, .06, .37)
        wave += .19 * air * envelope(0, .077, .216)
    elif name == "frost":
        # Thin cracks spread before the visible shatter at 220 ms.
        impact = .220
        strain = tone(570 + 4120 * np.minimum(T, impact) + 32 * np.sin(87 * T))
        wave = .18 * strain * np.exp(-((T - .142) / .062) ** 2)
        for t, f in ((.002, 1080), (.074, 1241), (.132, 1557), (.181, 1760)):
            wave += .4 * (air + .48 * grit) * envelope(t, .0005, .012)
            wave += .22 * ring(f, t, .051)
        wave += (air + .71 * grit) * envelope(impact, .0007, .041)
        wave += .88 * body(164, impact, .098) + .71 * ring(1174.66, impact, .25)
        wave += .46 * ring(1760, impact + .011, .22)
        wave += .34 * grit * debris(impact, impact + .19, 17)
        # A fan of small shards, with wider spacing as the last ones settle.
        for u in np.linspace(.05, 1, 16):
            at = impact + .016 + .55 * u ** 1.65 + rng.uniform(-.005, .005)
            hz = rng.choice((1318.51, 1760, 2349.32, 2637.02, 3520))
            wave += .275 * (1 - .63 * u) * ring(hz * rng.uniform(.989, 1.011), at, .15)
    elif name == "lightning":
        # Successive return strokes, with a different pitch bend per arc.
        wave = np.zeros_like(T)
        static = band(1575, 6240)
        for at, level in ((0, 1), (.035, .66), (.078, .84), (.126, .37), (.177, .23)):
            age = np.maximum(0, T - at)
            whine = tone(365 + 1460 * np.exp(-age / .012) + 176 * air)
            wave += level * (static + .66 * air + .54 * whine) * envelope(at, .00055, .024)
            wave += level * .7 * body(141, at, .048)
        wave += .32 * grit * debris(.006, .195, 23)
        # Filtered thunder arrives later, with two diffuse reflections.
        thunder = low + .6 * band(91, 329) + .42 * tone(93 - 32 * T)
        wave += .81 * thunder * envelope(.131, .036, .233)
        wave += .46 * body(64, .19, .207)
        wave += .47 * low * envelope(.304, .047, .209)
        wave += .26 * band(51, 168) * envelope(.479, .058, .17)
    else:
        raise ValueError(name)
    result = wave.copy()
    for seconds, gain in ((.037, .127), (.079, .092), (.136, .068), (.219, .05)):
        offset = round(seconds * RATE)
        result[offset:] += wave[:-offset] * gain
    result = sosfilt(butter(2, 45, btype="high", fs=RATE, output="sos"), result)
    result = .59 * np.tanh(.257 * result / result.std())
    return result * np.clip(T / .002, 0, 1) * np.clip((T[-1] - T) / .16, 0, 1)


def audit(path):
    decoded = subprocess.check_output([
        "ffmpeg", "-nostdin", "-v", "error", "-xerror", "-i", str(path),
        "-f", "f32le", "pipe:1",
    ])
    wave = np.frombuffer(decoded, dtype="<f4")
    peak = 20 * np.log10(np.max(np.abs(wave)))
    rms = 10 * np.log10(np.mean(wave ** 2))
    if wave.shape != T.shape or not (peak < -1 and -21 < rms < -16):
        raise ValueError(f"{path.name} failed length or level checks")
    print(f"{path.name}  {len(wave)/RATE:.3f}s  peak {peak:.1f} dBFS  RMS {rms:.1f} dBFS")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="Read-only decode and level checks")
    mode.add_argument("--replace", action="store_true", help="Regenerate all seven files")
    args = parser.parse_args()
    for name in NAMES:
        path = OUTPUT / f"finish_{name}.mp3"
        if path.is_symlink():
            raise ValueError("Refusing to follow an asset symlink")
        if not args.check and (args.replace or not path.exists()):
            wave = render(name)
            subprocess.run([
                "ffmpeg", "-nostdin", "-v", "error", "-y" if args.replace else "-n",
                "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0",
                "-c:a", "libmp3lame", "-b:a", "64k", str(path),
            ], input=wave.astype("<f4").tobytes(), check=True)
        audit(path)


if __name__ == "__main__":
    main()
