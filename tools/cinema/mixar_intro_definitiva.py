"""Builds the opening film (game/ui/boot/films/recanto_sports_intro.ogv) from
the finished intro video and the voice "Recanto Sports... to the game... dan
dan dan" (game/ui/boot/recanto_logo_intro.ogg), mixed into the video's own
sound.

    uv run --with numpy python -I tools/cinema/mixar_intro_definitiva.py \
        VIDEO.mp4 [--ffmpeg PATH] [--out game/ui/boot/films/recanto_sports_intro.ogv]

The mix (measured on intro_definitiva.mp4: 10 s, 117 BPM, -29 LUFS):
- the video's sound is raised to BED_LUFS and, after the last frame, keeps
  playing its last bar (BAR_FROM..VIDEO_END, looped on the bar) under the
  "dan dan dan", then fades out;
- the voice is filtered to sit in that bed (high-pass, less low-mid boom,
  a little presence, gentle compression, a short room) and placed so the
  first "dan" (VOICE_HIT into the cue) lands on the beat HIT_AT, the beat
  the title card slams in on (film_intro.gd VOICE_HIT_AT): "Recanto
  Sports... to the game" plays over golf and volleyball, before the card;
- the bed ducks DUCK_DB under the voice; the whole mix is set to
  MIX_LUFS (the old film's level) with a limiter at -1.5 dBFS;
- the picture holds its last frame for as long as the sound lasts, so the
  sound plays out under the title card; it is scaled to FILM_SIZE. The
  video is 1280x720: for a sharper film, upscale its frames first with
  Real-ESRGAN (realesr-animevideov3, x2) and pass the folder as --frames:

    ffmpeg -i VIDEO.mp4 -fps_mode passthrough src/%04d.png
    realesrgan-ncnn-vulkan -i src -o up -n realesr-animevideov3 -s 2
    ... mixar_intro_definitiva.py VIDEO.mp4 --frames up
"""
import argparse
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

RATE = 48000
## The film is cut on this frame (counted from 1, 24 fps) and holds it under
## the title card: the volleyball still in the air, before it hits the net
## (it touches the tape at 234; 240, the video's last, catches it broken by
## its motion blur against the net). The video's own sound stops there too,
## so the hit is not heard under the card (film_intro.gd TITLE_AT).
HOLD_FRAME = 232
VIDEO_END = HOLD_FRAME / 24.0
## The title card's picture: the top of the jump, held two frames by the
## video (225 = 226), so hands and feet have no motion blur. A still shows
## what motion hides, and an upscaler's guesses read as AI art there: the
## card mixes the general model (realesrgan-x4plus, x4, CARD_AI share)
## with a plain Lanczos + CAS sharpen of the source frame.
CARD_FRAME = 225
CARD_AI = 0.55
## The video's beat (s) and the start of its last bar (beats at 7.98 .. 9.53).
BEAT = 60.0 / 117.1875
BAR_FROM = VIDEO_END - 4 * BEAT
## The first "dan" in the voice cue (abertura.gd DANS[0]), and the beat it
## lands on in the film: the title card's slam.
VOICE_HIT = 4.11
HIT_AT = 10.55
## The bed's fade after the dans: from, to (film seconds).
FADE_FROM = HIT_AT + 0.5
FADE_TO = HIT_AT + 1.5
BED_LUFS = -21.0
VOICE_LUFS = -17.5
DUCK_DB = 6.0
MIX_LUFS = -18.0
## The film's picture size (the game's 1920x1080) and Theora quality (0-10).
FILM_SIZE = "1920:1080"
VIDEO_QUALITY = 9
## Silence after the voice's last "dan" rings out.
TAIL = 0.6
VOICE_FILTER = ",".join([
    "highpass=f=90",
    "equalizer=f=280:t=q:w=1.1:g=-3.5",
    "equalizer=f=3200:t=q:w=1.0:g=2.0",
    "acompressor=threshold=-20dB:ratio=3:attack=8:release=120:makeup=2",
    "aecho=0.85:0.5:38|61:0.22|0.14",
])


def run(ffmpeg, *args):
    subprocess.run([ffmpeg, "-v", "error", "-y", *args], check=True)


def decode(ffmpeg, path, out, filt=None):
    args = ["-i", path, "-vn", "-ac", "2", "-ar", str(RATE)]
    if filt:
        args += ["-af", filt]
    run(ffmpeg, *args, "-c:a", "pcm_f32le", out)
    return read_wav(ffmpeg, out)


def read_wav(ffmpeg, path):
    raw = path + ".raw"
    run(ffmpeg, "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(RATE), raw)
    data = np.fromfile(raw, dtype=np.float32).reshape(-1, 2).astype(np.float64)
    os.remove(raw)
    return data


def write_wav(path, data):
    pcm = np.clip(data, -1.0, 1.0)
    pcm = (pcm * 32767.0).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


def loudness(ffmpeg, data, tmp):
    path = os.path.join(tmp, "measure.wav")
    write_wav(path, data / max(1.0, np.abs(data).max()))
    scale = max(1.0, np.abs(data).max())
    out = subprocess.run([ffmpeg, "-hide_banner", "-i", path, "-af", "ebur128",
                          "-f", "null", "-"], capture_output=True, text=True).stderr
    value = [line for line in out.splitlines() if line.strip().startswith("I:")][-1]
    return float(value.split()[1]) + 20 * np.log10(scale)


def to_lufs(ffmpeg, data, target, tmp):
    return data * 10 ** ((target - loudness(ffmpeg, data, tmp)) / 20.0)


def envelope(data, attack, release):
    level = np.abs(data).max(axis=1)
    env = np.zeros_like(level)
    a = np.exp(-1.0 / (attack * RATE))
    r = np.exp(-1.0 / (release * RATE))
    held = 0.0
    for i, x in enumerate(level):
        k = a if x > held else r
        held = k * held + (1 - k) * x
        env[i] = held
    return env


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("video")
    parser.add_argument("--voice", default="game/ui/boot/recanto_logo_intro.ogg")
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--out", default="game/ui/boot/films/recanto_sports_intro.ogv")
    parser.add_argument("--wav", help="also write the mix here")
    parser.add_argument("--frames", help="the video's frames upscaled (folder of 0001.png...), "
                        "used for the picture instead of the video's own")
    parser.add_argument("--fps", type=float, default=24.0, help="frame rate of --frames")
    parser.add_argument("--card", help="also write the title card's picture (frame CARD_FRAME, "
                        "at FILM_SIZE) here, e.g. game/ui/boot/films/recanto_intro_cartao.png")
    parser.add_argument("--card-from", help="frame CARD_FRAME upscaled on its own with "
                        "realesrgan-x4plus (without it the card is Lanczos + CAS only)")
    opts = parser.parse_args()
    ff = opts.ffmpeg
    with tempfile.TemporaryDirectory() as tmp:
        bed = decode(ff, opts.video, os.path.join(tmp, "bed.wav"))[: int(VIDEO_END * RATE)]
        voice = decode(ff, opts.voice, os.path.join(tmp, "voice.wav"), VOICE_FILTER)
        voice_at = HIT_AT - VOICE_HIT
        total = int((voice_at + len(voice) / RATE + TAIL) * RATE)

        # The bed: the video's sound, then its last bar looped (crossfaded).
        bar = bed[int(BAR_FROM * RATE):]
        cross = int(0.03 * RATE)
        ramp = np.linspace(0.0, 1.0, cross)[:, None]
        long_bed = np.zeros((total, 2))
        long_bed[: len(bed)] = bed
        at = len(bed)
        while at < total:
            piece = bar.copy()
            piece[:cross] *= ramp
            long_bed[at - cross: at] *= 1.0 - ramp
            end = min(total, at - cross + len(piece))
            long_bed[at - cross: end] += piece[: end - (at - cross)]
            at = end
        t = np.arange(total) / RATE
        fade = np.clip((FADE_TO - t) / (FADE_TO - FADE_FROM), 0.0, 1.0)
        long_bed *= (np.sin(fade * np.pi / 2) ** 2)[:, None]
        long_bed = to_lufs(ff, long_bed, BED_LUFS, tmp)

        # The voice, on the beat, at its level over the bed.
        placed = np.zeros((total, 2))
        start = int(voice_at * RATE)
        placed[start: start + len(voice)] = voice[: total - start]
        placed = to_lufs(ff, placed[start:], VOICE_LUFS, tmp)
        placed = np.vstack([np.zeros((start, 2)), placed])

        # Duck the bed under the voice.
        env = envelope(placed, 0.01, 0.25)
        duck = np.clip(env / (np.percentile(env[env > 1e-4], 70) + 1e-9), 0.0, 1.0)
        long_bed *= (10 ** (-DUCK_DB * duck / 20.0))[:, None]

        mix = to_lufs(ff, long_bed + placed, MIX_LUFS, tmp)
        ceiling = 10 ** (-1.5 / 20.0)
        mix_path = opts.wav or os.path.join(tmp, "mix.wav")
        write_wav(os.path.join(tmp, "pre.wav"), mix / max(1.0, np.abs(mix).max()))
        gain_db = 20 * np.log10(max(1.0, np.abs(mix).max()))
        run(ff, "-i", os.path.join(tmp, "pre.wav"), "-af",
            f"volume={gain_db:.3f}dB,alimiter=limit={ceiling:.4f}:attack=2:release=60:level=false",
            "-c:a", "pcm_s16le", mix_path)
        seconds = total / RATE
        picture = ["-i", opts.video]
        if opts.frames:
            picture = ["-framerate", str(opts.fps), "-i", os.path.join(opts.frames, "%04d.png")]
        hold = seconds - HOLD_FRAME / opts.fps + 0.1
        run(ff, *picture, "-i", mix_path, "-map", "0:v:0", "-map", "1:a:0",
            "-vf", f"trim=end_frame={HOLD_FRAME},setpts=PTS-STARTPTS,"
                   f"scale={FILM_SIZE}:flags=lanczos,format=yuv420p,"
                   f"tpad=stop_mode=clone:stop_duration={hold:.3f}",
            "-t", f"{seconds:.3f}", "-c:v", "libtheora", "-q:v", str(VIDEO_QUALITY),
            "-c:a", "libvorbis", "-q:a", "6", opts.out)
        if opts.card:
            plain = ["-i", opts.video, "-vf",
                     f"select=eq(n\\,{CARD_FRAME - 1}),scale={FILM_SIZE}:flags=lanczos,cas=strength=0.7",
                     "-frames:v", "1"]
            if opts.card_from:
                sharp = os.path.join(tmp, "card_plain.png")
                run(ff, *plain, sharp)
                run(ff, "-i", opts.card_from, "-i", sharp, "-filter_complex",
                    f"[0]scale={FILM_SIZE}:flags=lanczos[a];"
                    f"[a][1]blend=all_expr='A*{CARD_AI}+B*{1 - CARD_AI:.2f}'", opts.card)
            else:
                run(ff, *plain, opts.card)
        print(f"{opts.out}: {seconds:.2f} s, voice at {voice_at:.2f} s, "
              f"mix {loudness(ff, read_wav(ff, mix_path), tmp):.1f} LUFS")


if __name__ == "__main__":
    sys.exit(main())
