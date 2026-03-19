#!/usr/bin/env bash
set -euo pipefail

# installEssentials.sh
# installs a small set of essential packages
# works on Ubuntu/Debian/Arch/Manjaro
# if yay missing on arch, it will install it

readonly BASE_PACKAGES=(
  curl
  wget
  git
  unzip
  ca-certificates
  gnupg
  lsb-release
  zsh
  openssl
)

readonly DEBIAN_JAVA_PACKAGES=(
  openjdk-21-jre
  openjdk-21-jdk
)

readonly ARCH_JAVA_PACKAGES=(
  jre-openjdk
  jdk-openjdk
)

readonly ARCH_BASE_PACKAGES=(
  base-devel
)

# install something from AUR
readonly AUR_PACKAGES=(
  # "google-chrome"
)

# ---- Helpers ----
log() {
  printf '%s %s\n' "$(date +'%Y-%m-%d %H:%M:%S')" "$*"
}

abort() {
  echo "ERROR: $*" >&2
  exit 1
}

ask_yes_no() {
  local prompt=${1:-"Continue?"}
  local default=${2:-Y}

  while true; do
    read -r -p "$prompt [$default] " answer
    answer=${answer:-$default}
    case "$answer" in
      [Yy]* ) return 0 ;;
      [Nn]* ) return 1 ;;
      * ) echo "Please answer yes or no." ;;
    esac
  done
}

# sudo privilege check
SUDO=""
if [ "$EUID" -ne 0 ]; then
  if command -v sudo >/dev/null 2>&1; then
    SUDO=sudo
  else
    abort "This script requires root privileges. Run as root or install sudo."
  fi
fi

# ---- Platform detection ----
if [ -r /etc/os-release ]; then
#   shellcheck disable=SC1091
  . /etc/os-release
else
  abort "Could not detect OS (missing /etc/os-release)."
fi

DISTRO_ID=${ID:-}
DISTRO_LIKE=${ID_LIKE:-}

is_debian_like=false
is_arch_like=false

case "${DISTRO_ID,,}" in
  ubuntu|debian) is_debian_like=true ;; 
  arch|manjaro) is_arch_like=true ;;
  *)
    if [[ "${DISTRO_LIKE,,}" == *debian* ]]; then
      is_debian_like=true
    elif [[ "${DISTRO_LIKE,,}" == *arch* ]]; then
      is_arch_like=true
    fi
    ;;
esac

if ! $is_debian_like && ! $is_arch_like; then
  abort "Unsupported distro: ${DISTRO_ID}. This script supports Ubuntu, Debian, Arch, and Manjaro."
fi

# ---- Package manager helpers ----
install_with_apt() {
  log "Updating apt package index..."
  $SUDO apt-get update -qq

  local packages=("${BASE_PACKAGES[@]}" "${DEBIAN_JAVA_PACKAGES[@]}")
  log "Installing packages: ${packages[*]}"
  $SUDO DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${packages[@]}"
}

install_with_pacman() {
  log "Updating pacman package index..."
  $SUDO pacman -Sy --noconfirm

  local packages=("${BASE_PACKAGES[@]}" "${ARCH_BASE_PACKAGES[@]}" "${ARCH_JAVA_PACKAGES[@]}")
  log "Installing packages: ${packages[*]}"
  $SUDO pacman -S --needed --noconfirm "${packages[@]}"
}

install_yay_if_missing() {
  if command -v yay >/dev/null 2>&1; then
    log "yay is already installed."
    return 0
  fi

  log "yay not found. It is required to install AUR packages."
  if ! ask_yes_no "Install yay now?" Y; then
    log "Skipping yay installation. AUR packages will not be installed."
    return 1
  fi

  log "Installing yay (AUR helper)..."

  # prerequisites are installed first
  $SUDO pacman -S --needed --noconfirm git base-devel

  tmpdir=$(mktemp -d)
  trap 'rm -rf "$tmpdir"' EXIT

  git clone https://aur.archlinux.org/yay.git "$tmpdir/yay" >/dev/null 2>&1
  pushd "$tmpdir/yay" >/dev/null
  makepkg -si --noconfirm
  popd >/dev/null

  if ! command -v yay >/dev/null 2>&1; then
    abort "yay installation failed."
  fi
  log "yay is installed."
  return 0
}

install_aur_packages() {
  if [ "${#AUR_PACKAGES[@]}" -eq 0 ]; then
    return 0
  fi

  if ! install_yay_if_missing; then
    log "Skipping AUR packages because yay is not available."
    return 0
  fi

  log "Installing AUR packages: ${AUR_PACKAGES[*]}"
  yay -S --noconfirm --needed "${AUR_PACKAGES[@]}"
}

# ---- Main ----
log "Detected distro: ${PRETTY_NAME:-$DISTRO_ID}"

if $is_debian_like; then
  if ! command -v apt-get >/dev/null 2>&1; then
    abort "apt-get not found; cannot install packages on Debian/Ubuntu." 
  fi
  install_with_apt
  log "Debian/Ubuntu package installation complete."

elif $is_arch_like; then
  if ! command -v pacman >/dev/null 2>&1; then
    abort "pacman not found; cannot install packages on Arch/Manjaro." 
  fi
  install_with_pacman
  install_aur_packages
  log "Arch/Manjaro package installation complete."
fi

log "All done."
