"""Рог сбора в лагере (cornu_call_01): синтез, без чужих записей. python3 cornu.py <папка для wav>
Волна в длинной медной трубе тем круче, чем громче дуют (сдвиг фазы на саму волну) — отсюда медный звон на подъёме;
раструб — верх излучается лучше низа; эхо — стена крепости в 35 м и склоны. Две ноты: 98 и 131 Гц.
В ogg кодирует ffmpeg: -c:a libvorbis -q:a 4 (моно, 32 кГц)."""
import os, sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt, sosfiltfilt

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
SR = 44100
rng = np.random.default_rng(33)
# Ноты: начало, конец, частота, сила
NOTES = [(0.0, 2.05, 98.0, 0.9), (2.62, 5.2, 130.8, 1.0)]
LEN = 5.5


def drift(n, hz):
    """Плавный шум с шагом 1/hz секунды."""
    k = int(n / SR * hz) + 4
    x = np.linspace(0, k - 2, n)
    i = x.astype(int)
    f = 0.5 - 0.5 * np.cos(np.pi * (x - i))
    v = rng.normal(size=k)
    return v[i] * (1 - f) + v[i + 1] * f


def filt(x, kind, cut, order=2):
    return sosfilt(butter(order, cut, kind, fs=SR, output='sos'), x)


def note(dur, f0, power):
    n = int((dur + 0.16) * SR)
    t = np.arange(n) / SR
    # Дыхание: толчок языком, провал, ровно, к концу сильнее, сброс
    air = np.interp(t, [0.0, 0.035, 0.1, 0.4, dur * 0.78, dur - 0.1, dur, dur + 0.16], [0.0, 0.95, 0.66, 0.78, 1.0, 0.95, 0.4, 0.0])
    air = sosfiltfilt(butter(1, 30, 'lowpass', fs=SR, output='sos'), air).clip(0) * power
    air *= 1.0 + 0.03 * drift(n, 9) + 0.02 * drift(n, 38)
    # Высота: въезжает снизу, держится неровно, в конце садится
    cents = np.interp(t, [0.0, 0.04, 0.15, dur - 0.15, dur + 0.16], [-190.0, -60.0, 0.0, 0.0, -90.0])
    cents += 5.0 * drift(n, 5) + 3.0 * drift(n, 30) + 7.0 * np.sin(2 * np.pi * 4.7 * t) * np.clip((t - 0.9) / 0.8, 0, 1)
    ph = 2 * np.pi * np.cumsum(f0 * 2 ** (cents / 1200)) / SR
    s = np.sin(ph) + 0.42 * np.sin(2 * ph + 0.35) + 0.2 * np.sin(3 * ph + 0.8) + 0.08 * np.sin(4 * ph + 1.1)
    s *= air / 1.5
    # Крутой фронт: точка волны приходит тем раньше, чем больше давление (сдвиг меньше предела, где волна ломается)
    steep = 1.35 * SR / (2 * np.pi * f0)
    y = np.interp(np.arange(n) + steep * s, np.arange(n), s)
    # Воздух: шипит вместе с волной
    hiss = filt(rng.normal(size=n), 'bandpass', [900, 4200]) * air ** 1.5 * (0.6 + 0.4 * np.sin(ph))
    return y + 0.012 * hiss


dry = np.zeros(int(LEN * SR))
for a, b, f0, power in NOTES:
    y = note(b - a, f0, power)
    i = int(a * SR)
    dry[i:i + len(y)] += y[:len(dry) - i]

# Раструб и своя окраска широкой бронзовой трубы
x = 0.12 * dry + 1.6 * filt(dry, 'highpass', 620, 1) + 0.9 * filt(dry, 'bandpass', [380, 760])
x = filt(x, 'lowpass', 4200)
x /= np.abs(x).max()

# Двор: отражения от земли и помоста, эхо от стены крепости, ответ склонов, хвост
n_ir = int(3.4 * SR)
at = np.arange(n_ir) / SR
wet = 0.012 * filt(rng.normal(size=n_ir) * np.exp(-at * 2.6) * np.clip(at / 0.12, 0, 1), 'bandpass', [180, 2200])
wet[0] = 1.0
for d, g in [(0.011, 0.3), (0.019, 0.2), (0.031, 0.14)]:
    wet[int(d * SR)] += g
for d, g, cut, blur in [(0.205, 0.32, 2600, 0.012), (0.43, 0.2, 1700, 0.03), (0.78, 0.14, 1200, 0.06), (1.25, 0.08, 900, 0.09)]:
    m = int(blur * SR)
    burst = filt(rng.normal(size=m) * np.hanning(m), 'lowpass', cut)
    i = int(d * SR)
    wet[i:i + m] += burst * g / np.sqrt((burst ** 2).sum())
y = fftconvolve(np.concatenate([x, np.zeros(n_ir)]), wet)[:int(8.6 * SR)]
y = filt(y, 'highpass', 70)
b = int(0.8 * SR)
y[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
y = resample_poly(y, 320, 441)
# Громкость — как у прочих сигналов игры: −12,5 дБ в самом громком месте (окно 0,12 с)
m = int(0.12 * 32000)
y *= 10 ** (-12.5 / 20) / np.sqrt(np.convolve(y ** 2, np.ones(m) / m, 'valid').max())
wavfile.write(os.path.join(OUT, 'cornu_call_01.wav'), 32000, (y * 32767).astype(np.int16))
print('cornu_call_01', round(len(y) / 32000, 2), 'с')
