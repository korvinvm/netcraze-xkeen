#!/usr/bin/env python3
"""Разбор журнала событий роутера: сколько длились обрывы, как часто менялись серверы.

    PYTHONPATH="" uv run --quiet --with paramiko python tools/analyze_events.py
    ... --days 2            # окно в днях (по умолчанию 1)
    ... --json              # ещё и машинный вывод

Читает /opt/var/log/xray-events.log (формат epoch|время|тип|подробности) и, если
событий мало, добирает старый журнал /opt/var/log/xray-sub.log по строкам keeper.
Роутер доступен по SSH: адрес и пароль из SECRETS.md, как в put_file.py.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import socket
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import paramiko

BASE = Path(__file__).resolve().parent.parent
SECRETS = BASE / "SECRETS.md"
EVENTS = "/opt/var/log/xray-events.log"
SUBLOG = "/opt/var/log/xray-sub.log"


def read_secret(key: str) -> str:
    text = SECRETS.read_text(encoding="utf-8", errors="replace")
    m = re.search(rf"^[-*\s]*{key}\s*:\s*(.+)$", text, re.M)
    return m.group(1).strip().strip("`'\"").strip() if m else ""


def connect():
    host = os.getenv("ROUTER_HOST", "192.168.2.1")
    port = int(os.getenv("ROUTER_PORT", "22"))
    user = os.getenv("ROUTER_USER", "admin")
    password = os.getenv("ROUTER_PASS") or read_secret("Пароль")
    kw = {}
    src = os.getenv("ROUTER_SRC", "")
    if src:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(12)
        s.bind((src, 0))
        s.connect((host, port))
        kw["sock"] = s
    c = paramiko.SSHClient()
    c.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    c.connect(host, port=port, username=user, password=password, timeout=25,
              allow_agent=False, look_for_keys=False,
              disabled_algorithms={"pubkeys": ["rsa-sha2-512", "rsa-sha2-256"]}, **kw)
    return c


def fetch(c, path: str, tail: int = 20000) -> str:
    # вход в shell роутера идёт через NDMS: без `exec sh -c` команда уходит в его CLI
    _, o, _ = c.exec_command(f'exec sh -c "tail -n {tail} {path} 2>/dev/null"')
    return o.read().decode("utf-8", "replace")


def parse_events(text: str) -> list[dict]:
    out = []
    for line in text.splitlines():
        parts = line.split("|", 3)
        if len(parts) < 3 or not parts[0].strip().isdigit():
            continue
        kind_detail = parts[2].split(" ", 1) if len(parts) < 4 else [parts[2]]
        detail = parts[3] if len(parts) == 4 else (kind_detail[1] if len(kind_detail) > 1 else "")
        out.append({"ts": int(parts[0]), "iso": parts[1], "kind": kind_detail[0].strip(), "detail": detail.strip()})
    return out


def fallback_from_sublog(text: str) -> list[dict]:
    """Если новый журнал пуст: грубая реконструкция по строкам сторожа."""
    out = []
    pat = re.compile(r"^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d) \[keeper\.sh\] (.*)$")
    for line in text.splitlines():
        m = pat.match(line.strip())
        if not m:
            continue
        try:
            ts = int(datetime.strptime(m.group(1), "%Y-%m-%d %H:%M:%S")
                     .replace(tzinfo=timezone(timedelta(hours=4))).timestamp())
        except ValueError:
            continue
        msg = m.group(2)
        kind = None
        if "туннель не отвечает" in msg or "туннель молчит" in msg or "две пробы подряд" in msg:
            kind = "tunnel_down"
        elif "переключились на" in msg and "отвечает" in msg:
            kind = "switch_ok"
        elif msg.startswith("пробую"):
            kind = "switch_start"
        if kind:
            out.append({"ts": ts, "iso": m.group(1), "kind": kind, "detail": msg})
    return out


def analyze(events: list[dict], since: int) -> dict:
    ev = [e for e in events if e["ts"] >= since]
    ev.sort(key=lambda e: e["ts"])

    # время показываем как записал роутер (у него свой часовой пояс и он может
    # отличаться от ноутбука на час), длительность считаем по epoch
    outages = []
    down_at = None
    down_iso = ""
    for e in ev:
        if e["kind"] == "tunnel_down" and down_at is None:
            down_at = e["ts"]
            down_iso = e["iso"]
        elif e["kind"] == "tunnel_up" and down_at is not None:
            outages.append((down_at, e["ts"], down_iso, e["iso"]))
            down_at = None

    now = int(datetime.now(timezone.utc).timestamp())
    open_outage = (down_at, now, down_iso) if down_at is not None else None

    switches = [e for e in ev if e["kind"] == "switch_ok"]
    starts = [e for e in ev if e["kind"] == "switch_start"]
    scans = [e for e in ev if e["kind"] == "pool_scan"]
    dead = [e for e in ev if e["kind"] in ("pool_dead", "restart_denied", "wan_down")]
    dns_on = [e for e in ev if e["kind"] == "dns_failopen_on"]
    dns_off = [e for e in ev if e["kind"] == "dns_failopen_off"]

    durations = [b - a for a, b, _, _ in outages]
    total_down = sum(durations)
    span = max(now - since, 1)

    return {
        "since": datetime.fromtimestamp(since).strftime("%Y-%m-%d %H:%M"),
        "until": datetime.fromtimestamp(now).strftime("%Y-%m-%d %H:%M"),
        "events": len(ev),
        "outages": [{"from": i1, "to": i2, "sec": b - a} for a, b, i1, i2 in outages],
        "open_outage": open_outage,
        "downtime_sec": total_down,
        "outage_count": len(outages),
        "mttr_sec": round(sum(durations) / len(durations)) if durations else 0,
        "longest_sec": max(durations) if durations else 0,
        "uptime_pct": round(100 * (1 - total_down / span), 3),
        "switches": [{"ts": s["ts"], "iso": s["iso"], "tag": s["detail"].split(" ")[0] if s["detail"] else ""} for s in switches],
        "switch_starts": len(starts),
        "scans": len(scans),
        "problems": [{"iso": d["iso"], "kind": d["kind"], "detail": d["detail"]} for d in dead],
        "dns_failopen": len(dns_on),
        "dns_failopen_off": len(dns_off),
        "switches_per_day": round(len(switches) / max(span / 86400, 0.01), 1),
    }


def report(r: dict) -> str:
    lines = [
        f"**Журнал роутера: {r['since']} → {r['until']}**",
        "",
        f"- обрывов: **{r['outage_count']}**, суммарно **{r['downtime_sec']} с** "
        f"({r['downtime_sec'] / 60:.1f} мин), аптайм **{r['uptime_pct']}%**",
        f"- средний обрыв (MTTR): **{r['mttr_sec']} с**, самый долгий: **{r['longest_sec']} с**",
        f"- смен сервера: **{len(r['switches'])}** (попыток: {r['switch_starts']}, "
        f"сканов пула: {r['scans']}), проблемных событий: {len(r['problems'])}",
        f"- DNS уходил мимо туннеля: **{r['dns_failopen']}** раз",
    ]
    if r["open_outage"]:
        a, b, iso = r["open_outage"]
        lines.append(f"- **туннель лежит прямо сейчас** уже {b - a} с (с {iso[11:]})")
    if r["outages"]:
        lines.append("")
        lines.append("Последние обрывы:")
        for o in r["outages"][-8:]:
            lines.append(f"- {o['from'][5:16]} → {o['sec']} с")
    if r["switches"]:
        lines.append("")
        lines.append("Последние смены сервера:")
        for s in r["switches"][-6:]:
            lines.append(f"- {s['iso'][5:16]} · {s['tag']}")
    if r["problems"]:
        lines.append("")
        lines.append("Что мешало:")
        for p in r["problems"][-6:]:
            lines.append(f"- {p['iso'][5:16]} · {p['kind']}: {p['detail']}")
    return "\n".join(lines)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--days", type=float, default=1.0)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    since = int((datetime.now(timezone.utc) - timedelta(days=args.days)).timestamp())
    c = connect()
    try:
        raw = fetch(c, EVENTS)
        events = parse_events(raw)
        if len(events) < 3:
            events = fallback_from_sublog(fetch(c, SUBLOG))
    finally:
        c.close()

    res = analyze(events, since)
    if args.json:
        print(json.dumps(res, ensure_ascii=False, indent=2))
    else:
        print(report(res))
    return 0


if __name__ == "__main__":
    sys.exit(main())
