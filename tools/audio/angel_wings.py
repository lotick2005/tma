"""Махи и хлопок крыльев ангела из той же записи, что angel_wings_loop.ogg (источники — audio/CREDITS.md).
python3 tools/audio/angel_wings.py     → audio/angel_beat_01…03 (дрейф), angel_beat_chase_01…03, angel_clap_01…02 (.ogg, моно)
Полная сила маха — через PEAK секунд от начала файла: по этому числу scripts/angel.gd (BEAT_PEAK) совмещает звук с крылом."""
import os, subprocess, tempfile
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfiltfilt, resample_poly

AUDIO = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'audio')
SR = 32000
raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', os.path.join(AUDIO, 'angel_wings_loop.ogg'), '-ac', '1', '-ar', str(SR),
                      '-f', 'f32le', '-'], capture_output=True, check=True).stdout
X = np.frombuffer(raw, np.float32).astype(float)


def filt(x, kind, f):
    return sosfiltfilt(butter(3, f, kind, fs=SR, output='sos'), x)


def flat(x, w):
    """Убрать собственные хлопки записи: ровный шум ткани, форму задаёт огибающая маха."""
    n = int(w * SR)
    e = np.sqrt(np.convolve(x ** 2, np.ones(n) / n, 'same') + 1e-9)
    return x / (e + 0.15 * e.mean())


def beat(at, peak, tail, slow, bright, flutter, seed):
    n = int((peak + tail) * SR)
    x = X[int(at * SR):int(at * SR) + int(n / slow) + SR]
    x = resample_poly(x, 100, int(round(100 / slow)))[:n]
    x = np.pad(x, (0, n - len(x)))
    t = np.arange(n) / SR
    up = np.clip(t / peak, 0, 1)
    env = np.where(t < peak, up ** 2.6, np.exp(-(t - peak) / (tail * 0.27)))
    env *= np.clip((peak + tail - t) / 0.08, 0, 1)
    low = filt(flat(x, 0.05), 'lowpass', 420)
    high = filt(flat(x, 0.05), 'bandpass', [420, bright])
    # Полотнище: дробь тем чаще, чем быстрее крыло
    ph = np.cumsum(9 + 16 * env) / SR * 2 * np.pi + seed
    y = low * env + high * env ** 1.8 * 0.55 * (1 - flutter + flutter * (0.5 + 0.5 * np.sin(ph)))
    thump = np.sin(2 * np.pi * np.cumsum(38 + 40 * np.exp(-np.abs(t - peak) / 0.05)) / SR) * np.exp(-((t - peak - 0.03) / 0.07) ** 2)
    return y / np.sqrt(np.mean(y ** 2)) * 0.1 + thump * 0.22


def clap(at, seed):
    n = int(0.45 * SR)
    x = flat(X[int(at * SR):int(at * SR) + n], 0.03)
    t = np.arange(n) / SR
    y = np.zeros(n)
    # Четыре ладони — почти разом
    for d, g in ((0.0, 0.7), (0.012, 0.8), (0.021, 1.0), (0.034, 0.6)):
        s = np.clip(t - d, 0, None)
        y += g * np.where(t >= d, np.exp(-s / 0.028) * np.clip(s / 0.002, 0, 1), 0) * np.roll(x, int(d * SR * 3) + seed)
    y = filt(y, 'bandpass', [110, 5200])
    return y / np.abs(y).max() + 0.5 * np.sin(2 * np.pi * 70 * t) * np.exp(-t / 0.05) * np.clip(t / 0.004, 0, 1)


def save(name, y, rms):
    n = int(0.12 * SR)
    loud = np.sqrt(np.convolve(y ** 2, np.ones(n) / n, 'valid').max())
    y = y * 10 ** (rms / 20) / loud
    y *= min(1.0, 0.89 / np.abs(y).max())
    y[-200:] *= np.linspace(1, 0, 200)
    with tempfile.TemporaryDirectory() as d:
        w = os.path.join(d, 'a.wav')
        sf.write(w, y, SR)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', w, '-c:a', 'libvorbis', '-q:a', '4', os.path.join(AUDIO, name + '.ogg')], check=True)
    e = np.sqrt(np.convolve(y ** 2, np.ones(1600) / 1600, 'same'))
    print(f'{name}: {len(y) / SR:.2f} с, полная сила на {np.argmax(e) / SR:.2f} с, пик {20 * np.log10(np.abs(y).max()):.1f} дБ')


for i, at in enumerate((0.3, 4.1, 7.6)):
    save(f'angel_beat_{i + 1:02d}', beat(at, 0.42, 0.95, 0.72, 1500, 0.55, i), -14)
for i, at in enumerate((1.6, 5.4, 8.6)):
    save(f'angel_beat_chase_{i + 1:02d}', beat(at, 0.16, 0.42, 1.0, 2600, 0.45, i * 2), -13)
for i, at in enumerate((0.9, 9.3)):
    save(f'angel_clap_{i + 1:02d}', clap(at, i * 700), -13)
