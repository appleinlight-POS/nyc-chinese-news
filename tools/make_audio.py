#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate the audio broadcast (MP3) from a plain-text news draft.

Usage:
  python tools/make_audio.py --text <draft.txt> --out assets/audio/2026-12-25-am.mp3

Requires: edge-tts (pip install edge-tts), ffmpeg/ffprobe (optional, for
re-encoding to 32kbps mono and probing duration).
"""
import argparse
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_VOICE = "zh-CN-XiaoxiaoNeural"
DEFAULT_RATE = "-5%"
MAX_ATTEMPTS = 3


def log(msg: str) -> None:
    print(msg, flush=True)


def prepare_text(text: str) -> str:
    """Turn the broadcast draft into clean spoken text for TTS."""
    lines = []
    for raw in text.splitlines():
        line = raw.strip()
        if not line:
            continue
        # decorative separators
        if re.fullmatch(r"[=\-—–_*·~]{3,}", line):
            continue
        line = re.sub(r"^#{1,6}\s*", "", line)
        line = re.sub(r"\*\*(.+?)\*\*", r"\1", line)
        line = re.sub(r"^[-•·]\s+", "", line)
        # 【标签】标题 -> 标签，标题 (labels alone are dropped)
        m = re.match(r"^【([^】]+)】\s*(.*)$", line)
        if m:
            tag, rest = m.group(1).strip(), m.group(2).strip()
            if not rest:
                continue
            if tag not in ("开场白", "结束语") and len(tag) <= 8:
                line = "{}，{}".format(tag, rest)
            else:
                line = rest
        # 一、财经 -> 第一板块，财经。
        m = re.match(r"^([一二三四五六七八九十]+)、\s*(.+)$", line)
        if m:
            line = "第{}板块，{}。".format(m.group(1), m.group(2))
        line = line.replace("——", "，").replace("--", "，")
        lines.append(line)
    return "\n".join(lines)


def find_edge_tts():
    cand = Path(sys.executable).parent / "Scripts" / "edge-tts.exe"
    if cand.exists():
        return [str(cand)]
    exe = shutil.which("edge-tts")
    if exe:
        return [exe]
    return [sys.executable, "-m", "edge_tts"]


def probe_duration(path: Path):
    exe = shutil.which("ffprobe")
    if not exe:
        return None
    try:
        r = subprocess.run(
            [exe, "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
            capture_output=True, text=True, timeout=60,
        )
        return round(float(r.stdout.strip()), 1)
    except Exception:
        return None


def synthesize(prep: Path, raw: Path, voice: str, rate: str) -> None:
    base = find_edge_tts()
    cmd = base + [
        "--voice", voice,
        "--rate={}".format(rate),
        "--file", str(prep),
        "--write-media", str(raw),
        "--no-progress",
    ]
    last_err = ""
    for attempt in range(1, MAX_ATTEMPTS + 1):
        if raw.exists():
            try:
                raw.unlink()
            except OSError:
                pass
        r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=900)
        ok = raw.exists() and raw.stat().st_size > 5000
        if ok:
            return
        last_err = (r.stderr or r.stdout or "").strip()[-400:]
        log("make_audio: TTS attempt {}/{} failed (exit {}) {}".format(attempt, MAX_ATTEMPTS, r.returncode, last_err))
        if attempt < MAX_ATTEMPTS:
            time.sleep(3)
    raise RuntimeError("edge-tts failed after {} attempts: {}".format(MAX_ATTEMPTS, last_err))


def reencode(raw: Path, out: Path) -> bool:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        return False
    try:
        r = subprocess.run(
            [ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", str(raw),
             "-ac", "1", "-ar", "24000", "-b:a", "32k", str(out)],
            capture_output=True, text=True, timeout=300,
        )
        return r.returncode == 0 and out.exists() and out.stat().st_size > 5000
    except Exception:
        return False


def main() -> int:
    ap = argparse.ArgumentParser(description="Generate spoken MP3 for the news broadcast")
    ap.add_argument("--text", required=True, help="plain-text draft (UTF-8)")
    ap.add_argument("--out", required=True, help="output mp3 path")
    ap.add_argument("--voice", default=DEFAULT_VOICE, help="edge-tts voice (default %s)" % DEFAULT_VOICE)
    ap.add_argument("--rate", default=DEFAULT_RATE, help="speaking rate, e.g. -5%% (default %s)" % DEFAULT_RATE)
    args = ap.parse_args()

    t0 = time.time()
    src = Path(args.text)
    if not src.exists():
        log("make_audio: ERROR input not found: {}".format(src))
        return 1
    out = Path(args.out)
    if not out.is_absolute():
        out = ROOT / out
    out.parent.mkdir(parents=True, exist_ok=True)

    text = src.read_text(encoding="utf-8")
    spoken = prepare_text(text)
    if len(spoken) < 20:
        log("make_audio: ERROR draft is empty after cleanup")
        return 1

    with tempfile.TemporaryDirectory(prefix="nycnews_tts_") as td:
        tdp = Path(td)
        prep = tdp / "prepared.txt"
        raw = tdp / "raw.mp3"
        prep.write_text(spoken, encoding="utf-8")
        log("make_audio: synthesizing {} chars with {} (rate {}) ...".format(len(spoken), args.voice, args.rate))
        try:
            synthesize(prep, raw, args.voice, args.rate)
        except Exception as e:
            log("make_audio: ERROR {}".format(e))
            return 1
        if not reencode(raw, out):
            shutil.copyfile(raw, out)

    dur = probe_duration(out)
    size_mb = out.stat().st_size / (1024 * 1024)
    try:
        rel = out.resolve().relative_to(ROOT).as_posix()
    except Exception:
        rel = str(out)
    log("make_audio: OK -> {} | duration={}s | size={:.2f}MB | elapsed={:.1f}s".format(
        rel, dur if dur is not None else "?", size_mb, time.time() - t0))
    return 0


if __name__ == "__main__":
    sys.exit(main())
