#!/bin/bash
# =============================================================================
#  build.sh — personalizzazioni BruBazzite (eseguito durante la build)
#  Applica in fase di build le impostazioni predefinite e installa i
#  pacchetti necessari per unire il PC a un dominio Active Directory
#  (la configurazione del dominio vera e propria resta fuori dall'immagine).
# =============================================================================
set -ouex pipefail

VARIANT="${VARIANT:-intel}"
IMAGE_NAME="${IMAGE_NAME:-brubazzite-${VARIANT}}"
echo "Build variante: ${VARIANT} (${IMAGE_NAME})"

# ---------------------------------------------------------------------------
# File statici (system_files/ -> /)
# ---------------------------------------------------------------------------
cp -avf /ctx/system_files/. /

# ---------------------------------------------------------------------------
# /opt scrivibile in build (Brave e RDM si installano in /opt)
# Nelle immagini bootc /opt è un link a /var/opt, che non viene distribuito
# con l'immagine: lo trasformo in una cartella vera dentro l'immagine.
# ---------------------------------------------------------------------------
if [[ -L /opt ]]; then
    rm /opt
    mkdir /opt
fi

# ---------------------------------------------------------------------------
# Repository di terze parti
# ---------------------------------------------------------------------------
GPG_DIR=/etc/pki/rpm-gpg
mkdir -p "$GPG_DIR"

# Brave
curl -fsSL --retry 3 https://brave-browser-rpm-release.s3.brave.com/brave-core.asc -o "$GPG_DIR/brave-core.asc"
curl -fsSL --retry 3 https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo -o /etc/yum.repos.d/brave-browser.repo
sed -i "s|^gpgkey=.*|gpgkey=file://$GPG_DIR/brave-core.asc|" /etc/yum.repos.d/brave-browser.repo

# VS Code
curl -fsSL --retry 3 https://packages.microsoft.com/keys/microsoft.asc -o "$GPG_DIR/microsoft.asc"
cat << EOR > /etc/yum.repos.d/vscode.repo
[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
gpgcheck=1
gpgkey=file://$GPG_DIR/microsoft.asc
EOR

# Devolutions Remote Desktop Manager
curl -fsSL --retry 3 https://dl.cloudsmith.io/public/devolutions/rdm/gpg.FE7407ECB26FD2FE.key -o "$GPG_DIR/devolutions-rdm.key"
cat << EOR > /etc/yum.repos.d/devolutions-rdm.repo
[devolutions-rdm]
name=Devolutions RDM Repository
baseurl=https://dl.cloudsmith.io/public/devolutions/rdm/rpm/any-distro/any-version/\$basearch
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=file://$GPG_DIR/devolutions-rdm.key
sslverify=1
metadata_expire=300
EOR

# ---------------------------------------------------------------------------
# Pacchetti da rimuovere
# ---------------------------------------------------------------------------
REMOVE_CANDIDATES=(nano nano-default-editor dragon elisa-player)
mapfile -t LO_PKGS < <(rpm -qa --qf '%{NAME}\n' | grep -i libreoff || true)
REMOVE_CANDIDATES+=("${LO_PKGS[@]}")

TO_REMOVE=()
for p in "${REMOVE_CANDIDATES[@]}"; do
    rpm -q "$p" &>/dev/null && TO_REMOVE+=("$p")
done
if (( ${#TO_REMOVE[@]} > 0 )); then
    dnf5 -y remove "${TO_REMOVE[@]}"
fi

# ---------------------------------------------------------------------------
# Pacchetti da aggiungere
# ---------------------------------------------------------------------------
PACKAGES=(
    # --- Bazzite_defaults ---
    btop NetworkManager rsync nfs-utils cifs-utils openssh-server wget sudo
    glibc-all-langpacks
    postfix s-nail cyrus-sasl-plain cyrus-sasl-lib cyrus-sasl
    openssl openssl-devel openssl-libs
    nmap git ncdu plocate
    code
    zram-generator btrfs-assistant
    haruna kf6-kimageformats
    brave-browser
    RemoteDesktopManager
    # --- Pacchetti per il join a un dominio Active Directory ---
    realmd sssd sssd-ad sssd-tools adcli samba-common-tools
    krb5-workstation oddjob oddjob-mkhomedir authselect
)
TO_INSTALL=()
for p in "${PACKAGES[@]}"; do
    rpm -q "$p" &>/dev/null || TO_INSTALL+=("$p")
done
if (( ${#TO_INSTALL[@]} > 0 )); then
    dnf5 -y install "${TO_INSTALL[@]}"
fi

# ---------------------------------------------------------------------------
# Fuso orario (lingua e tastiera sono in /etc/locale.conf e /etc/vconsole.conf)
# ---------------------------------------------------------------------------
ln -sf ../usr/share/zoneinfo/Europe/Rome /etc/localtime

# ---------------------------------------------------------------------------
# NTP italiano
# ---------------------------------------------------------------------------
sed -i '/^pool/ c\pool 0.it.pool.ntp.org iburst' /etc/chrony.conf
grep -q '^pool 0.it.pool.ntp.org' /etc/chrony.conf

# ---------------------------------------------------------------------------
# su solo per il gruppo wheel
# ---------------------------------------------------------------------------
sed -i -E 's|^#(auth[[:space:]]+required[[:space:]]+pam_wheel\.so[[:space:]]+use_uid)|\1|' /etc/pam.d/su
grep -Eq '^auth[[:space:]]+required[[:space:]]+pam_wheel\.so[[:space:]]+use_uid' /etc/pam.d/su

# ---------------------------------------------------------------------------
# sshd: permessi del drop-in e verifica sintassi (con una chiave temporanea)
# ---------------------------------------------------------------------------
chmod 600 /etc/ssh/sshd_config.d/10-hardening.conf
ssh-keygen -q -t ed25519 -N '' -f /tmp/sshd_test_key
sshd -t -h /tmp/sshd_test_key
rm -f /tmp/sshd_test_key /tmp/sshd_test_key.pub

# ---------------------------------------------------------------------------
# Aspetto: Breeze scuro come Fedora KDE, icone Win11-black-dark, sfondo Crepuscolo
# ---------------------------------------------------------------------------
# Icone Win11 (GPL-3.0) da https://github.com/yeyushengfan258/Win11-icon-theme
# Commit fissato per avere build riproducibili.
WIN11_COMMIT=a5b460a407da143b32f19a503d7fcebb3edf2371
mkdir -p /tmp/win11
curl -fsSL --retry 3 "https://github.com/yeyushengfan258/Win11-icon-theme/archive/${WIN11_COMMIT}.tar.gz" \
    | tar -xz -C /tmp/win11 --strip-components=1
# NB: nello script upstream l'opzione "purple" corrisponde alla variante "-black"
(cd /tmp/win11 && DESKTOP_SESSION= ./install.sh -d /usr/share/icons -t purple)
test -f /usr/share/icons/Win11-black/index.theme
test -f /usr/share/icons/Win11-black-dark/index.theme
rm -rf /tmp/win11

# Il tema globale Breeze scuro deve esistere nell'immagine base
test -d /usr/share/plasma/look-and-feel/org.kde.breezedark.desktop

# Barra: le stesse impostazioni anche nel layout predefinito dei nuovi utenti
# (lo script in updates/ si applica una volta agli utenti esistenti)
LAYOUT=/usr/share/plasma/layout-templates/org.kde.plasma.desktop.defaultPanel/contents/layout.js
test -f "$LAYOUT"
# $r è un comando di sed, non una variabile
# shellcheck disable=SC2016
sed -i '$r /usr/share/plasma/shells/org.kde.plasma.desktop/contents/updates/brubo-panel.js' "$LAYOUT"

# Sfondo anche per la schermata di login (Plasma Login)
if [[ -f /usr/lib/plasmalogin/defaults.conf ]]; then
    sed -i -E 's#^(Image|PreviewImage)=.*#\1=/usr/share/wallpapers/Crepuscolo#' \
        /usr/lib/plasmalogin/defaults.conf
fi
# Sfondo predefinito di sistema (usato da Plasma per i nuovi desktop)
for f in /usr/share/backgrounds/default.jxl /usr/share/backgrounds/default-dark.jxl; do
    [[ -e "$f" || -L "$f" ]] && ln -sf /usr/share/wallpapers/Crepuscolo/contents/images/3840x2160.jpg "$f"
done

# ---------------------------------------------------------------------------
# Servizi
# ---------------------------------------------------------------------------
systemctl enable sshd.service
systemctl enable chronyd.service
systemctl enable oddjobd.service
systemctl enable plocate-updatedb.timer
systemctl enable brubo-flatpak-setup.service

# ---------------------------------------------------------------------------
# Pulizia
# ---------------------------------------------------------------------------
dnf5 clean all
rm -rf /var/lib/dnf
