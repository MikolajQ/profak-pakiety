#!/usr/bin/env bash
# Buduje profak_X-N_amd64.deb i profak-X-N.x86_64.rpm z oficjalnego wydania.
#
#   skrypty/zbuduj-paczki.sh WERSJA WYDANIE KATALOG_WYJŚCIOWY
#
# Pobiera archiwum linux.tar.gz z wydania vWERSJA w lkosson/profak i sprawdza
# je sumą SHA-256 podaną przez API GitHuba; ikonę i licencję bierze z tego
# samego tagu. Pliki programu idą do paczki bez zmian.
#
# Wymaga: gh (zalogowane albo GH_TOKEN), jq, curl, icotool (icoutils), nfpm.
# NFPM_RPM_KLUCZ = plik z prywatnym kluczem OpenPGP (ASCII) do podpisu .rpm.
set -euo pipefail

[[ $# -eq 3 ]] || { echo "użycie: $0 WERSJA WYDANIE KATALOG_WYJŚCIOWY" >&2; exit 2; }
wersja=$1 wydanie=$2
wyjscie=$(realpath -m "$3")
upstream=${UPSTREAM:-lkosson/profak}
korzen=$(cd "$(dirname "$0")/.." && pwd)
nfpm=${NFPM:-nfpm}

[[ -r ${NFPM_RPM_KLUCZ:-} ]] || { echo "NFPM_RPM_KLUCZ: brak pliku z kluczem" >&2; exit 1; }

praca=$(mktemp -d)
trap 'rm -rf "$praca"' EXIT

gh api "repos/$upstream/releases/tags/v$wersja" > "$praca/wydanie.json"
# Autor nazywał archiwum różnie (1.20.5: „.linux.tar.gz”), stąd wzorzec.
jq -r '[.assets[] | select(.name | test("linux.*\\.tar\\.gz$"))]
       | if length == 1 then .[0] | "\(.name) \(.browser_download_url) \(.digest)"
         else error("oczekiwano jednego archiwum linux.tar.gz, jest \(length)") end' \
  "$praca/wydanie.json" > "$praca/archiwum.txt"
read -r nazwa url skrot < "$praca/archiwum.txt"
[[ $skrot == sha256:* ]] || { echo "$nazwa: API nie podało sumy SHA-256" >&2; exit 1; }

curl -fsSL --retry 3 -o "$praca/$nazwa" "$url"
echo "${skrot#sha256:}  $praca/$nazwa" | sha256sum -c --quiet -

mkdir "$praca/build"
tar -xzf "$praca/$nazwa" -C "$praca/build"
[[ -x $praca/build/ProFak/bin/ProFak ]] || { echo "$nazwa: brak ProFak/bin/ProFak" >&2; exit 1; }
# Uprawnienia w archiwum bywają przypadkowe (np. czcionki 0744) – ujednolicone,
# treść plików bez zmian.
find "$praca/build/ProFak/bin" -type d -exec chmod 0755 {} +
find "$praca/build/ProFak/bin" -type f -exec chmod 0644 {} +
chmod 0755 "$praca/build/ProFak/bin/ProFak" "$praca/build/ProFak/bin/createdump"

surowe="https://raw.githubusercontent.com/$upstream/v$wersja"
curl -fsSL --retry 3 -o "$praca/ikona.ico" "$surowe/ikona.ico"
mkdir "$praca/build/ikony"
icotool -x -o "$praca/build/ikony" "$praca/ikona.ico"
for png in "$praca"/build/ikony/*.png; do
  rozmiar=${png##*_}      # ikona_1_32x32x24.png -> 32x32x24.png
  rozmiar=${rozmiar%%x*}  # -> 32
  mv "$png" "$praca/build/ikony/$rozmiar.png"
done
for r in 16 32 48; do
  [[ -s $praca/build/ikony/$r.png ]] || { echo "ikona.ico: brak ikony ${r}px" >&2; exit 1; }
done

curl -fsSL --retry 3 -o "$praca/README.md" "$surowe/README.md"
sed -n '/^## Licencja/,$p' "$praca/README.md" > "$praca/build/LICENSE"
[[ -s $praca/build/LICENSE ]] || { echo "README.md: brak sekcji Licencja" >&2; exit 1; }

cp -r "$korzen/pliki" "$praca/pliki"
cp "$korzen/profak.yaml" "$praca/"

# Czas plików w paczkach = czas publikacji wydania (powtarzalny build .deb).
SOURCE_DATE_EPOCH=$(date -d "$(jq -r .published_at "$praca/wydanie.json")" +%s)
export SOURCE_DATE_EPOCH PROFAK_WERSJA=$wersja PROFAK_WYDANIE=$wydanie

mkdir -p "$wyjscie"
cd "$praca"
"$nfpm" package --config profak.yaml --packager deb --target "$wyjscie/"
"$nfpm" package --config profak.yaml --packager rpm --target "$wyjscie/"
ls -l "$wyjscie"
