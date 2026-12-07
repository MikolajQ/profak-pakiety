#!/usr/bin/env bash
# Test opublikowanego repozytorium w czystym kontenerze: dodaje je dokładnie
# tak, jak podaje instrukcja na stronie, instaluje profak i sprawdza wersję.
#
#   skrypty/test-repo.sh ADRES OCZEKIWANA_WERSJA   (np. 1.21.1-1)
#
# GitHub Pages trzyma pliki w pamięci podręcznej do 10 min, więc przy starej
# wersji ponawia przez 15 min.
set -euo pipefail

adres=$1 oczekiwana=$2
. /etc/os-release
echo "== $PRETTY_NAME"

case " $ID ${ID_LIKE:-} " in
  *" debian "*|*" ubuntu "*)
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -q
    apt-get install -y -q --no-install-recommends curl ca-certificates
    curl -fsSL -o /etc/apt/sources.list.d/profak.sources "$adres/profak.sources"
    zainstaluj() { apt-get update -q && apt-get install -y -q --no-install-recommends profak; }
    wersja() { dpkg-query -W -f='${Version}' profak; }
    ;;
  *" fedora "*|*" rhel "*)
    command -v curl >/dev/null || dnf -y -q install curl
    curl -fsSL -o /etc/yum.repos.d/profak.repo "$adres/profak.repo"
    zainstaluj() { dnf -y -q --refresh install profak; }
    wersja() { rpm -q --qf '%{VERSION}-%{RELEASE}' profak; }
    ;;
  *" suse "*|*" opensuse "*)
    command -v curl >/dev/null || zypper -n -q install curl
    # Klucz z góry, żeby zypper go nie pytał (i żeby nie ufał innym kluczom).
    curl -fsSL -o /tmp/profak.asc "$adres/profak.asc"
    rpm --import /tmp/profak.asc
    zypper -n addrepo "$adres/profak.repo"
    zainstaluj() { zypper -n refresh -f profak && zypper -n install --no-recommends profak; }
    wersja() { rpm -q --qf '%{VERSION}-%{RELEASE}' profak; }
    ;;
  *) echo "nieznana dystrybucja: $ID" >&2; exit 1 ;;
esac

for proba in $(seq 16); do
  if zainstaluj && [[ $(wersja) == "$oczekiwana" ]]; then
    echo "== OK: profak $(wersja) z $adres"
    exit 0
  fi
  echo "== próba $proba: jest $(wersja 2>/dev/null || echo brak), oczekiwano $oczekiwana – czekam minutę"
  sleep 60
done
exit 1
