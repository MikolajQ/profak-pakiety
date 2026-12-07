#!/usr/bin/env bash
# Ustala, co zbudować i co opublikować. Wypisuje linie dla $GITHUB_OUTPUT:
#   budowac=[{"wersja":"1.21.1","wydanie":"1"}, ...]   brakujące paczki
#   tagi=["v1.21.1-1","v1.21.0-1"]                       wydania tego repo na stronie
#   najnowsza=1.21.1-1                                     wersja, którą ma dać apt/dnf
#
# Na stronie są dwie najnowsze wersje upstreamu (druga – na wypadek cofania).
# Najnowsza zawsze w bieżącym WYDANIE (podbicie WYDANIE = przebudowa paczek
# po zmianie w pakowaniu); starsza w takim wydaniu, jakie już istnieje.
#
# Wymaga: gh (GH_TOKEN), jq. GITHUB_REPOSITORY = to repozytorium.
set -euo pipefail

upstream=${UPSTREAM:-lkosson/profak}
nasze=${GITHUB_REPOSITORY:?brak GITHUB_REPOSITORY}
korzen=$(cd "$(dirname "$0")/.." && pwd)
wydanie=$(tr -d '[:space:]' < "$korzen/WYDANIE")
[[ $wydanie =~ ^[1-9][0-9]*$ ]] || { echo "WYDANIE: zła wartość" >&2; exit 1; }

mapfile -t wersje < <(gh api "repos/$upstream/releases?per_page=30" --jq '
  [.[] | select((.draft or .prerelease) | not)
       | select(any(.assets[]; .name | test("linux.*\\.tar\\.gz$")))
       | .tag_name | ltrimstr("v")][0:2][]')
[[ ${#wersje[@]} -gt 0 ]] || { echo "brak wydań z archiwum linux.tar.gz" >&2; exit 1; }

mapfile -t istniejace < <(gh api --paginate "repos/$nasze/releases?per_page=100" --jq '.[].tag_name')

budowac='[]' tagi='[]'
for i in "${!wersje[@]}"; do
  w=${wersje[$i]}
  if [[ $i -eq 0 ]]; then
    tag="v$w-$wydanie"
    printf '%s\n' "${istniejace[@]}" | grep -qxF "$tag" ||
      budowac=$(jq -c --arg w "$w" --arg n "$wydanie" '. + [{wersja: $w, wydanie: $n}]' <<< "$budowac")
    echo "najnowsza=$w-$wydanie"
  else
    tag=$(printf '%s\n' "${istniejace[@]}" | grep -E "^v${w//./\\.}-[0-9]+$" | sort -V | tail -n1 || true)
    if [[ -z $tag ]]; then
      tag="v$w-$wydanie"
      budowac=$(jq -c --arg w "$w" --arg n "$wydanie" '. + [{wersja: $w, wydanie: $n}]' <<< "$budowac")
    fi
  fi
  tagi=$(jq -c --arg t "$tag" '. + [$t]' <<< "$tagi")
done

echo "budowac=$budowac"
echo "tagi=$tagi"
