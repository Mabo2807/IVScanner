#!/usr/bin/env python3
"""
Erzeugt Shared/BaseStats.json mit ALLEN Spezies:
  - Basiswerte:  PokeMiners Game Master (immer aktuell, community-gepflegt)
  - Deutsche Namen: PokeAPI-CSV (language_id 6 = Deutsch)

Nutzung (auf dem Mac, keine Abhängigkeiten nötig):
    python3 scripts/build_basestats.py
"""

import csv
import io
import json
import re
import urllib.request
from pathlib import Path

GM_URL = "https://raw.githubusercontent.com/PokeMiners/game_masters/master/latest/latest.json"
NAMES_URL = "https://raw.githubusercontent.com/PokeAPI/pokeapi/master/data/v2/csv/pokemon_species_names.csv"
OUT = Path(__file__).resolve().parent.parent / "Shared" / "BaseStats.json"

GERMAN = "6"
ENGLISH = "9"


def fetch(url: str) -> bytes:
    print(f"Lade {url} ...")
    with urllib.request.urlopen(url, timeout=120) as r:
        return r.read()


def load_names() -> tuple[dict, dict]:
    de, en = {}, {}
    text = fetch(NAMES_URL).decode("utf-8")
    for row in csv.DictReader(io.StringIO(text)):
        sid = int(row["pokemon_species_id"])
        if row["local_language_id"] == GERMAN:
            de[sid] = row["name"]
        elif row["local_language_id"] == ENGLISH:
            en[sid] = row["name"]
    return de, en


def load_stats() -> dict:
    """dex_id -> (atk, def, sta) – nur Grundformen, keine Megas/Kostüme."""
    data = json.loads(fetch(GM_URL))
    stats: dict[int, tuple] = {}
    pattern = re.compile(r"^V(\d{4})_POKEMON_([A-Z0-9_]+)$")

    for item in data:
        tid = item.get("templateId", "")
        m = pattern.match(tid)
        if not m:
            continue
        ps = item.get("data", {}).get("pokemonSettings")
        if not ps:
            continue

        # Sonderformen überspringen (Mega, Kostüme, regionale Varianten etc.)
        form = ps.get("form", "")
        if form and not form.endswith("_NORMAL"):
            continue

        s = ps.get("stats", {})
        if not all(k in s for k in ("baseAttack", "baseDefense", "baseStamina")):
            continue

        dex = int(m.group(1))
        if dex not in stats:  # erste (Normal-)Form gewinnt
            stats[dex] = (s["baseAttack"], s["baseDefense"], s["baseStamina"])

    return stats


def main():
    de_names, en_names = load_names()
    stats = load_stats()

    entries = []
    for dex in sorted(stats):
        if dex not in de_names:
            continue
        atk, dfn, sta = stats[dex]
        entries.append({
            "id": dex,
            "de": de_names[dex],
            "en": en_names.get(dex, de_names[dex]),
            "atk": atk,
            "def": dfn,
            "sta": sta,
        })

    OUT.write_text(
        json.dumps({"entries": entries}, ensure_ascii=False, indent=1),
        encoding="utf-8",
    )
    print(f"OK: {len(entries)} Spezies -> {OUT}")


if __name__ == "__main__":
    main()
