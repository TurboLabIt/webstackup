#!/usr/bin/env bash
### AUTOMATIC REMMINA INSTALLER (FLATHUB) BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/remmina/install.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/remmina/install.sh | sudo bash
#
# Based on: https://gitlab.com/Remmina/Remmina/-/wikis/home
#
# Replaces the apt package with the Flathub one, which gets every Remmina release within days (the PPA can go
# months without a build). The preferences and profiles of every user are copied over

## bash-fx
if [ -z $(command -v curl) ]; then sudo apt update && sudo apt install curl -y; fi

if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "🖥️ Remmina installer (Flathub)"
rootCheck

REMMINA_FLATPAK_ID=org.remmina.Remmina


## Flatpak + Flathub
if [ -z "$(command -v flatpak)" ]; then
  FLATPAK_JUST_INSTALLED=1
fi

WSU_DIR=/usr/local/turbolab.it/webstackup/
if [ -f "${WSU_DIR}script/flatpak/install.sh" ]; then
  bash "${WSU_DIR}script/flatpak/install.sh"
else
  curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/flatpak/install.sh | sudo bash
fi

if [ "$?" != 0 ] || [ -z "$(command -v flatpak)" ]; then
  fxCatastrophicError "Flatpak and Flathub are not ready"
fi


## the apt package is removed only once the Flatpak is in: a failed download leaves Remmina as it was
fxTitle "💿 Installing Remmina from Flathub..."
flatpak install -y --or-update flathub "${REMMINA_FLATPAK_ID}"

if ! flatpak info "${REMMINA_FLATPAK_ID}" > /dev/null 2>&1; then
  fxCatastrophicError "Remmina was not installed from Flathub"
fi


fxTitle "🎞️ Installing the H.264 codecs..."
## FreeRDP decodes H.264 with FFmpeg, and the FFmpeg of the runtime has no patent-encumbered codecs: the full one is the
## codecs-extra extension of the runtime. The wiki's org.freedesktop.Platform.openh264 is obsolete: current runtimes
## don't declare it anymore. "flatpak update" brings the matching codecs-extra in when Remmina moves to a newer runtime
REMMINA_RUNTIME=$(flatpak info --show-runtime "${REMMINA_FLATPAK_ID}")
CODECS_EXTRA_BRANCH=$(flatpak info --show-metadata "${REMMINA_RUNTIME}" | \
  awk -F' *= *' '/^\[/ { f = ($0 == "[Extension org.freedesktop.Platform.codecs-extra]") } f && $1 == "version" { print $2 }')

if [ -z "${CODECS_EXTRA_BRANCH}" ]; then
  fxWarning "##${REMMINA_RUNTIME}## declares no codecs-extra extension: no H.264"
else
  flatpak install -y --or-update flathub "org.freedesktop.Platform.codecs-extra//${CODECS_EXTRA_BRANCH}"
fi


fxTitle "🔪 Closing Remmina..."
## nothing may write the preferences and profiles while they're copied. The Flatpak's process is "remmina" too
if pgrep -x remmina > /dev/null; then

  pkill -x remmina

  for REMMINA_WAIT in {1..10}; do

    if ! pgrep -x remmina > /dev/null; then
      break
    fi

    sleep 1
  done

  if pgrep -x remmina > /dev/null; then
    pkill -9 -x remmina
  fi

  fxOK "Remmina closed"

else

  fxInfo "Remmina is not running"
fi


fxTitle "📂 Copying the preferences and profiles..."
## the Flatpak reads them from ~/.var/app/org.remmina.Remmina/. Copied, not moved: the originals stay as they are.
## A folder already there is never overwritten (a re-run, or the Flatpak was used before)
function remminaCopyUserDir()
{
  local REMMINA_USER=$1
  local SOURCE_DIR=$2
  local TARGET_DIR=$3

  if [ ! -d "${SOURCE_DIR}" ]; then
    return 1
  fi

  if [ -e "${TARGET_DIR}" ]; then

    fxInfo "##${TARGET_DIR}## already exists: not overwritten"
    return 1
  fi

  ## as the user: everything created (~/.var too, when missing) must be theirs, or the Flatpak can't write there
  sudo -u "${REMMINA_USER}" mkdir -p "$(dirname "${TARGET_DIR}")"

  if ! sudo -u "${REMMINA_USER}" cp -a "${SOURCE_DIR}" "${TARGET_DIR}"; then

    fxWarning "Copy failed: ##${SOURCE_DIR}## ➡️ ##${TARGET_DIR}##"
    return 1
  fi

  fxOK "${SOURCE_DIR} ➡️ ${TARGET_DIR}"
}


REMMINA_USERS_FOUND=0
while IFS=: read -r REMMINA_USER _ REMMINA_USER_UID _ _ REMMINA_USER_HOME _; do

  ## people only, no system accounts
  if [ "${REMMINA_USER_UID}" -lt 1000 ] || [ "${REMMINA_USER_UID}" -ge 65534 ]; then
    continue
  fi

  if [ ! -d "${REMMINA_USER_HOME}/.config/remmina" ] && [ ! -d "${REMMINA_USER_HOME}/.local/share/remmina" ]; then
    continue
  fi

  REMMINA_USERS_FOUND=1
  fxInfo "👤 ${REMMINA_USER}"

  REMMINA_USER_FLATPAK_DIR="${REMMINA_USER_HOME}/.var/app/${REMMINA_FLATPAK_ID}"

  ## preferences
  remminaCopyUserDir "${REMMINA_USER}" "${REMMINA_USER_HOME}/.config/remmina" "${REMMINA_USER_FLATPAK_DIR}/config/remmina"

  ## profiles. A password stored in the keyring ("password=." in the profile) is bound to the full path of the
  ## profile, which just changed: Remmina asks for it again, once
  if
    remminaCopyUserDir "${REMMINA_USER}" "${REMMINA_USER_HOME}/.local/share/remmina" "${REMMINA_USER_FLATPAK_DIR}/data/remmina" &&
    grep -Eqs '^[a-z_]*(password|passphrase)=\.$' "${REMMINA_USER_FLATPAK_DIR}/data/remmina/"*.remmina
  then
    fxWarning "The passwords saved in the keyring don't follow the profiles: Remmina asks for each of them once. The old ones are still in Passwords and Keys, as \"Remmina: <profile> - password\""
  fi

  ## the tray applet autostart runs "remmina -i", which is gone with the apt package. The Flatpak leaves an existing
  ## file alone, so it's rewritten the way the Flatpak writes it (with no TryExec, which would hide the entry)
  REMMINA_AUTOSTART_FILE="${REMMINA_USER_HOME}/.config/autostart/remmina-applet.desktop"
  if [ -f "${REMMINA_AUTOSTART_FILE}" ] && grep -q '^Exec=remmina ' "${REMMINA_AUTOSTART_FILE}"; then

    sudo -u "${REMMINA_USER}" sed -i -e "s|^Exec=remmina |Exec=flatpak run ${REMMINA_FLATPAK_ID} |" -e '/^TryExec=remmina$/d' \
      "${REMMINA_AUTOSTART_FILE}"

    fxOK "Tray applet autostart: $(grep '^Exec=' "${REMMINA_AUTOSTART_FILE}")"
  fi

done < <(getent passwd)

if [ "${REMMINA_USERS_FOUND}" = 0 ]; then
  fxInfo "No preferences or profiles found"
fi


fxTitle "🗑️ Removing the apt package..."
## no --auto-remove: it would take along every autoremovable package of the system. zzupdate's autoremove gets the leftovers
DEBIAN_FRONTEND=noninteractive apt purge 'remmina*' -y

if [ -n "$(command -v snap)" ] && snap list remmina > /dev/null 2>&1; then
  fxWarning "Remmina is installed as a snap too, left alone: its profiles are in ~/snap/remmina. Once they're safe: sudo snap remove remmina"
fi


fxTitle "ℹ️ Installed version"
flatpak info "${REMMINA_FLATPAK_ID}" | grep -E '^ *(Ref|Version|Runtime):'

fxOK "Remmina is ready! Start it from the apps menu or with: flatpak run ${REMMINA_FLATPAK_ID}"
fxInfo "zzupdate keeps it updated (flatpak update)"

if [ "${FLATPAK_JUST_INSTALLED}" = "1" ]; then
  fxImportantMessage "Flatpak was just installed: restart the system, or Remmina won't show up in the apps menu"
fi

fxEndFooter
