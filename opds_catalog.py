#!/usr/bin/env python3
"""opds_catalog — the Kiwix OPDS catalog and the local ZIM store it describes.

Shared by verify-opds-catalog (reports the difference) and
download-opds-catalog (closes it). One parser, because a filename parsed two
ways is two answers about the same file.

WHY the catalog is read from beside this module: it is the upstream truth, and
a relative "entries.atom" made every answer depend on the caller's directory.
Refresh it with:

  curl -o entries.atom 'https://browse.library.kiwix.org/catalog/v2/entries?count=5000'

WHY KEEP_DEFAULT is here and not a flag: "the two newest per group, nothing
older" is the store's shape, not a per-run decision. A different shape is a
change to this constant, with its own diff to review.
"""

import re
import sys
import xml.etree.ElementTree as ET
from collections import defaultdict
from pathlib import Path

CATALOG_FILE = Path(__file__).resolve().parent / "entries.atom"
CATALOG_URL = "https://browse.library.kiwix.org/catalog/v2/entries?count=5000"
DEFAULT_STORAGE = Path.home() / "Downloads/references/kiwix"
KEEP_DEFAULT = 2
KNOWN_FLAVOURS = {"maxi", "mini", "nopic"}

NS = {
    "atom": "http://www.w3.org/2005/Atom",
    "dc": "http://purl.org/dc/terms/",
    "opds": "https://specs.opds.io/opds-1.2",
}


def style(text, *codes):
    """ANSI styling, dropped when stdout is not a terminal."""
    if not sys.stdout.isatty():
        return text
    return "\033[" + ";".join(str(c) for c in codes) + "m" + text + "\033[0m"


def fmt_size(n_bytes):
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if abs(n_bytes) < 1024:
            return f"{n_bytes:.1f} {unit}"
        n_bytes /= 1024
    return f"{n_bytes:.1f} PB"


def parse_filename(fname):
    """Parse a .zim filename into (name, flavour, date_ym), or None.

    The month stamp is the version: Kiwix republishes a title monthly under the
    same name, so the date is the only identity a group of files shares.
    """
    stem = fname.removesuffix(".zim")
    match = re.search(r"(\d{4}-\d{2})$", stem)
    if not match:
        return None
    date_ym = match.group(1)
    name_flavour = stem[: match.start()].rstrip("_")
    parts = name_flavour.rsplit("_", 1)
    if len(parts) == 2 and parts[1] in KNOWN_FLAVOURS:
        return parts[0], parts[1], date_ym
    return name_flavour, "", date_ym


def load_catalog():
    """The catalog bytes, or the error that says how to refresh it."""
    if not CATALOG_FILE.exists():
        raise FileNotFoundError(
            f"catalog file not found: {CATALOG_FILE}\n"
            f"download it first: curl -o {CATALOG_FILE.name} '{CATALOG_URL}'"
        )
    return CATALOG_FILE.read_bytes()


def build_index(xml_data):
    """{name: {flavour: {"date": "YYYY-MM", "url": "..."}}} from the catalog.

    One entry per (name, flavour): the NEWEST the catalog publishes. A later
    entry for the same pair replaces an earlier one, because the catalog is a
    list of acquisitions and the newest is the only one a store should hold.
    """
    root = ET.fromstring(xml_data)
    index = {}
    for entry in root.findall("atom:entry", NS):
        name_el = entry.find("atom:name", NS)
        issued_el = entry.find("dc:issued", NS)
        if name_el is None or issued_el is None:
            continue
        flavour_el = entry.find("atom:flavour", NS)
        name = name_el.text or ""
        flavour = (flavour_el.text or "") if flavour_el is not None else ""
        match = re.match(r"(\d{4}-\d{2})", issued_el.text or "")
        if not match:
            continue
        date_ym = match.group(1)

        url = ""
        for link in entry.findall("atom:link", NS):
            rel = link.get("rel", "")
            typ = link.get("type", "")
            href = link.get("href", "")
            if "acquisition" in rel and "x-zim" in typ and href:
                url = href.removesuffix(".meta4")
                break

        by_flavour = index.setdefault(name, {})
        current = by_flavour.get(flavour)
        if current is None or date_ym > current["date"]:
            by_flavour[flavour] = {"date": date_ym, "url": url}
    return index


def local_zims(root):
    """Every complete .zim under ROOT: no partial splits, no .part fragments."""
    return sorted(
        path
        for path in root.rglob("*.zim")
        if not path.name.endswith((".zimaa", ".zimb"))
        and "(1)" not in path.name
    )


def group_local(paths):
    """Group local files by (name, flavour), newest first, plus the leftovers.

    Returns (groups, unparsed) where groups maps (name, flavour) to a
    [(path, date_ym)] list in descending date order.
    """
    groups = defaultdict(list)
    unparsed = []
    for path in paths:
        parsed = parse_filename(path.name)
        if parsed is None:
            unparsed.append(path)
            continue
        name, flavour, date_ym = parsed
        groups[(name, flavour)].append((path, date_ym))
    for versions in groups.values():
        versions.sort(key=lambda item: item[1], reverse=True)
    return groups, unparsed


def upstream_of(index, key):
    """The catalog's newest entry for one group, with the empty-flavour fallback."""
    name, flavour = key
    by_flavour = index.get(name, {})
    entry = by_flavour.get(flavour)
    if entry is None:
        entry = by_flavour.get("")
    return entry


def missing_versions(index, groups):
    """One item per group whose catalog-newest month is absent locally.

    Each item is (key, url, destination, date_ym). The destination keeps the
    group's directory and takes the upstream filename, so a store split across
    folders is never silently given a second home.
    """
    wanted = []
    for key, versions in sorted(groups.items()):
        entry = upstream_of(index, key)
        if entry is None or not entry["url"] or not entry["date"]:
            continue
        if entry["date"] in [date for _, date in versions]:
            continue
        dest = versions[0][0].parent / entry["url"].rsplit("/", 1)[-1]
        wanted.append((key, entry["url"], dest, entry["date"]))
    return wanted


def prune_candidates(groups, keep):
    """Local files beyond the KEEP newest of their group, oldest first."""
    doomed = []
    for versions in groups.values():
        doomed.extend(versions[keep:])
    return doomed
