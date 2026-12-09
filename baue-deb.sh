#!/usr/bin/env bash
# .deb bauen:  ./baue-deb.sh [version]
#   → dist/studio-installer_<version>_all.deb und dist/studio-installer.deb (fester Name für „latest“)
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${1:-$(sed -n 's/^Version: //p' paket/DEBIAN/control)}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Version wie 0.1.0 erwartet, nicht '$VERSION'" >&2; exit 1; }

BAU=$(mktemp -d)
trap 'rm -rf "$BAU"' EXIT
WURZEL="$BAU/studio-installer"
cp -a paket "$WURZEL"
find "$WURZEL" -name __pycache__ -prune -exec rm -rf {} +
sed -i "s/^Version: .*/Version: $VERSION/" "$WURZEL/DEBIAN/control"
echo "$VERSION" > "$WURZEL/opt/studio-installer/VERSION"

# Marke dieses Releases (README „Marke“) aus der Umgebung: MARKE, CLOUD_URL, INSTALLER_GITHUB, KASSENPLATZ_APP_GITHUB,
# CLOUD_KEY_PUB. Leer = neutral (Studio, ohne Cloud und ohne Repos). MARKE_PFLICHT=1 (Release) verlangt Cloud und Repo.
python3 - "$WURZEL" <<'PY'
import base64, json, os, re, sys
from pathlib import Path
w = Path(sys.argv[1])
env = lambda n: (os.environ.get(n) or "").strip()
marke = env("MARKE") or "Studio"
if not re.fullmatch(r"[0-9A-Za-zÄÖÜäöüß][0-9A-Za-zÄÖÜäöüß .+_-]{0,39}", marke):
    sys.exit(f"MARKE ungültig: {marke!r} (Buchstaben, Ziffern, Leerzeichen, . + _ -, höchstens 40 Zeichen)")
cloud = env("CLOUD_URL").rstrip("/")
if cloud and not re.fullmatch(r"https://[A-Za-z0-9.-]+(:[0-9]{1,5})?", cloud):
    sys.exit(f"CLOUD_URL ungültig: {cloud!r} (https://host ohne Pfad)")
repo = lambda n: env(n).strip("/")
for n in ("INSTALLER_GITHUB", "KASSENPLATZ_APP_GITHUB"):
    if repo(n) and not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9._-]{1,100}", repo(n)):
        sys.exit(f"{n} ungültig: {repo(n)!r} (Konto/Repo)")
if env("MARKE_PFLICHT") and not (cloud and repo("INSTALLER_GITHUB")):
    sys.exit("Release ohne CLOUD_URL oder INSTALLER_GITHUB: Der Installer wüsste nicht, wo er sich anmeldet und Updates holt.")
ziel = w / "opt/studio-installer"
(ziel / "marke.json").write_text(json.dumps({"marke": marke, "cloud": cloud, "installer_github": repo("INSTALLER_GITHUB"),
                                             "kassenplatz_app_github": repo("KASSENPLATZ_APP_GITHUB")}, ensure_ascii=False, indent=2) + "\n")
if env("CLOUD_KEY_PUB"):
    k = env("CLOUD_KEY_PUB")
    try:
        assert len(base64.urlsafe_b64decode(k + "=" * (-len(k) % 4))) == 32
    except Exception:
        sys.exit("CLOUD_KEY_PUB ungültig: erwartet wird public_key aus GET /api/v1/install/schluessel (Ed25519, base64url)")
    (ziel / "cloud-key.pub").write_text(k + "\n")
d = w / "usr/share/applications/studio.desktop"
d.write_text(re.sub(r"(?m)^Name=.*$", f"Name={marke}", d.read_text()))
c = w / "DEBIAN/control"
host = cloud.removeprefix("https://").split(":")[0] if cloud else "localhost"
t = re.sub(r"(?m)^Maintainer: .*$", f"Maintainer: {marke}-Plattform <noreply@{host}>", c.read_text())
if repo("INSTALLER_GITHUB"):
    t = t.replace("\nDescription:", f"\nHomepage: https://github.com/{repo('INSTALLER_GITHUB')}\nDescription:", 1)
c.write_text(t)
print(f"Marke: {marke} · Cloud: {cloud or '–'} · Installer: {repo('INSTALLER_GITHUB') or '–'} · Kassenplatz-App: {repo('KASSENPLATZ_APP_GITHUB') or '–'}")
PY

# Rechte fest setzen, unabhängig von der umask des Bau-Rechners
find "$WURZEL" -type d -exec chmod 755 {} +
find "$WURZEL" -type f -exec chmod 644 {} +
chmod 755 "$WURZEL"/DEBIAN/{postinst,prerm,postrm} "$WURZEL"/usr/bin/* \
  "$WURZEL"/usr/lib/studio-installer/*.sh "$WURZEL"/opt/studio-installer/setup.py

mkdir -p dist
dpkg-deb --root-owner-group -Zxz --build "$WURZEL" "dist/studio-installer_${VERSION}_all.deb"
cp "dist/studio-installer_${VERSION}_all.deb" dist/studio-installer.deb
echo "gebaut: dist/studio-installer_${VERSION}_all.deb"
