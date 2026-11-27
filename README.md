# BruBazzite

Immagini [Bazzite](https://bazzite.gg) (KDE) personalizzate, costruite ogni giorno con GitHub Actions
partendo dalle immagini ufficiali di Universal Blue.

| Immagine | Base | Per |
|---|---|---|
| `ghcr.io/brubo83/brubazzite-rtx` | `bazzite-nvidia-open:stable` | NVIDIA RTX (driver open) |
| `ghcr.io/brubo83/brubazzite-gtx` | `bazzite-nvidia:stable` | NVIDIA GTX 9xx / 10xx (driver proprietario, ramo 580) |
| `ghcr.io/brubo83/brubazzite-intel` | `bazzite:stable` | grafica integrata Intel (e AMD) |

## Cosa cambia rispetto a Bazzite

- **Pacchetti aggiunti:** btop, rsync, nfs-utils, cifs-utils, openssh-server, wget, glibc-all-langpacks,
  postfix, s-nail, cyrus-sasl, openssl(-devel), nmap, git, ncdu, plocate, VS Code, btrfs-assistant,
  Haruna, kf6-kimageformats, Brave, Remote Desktop Manager.
- **Pacchetti per il join a un dominio AD:** realmd, sssd, sssd-ad, sssd-tools, adcli,
  samba-common-tools, krb5-workstation, oddjob, oddjob-mkhomedir, authselect (nessuna configurazione di dominio inclusa).
- **Pacchetti rimossi:** nano, nano-default-editor, dragon, elisa-player, LibreOffice.
- **Impostazioni:** lingua italiana, tastiera italiana, fuso Europe/Rome, NTP `0.it.pool.ntp.org`,
  umask 007 e history con data/ora, zram al 50% con zstd, plocate ogni 3 ore, `su` solo per wheel,
  hardening di sshd (attivo all'avvio), hardening sysctl, scorciatoie di Haruna.
- **Aspetto:** come Fedora KDE classica invece del tema Vapor di Bazzite. Tema globale Breeze scuro,
  icone [Win11-black-dark](https://github.com/yeyushengfan258/Win11-icon-theme) (GPL-3.0) e sfondo
  "Crepuscolo" originale (16:9 4K e 21:9), generato con `tools/genera-sfondo-crepuscolo.py`, anche per il blocco schermo e il login.
  Al primo login di ogni utente, nuovo o già esistente, `brubo-apply-look` applica tema, icone e sfondo una sola volta;
  dopo si possono cambiare normalmente da Impostazioni di sistema.
- **Barra:** in basso, centrata, larga quanto il contenuto, evita le finestre, opacità adattiva,
  fluttuante (pannello e applet), altezza 46. Vale per i nuovi utenti e viene applicata una volta
  anche agli utenti esistenti (`brubo-panel.js`).
- **Flatpak** (installati al primo avvio da `brubo-flatpak-setup.service`): Finamp, Telegram, ONLYOFFICE.
  La lista è in `system_files/usr/share/brubo/flatpaks.list`.

## Installazione

### PC con Bazzite già installata

Il modo più semplice è lo script che riconosce la scheda video e consiglia l'immagine giusta:

```bash
curl -fsSLO https://raw.githubusercontent.com/brubo83/BruBazzite/main/convert-to-brubazzite.sh
bash convert-to-brubazzite.sh
```

Oppure, a mano:

Scegli l'immagine in base alla scheda video e passaci sopra:

```bash
# RTX (es. 3070)
sudo bootc switch ghcr.io/brubo83/brubazzite-rtx:latest
# GTX 9xx / 10xx (es. 980M, 1070, 1070 Ti)
sudo bootc switch ghcr.io/brubo83/brubazzite-gtx:latest
# Intel integrata (es. N100, Core di 7a/8a gen)
sudo bootc switch ghcr.io/brubo83/brubazzite-intel:latest

systemctl reboot
```

Al riavvio il PC usa la nuova immagine e da lì riceve gli aggiornamenti in automatico, come con Bazzite.
L'immagine precedente resta selezionabile dal menu di avvio. Per tornare indietro in modo definitivo,
fai `bootc switch` sull'immagine Bazzite originale (es. `ghcr.io/ublue-os/bazzite-nvidia:stable`).

Se il PC aveva pacchetti aggiunti a mano con `rpm-ostree install`, che ora sono già nell'immagine,
puoi toglierli dopo il riavvio con `rpm-ostree reset` e poi un altro riavvio.

### Nuova installazione

1. Scarica da [bazzite.gg](https://bazzite.gg) la ISO **KDE** che corrisponde alla variante:
   NVIDIA "RTX/GTX 16xx+" per `-rtx`, NVIDIA "GTX 9xx/10xx" (driver proprietario) per `-gtx`,
   AMD/Intel per `-intel`.
2. Installa normalmente e completa la configurazione iniziale.
3. Esegui il `bootc switch` della sezione precedente e riavvia.

Partire dalla ISO della stessa famiglia evita di cambiare driver video durante il passaggio.

## Struttura

- `Containerfile`: parte dall'immagine base passata dal workflow ed esegue `build_files/build.sh`
- `build_files/build.sh`: repository, pacchetti, impostazioni, servizi
- `system_files/`: file copiati così come sono nell'immagine
- `.github/workflows/build.yml`: build delle tre varianti ogni giorno e a ogni push su `main`
