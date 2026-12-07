#!/usr/bin/env bash
# Test w czystym kontenerze: instaluje paczkę z katalogu i uruchamia ProFak
# pod Xvfb. Sukces = pojawia się okno „ProFak - Pierwsze uruchomienie”
# (w świeżym katalogu domowym), czyli .NET, ICU, X11, fontconfig i Skia
# wstały. Okno „ProFak - Błąd” albo koniec procesu = porażka.
#
#   skrypty/test-paczki.sh KATALOG_PACZEK [KATALOG_WYNIKÓW]
#
# KATALOG_PACZEK: *.deb / *.rpm (bierze najnowszą wersję) i profak.asc.
set -euo pipefail

paczki=$(realpath "$1")
wyniki=$(realpath -m "${2:-wyniki}")
mkdir -p "$wyniki"

najnowsza() { ls -1 "$paczki"/$1 | sort -V | tail -n1; }

. /etc/os-release
echo "== $PRETTY_NAME"
case " $ID ${ID_LIKE:-} " in
  *" debian "*|*" ubuntu "*)
    export DEBIAN_FRONTEND=noninteractive
    deb=$(najnowsza 'profak_*.deb')
    apt-get update -q
    # Zależności muszą wystarczyć same – narzędzia testu osobno, po paczce.
    apt-get install -y -q --no-install-recommends "$deb"
    apt-get install -y -q --no-install-recommends xvfb x11-utils x11-apps
    dpkg-query -W -f='zainstalowano ${Package} ${Version}\n' profak
    ;;
  *" fedora "*|*" rhel "*)
    rpmplik=$(najnowsza 'profak-*.rpm')
    rpm --import "$paczki/profak.asc"
    rpm -K "$rpmplik"
    dnf -y -q install --setopt=install_weak_deps=False "$rpmplik"
    dnf -y -q install xorg-x11-server-Xvfb xwininfo xwd
    rpm -q profak
    ;;
  *" suse "*|*" opensuse "*)
    rpmplik=$(najnowsza 'profak-*.rpm')
    rpm --import "$paczki/profak.asc"
    rpm -K "$rpmplik"
    zypper -n -q install --no-recommends "$rpmplik"
    zypper -n -q install --no-recommends xorg-x11-server-Xvfb xwininfo xwd
    rpm -q profak
    ;;
  *) echo "nieznana dystrybucja: $ID" >&2; exit 1 ;;
esac

test -x /usr/bin/profak
test -s /usr/share/applications/profak.desktop
test -s /usr/share/icons/hicolor/48x48/apps/profak.png

export HOME=$(mktemp -d) DISPLAY=:99
Xvfb :99 -screen 0 1280x800x24 -nolisten tcp &
xvfb=$!
for _ in $(seq 50); do xwininfo -root >/dev/null 2>&1 && break; sleep 0.2; done

profak > "$wyniki/profak.log" 2>&1 &
pid=$!
wynik=limit-czasu
for _ in $(seq 180); do
  okna=$(xwininfo -root -tree 2>/dev/null || true)
  case "$okna" in
    *'"ProFak - Pierwsze uruchomienie"'*) wynik=ok; break ;;
    *'"ProFak - B'*) wynik=okno-bledu; break ;;
  esac
  kill -0 "$pid" 2>/dev/null || { wynik=proces-zakonczony; break; }
  sleep 1
done
# Samo okno to za mało: wyjątek przy rysowaniu (np. brak czcionek) zabija
# proces dopiero po jego utworzeniu. Program musi przeżyć jeszcze chwilę
# bez nieobsłużonego wyjątku i bez okna błędu.
if [[ $wynik == ok ]]; then
  sleep 10
  if ! kill -0 "$pid" 2>/dev/null; then
    wynik=proces-zakonczony-po-otwarciu-okna
  elif grep -q 'Unhandled exception' "$wyniki/profak.log"; then
    wynik=wyjatek-w-logu
  else
    case "$(xwininfo -root -tree 2>/dev/null || true)" in
      *'"ProFak - B'*) wynik=okno-bledu ;;
    esac
  fi
fi
xwd -root -silent > "$wyniki/ekran.xwd" 2>/dev/null || true
xwininfo -root -tree > "$wyniki/okna.txt" 2>&1 || true
kill "$pid" 2>/dev/null || true
kill "$xvfb" 2>/dev/null || true
wait 2>/dev/null || true

echo "== wynik: $wynik"
echo "== log programu:"
cat "$wyniki/profak.log"
[[ $wynik == ok ]]
