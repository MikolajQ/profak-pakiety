# ProFak – nieoficjalne paczki .deb i .rpm

Repozytorium APT i RPM dla [ProFaka](https://github.com/lkosson/profak), prostego, darmowego programu do fakturowania (KSeF, JPK, PIT, ZUS).
Paczki zawierają **niezmienione** pliki programu z oficjalnych wydań (`ProFak-X-linux.tar.gz`). Nowa wersja trafia tu automatycznie w ciągu doby od wydania.

Strona z instrukcją: **https://mikolajq.github.io/profak-pakiety/**

## Instalacja

Debian 12+, Ubuntu 22.04+, Linux Mint 21+:

```sh
sudo curl -fsSL -o /etc/apt/sources.list.d/profak.sources https://mikolajq.github.io/profak-pakiety/profak.sources
sudo apt update
sudo apt install profak
```

Fedora, RHEL i pochodne:

```sh
sudo curl -fsSL -o /etc/yum.repos.d/profak.repo https://mikolajq.github.io/profak-pakiety/profak.repo
sudo dnf install profak
```

openSUSE:

```sh
sudo zypper addrepo https://mikolajq.github.io/profak-pakiety/profak.repo
sudo zypper install profak
```

Pojedyncze paczki są też w [wydaniach](https://github.com/MikolajQ/profak-pakiety/releases). Arch Linux: [`profak-bin`](https://aur.archlinux.org/packages/profak-bin) w AUR.

Klucz podpisujący: [`profak.asc`](profak.asc), odcisk `B6FE A198 E4B5 96A6 3F09 27F4 38B0 CFA0 C188 25FD`.

## Co jest w paczce

- `/usr/lib/profak` – pliki programu z wydania, bez zmian (ujednolicone są tylko uprawnienia),
- `/usr/bin/profak`, wpis w menu i ikony,
- licencja (sekcja „Licencja” z README programu).

Zależności to biblioteki, które program ładuje w czasie działania: ICU, OpenSSL, fontconfig i X11. Baza danych domyślnie trafia do `~/.local/share/ProFak`.

## Jak to działa

[`aktualizuj.yml`](.github/workflows/aktualizuj.yml) uruchamia się codziennie:

1. [`skrypty/plan.sh`](skrypty/plan.sh) – sprawdza dwie najnowsze wersje w lkosson/profak i brakujące paczki,
2. [`skrypty/zbuduj-paczki.sh`](skrypty/zbuduj-paczki.sh) – pobiera archiwum (suma SHA-256 z API GitHuba), buduje `.deb` i podpisany `.rpm` przez [nfpm](https://nfpm.goreleaser.com) według [`profak.yaml`](profak.yaml),
3. [`skrypty/test-paczki.sh`](skrypty/test-paczki.sh) – w czystych kontenerach (Ubuntu 22.04/24.04/26.04, Debian 12/13, Fedora, openSUSE Tumbleweed i Leap 16) instaluje paczkę i uruchamia program pod Xvfb aż do okna pierwszego uruchomienia,
4. paczki trafiają do wydania tego repozytorium,
5. [`skrypty/zbuduj-repo.sh`](skrypty/zbuduj-repo.sh) – składa i podpisuje repozytorium (dwie najnowsze wersje) i publikuje je na GitHub Pages,
6. [`skrypty/test-repo.sh`](skrypty/test-repo.sh) – instaluje program z opublikowanego repozytorium dokładnie według instrukcji.

Zmiana w samym pakowaniu: podbić numer w pliku `WYDANIE` – najnowsza wersja zostanie przebudowana jako `X-N`.

Problemy z programem zgłaszaj [autorowi](https://github.com/lkosson/profak/issues), a z paczkami – [tutaj](https://github.com/MikolajQ/profak-pakiety/issues).
