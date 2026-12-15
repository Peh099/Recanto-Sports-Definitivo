"""Gera os efeitos sonoros originais dos esportes (menos o basquete, que usa
os sons gravados de game/basketball/audio) e da abertura.

Tudo é sintetizado aqui, de forma determinística (sementes fixas): impactos
por síntese modal (senoides amortecidas) mais ruído filtrado, apito de juiz
por FM com trinado, torcida por vozes (trem de pulsos com formantes) e palmas.

    python3 tools/audio/gerar_sfx.py            # grava em game/audio/sfx/
    python3 tools/audio/gerar_sfx.py <pasta>    # grava em outra pasta

Depois rode o import do Godot (godot4 --headless --path . --import) para os
.import dos WAVs novos. Só precisa de numpy.
"""
import os
import sys
import wave

import numpy as np

RATE = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "audio", "sfx")


# --- Ferramentas ------------------------------------------------------------

def t_axis(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def rng(seed):
    return np.random.default_rng(seed)


def noise(seconds, seed):
    return rng(seed).uniform(-1.0, 1.0, int(seconds * RATE))


def spectral(x, gain_of_freq):
    """Filtra x multiplicando o espectro por gain_of_freq(f) (fase zero)."""
    n = len(x)
    size = 1 << int(np.ceil(np.log2(max(n, 2) * 2)))
    spectrum = np.fft.rfft(x, size)
    freqs = np.fft.rfftfreq(size, 1.0 / RATE)
    return np.fft.irfft(spectrum * gain_of_freq(freqs), size)[:n]


def band(x, low, high, slope=1.5):
    """Passa-faixa suave entre low e high (Hz)."""
    def gain(f):
        f = np.maximum(f, 1.0)
        g = np.ones_like(f)
        if low > 0:
            g *= 1.0 / (1.0 + (low / f) ** (2 * slope))
        if high > 0:
            g *= 1.0 / (1.0 + (f / high) ** (2 * slope))
        return g
    return spectral(x, gain)


def peaks(x, centres, widths, gains):
    """Formantes / ressonâncias: soma de picos gaussianos no espectro."""
    def gain(f):
        g = np.zeros_like(f)
        for c, w, a in zip(centres, widths, gains):
            g += a * np.exp(-0.5 * ((f - c) / w) ** 2)
        return g
    return spectral(x, gain)


def env_exp(t, decay, attack=0.002):
    """Ataque linear curto e queda exponencial (decay = s para cair 1/e)."""
    a = np.clip(t / max(attack, 1e-5), 0.0, 1.0)
    return a * np.exp(-t / decay)


def mode(t, freq, decay, amp=1.0, glide=0.0, phase=0.0):
    """Modo amortecido; glide = queda relativa de frequência por segundo."""
    f = freq * (1.0 - glide * t).clip(0.3, None)
    ph = 2 * np.pi * np.cumsum(f) / RATE + phase
    return amp * np.sin(ph) * np.exp(-t / decay)


def fit(x, seconds):
    n = int(seconds * RATE)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def at(base, x, start):
    """Soma x em base a partir de start (s)."""
    i = int(start * RATE)
    j = min(len(base), i + len(x))
    if i < j:
        base[i:j] += x[:j - i]
    return base


def room(x, seconds, seed, mix=0.25, bright=6000.0):
    """Reverb simples: convolução com cauda de ruído que decai."""
    tail_t = t_axis(seconds)
    tail = band(noise(seconds, seed), 0, bright) * np.exp(-tail_t / (seconds / 5.0))
    tail /= np.sqrt(np.sum(tail ** 2)) + 1e-9
    n = len(x) + len(tail)
    size = 1 << int(np.ceil(np.log2(n)))
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)[:len(x)]
    return x + mix * wet


def fade(x, inn=0.002, out=0.02):
    n_in, n_out = int(inn * RATE), int(out * RATE)
    y = x.copy()
    if n_in:
        y[:n_in] *= np.linspace(0, 1, n_in)
    if n_out:
        y[-n_out:] *= np.linspace(1, 0, n_out)
    return y


def save(path, x, peak_db=-1.0):
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x)
    top = np.max(np.abs(x)) or 1.0
    x = x / top * (10 ** (peak_db / 20.0))
    full = os.path.join(OUT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with wave.open(full, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print("%-34s %.2f s" % (path, len(x) / RATE))


# --- Blocos -----------------------------------------------------------------

def thump(seconds, freq, decay, seed, slap=0.5, slap_band=(800, 4000), slap_decay=0.012, glide=0.6):
    """Bola batendo: corpo grave que cai de tom + estalo de ruído."""
    t = t_axis(seconds)
    body = mode(t, freq, decay, glide=glide) + mode(t, freq * 2.3, decay * 0.5, 0.3, glide=glide)
    click = band(noise(seconds, seed), *slap_band) * env_exp(t, slap_decay, 0.0005)
    return body + slap * click / (np.max(np.abs(click)) + 1e-9)


def whistle(seconds, freq, seed, trill=27.0):
    """Apito de juiz (com bolinha): FM rápido do trinado, sopro e ataque curto."""
    t = t_axis(seconds)
    r = rng(seed)
    wobble = 1.0 + 0.012 * np.sin(2 * np.pi * trill * t + r.uniform(0, 6)) \
        + 0.004 * np.sin(2 * np.pi * 5.0 * t)
    ph = 2 * np.pi * np.cumsum(freq * wobble) / RATE
    tone = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)
    am = 1.0 - 0.35 * (0.5 + 0.5 * np.sin(2 * np.pi * trill * t))
    breath = band(noise(seconds, seed + 1), freq * 0.7, freq * 1.6) * 0.25
    env = np.clip(t / 0.025, 0, 1) * np.clip((seconds - t) / 0.06, 0, 1)
    return (tone * am + breath) * env


def voices(seconds, count, seed, f0=(140, 320), vowel=None, swell=None, jitter=0.03):
    """Multidão: trens de pulsos glotais com vibrato, filtrados por formantes."""
    t = t_axis(seconds)
    r = rng(seed)
    mix = np.zeros_like(t)
    for _ in range(count):
        base = r.uniform(*f0)
        vib = 1.0 + 0.02 * np.sin(2 * np.pi * r.uniform(4, 7) * t + r.uniform(0, 6))
        drift = 1.0 + jitter * np.cumsum(r.normal(0, 1, len(t))) / np.sqrt(len(t)) * 3
        f = base * vib * drift
        ph = np.cumsum(f) / RATE
        saw = 2.0 * (ph - np.floor(ph + 0.5))
        start = r.uniform(0, seconds * 0.15)
        on = np.clip((t - start) / r.uniform(0.05, 0.3), 0, 1)
        mix += saw * on * r.uniform(0.5, 1.0)
    formants = vowel or ([750, 1200, 2600], [110, 140, 220], [1.0, 0.55, 0.25])
    sung = peaks(mix, *formants)
    breath = peaks(noise(seconds, seed + 7), *formants) * 0.6 * count ** 0.5
    out = sung + breath
    if swell is not None:
        out *= swell(t)
    return out


def claps(seconds, rate_per_s, seed, start=0.0):
    t = t_axis(seconds)
    r = rng(seed)
    out = np.zeros_like(t)
    hits = int(rate_per_s * (seconds - start))
    for _ in range(hits):
        at_s = r.uniform(start, seconds - 0.05)
        c = band(noise(0.05, int(r.integers(1 << 30))), 900, 3200) * env_exp(t_axis(0.05), 0.008, 0.0005)
        at(out, c * r.uniform(0.3, 1.0), at_s)
    return out


# --- Sons -------------------------------------------------------------------

def comum():
    save("comum/apito.wav", fade(whistle(0.42, 2250.0, 11), out=0.03))
    # Vibração da torcida: vozes que crescem, palmas e assobios por cima.
    sec = 2.6
    swell = lambda t: np.clip(t / 0.25, 0, 1) * (0.75 + 0.25 * np.clip(t / 0.9, 0, 1)) * np.clip((sec - t) / 1.1, 0, 1)
    crowd = voices(sec, 48, 21, f0=(150, 340), swell=swell)
    crowd /= np.max(np.abs(crowd))
    clap = claps(sec, 60, 22, start=0.2) * np.clip((sec - t_axis(sec)) / 1.2, 0, 1)
    clap /= np.max(np.abs(clap)) + 1e-9
    hoot = np.zeros(int(sec * RATE))
    for k, (s, f) in enumerate([(0.35, 1900), (0.8, 2300)]):
        at(hoot, whistle(0.5, f, 30 + k, trill=7.0) * np.linspace(1, 0.3, int(0.5 * RATE)), s)
    save("comum/torcida_vibra.wav", fade(room(crowd + 0.35 * clap + 0.12 * hoot, 1.2, 23, 0.3), out=0.2))
    # Ambiente: murmúrio de arquibancada em laço de 10 s (fim cruza no começo).
    sec = 10.0
    cross = 1.0
    parts = []
    for k, vowel in enumerate([([700, 1150, 2500], [140, 180, 260], [1.0, 0.5, 0.2]),
                               ([450, 1900, 2600], [120, 200, 260], [1.0, 0.45, 0.2]),
                               ([500, 900, 2400], [120, 160, 260], [1.0, 0.5, 0.2])]):
        slow = lambda t, k=k: 0.6 + 0.4 * np.sin(2 * np.pi * (0.13 + 0.07 * k) * t + k) ** 2
        parts.append(voices(sec + cross, 14, 40 + k, f0=(110, 260), vowel=vowel, swell=slow, jitter=0.08))
    murmur = band(sum(parts), 120, 3500)
    murmur /= np.max(np.abs(murmur))
    n, c = int(sec * RATE), int(cross * RATE)
    loop = murmur[:n].copy()
    ramp = np.linspace(0, 1, c)
    loop[:c] = murmur[:c] * ramp + murmur[n:n + c] * (1 - ramp)
    save("comum/torcida_ambiente.wav", room(loop, 0.8, 44, 0.2), peak_db=-3.0)


def volei():
    # Toque (manchete, levantamento, saque): palma na bola de couro sintético.
    x = thump(0.22, 210.0, 0.03, 101, slap=0.9, slap_band=(900, 5000), slap_decay=0.01, glide=0.4)
    save("volei/toque.wav", fade(room(x, 0.25, 102, 0.12)))
    # Cortada: estalo seco e forte, corpo grave e um pouco de ar.
    t = t_axis(0.4)
    x = thump(0.4, 150.0, 0.05, 103, slap=1.6, slap_band=(700, 7000), slap_decay=0.016, glide=0.5)
    x += 0.35 * band(noise(0.4, 104), 2500, 9000) * env_exp(t, 0.004, 0.0003)
    save("volei/cortada.wav", fade(room(x, 0.35, 105, 0.15)))
    # Bola no chão: baque abafado com um pouco de areia/quadra.
    t = t_axis(0.35)
    x = thump(0.35, 115.0, 0.06, 106, slap=0.45, slap_band=(300, 2200), slap_decay=0.02, glide=0.7)
    x += 0.2 * band(noise(0.35, 107), 1500, 6000) * env_exp(t, 0.05, 0.002)
    save("volei/quique.wav", fade(x))


def tenis():
    # Raquetada: "pock" das cordas (ressonância ~ 560 Hz) com feltro e o aro.
    t = t_axis(0.25)
    x = mode(t, 560, 0.03, 1.0) + mode(t, 1180, 0.018, 0.45) + mode(t, 2450, 0.008, 0.25)
    x += 0.6 * band(noise(0.25, 201), 600, 4000) * env_exp(t, 0.006, 0.0004)
    x += 0.5 * mode(t, 160, 0.03, 1.0, glide=0.5)
    save("tenis/raquetada.wav", fade(room(x, 0.3, 202, 0.1)))
    # Ponto: duas notas de sino brilhantes (mi e si), subindo.
    sec = 0.9
    t = t_axis(sec)
    x = np.zeros_like(t)
    for start, f in [(0.0, 1318.5), (0.11, 1975.5)]:
        tt = t_axis(sec - start)
        note = mode(tt, f, 0.32) + mode(tt, f * 2.0, 0.12, 0.35) + mode(tt, f * 3.01, 0.06, 0.18) \
            + mode(tt, f * 0.5, 0.25, 0.3)
        at(x, note, start)
    save("tenis/ponto.wav", fade(room(x, 0.6, 203, 0.2), out=0.1))


def golfe():
    # Drive: "tink" da cabeça de titânio, estalo agudo e corpo curto.
    t = t_axis(0.5)
    x = mode(t, 3900, 0.05, 0.8) + mode(t, 5600, 0.03, 0.5) + mode(t, 2300, 0.06, 0.35)
    x += 0.9 * band(noise(0.5, 301), 2000, 12000) * env_exp(t, 0.003, 0.0002)
    x += 0.4 * mode(t, 220, 0.02, glide=0.4)
    save("golfe/tacada_drive.wav", fade(room(x, 0.6, 302, 0.18), out=0.08))
    # Putt: "toc" macio do putter.
    t = t_axis(0.2)
    x = mode(t, 1050, 0.025, 1.0) + mode(t, 2200, 0.012, 0.35)
    x += 0.4 * band(noise(0.2, 303), 800, 5000) * env_exp(t, 0.003, 0.0003)
    save("golfe/tacada_putt.wav", fade(x))
    # Bola dura batendo (caminho, pedra, borda do copo): "tic" curto.
    t = t_axis(0.18)
    x = mode(t, 2600, 0.02, 1.0) + mode(t, 4100, 0.01, 0.5)
    x += 0.5 * band(noise(0.18, 304), 2000, 9000) * env_exp(t, 0.002, 0.0002)
    save("golfe/quique.wav", fade(x))
    # Onde a bola cai.
    t = t_axis(0.4)
    save("golfe/chao_grama.wav", fade(
        0.8 * mode(t, 140, 0.03, glide=0.6) + band(noise(0.4, 311), 300, 2500) * env_exp(t, 0.03, 0.003)))
    save("golfe/chao_areia.wav", fade(
        0.4 * mode(t, 120, 0.025, glide=0.6) + band(noise(0.4, 312), 1200, 9000) * env_exp(t, 0.08, 0.004)))
    save("golfe/chao_terra.wav", fade(
        mode(t, 170, 0.035, glide=0.5) + 0.7 * band(noise(0.4, 313), 400, 3000) * env_exp(t, 0.04, 0.002)))
    save("golfe/chao_piso.wav", fade(
        mode(t, 1800, 0.03, 0.8) + mode(t, 3300, 0.015, 0.4) + 0.5 * band(noise(0.4, 314), 2000, 8000) * env_exp(t, 0.004, 0.0003)))
    # Água: "ploc" com gotas.
    sec = 0.7
    t = t_axis(sec)
    x = mode(t, 900, 0.04, 0.6, glide=-1.5) + band(noise(sec, 315), 400, 6000) * env_exp(t, 0.12, 0.004)
    r = rng(316)
    for _ in range(9):
        s = r.uniform(0.06, 0.5)
        at(x, mode(t_axis(0.06), r.uniform(1400, 3200), 0.012, r.uniform(0.15, 0.4), glide=-3.0), s)
    save("golfe/chao_agua.wav", fade(x, out=0.1))


def futebol():
    # Chute: baque fundo de couro e o estalo do peito do pé.
    t = t_axis(0.35)
    x = thump(0.35, 95.0, 0.06, 401, slap=1.1, slap_band=(500, 3500), slap_decay=0.012, glide=0.5)
    x += 0.5 * mode(t, 420, 0.02)
    save("futebol/chute.wav", fade(room(x, 0.3, 402, 0.1)))
    # Quique na grama: baque abafado.
    t = t_axis(0.3)
    x = thump(0.3, 105.0, 0.05, 403, slap=0.35, slap_band=(250, 1500), slap_decay=0.02, glide=0.6)
    x += 0.15 * band(noise(0.3, 404), 800, 4000) * env_exp(t, 0.03)
    save("futebol/quique.wav", fade(x))
    # Bola na rede: rede balançando (ruído chacoalhado) e o baque da bola.
    sec = 0.8
    t = t_axis(sec)
    rattle = 0.55 + 0.45 * np.sin(2 * np.pi * 17 * t * (1 - 0.4 * t)) ** 2
    x = band(noise(sec, 405), 500, 6000) * rattle * env_exp(t, 0.2, 0.01)
    x += 0.7 * thump(sec, 120.0, 0.05, 406, slap=0.3, slap_band=(400, 2000))
    save("futebol/rede.wav", fade(x, out=0.15))


def sinuca():
    # Taco na bola branca: "toc" de couro e madeira.
    t = t_axis(0.2)
    x = mode(t, 1650, 0.02, 1.0) + mode(t, 680, 0.03, 0.5) + mode(t, 3300, 0.008, 0.3)
    x += 0.4 * band(noise(0.2, 501), 900, 6000) * env_exp(t, 0.002, 0.0002)
    save("sinuca/taco.wav", fade(x))
    # Bola na bola: estalo de resina, agudo e seco.
    def click(seed, scale=1.0):
        t = t_axis(0.15)
        r = rng(seed)
        f = r.uniform(3600, 4300) * scale
        y = mode(t, f, 0.012, 1.0) + mode(t, f * 1.52, 0.007, 0.5) + mode(t, f * 0.6, 0.015, 0.25)
        return y + 0.5 * band(noise(0.15, seed + 1), 2500, 12000) * env_exp(t, 0.0012, 0.0001)
    save("sinuca/bolas.wav", fade(click(511)))
    # Quebra: o choque na pirâmide e uma chuva de estalos que se espalham.
    sec = 0.9
    x = np.zeros(int(sec * RATE))
    at(x, 1.6 * click(520, 0.95), 0.0)
    r = rng(521)
    for k in range(16):
        s = 0.01 + r.uniform(0, 0.55) ** 1.6
        at(x, click(530 + k * 3, r.uniform(0.85, 1.15)) * r.uniform(0.15, 0.7) * (1 - s), s)
    t = t_axis(sec)
    x += 0.25 * band(noise(sec, 599), 80, 600) * env_exp(t, 0.25, 0.01)
    save("sinuca/quebra.wav", fade(room(x, 0.4, 522, 0.12), out=0.1))


def bar():
    # Objetos do bar da sinuca: palma, taco no chão, sino, lata, petisco,
    # latido, tampinha, copo, interruptor e botão da jukebox.
    def put(name, x, peak=-3.0):
        save("sinuca/bar_%s.wav" % name, fade(x), peak_db=peak)

    sec = 1.5
    x = np.zeros(int(sec * RATE))
    r = rng(701)
    for k in range(7):
        t = t_axis(0.12)
        clap = band(noise(0.12, 702 + k), 700, 4200) * env_exp(t, 0.014, 0.0006)
        at(x, clap * r.uniform(0.7, 1.0), 0.02 + k * 0.19)
    put("palmas", room(x, 0.4, 710, 0.15))
    x = np.zeros(int(0.9 * RATE))
    for k in range(3):
        t = t_axis(0.25)
        knock = mode(t, 165, 0.05, 1.0) + mode(t, 430, 0.03, 0.6) + mode(t, 960, 0.012, 0.35)
        at(x, knock, 0.02 + k * 0.26)
    put("taco", room(x, 0.3, 711, 0.12))
    t = t_axis(1.6)
    put("sino", sum(mode(t, 2090 * m, d, a) for m, d, a in ((1, 0.55, 1.0), (2.01, 0.35, 0.5), (2.98, 0.22, 0.35), (4.2, 0.1, 0.2))))
    x = np.zeros(int(0.9 * RATE))
    t = t_axis(0.08)
    at(x, mode(t, 2600, 0.01) + band(noise(0.08, 720), 1500, 8000) * env_exp(t, 0.008, 0.0004), 0.01)
    t = t_axis(0.75)
    at(x, 0.5 * band(noise(0.75, 721), 3500, 13000) * env_exp(t, 0.2, 0.01), 0.07)
    put("lata", x)
    x = np.zeros(int(0.6 * RATE))
    for k in range(5):
        t = t_axis(0.1)
        at(x, band(noise(0.1, 730 + k), 900, 6500) * env_exp(t, 0.016, 0.001), 0.01 + k * 0.1)
    put("petisco", x, -6.0)
    x = np.zeros(int(0.65 * RATE))
    for k in range(2):
        t = t_axis(0.2)
        f = 430 + 170 * np.exp(-((t - 0.04) / 0.04) ** 2)
        ph = 2 * np.pi * np.cumsum(f) / RATE
        buzz = sum(np.sin(ph * h) / h for h in range(1, 12))
        yap = peaks(buzz + 0.5 * noise(0.2, 740 + k), (750, 1500, 2600), (260, 380, 600), (1.0, 0.7, 0.3))
        at(x, yap * env_exp(t, 0.055, 0.012), 0.01 + k * 0.27)
    put("latido", x, -5.0)
    t = t_axis(0.16)
    put("tampinha", mode(t, 3900, 0.022) + mode(t, 6100, 0.014, 0.6) + mode(t, 2500, 0.01, 0.4), -8.0)
    t = t_axis(0.7)
    put("copo", mode(t, 2350, 0.16) + mode(t, 4150, 0.1, 0.5) + mode(t, 6400, 0.05, 0.3))
    t = t_axis(0.1)
    put("luz", mode(t, 1500, 0.007) + mode(t, 620, 0.012, 0.6) + 0.4 * band(noise(0.1, 750), 1500, 7000) * env_exp(t, 0.003, 0.0003), -8.0)
    t = t_axis(0.3)
    put("botao", mode(t, 880, 0.05) * (t < 0.12) + np.where(t >= 0.1, mode(np.maximum(t - 0.1, 0), 1320, 0.06), 0), -10.0)


def intro():
    # Whoosh dos cortes: ruído com faixa que sobe e cresce até o corte (fim).
    sec = 0.5
    t = t_axis(sec)
    src = noise(sec, 601)
    x = np.zeros_like(t)
    steps = 10
    for k in range(steps):
        lo = 300 * (1.35 ** k)
        part = band(src, lo, lo * 3.0)
        w = np.exp(-0.5 * ((t / sec - (k + 0.5) / steps) / 0.09) ** 2)
        x += part * w
    x *= np.clip(t / sec, 0, 1) ** 1.6 * np.clip((sec - t) / 0.04, 0, 1)
    save("intro/whoosh.wav", x, peak_db=-3.0)
    # Impacto (título da abertura, terremoto e bomba do golfe): boom grave que
    # desce, estalo e cauda.
    sec = 1.8
    t = t_axis(sec)
    boom = mode(t, 70, 0.35, 1.0, glide=0.25) + mode(t, 45, 0.5, 0.7, glide=0.15)
    crack = band(noise(sec, 602), 1500, 12000) * env_exp(t, 0.025, 0.0005)
    body = band(noise(sec, 603), 100, 1200) * env_exp(t, 0.12, 0.002)
    x = boom + 0.8 * crack + 0.6 * body
    save("comum/impacto.wav", fade(room(x, 1.4, 604, 0.35), out=0.3))


if __name__ == "__main__":
    for make in (comum, volei, tenis, golfe, futebol, sinuca, bar, intro):
        make()
