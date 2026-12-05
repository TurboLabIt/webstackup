#!/usr/bin/env bash
### SHOW EVERY INSTALLED OS IN THE GRUB BOOT MENU (DUAL BOOT) BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/power/boot-os-reprober.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/power/boot-os-reprober.sh | sudo bash
#
# Based on: https://turbolab.it/3551

## bash-fx
if [ -z $(command -v curl) ]; then sudo apt update && sudo apt install curl -y; fi

if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "🥾 Boot OS re-prober"
rootCheck


fxTitle "💿 Installing os-prober..."
if [ -n "$(command -v os-prober)" ]; then

  fxOK "Already installed"

else

  fxAptUpdate
  apt install os-prober -y

  if [ -z "$(command -v os-prober)" ]; then
    fxCatastrophicError "os-prober was not installed (apt failure?)"
  fi
fi


fxTitle "🧹 Removing the grub-windows.sh files (if any)..."
rm -fv /etc/grub.d/40_webstackup_windows /etc/default/grub.d/webstackup_disable-os-prober.cfg


fxTitle "📂 Creating /etc/default/grub.d..."
mkdir -p /etc/default/grub.d


fxTitle "📝 Writing /etc/default/grub.d/webstackup_dual-boot.cfg..."
printf 'GRUB_DISABLE_OS_PROBER=false\nGRUB_TIMEOUT_STYLE=menu\nGRUB_TIMEOUT=5\n' | tee /etc/default/grub.d/webstackup_dual-boot.cfg


fxTitle "🔄 Running update-grub..."
update-grub


fxEndFooter
