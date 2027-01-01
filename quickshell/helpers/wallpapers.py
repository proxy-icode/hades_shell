"""Index local wallpapers and make one bounded preview per request."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


def cache_key(path, stat):
    return hashlib.sha256(os.fsencode(path) + f":{stat.st_mtime_ns}:{stat.st_size}".encode()).hexdigest()


def lock_frame(source, cache, prepare):
    """Only a selection or unlock may start a decoder. Lock requests are read-only."""
    if not source.is_file():
        return None
    key = cache_key(source, source.stat())
    target = cache / (key + ".jpg")
    if target.is_file() and target.stat().st_size:
        return target
    if not prepare:
        return None

    cache.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=cache) as folder:
        temp = Path(folder) / "frame.jpg"
        subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y",
                        "-protocol_whitelist", "file", "-threads", "1", "-i", str(source),
                        "-map", "0:V:0", "-frames:v", "1", "-threads", "1",
                        "-q:v", "2", "-update", "1", temp], check=True, timeout=12)
        if not os.path.getsize(temp) or cache_key(source, source.stat()) != key:
            return None
        temp.replace(target)

    # Bound this separate, full-resolution cache to four recent selections.
    if not cache.is_symlink():
        try:
            old = [p for p in cache.glob("*.jpg") if p != target and not p.is_symlink()
                   and re.fullmatch(r"[0-9a-f]{64}\.jpg", p.name)]
            for path in sorted(old, key=lambda p: p.stat().st_mtime_ns, reverse=True)[3:]:
                path.unlink()
        except OSError:
            pass
    return target


def library(root, cache):
    try:
        cache.mkdir(mode=0o700, parents=True, exist_ok=True)
    except OSError:
        cache = None  # Browsing and selection still work without previews.
    entries = []
    errors = []
    for folder, dirs, files in os.walk(root, onerror=errors.append):
        dirs[:] = [d for d in dirs if not d.startswith(".")]
        for name in files:
            path = Path(folder) / name
            if name.startswith(".") or path.suffix.lower() not in {
                ".jpg", ".jpeg", ".png", ".avif", ".mp4", ".webm", ".mkv", ".mov"
            }:
                continue
            try:
                if not path.is_file():
                    continue
                stat = path.stat()
            except OSError as error:
                errors.append(error)
                continue
            key = cache_key(path, stat)
            preview = cache / (key + ".jpg") if cache else None
            entries.append(dict(path=str(path), name=name, preview=str(preview) if preview else "",
                                cached=bool(preview and preview.is_file())))
    # Only prune generated thumbnails after a complete scan.
    if cache and not errors and not cache.is_symlink():
        current = {item["preview"] for item in entries}
        for path in cache.glob("*.jpg"):
            if str(path) in current or not re.fullmatch(r"[0-9a-f]{64}\.jpg", path.name):
                continue
            try:
                if not path.is_symlink() and path.is_file():
                    path.unlink()
            except OSError:
                pass
    return sorted(entries, key=lambda entry: entry["name"].casefold())


if __name__ == "__main__":
    cache_home = os.getenv("XDG_CACHE_HOME") or Path.home() / ".cache"
    if len(sys.argv) == 3 and sys.argv[1] in ("--prepare-frame", "--cached-frame"):
        try:
            frame = lock_frame(Path(sys.argv[2]), Path(cache_home) / "quickshell/lock-frames",
                               sys.argv[1] == "--prepare-frame")
            if frame:
                print(frame)
        except (OSError, subprocess.SubprocessError):
            sys.exit(1)
    elif len(sys.argv) == 1:
        print(json.dumps(library(Path.home() / "Pictures/Wallpapers",
                                 Path(cache_home) / "quickshell/wallpapers")))
    else:
        # Replace this process so the picker can cancel the decoder directly.
        source, target = sys.argv[1:]
        os.execlp("ffmpeg", "ffmpeg", "-nostdin", "-v", "error", "-y",
                  "-protocol_whitelist", "file", "-threads", "1", "-i", source,
                  "-map", "0:v:0", "-frames:v", "1", "-filter_threads", "1",
                  "-vf", "scale=288:162:force_original_aspect_ratio=increase,crop=288:162",
                  "-threads", "1", "-q:v", "4", "-update", "1", "-atomic_writing", "1", target)
