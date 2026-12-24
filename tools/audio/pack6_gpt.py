"""Шестой набор: звуки, сгенерированные в ChatGPT (модель ChatGPT Sound, 24.12.2026), — раскладка по именам игры.

python3 tools/audio/pack6_gpt.py <папка>      — в папке три распакованных архива: in_01, in_02, in_03 (wav/ и prompts.json);
нужны numpy, scipy, soundfile и ffmpeg. Исходников в репозитории нет, тексты запросов — tools/audio/gpt_prompts.json.

ChatGPT отдал файлы уже обрезанными и подогнанными по громкости к docs/audio_levels.md. Здесь поправлено только:
  • hide_in — быстрый стук ладоней читался как копыта: удары придавлены, поверх — шорох ткани из hide_out;
  • bronze_pan — звон глухой, всё ниже 400 Гц: подняты верхние обертоны (+8 дБ);
  • angel_burn — пепел на 30 дБ тише огня, его не слышно: +14 дБ;
  • angel_chord — хвост гас раньше, чем разгорится следующая копия (angel.gd пускает их через 7,6 с), и хор
    проседал на 6 дБ: хвост вытянут в линейный спад 8,5–10 с, как у прежней заглушки;
  • hit_head, angel_open — отрезано начало (40 и 120 мс): удар и раскрытие глаза опаздывали за картинкой.
Замены старых записей — имя_new_NN.ogg (старые лежат рядом), новые звуки — имя_NN.ogg.
"""
import glob, os, re, subprocess, sys, tempfile
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfiltfilt

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = os.path.join(ROOT, 'audio')
# Эти имена уже есть в игре записями — новые кладём рядом
REPLACES = {'thud_far', 'body_fall', 'hit_head', 'grab', 'hit_wet', 'heartbeat', 'pot_wobble', 'wood_fall', 'wood_clack',
            'breath_tired', 'breath_calm', 'crowd_panic', 'crowd_stampede'}
LOOPS = {'crowd_panic', 'crowd_stampede'}
PEAK = -1.6
# Тихие звуки у рук тише сделаны самим файлом (дБ), а не db в реестре: у AudioStreamPlayer3D фильтр затухания считается
# от громкости вместе с volume_db, и при db −10 всё выше 5 кГц глохнет на ~15 дБ — шипение фитиля и звяк пропадали.
# Подобрано по записи выхода игры (Master) против шагов героя и фона тьмы.
LEVEL = {'lamp_on': -9, 'lamp_off': -12, 'lamp_take': -6, 'throw_swing': -9, 'hide_in': -13, 'hide_out': -13, 'chest_lid_open': -9,
         'chest_lid_close': -8, 'well_bucket': -6, 'key_in_jar': -9, 'bronze_pan': -4, 'grab': -7}
# Отрезать в начале, с: сам удар — сразу, а не через 50–200 мс
TRIM = {'hit_head': .040, 'angel_open': .120}


def filt(x, f, sr, kind, order=2):
    return sosfiltfilt(butter(order, f, kind, fs=sr, output='sos'), x)


def loud(m, sr):
    n = int(.12 * sr)
    return 10 * np.log10(np.convolve(m ** 2, np.ones(n) / n, 'valid').max() + 1e-12)


def norm(m, sr, target):
    m = m * 10 ** ((target - loud(m, sr)) / 20)
    p = 20 * np.log10(abs(m).max())
    return m * 10 ** ((PEAK - p) / 20) if p > PEAK else m


def tame(m, sr, depth=.75):
    """Придавить короткие удары: быстрый уровень над медленным."""
    e = np.abs(m)
    f = np.empty_like(e)
    a, v = np.exp(-1 / (.012 * sr)), 0.0
    for i, z in enumerate(e):
        v = max(z, a * v + (1 - a) * z)
        f[i] = v
    n = int(.09 * sr)
    s = np.convolve(e, np.ones(n) / n, 'same') * 2.2 + 1e-5
    g = np.minimum(1, s / np.maximum(f, 1e-6)) ** depth
    k = int(.002 * sr)
    return m * np.convolve(g, np.ones(k) / k, 'same')


def hide_in(m, sr, cloth):
    a = tame(m, sr)
    b = filt(a, 3500, sr, 'low') * .75 + a * .25
    y = filt(b, 220, sr, 'high') * .6
    y[:len(cloth)] += cloth * .7
    return norm(y, sr, -22.0)


def bronze(m, sr):
    return norm(m * .8 + filt(m, 420, sr, 'high', 1) * (10 ** (8 / 20) - 1), sr, -18.7)


def burn(m, sr):
    i = int(2.4 * sr)                      # тишина между огнём и пеплом
    y = m.copy()
    y[i:] *= 10 ** (14 / 20)
    return y


def chord(m, sr):
    n = int(.25 * sr)
    e = np.sqrt(np.convolve(m ** 2, np.ones(n) / n, 'same')) + 1e-9
    t = np.arange(len(m)) / sr
    want = np.median(e[2 * sr:int(7.5 * sr)]) * np.clip((len(m) / sr - t) / 1.5, 0, 1)
    g = np.where(t > 7.8, np.clip(want / e, 1, 10 ** (16 / 20)), 1.0)
    k = int(.12 * sr)
    y = m * np.convolve(np.pad(g, k // 2, 'edge'), np.ones(k) / k, 'same')[k // 2:k // 2 + len(m)]
    f = int(.05 * sr)
    y[-f:] *= np.linspace(1, 0, f)
    return y


def encode(x, sr, dst):
    with tempfile.NamedTemporaryFile(suffix='.wav') as t:
        sf.write(t.name, x, sr, subtype='PCM_24')
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', t.name, '-c:a', 'libvorbis', '-q:a', '4', dst], check=True)


def main(src):
    groups = {}
    for f in sorted(glob.glob(os.path.join(src, 'in_0*', 'wav', '*.wav'))):
        groups.setdefault(re.sub(r'^\d+_', '', os.path.basename(f)[:-4]), []).append(f)
    for name, files in groups.items():
        # Варианты одного звука — к одной громкости (правило level_groups.py): медиана, пик не выше PEAK — тише вся группа
        gains = [0.0] * len(files)
        if len(files) > 1 and name not in LOOPS:
            raw = [sf.read(f, dtype='float64', always_2d=True) for f in files]
            ls = [loud(x.mean(1), sr) for x, sr in raw]
            if max(ls) - min(ls) > 1.0:
                ps = [20 * np.log10(abs(x).max()) for x, sr in raw]
                t = min([float(np.median(ls))] + [PEAK - p + l for p, l in zip(ps, ls)])
                gains = [t - l for l in ls]
        for i, f in enumerate(files):
            x, sr = sf.read(f, dtype='float64', always_2d=True)
            x *= 10 ** (gains[i] / 20)
            if name not in LOOPS:
                m = x.mean(1)
                if name == 'hide_in':
                    m = hide_in(m, sr, sf.read(groups['hide_out'][i])[0])
                elif name == 'bronze_pan':
                    m = bronze(m, sr)
                elif name == 'angel_burn':
                    m = burn(m, sr)
                elif name == 'angel_chord':
                    m = chord(m, sr)
                if name in TRIM:
                    m = m[int(TRIM[name] * sr):].copy()
                    f = int(.004 * sr)
                    m[:f] *= np.linspace(0, 1, f)
                m *= 10 ** (LEVEL.get(name, 0) / 20)
                x = m
            base = name + ('_new' if name in REPLACES else '') + ('' if name in LOOPS else f'_{i + 1:02d}')
            encode(x, sr, os.path.join(OUT, base + '.ogg'))
    print('звуков:', sum(len(v) for v in groups.values()), 'имён:', len(groups))


if __name__ == '__main__':
    main(sys.argv[1])
