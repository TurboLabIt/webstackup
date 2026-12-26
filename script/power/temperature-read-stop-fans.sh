#!/usr/bin/env bash
## Fan always on, or always off? On some mini PCs (CHUWI LarkBox) the firmware updates the fan only when the OS reads the temperature.
## This script installs a service which reads it every 2 seconds.
#
# clear && sudo bash /usr/local/turbolab.it/webstackup/script/power/temperature-read-stop-fans.sh
#
# Source: https://forum.chuwi.com/t/larkbox-fan-does-not-work-rigth-on-linux/14697/9

echo ""

## bash-fx
if [ -z $(command -v curl) ]; then sudo apt update && sudo apt install curl -y; fi
if [ ! -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/master/setup.sh | sudo bash; fi
source /usr/local/turbolab.it/bash-fx/bash-fx.sh
## bash-fx is ready


fxHeader "🔇 Read the temperature, stop the fans!"
rootCheck


fxTitle "thermal_zone..."
if ! ls /sys/class/thermal/thermal_zone*/temp > /dev/null 2>&1; then
  fxCatastrophicError "No thermal zone found: there's no temperature to read on this system"
fi

for THERMAL_ZONE in /sys/class/thermal/thermal_zone*; do
  echo "$(basename "$THERMAL_ZONE") | $(cat "$THERMAL_ZONE/type") | $(cat "$THERMAL_ZONE/temp" 2>&1)"
done


if [ ! -z "$(command -v sensors)" ]; then
  fxTitle "sensors..."
  sensors
fi


fxTitle "Installing the service..."
## https://github.com/TurboLabIt/webstackup/blob/master/config/power/temperature-read-stop-fans.service
READ_TEMPS_SERVICE=temperature-read-stop-fans.service
fxLink "/usr/local/turbolab.it/webstackup/config/power/${READ_TEMPS_SERVICE}" "/etc/systemd/system/${READ_TEMPS_SERVICE}"
systemctl daemon-reload
systemctl enable "$READ_TEMPS_SERVICE"
systemctl restart "$READ_TEMPS_SERVICE"
systemctl --no-pager status "$READ_TEMPS_SERVICE"
systemctl is-active --quiet "$READ_TEMPS_SERVICE"
fxExitOnNonZero $?


fxEndFooter
