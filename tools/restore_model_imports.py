"""Restore the original model imports referenced by this project."""
import argparse
import hashlib
import re
import struct
from pathlib import Path


def pack_entries(data):
    if data[:4] != b"GDPC":
        raise ValueError("Expected a Godot PCK file.")
    version, _, _, _, flags = struct.unpack_from("<5I", data, 4)
    if (version, flags) != (4, 2):
        raise ValueError("Expected an unencrypted Godot PCK version 4.")
    base, index = struct.unpack_from("<QQ", data, 24)
    count, = struct.unpack_from("<I", data, index)
    entries = {}
    pos = index + 4
    for _ in range(count):
        length, = struct.unpack_from("<I", data, pos)
        pos += 4
        name = data[pos:pos + length].rstrip(b"\0").decode()
        pos += length
        offset, size, md5, flags = struct.unpack_from("<QQ16sI", data, pos)
        entries[name] = (offset, size, md5, flags)
        pos += 36
    return base, index, entries


def append_files(data, files):
    base, index, entries = pack_entries(data)
    out = bytearray(data[:index])
    for name, (payload, flags) in files.items():
        if name in entries:
            raise ValueError(f"Duplicate entry in export: {name}")
        out.extend(b"\0" * (-len(out) % 16))
        entries[name] = (len(out) - base, len(payload), hashlib.md5(payload).digest(), flags)
        out.extend(payload)
    out.extend(b"\0" * (-len(out) % 16))
    index = len(out)
    out.extend(struct.pack("<I", len(entries)))
    for name, (offset, size, checksum, flags) in sorted(entries.items()):
        path = name.encode()
        path += b"\0" * (-len(path) % 4)
        out.extend(struct.pack("<I", len(path)))
        out.extend(path)
        out.extend(struct.pack("<QQ16sI", offset, size, checksum, flags))
        start = base + offset
        if hashlib.md5(out[start:start + size]).digest() != checksum:
            raise ValueError(f"Invalid checksum in export for {name}")
    struct.pack_into("<Q", out, 32, index)
    return out


def model_paths(repo):
    for metadata in sorted((repo / "game").rglob("*.blend.import")):
        if metadata.with_suffix("").exists():
            continue
        mapping = re.search(r'^path="res://(\.godot/imported/[^"]+)"',
                            metadata.read_text(encoding="utf-8"), re.MULTILINE)
        if not mapping:
            raise ValueError(f"Missing import path in {metadata}")
        yield metadata.relative_to(repo).as_posix(), mapping[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path, help="Recanto-Sports.pck from V19.7")
    parser.add_argument("--export", type=Path, help="Patch the exported PCK instead of the editor cache")
    args = parser.parse_args()
    repo = Path(__file__).resolve().parent.parent
    original = args.original.read_bytes()
    base, _, entries = pack_entries(original)

    if args.export and args.original.resolve() == args.export.resolve():
        parser.error("The export must be a separate file from the original V19.7 PCK.")
    export = args.export.read_bytes() if args.export else None
    exported_names = pack_entries(export)[2] if export is not None else {}
    files = {}
    for metadata, cache in model_paths(repo):
        names = (metadata, cache) if export is not None else (cache,)
        for name in names:
            if name in exported_names:
                continue
            offset, size, checksum, flags = entries[name]
            start = base + offset
            payload = original[start:start + size]
            if hashlib.md5(payload).digest() != checksum:
                raise ValueError(f"Invalid checksum for {name}")
            files[name] = payload, flags

    if export is None:
        for name, (payload, _) in files.items():
            path = repo / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(payload)
    elif files:
        staged = args.export.with_suffix(".pck.tmp")
        staged.write_bytes(append_files(export, files))
        staged.replace(args.export)
    print(f"Restored {len(files)} model import files.")


if __name__ == "__main__":
    main()
