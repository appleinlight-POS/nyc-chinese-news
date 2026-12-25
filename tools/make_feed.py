#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Rebuild feed.xml (podcast RSS 2.0 + iTunes tags) from archive pages + MP3s."""
import html
import re
import shutil
import subprocess
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ARCHIVE = ROOT / "archive"
AUDIO = ROOT / "assets" / "audio"
COVER = ROOT / "assets" / "cover.jpg"
SITE = "https://appleinlight-pos.github.io/nyc-chinese-news/"
SITE_NAME = "纽约华人社区新闻播报"

LABELS = {"am": "早间版", "pm": "晚间版", "special": "特刊"}
HOURS = {"am": 6, "pm": 22, "special": 8}
ORDER = {"special": 1, "am": 2, "pm": 3}

MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
DAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]


def et_offset_hours(local_dt: datetime) -> int:
    """US Eastern offset (-5 EST / -4 EDT) without tzdata."""
    def nth_sunday(year: int, month: int, n: int) -> int:
        first = datetime(year, month, 1)
        offset = (6 - first.weekday()) % 7
        return 1 + offset + 7 * (n - 1)

    dst_start = datetime(local_dt.year, 3, nth_sunday(local_dt.year, 3, 2), 2)
    dst_end = datetime(local_dt.year, 11, nth_sunday(local_dt.year, 11, 1), 2)
    return -4 if dst_start <= local_dt < dst_end else -5


def rfc822(dt_utc: datetime) -> str:
    return "{}, {:02d} {} {:04d} {:02d}:{:02d}:{:02d} +0000".format(
        DAYS[dt_utc.weekday()], dt_utc.day, MONTHS[dt_utc.month - 1],
        dt_utc.year, dt_utc.hour, dt_utc.minute, dt_utc.second)


def esc(s: str) -> str:
    return html.escape(s, quote=True)


def probe_duration(path: Path):
    exe = shutil.which("ffprobe")
    if not exe:
        return None
    try:
        r = subprocess.run(
            [exe, "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
            capture_output=True, text=True, timeout=60,
        )
        return max(1, int(round(float(r.stdout.strip()))))
    except Exception:
        return None


def main() -> int:
    episodes = []
    if ARCHIVE.exists():
        for page in sorted(ARCHIVE.glob("*.html")):
            m = re.match(r"^(\d{4})-(\d{2})-(\d{2})-(am|pm|special)$", page.stem)
            if not m:
                continue
            y, mo, d, ed = int(m.group(1)), int(m.group(2)), int(m.group(3)), m.group(4)
            base = page.stem
            mp3 = AUDIO / (base + ".mp3")
            if not mp3.exists():
                continue
            page_html = page.read_text(encoding="utf-8", errors="replace")
            tm = re.search(r"<h1>(.*?)</h1>", page_html, re.S)
            title = html.unescape(re.sub(r"<[^>]+>", "", tm.group(1))).strip() if tm else SITE_NAME
            local_dt = datetime(y, mo, d, HOURS[ed], 0, 0)
            offset = et_offset_hours(local_dt)
            utc_dt = local_dt - timedelta(hours=offset)
            date_cn = "{}年{}月{}日".format(y, mo, d)
            episodes.append({
                "base": base,
                "title": title,
                "date_cn": date_cn,
                "label": LABELS[ed],
                "sort_key": (y, mo, d, ORDER[ed]),
                "pub": rfc822(utc_dt),
                "url": SITE + "archive/" + base + ".html",
                "mp3": mp3,
                "dur": probe_duration(mp3),
                "size": mp3.stat().st_size,
                "desc": "{} · {}。纽约华人社区财经、科技、移民政策与社区安全语音播报。".format(date_cn, LABELS[ed]),
            })

    episodes.sort(key=lambda e: e["sort_key"], reverse=True)
    now_rfc = rfc822(datetime.now(timezone.utc).replace(microsecond=0))

    channel = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd" xmlns:atom="http://www.w3.org/2005/Atom">',
        '  <channel>',
        '    <title>{}</title>'.format(esc(SITE_NAME)),
        '    <link>{}</link>'.format(esc(SITE)),
        '    <atom:link href="{}" rel="self" type="application/rss+xml"/>'.format(esc(SITE + "feed.xml")),
        '    <language>zh-cn</language>',
        '    <description>{}</description>'.format(esc("每天纽约时间 6:00 早间版、22:00 晚间版，纽约华人社区财经、科技、移民政策与社区犯罪安全语音播报。")),
        '    <lastBuildDate>{}</lastBuildDate>'.format(now_rfc),
        '    <generator>nyc-chinese-news tools/make_feed.py</generator>',
        '    <itunes:author>{}</itunes:author>'.format(esc(SITE_NAME)),
        '    <itunes:summary>{}</itunes:summary>'.format(esc("每天两期（6:00 / 22:00 纽约时间）的纽约华人社区新闻语音播报：财经、科技、移民政策、社区犯罪与安全。")),
        '    <itunes:type>episodic</itunes:type>',
        '    <itunes:explicit>false</itunes:explicit>',
        '    <itunes:category text="News"><itunes:category text="Daily News"/></itunes:category>',
        '    <itunes:owner>',
        '      <itunes:name>{}</itunes:name>'.format(esc(SITE_NAME)),
        '      <itunes:email>huijialuo2026@gmail.com</itunes:email>',
        '    </itunes:owner>',
    ]
    if COVER.exists():
        cover_url = SITE + "assets/cover.jpg"
        channel.append('    <itunes:image href="{}"/>'.format(esc(cover_url)))
        channel.append('    <image><url>{}</url><title>{}</title><link>{}</link></image>'.format(esc(cover_url), esc(SITE_NAME), esc(SITE)))

    for ep in episodes:
        enclosure = SITE + "assets/audio/" + ep["base"] + ".mp3"
        channel.append('    <item>')
        channel.append('      <title>{}</title>'.format(esc(ep["date_cn"] + ep["label"] + "｜" + ep["title"])))
        channel.append('      <link>{}</link>'.format(esc(ep["url"])))
        channel.append('      <guid isPermaLink="true">{}</guid>'.format(esc(ep["url"])))
        channel.append('      <pubDate>{}</pubDate>'.format(ep["pub"]))
        channel.append('      <description>{}</description>'.format(esc(ep["desc"])))
        channel.append('      <itunes:title>{}</itunes:title>'.format(esc(ep["title"])))
        channel.append('      <itunes:summary>{}</itunes:summary>'.format(esc(ep["desc"])))
        channel.append('      <itunes:explicit>false</itunes:explicit>')
        if ep["dur"]:
            channel.append('      <itunes:duration>{}</itunes:duration>'.format(ep["dur"]))
        channel.append('      <enclosure url="{}" length="{}" type="audio/mpeg"/>'.format(esc(enclosure), ep["size"]))
        channel.append('    </item>')
    channel += ['  </channel>', '</rss>', '']

    out = ROOT / "feed.xml"
    out.write_text("\n".join(channel), encoding="utf-8", newline="\n")
    print("make_feed: wrote feed.xml ({} episodes{})".format(
        len(episodes), ", latest=" + episodes[0]["base"] if episodes else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
