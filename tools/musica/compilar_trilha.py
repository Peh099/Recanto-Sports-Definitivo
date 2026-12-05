#!/usr/bin/env python3
"""Compila faixas geradas por compor_eletrofunk.gd (_L.raw/_R.raw) ou importa
faixas externas (.wav/.mp3/.ogg) para game/audio/musica/*.ogg (44.1 kHz, Vorbis q6).

Uso:
  # Compilar faixas sintetizadas pelo Godot:
  python3 tools/musica/compilar_trilha.py raw /tmp/trilha_raw game/audio/musica eletrofunk_sinuca eletrofunk_golfe mtg_recanto_baile mtg_quadra_drop

  # Importar faixa gravada/gratuita normalizada para ~-16 LUFS:
  python3 tools/musica/compilar_trilha.py import minha_musica.mp3 game/audio/musica/minha_musica.ogg
"""
import array
import math
import os
import subprocess
import sys
import tempfile
import wave

SR = 44100
TARGET_RMS = 0.17


def encode_wav_to_ogg(wav_path: str, ogg_path: str) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(ogg_path)), exist_ok=True)
    cmd = [
        "gst-launch-1.0", "-q",
        "filesrc", f"location={wav_path}",
        "!", "wavparse",
        "!", "audioconvert",
        "!", "audioresample",
        "!", f"audio/x-raw,rate={SR},channels=2",
        "!", "vorbisenc", "quality=0.6",
        "!", "oggmux",
        "!", "filesink", f"location={ogg_path}",
    ]
    subprocess.run(cmd, check=True)


def raw_pair_to_ogg(raw_dir: str, out_dir: str, name: str) -> None:
    l_path = os.path.join(raw_dir, f"{name}_L.raw")
    r_path = os.path.join(raw_dir, f"{name}_R.raw")
    left = array.array("f")
    right = array.array("f")
    with open(l_path, "rb") as fl:
        left.frombytes(fl.read())
    with open(r_path, "rb") as fr:
        right.frombytes(fr.read())
    n = min(len(left), len(right))
    pcm = array.array("h", [0]) * (n * 2)
    for i in range(n):
        lv = max(-1.0, min(1.0, left[i]))
        rv = max(-1.0, min(1.0, right[i]))
        pcm[2 * i] = int(lv * 32767.0)
        pcm[2 * i + 1] = int(rv * 32767.0)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        wav_path = tmp.name
    try:
        with wave.open(wav_path, "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(pcm.tobytes())
        ogg_path = os.path.join(out_dir, f"{name}.ogg")
        encode_wav_to_ogg(wav_path, ogg_path)
        size_kb = os.path.getsize(ogg_path) / 1024.0
        print(f"OGG_OK {ogg_path} ({n / SR:.1f}s, {size_kb:.0f} KB)")
    finally:
        if os.path.exists(wav_path):
            os.remove(wav_path)


def import_external_to_ogg(src_path: str, ogg_path: str) -> None:
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp_in:
        decoded_wav = tmp_in.name
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp_norm:
        norm_wav = tmp_norm.name
    try:
        cmd_dec = [
            "gst-launch-1.0", "-q",
            "filesrc", f"location={src_path}",
            "!", "decodebin",
            "!", "audioconvert",
            "!", "audioresample",
            "!", f"audio/x-raw,format=S16LE,rate={SR},channels=2",
            "!", "wavenc",
            "!", "filesink", f"location={decoded_wav}",
        ]
        subprocess.run(cmd_dec, check=True)
        with wave.open(decoded_wav, "rb") as wf:
            samples = array.array("h")
            samples.frombytes(wf.readframes(wf.getnframes()))
        sq = sum((s / 32768.0) ** 2 for s in samples)
        rms = math.sqrt(sq / max(1, len(samples)))
        gain = TARGET_RMS / max(rms, 1e-4)
        norm = array.array("h", [
            int(max(-1.0, min(1.0, math.tanh((s / 32768.0) * gain) * 0.74)) * 32767.0)
            for s in samples
        ])
        with wave.open(norm_wav, "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(norm.tobytes())
        encode_wav_to_ogg(norm_wav, ogg_path)
        size_kb = os.path.getsize(ogg_path) / 1024.0
        print(f"IMPORT_OK {ogg_path} ({len(samples) / 2 / SR:.1f}s, {size_kb:.0f} KB)")
    finally:
        for p in (decoded_wav, norm_wav):
            if os.path.exists(p):
                os.remove(p)


def main() -> None:
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    mode = sys.argv[1]
    if mode == "raw":
        raw_dir, out_dir = sys.argv[2], sys.argv[3]
        names = sys.argv[4:]
        for name in names:
            raw_pair_to_ogg(raw_dir, out_dir, name)
    elif mode == "import":
        import_external_to_ogg(sys.argv[2], sys.argv[3])
    else:
        print(f"Modo desconhecido: {mode}")
        sys.exit(1)


if __name__ == "__main__":
    main()
