#!/usr/bin/env bash
### AUTOMATIC FLATPAK INSTALLER BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/flatpak/install.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/flatpak/install.sh | sudo bash
#
# Based on: https://flathub.org/en/setup/Ubuntu (Bazaar skipped)

## bash-fx
if [ -z $(command -v curl) ]; then sudo apt update && sudo apt install curl -y; fi

if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "📦 Flatpak installer"
rootCheck


fxTitle "💿 Installing Flatpak..."
if [ -n "$(command -v flatpak)" ]; then

  fxOK "Already installed: $(flatpak --version)"

else

  fxAptUpdate
  apt install flatpak -y

  if [ -z "$(command -v flatpak)" ]; then
    fxCatastrophicError "Flatpak was not installed (apt failure?)"
  fi

  FLATPAK_JUST_INSTALLED=1
fi


fxTitle "🏪 Adding the Flathub repository..."
## run as root, so it's the system-wide installation: shared by every user, updated by zzupdate
if ! flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo; then
  fxCatastrophicError "Flathub could not be added"
fi

fxOK "Flathub is ready"


if [ "${FLATPAK_JUST_INSTALLED}" = "1" ]; then
  fxImportantMessage "Restart the system to complete the setup: Flatpak apps show up in the apps menu only after that"
fi

fxEndFooter
