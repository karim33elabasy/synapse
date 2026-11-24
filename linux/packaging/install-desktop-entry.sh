#!/usr/bin/env bash
# Puts SYNAPSE in the GNOME app grid and dock with its own icon, for the current user only.
#
# GNOME (Wayland especially) takes the dock and launcher icon from a .desktop file whose name and
# StartupWMClass match the app id (com.karimelabasy.synapse), not from the window icon. This copies
# the icons into ~/.local/share/icons/hicolor and writes the .desktop file into
# ~/.local/share/applications with Exec= pointing at the built bundle.
#
# Usage (from anywhere):
#   linux/packaging/install-desktop-entry.sh [path/to/bundle/synapse]
#   linux/packaging/install-desktop-entry.sh --uninstall
# The build also copies this folder into the bundle, so a copied bundle can run
#   <bundle>/packaging/install-desktop-entry.sh
#
# Default executable: the bundle around this script, else
# <repo>/build/linux/x64/release/bundle/synapse. Safe to run again (it overwrites its own files
# only); needs no sudo.
set -euo pipefail

APP_ID="com.karimelabasy.synapse"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "${HERE}/../.." && pwd)"  # linux/packaging -> repo root
DATA_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}"
ICON_ROOT="${DATA_HOME}/icons/hicolor"
APPS_DIR="${DATA_HOME}/applications"
DESKTOP_FILE="${APPS_DIR}/${APP_ID}.desktop"
SIZES=(48 64 128 256 512)

refresh() {
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    # -t: the user's hicolor folder usually has no index.theme; the cache is still used.
    gtk-update-icon-cache -f -t -q "${ICON_ROOT}" 2>/dev/null || true
  fi
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q "${APPS_DIR}" 2>/dev/null || true
  fi
}

if [ "${1:-}" = "--uninstall" ]; then
  rm -f "${DESKTOP_FILE}"
  for s in "${SIZES[@]}"; do
    rm -f "${ICON_ROOT}/${s}x${s}/apps/${APP_ID}.png"
  done
  refresh
  echo "Removed the SYNAPSE launcher entry."
  exit 0
fi

# Default: the bundle this script was installed into (bundle/packaging/), else the repo's
# release build.
if [ -x "${HERE}/../synapse" ]; then
  DEFAULT_EXEC="$(cd "${HERE}/.." && pwd)/synapse"
else
  DEFAULT_EXEC="${REPO}/build/linux/x64/release/bundle/synapse"
fi
EXEC="${1:-${DEFAULT_EXEC}}"
# An absolute path, so the launcher works from any folder.
case "${EXEC}" in
  /*) ;;
  *) EXEC="$(pwd)/${EXEC}" ;;
esac
if [ ! -x "${EXEC}" ]; then
  echo "No SYNAPSE executable at: ${EXEC}" >&2
  echo "Build it first (flutter build linux --release) or pass its path." >&2
  exit 1
fi

case "${EXEC}" in
  *'"'* | *'`'* | *'$'* | *'\'* | *'%'*)
    echo "Move SYNAPSE to a folder whose path has none of these characters: \" \` \$ \\ %" >&2
    exit 1
    ;;
esac

for s in "${SIZES[@]}"; do
  src="${HERE}/icons/hicolor/${s}x${s}/apps/${APP_ID}.png"
  install -D -m 0644 "${src}" "${ICON_ROOT}/${s}x${s}/apps/${APP_ID}.png"
done

mkdir -p "${APPS_DIR}"
# The template with Exec= pointing at this bundle (quoted: the path may hold spaces).
tmp="$(mktemp "${APPS_DIR}/.${APP_ID}.XXXXXX")"
while IFS= read -r line || [ -n "${line}" ]; do
  case "${line}" in
    Exec=*) printf 'Exec="%s"\n' "${EXEC}" ;;
    *) printf '%s\n' "${line}" ;;
  esac
done < "${HERE}/${APP_ID}.desktop" > "${tmp}"
chmod 0644 "${tmp}"
mv -f "${tmp}" "${DESKTOP_FILE}"

if command -v desktop-file-validate >/dev/null 2>&1; then
  desktop-file-validate "${DESKTOP_FILE}" || true
fi
refresh

echo "Installed ${DESKTOP_FILE}"
echo "  Exec: ${EXEC}"
echo "Start SYNAPSE from the app grid (or log out and in once if the dock still shows the old icon)."
