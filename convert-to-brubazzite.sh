#!/usr/bin/env bash
# =============================================================================
#  convert-to-brubazzite.sh
#  Rileva la scheda video, consiglia l'immagine BruBazzite adatta e, dopo la
#  tua scelta, esegue "sudo bootc switch" verso quell'immagine.
#
#  Uso: bash convert-to-brubazzite.sh
# =============================================================================
set -euo pipefail

REGISTRY="ghcr.io/brubo83"
TAG="latest"

BOLD='\033[1m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info() { echo -e "${GREEN}[INFO]${NC}  $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC}  $*"; }
die()  { echo -e "${RED}[ERRORE]${NC} $*" >&2; exit 1; }

declare -A DESC=(
    [rtx]="NVIDIA RTX e GTX 16xx (driver open)            - es. RTX 3070"
    [gtx]="NVIDIA GTX 9xx / 10xx (driver proprietario 580) - es. GTX 980M, 1070, 1070 Ti"
    [intel]="Intel integrata (vale anche per AMD)            - es. N100, Core 7a/8a gen"
)
ORDER=(rtx gtx intel)

# ─── Controlli ───────────────────────────────────────────────────────────────
[[ -e /run/ostree-booted ]] || die "Questo PC non usa un sistema immutabile (bootc/rpm-ostree): lo script è per Bazzite."
command -v bootc >/dev/null || die "Comando bootc non trovato."

# ─── Rilevamento schede video (da /sys, funziona anche senza lspci) ─────────
nvidia_ids=(); has_intel=0; has_amd=0; gpu_names=()
for dev in /sys/bus/pci/devices/*; do
    class=$(<"$dev/class")
    [[ "$class" == 0x03* ]] || continue          # 0x03xxxx = controller video
    vendor=$(<"$dev/vendor"); device=$(<"$dev/device")
    name=""
    if command -v lspci >/dev/null; then
        name=$(lspci -s "${dev##*/}" 2>/dev/null | sed -E 's/^[^ ]+ [^:]+: //')
    fi
    gpu_names+=("${name:-$vendor:$device}")
    case "$vendor" in
        0x10de) nvidia_ids+=("$device") ;;
        0x8086) has_intel=1 ;;
        0x1002) has_amd=1 ;;
    esac
done

echo ""
echo -e "${BOLD}Schede video trovate:${NC}"
if (( ${#gpu_names[@]} == 0 )); then
    echo "  (nessuna)"
else
    printf '  - %s\n' "${gpu_names[@]}"
fi

# ─── Consiglio ───────────────────────────────────────────────────────────────
# NVIDIA: Turing e successive (ID >= 0x1e00: RTX 20xx/30xx/40xx/50xx, GTX 16xx)
# vanno con il driver open; Maxwell e Pascal (GTX 9xx/10xx) con il proprietario.
# Se c'è una NVIDIA (anche insieme a una Intel, come nei portatili) ha la precedenza.
recommended=""; reason=""
if (( ${#nvidia_ids[@]} > 0 )); then
    best=0
    for id in "${nvidia_ids[@]}"; do
        (( 16#${id#0x} > best )) && best=$(( 16#${id#0x} ))
    done
    if (( best >= 16#1e00 )); then
        recommended="rtx"; reason="NVIDIA Turing o più recente (RTX / GTX 16xx)"
    else
        recommended="gtx"; reason="NVIDIA Maxwell o Pascal (GTX 9xx / 10xx)"
    fi
elif (( has_intel || has_amd )); then
    recommended="intel"
    (( has_intel )) && reason="grafica Intel" || reason="grafica AMD"
fi

current=$(rpm-ostree status --booted --json 2>/dev/null \
    | grep -oE '"container-image-reference" *: *"[^"]*"' | head -1 | sed -E 's/.*: *"(.*)"/\1/' || true)
[[ -n "$current" ]] && { echo ""; echo -e "${BOLD}Immagine attuale:${NC} $current"; }

echo ""
if [[ -n "$recommended" ]]; then
    echo -e "${BOLD}Consigliata:${NC} ${GREEN}brubazzite-${recommended}${NC}  ($reason)"
    echo "  ${DESC[$recommended]}"
else
    warn "Non riesco a stabilire quale immagine consigliare: scegli tu dall'elenco."
fi

# ─── Scelta ──────────────────────────────────────────────────────────────────
choose_from_list() {
    echo "" >&2
    echo -e "${BOLD}Immagini disponibili:${NC}" >&2
    local i=1
    for v in "${ORDER[@]}"; do
        local mark=""; [[ "$v" == "$recommended" ]] && mark="  <- consigliata"
        printf '  %d) brubazzite-%-6s %s%s\n' "$i" "$v" "${DESC[$v]}" "$mark" >&2
        i=$((i + 1))
    done
    echo "  0) Esci" >&2
    local n
    while true; do
        read -rp "Numero: " n
        case "$n" in
            0) echo ""; return ;;
            [1-9]) (( n <= ${#ORDER[@]} )) && { echo "${ORDER[$((n - 1))]}"; return; } ;;
        esac
        echo "Scelta non valida." >&2
    done
}

echo ""
echo -e "${BOLD}Cosa vuoi fare?${NC}"
[[ -n "$recommended" ]] && echo "  1) Procedi con quella consigliata (brubazzite-${recommended})"
echo "  2) Scegli un'altra immagine dall'elenco"
echo "  0) Esci senza fare nulla"
choice=""
while true; do
    read -rp "Scelta: " ans
    case "$ans" in
        1) [[ -n "$recommended" ]] && { choice="$recommended"; break; } ;;
        2) choice=$(choose_from_list); break ;;
        0) break ;;
    esac
    echo "Scelta non valida."
done

[[ -z "$choice" ]] && { info "Nessuna modifica fatta."; exit 0; }

if [[ -n "$recommended" && "$choice" != "$recommended" ]]; then
    warn "Hai scelto brubazzite-${choice} ma per questo PC è consigliata brubazzite-${recommended}."
    warn "Con il driver sbagliato potresti avere grafica lenta o schermo nero (si torna indietro dal menu di avvio)."
fi

TARGET="${REGISTRY}/brubazzite-${choice}:${TAG}"
if [[ "$current" == *"brubazzite-${choice}"* ]]; then
    info "Questo PC usa già ${TARGET}: niente da fare."
    exit 0
fi

echo ""
echo -e "Verrà eseguito: ${BOLD}sudo bootc switch ${TARGET}${NC}"
read -rp "Confermi? [s/N] " ok
[[ "${ok,,}" == "s" ]] || { info "Annullato, nessuna modifica fatta."; exit 0; }

sudo bootc switch "$TARGET"

echo ""
info "Fatto. L'immagine nuova sarà attiva al prossimo riavvio."
info "Se qualcosa non va, al riavvio puoi scegliere la voce precedente dal menu di avvio."
read -rp "Riavviare ora? [s/N] " rb
[[ "${rb,,}" == "s" ]] && systemctl reboot
exit 0
