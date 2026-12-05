#!/usr/bin/env bash
### ADD A WINDOWS ENTRY TO THE GRUB BOOT MENU (DUAL BOOT WITHOUT OS-PROBER) BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/power/grub-windows.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/power/grub-windows.sh | sudo bash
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

fxHeader "🪟 GRUB Windows entry"
rootCheck


fxTitle "⬇️ Downloading grub-windows.conf..."
## into a temp file first: update-grub runs every file in /etc/grub.d and stops at the first one that fails,
## so a truncated download or an error page must never land there
GRUB_WINDOWS_TMP=$(mktemp)
curl -fsSL -o "${GRUB_WINDOWS_TMP}" https://raw.githubusercontent.com/TurboLabIt/webstackup/master/config/power/grub-windows.conf

if [ "$?" != 0 ] || ! grep -q "^menuentry 'Windows'" "${GRUB_WINDOWS_TMP}"; then
  rm -f "${GRUB_WINDOWS_TMP}"
  fxCatastrophicError "Download failed: nothing was changed"
fi


fxTitle "📋 Installing it as /etc/grub.d/40_webstackup_windows..."
mv "${GRUB_WINDOWS_TMP}" /etc/grub.d/40_webstackup_windows


fxTitle "🔑 Making it executable (update-grub skips the other files)..."
chmod u=rwx,go=rx /etc/grub.d/40_webstackup_windows


fxTitle "🧹 Removing /etc/default/grub.d/webstackup_dual-boot.cfg (if any)..."
rm -fv /etc/default/grub.d/webstackup_dual-boot.cfg


fxTitle "📂 Creating /etc/default/grub.d..."
mkdir -p /etc/default/grub.d


fxTitle "📝 Writing /etc/default/grub.d/webstackup_disable-os-prober.cfg..."
printf 'GRUB_DISABLE_OS_PROBER=true\nGRUB_TIMEOUT_STYLE=menu\nGRUB_TIMEOUT=5\n' | tee /etc/default/grub.d/webstackup_disable-os-prober.cfg


fxTitle "🔄 Running update-grub..."
update-grub


fxEndFooter
