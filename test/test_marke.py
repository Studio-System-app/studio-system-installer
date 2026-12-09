"""Marke und Adressen des Installers aus marke.json statt fest im Code (paket/opt/studio-installer/marke.py)."""
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "paket/opt/studio-installer"))
import marke  # noqa: E402


class MarkeTest(unittest.TestCase):
    def lesen(self, inhalt, env=None):
        datei = Path(tempfile.mkdtemp(prefix="studio-installer-marke-")) / "marke.json"
        if inhalt is not None:
            datei.write_text(inhalt if isinstance(inhalt, str) else json.dumps(inhalt))
        return tuple(marke.lesen(datei, env or {}))

    def test_repo_datei_ist_neutral(self):
        self.assertEqual(json.loads(marke.DATEI.read_text()),
                         {"marke": "Studio", "cloud": "", "installer_github": "", "kassenplatz_app_github": ""})

    def test_werte_aus_der_datei(self):
        self.assertEqual(self.lesen({"marke": "Muster", "cloud": "https://cloud.example/", "installer_github": "konto/edge-installer",
                                     "kassenplatz_app_github": "konto/kassen-app"}),
                         ("Muster", "https://cloud.example", "konto/edge-installer", "konto/kassen-app",
                          "https://github.com/konto/edge-installer/releases/latest/download"))

    def test_ohne_datei_neutral_und_ohne_adressen(self):
        self.assertEqual(self.lesen(None), ("Studio", "", "", "", ""))
        self.assertEqual(self.lesen("kein json"), ("Studio", "", "", "", ""))

    def test_falsches_repo_wird_keine_adresse(self):
        for wert in ("konto", "https://github.com/konto/repo", "konto/repo; rm -rf /", "konto/repo/x", "-konto/repo"):
            _, _, inst, app, quelle = self.lesen({"installer_github": wert, "kassenplatz_app_github": wert})
            self.assertEqual((inst, app, quelle), ("", "", ""), wert)

    def test_umgebung_geht_vor(self):
        werte = self.lesen({"cloud": "https://cloud.example", "installer_github": "konto/repo"},
                           env={"STUDIO_CLOUD": "https://test.example/", "STUDIO_INSTALLER_QUELLE": "https://spiegel.example/dl/"})
        self.assertEqual((werte[1], werte[4]), ("https://test.example", "https://spiegel.example/dl"))


if __name__ == "__main__":
    unittest.main()
