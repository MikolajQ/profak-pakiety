#!/usr/bin/env bash
# Składa podpisane repozytorium APT i RPM (strona GitHub Pages).
#
#   skrypty/zbuduj-repo.sh KATALOG_PACZEK KATALOG_STRONY
#
# KATALOG_PACZEK: wszystkie *.deb i *.rpm, które mają być w repozytorium.
# Podpisuje kluczem GPG_ID z bieżącego GNUPGHOME. ADRES = adres strony.
# Wymaga: apt-ftparchive (apt-utils), createrepo_c, gpg, xz, gzip.
set -euo pipefail

[[ $# -eq 2 ]] || { echo "użycie: $0 KATALOG_PACZEK KATALOG_STRONY" >&2; exit 2; }
paczki=$(realpath "$1")
strona=$(realpath -m "$2")
: "${GPG_ID:?brak GPG_ID}" "${ADRES:?brak ADRES}"
korzen=$(cd "$(dirname "$0")/.." && pwd)

podpisz() { gpg --batch --yes --local-user "$GPG_ID" "$@"; }

rm -rf "$strona"
mkdir -p "$strona/deb/pool/main/p/profak" "$strona/deb/dists/stable/main/binary-amd64" "$strona/rpm/x86_64"
cp "$paczki"/*.deb "$strona/deb/pool/main/p/profak/"
cp "$paczki"/*.rpm "$strona/rpm/x86_64/"

# APT: dists/stable/main, podpis InRelease (inline) i Release.gpg (osobny).
(
  cd "$strona/deb"
  indeks=dists/stable/main/binary-amd64
  apt-ftparchive packages pool > "$indeks/Packages"
  gzip -9nk "$indeks/Packages"
  xz -9k "$indeks/Packages"
  apt-ftparchive \
    -o APT::FTPArchive::Release::Origin="MikolajQ" \
    -o APT::FTPArchive::Release::Label="ProFak" \
    -o APT::FTPArchive::Release::Suite="stable" \
    -o APT::FTPArchive::Release::Codename="stable" \
    -o APT::FTPArchive::Release::Architectures="amd64" \
    -o APT::FTPArchive::Release::Components="main" \
    -o APT::FTPArchive::Release::Description="ProFak - nieoficjalne paczki (github.com/MikolajQ/profak-pakiety)" \
    release dists/stable > ../Release.tmp
  mv ../Release.tmp dists/stable/Release
  podpisz --clearsign -o dists/stable/InRelease dists/stable/Release
  podpisz --armor --detach-sign -o dists/stable/Release.gpg dists/stable/Release
)

# RPM: metadane gz (czytają je też starsze zypper/dnf), podpis repomd.xml.
createrepo_c --quiet --general-compress-type=gz "$strona/rpm"
podpisz --armor --detach-sign -o "$strona/rpm/repodata/repomd.xml.asc" "$strona/rpm/repodata/repomd.xml"

# Klucz i gotowe pliki źródeł dla menedżerów paczek.
gpg --armor --export "$GPG_ID" > "$strona/profak.asc"
{
  echo "Types: deb"
  echo "URIs: $ADRES/deb"
  echo "Suites: stable"
  echo "Components: main"
  echo "Architectures: amd64"
  echo "Signed-By:"
  # Klucz w środku pliku (apt >= 2.3.10: Ubuntu 22.04+, Debian 12+);
  # puste linie w polu deb822 zapisuje się jako „ .”.
  sed 's/^$/./; s/^/ /' "$strona/profak.asc"
} > "$strona/profak.sources"
cat > "$strona/profak.repo" <<EOF
[profak]
name=ProFak (nieoficjalne paczki)
baseurl=$ADRES/rpm
type=rpm-md
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=$ADRES/profak.asc
EOF

sed "s|@ADRES@|$ADRES|g" "$korzen/strona/index.html" > "$strona/index.html"
touch "$strona/.nojekyll"

# Kontrola: podpisy weryfikują się kluczem ze strony.
spr=$(mktemp -d)
trap 'rm -rf "$spr"' EXIT
gpg --dearmor < "$strona/profak.asc" > "$spr/klucz.gpg"
gpgv --keyring "$spr/klucz.gpg" "$strona/deb/dists/stable/InRelease"
gpgv --keyring "$spr/klucz.gpg" "$strona/rpm/repodata/repomd.xml.asc" "$strona/rpm/repodata/repomd.xml"
find "$strona" -type f | sort
