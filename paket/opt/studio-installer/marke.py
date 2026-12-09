"""Marke und Adressen dieses Installers (README „Marke“): nichts davon steht fest im Code.

`marke.json` liegt neben diesem Modul. Im Repo stehen neutrale Werte; `baue-deb.sh` schreibt beim Bauen die Werte des
Releases hinein (Workflow-Variablen MARKE, CLOUD_URL, KASSENPLATZ_APP_GITHUB und das eigene Repo). Umgebungsvariablen
gehen vor (STUDIO_CLOUD, STUDIO_INSTALLER_QUELLE), etwa für Tests oder eine Test-Cloud.
"""
from __future__ import annotations

import json
import os
import re
from pathlib import Path
from typing import Mapping, NamedTuple

DATEI = Path(__file__).resolve().parent / "marke.json"
_REPO = re.compile(r"^[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})/[A-Za-z0-9._-]{1,100}$")


class Marke(NamedTuple):
    marke: str
    cloud: str
    installer_github: str
    kassenplatz_app_github: str
    installer_quelle: str


def _repo(wert: object) -> str:
    """„Konto/Repo“ oder leer – eine falsche Angabe wird nie zu einer Adresse."""
    w = str(wert or "").strip().strip("/")
    return w if _REPO.match(w) else ""


def lesen(datei: Path = DATEI, umgebung: Mapping[str, str] = os.environ) -> Marke:
    try:
        d = json.loads(datei.read_text())
        d = d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        d = {}
    name = str(d.get("marke") or "").strip()[:40] or "Studio"
    cloud = (umgebung.get("STUDIO_CLOUD") or str(d.get("cloud") or "")).strip().rstrip("/")
    inst = _repo(d.get("installer_github"))
    quelle = (umgebung.get("STUDIO_INSTALLER_QUELLE") or "").strip().rstrip("/") or (
        f"https://github.com/{inst}/releases/latest/download" if inst else "")
    return Marke(name, cloud, inst, _repo(d.get("kassenplatz_app_github")), quelle)


_M = lesen()
#: Name in der Einrichtung, im Startmenü und im Titel des Releases
MARKE: str = _M.marke
#: Cloud, bei der sich dieser Edge anmeldet. Leer = nicht eingestellt (Fehler beim ersten Aufruf, nicht beim Start).
CLOUD: str = _M.cloud
#: Eigenes Repo („Konto/Repo“) für Updates des Installers
INSTALLER_GITHUB: str = _M.installer_github
#: Repo der Kassenplatz-App für Windows; der Edge zeigt daraus den Download-Link
KASSENPLATZ_APP_GITHUB: str = _M.kassenplatz_app_github


def installer_quelle() -> str:
    """Ordner der neuesten Release-Dateien des Installers (SHA256SUMS, .deb). Leer = keine Updates des Installers."""
    return _M.installer_quelle
