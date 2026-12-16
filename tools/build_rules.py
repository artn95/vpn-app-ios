#!/usr/bin/env python3
"""Builds Packages/AnywhereRules/Sources/AnywhereRules/Resources/Rules.db.

Sources (downloaded at build time of the database, not of the app):
- v2fly/domain-list-community (MIT): domain lists for ads, services, countries.
- ipverse/rir-ip (CC0): country IP ranges.
- ipverse/asn-ip (CC0): IP ranges of service networks (Telegram).
Run: python3 tools/build_rules.py
"""
import json, os, re, sqlite3, sys, urllib.request

DLC = "https://raw.githubusercontent.com/v2fly/domain-list-community/master/data/"
RIR = "https://raw.githubusercontent.com/ipverse/rir-ip/master/country/{cc}/{v}-aggregated.txt"
ASN = "https://raw.githubusercontent.com/ipverse/asn-ip/master/as/{asn}/{v}-aggregated.txt"

IP4, IP6, SUFFIX, KEYWORD = 0, 1, 2, 3

SERVICES = {  # source name in the app -> domain-list-community lists, ASNs
    "Google": (["google"], []),
    "Telegram": (["telegram"], [62041, 62014, 59930, 44907, 211157]),
    "Netflix": (["netflix"], []),
    "YouTube": (["youtube"], []),
    "TikTok": (["tiktok"], []),
    "ChatGPT": (["openai"], []),
    "Claude": (["anthropic"], []),
    "Spotify": (["spotify"], []),
}
COUNTRIES = {"RU": ["category-ru"], "BY": []}
EXTRA_SUFFIXES = {"BY": {"by", "xn--90ais"}}
LANGUAGE_TO_COUNTRY = {"ru": "RU", "be": "BY"}

_cache = {}
def fetch(url):
    if url not in _cache:
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                _cache[url] = r.read().decode("utf-8")
        except urllib.error.HTTPError as e:
            if e.code == 404:
                print("missing:", url, file=sys.stderr); _cache[url] = ""
            else:
                raise
    return _cache[url]

def dlc(name, seen=None, attr=None):
    """Returns (suffixes, keywords) of a domain-list-community list, includes resolved."""
    seen = seen if seen is not None else set()
    if name in seen: return set(), set()
    seen.add(name)
    suffixes, keywords = set(), set()
    for raw in fetch(DLC + name).splitlines():
        line = raw.split("#", 1)[0].strip()
        if not line: continue
        parts = line.split()
        entry, attrs = parts[0], [p[1:] for p in parts[1:] if p.startswith("@")]
        if attr and attr not in attrs and not entry.startswith("include:"): continue
        if entry.startswith("include:"):
            inc = entry[8:]
            inc_attr = None
            if "@" in inc: inc, inc_attr = inc.split("@", 1)
            s, k = dlc(inc, seen, inc_attr or attr); suffixes |= s; keywords |= k
        elif entry.startswith("keyword:"): keywords.add(entry[8:])
        elif entry.startswith("regexp:"): continue
        elif entry.startswith("full:"): suffixes.add(entry[5:])
        elif entry.startswith("domain:"): suffixes.add(entry[7:])
        else: suffixes.add(entry)
    return suffixes, keywords

def cidrs(url):
    return [l.strip() for l in fetch(url).splitlines() if l.strip() and not l.startswith("#")]

def main():
    out = os.path.join(os.path.dirname(__file__), "..", "Packages", "AnywhereRules",
                       "Sources", "AnywhereRules", "Resources", "Rules.db")
    if os.path.exists(out): os.remove(out)
    db = sqlite3.connect(out)
    db.executescript("""
        CREATE TABLE metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        CREATE TABLE rules (source TEXT NOT NULL, type INTEGER NOT NULL, value TEXT NOT NULL);
        CREATE INDEX idx_rules_source ON rules(source);
    """)
    def add(source, suffixes=(), keywords=(), v4=(), v6=()):
        rows = [(source, SUFFIX, d) for d in sorted(suffixes)] + [(source, KEYWORD, k) for k in sorted(keywords)]
        rows += [(source, IP4, c) for c in v4] + [(source, IP6, c) for c in v6]
        db.executemany("INSERT INTO rules VALUES (?,?,?)", rows)
        print(f"{source}: {len(rows)}")

    s, k = dlc("category-ads-all")
    add("ADBlock", s, k)
    for name, (lists, asns) in SERVICES.items():
        s, k = set(), set()
        for l in lists:
            a, b = dlc(l); s |= a; k |= b
        v4 = [c for a in asns for c in cidrs(ASN.format(asn=a, v="ipv4"))]
        v6 = [c for a in asns for c in cidrs(ASN.format(asn=a, v="ipv6"))]
        add(name, s, k, v4, v6)
    for cc, lists in COUNTRIES.items():
        s, k = set(EXTRA_SUFFIXES.get(cc, ())), set()
        for l in lists:
            a, b = dlc(l); s |= a; k |= b
        add(cc, s, k, cidrs(RIR.format(cc=cc.lower(), v="ipv4")), cidrs(RIR.format(cc=cc.lower(), v="ipv6")))

    meta = {
        "supportedServices": json.dumps(list(SERVICES)),
        "supportedCountryCodes": json.dumps(list(COUNTRIES)),
        "languageToCountry": json.dumps(LANGUAGE_TO_COUNTRY),
    }
    db.executemany("INSERT INTO metadata VALUES (?,?)", meta.items())
    db.commit(); db.execute("VACUUM"); db.close()
    print("written", os.path.getsize(out), "bytes")

if __name__ == "__main__":
    main()
