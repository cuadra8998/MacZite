#!/usr/bin/env bash
# MangoOS is the system's name: the boot menu, "About This Mac", hostnamectl
# and every tool that reads /etc/os-release say MangoOS. The base stays
# recorded (ID_LIKE, MANGOOS_BASE) for tools that look for a Fedora- or
# Bazzite-like system; VERSION_ID stays the base's Fedora release number,
# which tools read, while VERSION is MangoOS's own. Runs at image build.
set -euo pipefail

version="${MANGOOS_VERSION:-dev}"
release=/usr/lib/os-release
base_name="$(. "$release"; echo "${NAME:-Bazzite}")"
base_version="$(. "$release"; echo "${VERSION_ID:-}")"
support_end="$(. "$release"; echo "${SUPPORT_END:-}")"

cat > "$release" <<OSR
NAME="MangoOS"
PRETTY_NAME="MangoOS"
VERSION="${version}"
VERSION_ID="${base_version}"
ID=mangoos
ID_LIKE="bazzite fedora"
VARIANT="MangoOS"
VARIANT_ID=mangoos
IMAGE_ID="mangoos"
IMAGE_VERSION="${version}"
BUILD_ID="${version}"
BOOTLOADER_NAME="MangoOS ${version}"
ANSI_COLOR="0;38;2;255;159;10"
DEFAULT_HOSTNAME="mangoos"
HOME_URL="https://github.com/cuadra8998/MangoOS"
BUG_REPORT_URL="https://github.com/cuadra8998/MangoOS/issues"
SUPPORT_END=${support_end}
MANGOOS_BASE="${base_name} ${base_version}"
OSR
# /etc/os-release is a link to it on Fedora; keep it that way.
[[ -L /etc/os-release ]] || ln -sf ../usr/lib/os-release /etc/os-release
grep -q '^NAME="MangoOS"' /etc/os-release
echo "==> System name: MangoOS ${version} (based on ${base_name} ${base_version})"
