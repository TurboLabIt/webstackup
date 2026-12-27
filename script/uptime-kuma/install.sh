#!/usr/bin/env bash
### AUTOMATIC UPTIME KUMA INSTALLER BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/uptime-kuma/install.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/uptime-kuma/install.sh | sudo bash
#
# It installs the latest stable release, run by PM2 as webstackup. Run it again to update: the data folder is kept.
# It listens on localhost only: https://github.com/TurboLabIt/webstackup/tree/master/script/caddy/install.sh
#
# Based on: https://github.com/louislam/uptime-kuma/wiki/%F0%9F%94%A7-How-to-Install

## bash-fx
if [ -z $(command -v curl) ]; then sudo apt update && sudo apt install curl -y; fi

if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "💿 Uptime Kuma installer"
rootCheck


UPTIME_KUMA_INSTALL_DIR=/var/www/uptime-kuma/


fxTitle "Installing pre-requisites..."
fxAptUpdate
## iputils-ping: the "Ping" monitors run the system command, and a minimized Ubuntu doesn't have it
apt install git iputils-ping -y

# https://github.com/TurboLabIt/webstackup/tree/master/script/account/generate-www-data.sh
curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/account/generate-www-data.sh | sudo bash

if [ -z "$(command -v npm)" ]; then

  # https://github.com/TurboLabIt/webstackup/tree/master/script/node.js/install.sh
  curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/node.js/install.sh | sudo bash
fi


fxTitle "Application check..."
if [ ! -d "${UPTIME_KUMA_INSTALL_DIR}" ]; then

  fxInfo "Directory not found. Cloning..."
  sudo -u webstackup -H git clone https://github.com/louislam/uptime-kuma.git "${UPTIME_KUMA_INSTALL_DIR}"
fi

cd "${UPTIME_KUMA_INSTALL_DIR}" || fxCatastrophicError "Can't access ##${UPTIME_KUMA_INSTALL_DIR}##"


fxTitle "Looking for the latest stable release..."
## the default branch is the development version: it must never be run
sudo -u webstackup -H git fetch --tags --force
UPTIME_KUMA_VERSION=$(sudo -u webstackup -H git tag --list | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)

if [ -z "${UPTIME_KUMA_VERSION}" ]; then
  fxCatastrophicError "No stable release found"
fi

fxOK "${UPTIME_KUMA_VERSION}"


fxTitle "Checking the Node.js version..."
UPTIME_KUMA_NODE_MIN=$(sudo -u webstackup -H git show "${UPTIME_KUMA_VERSION}:package.json" | grep -oP '"node": *">= *\K[0-9.]+')
NODE_CURRENT=$(node --version)
NODE_CURRENT=${NODE_CURRENT#v}

if fxVersionMinCheck "${UPTIME_KUMA_NODE_MIN}" "${NODE_CURRENT}"; then
  fxCatastrophicError "Uptime Kuma ${UPTIME_KUMA_VERSION} requires Node.js ${UPTIME_KUMA_NODE_MIN} or later, but the current version is ${NODE_CURRENT}"
fi

fxOK "OK, ##${NODE_CURRENT}## (required: ${UPTIME_KUMA_NODE_MIN})"


fxTitle "Switching to ##${UPTIME_KUMA_VERSION}##..."
sudo -u webstackup -H git -c advice.detachedHead=false checkout --force "${UPTIME_KUMA_VERSION}" || fxCatastrophicError "git checkout failed"


fxTitle "Installing the dependencies..."
sudo -u webstackup -H npm ci --omit dev --no-audit || fxCatastrophicError "npm ci failed"


fxTitle "Downloading the pre-built frontend..."
## download-dist reports success even when the download fails
rm -rf "${UPTIME_KUMA_INSTALL_DIR}dist"
sudo -u webstackup -H npm run download-dist

if [ ! -f "${UPTIME_KUMA_INSTALL_DIR}dist/index.html" ]; then
  fxCatastrophicError "Frontend download failed"
fi


fxTitle "Listening on localhost only..."
UPTIME_KUMA_ENV_FILE=${UPTIME_KUMA_INSTALL_DIR}.env
sudo -u webstackup -H touch "${UPTIME_KUMA_ENV_FILE}"

if grep -q '^UPTIME_KUMA_HOST=' "${UPTIME_KUMA_ENV_FILE}"; then
  fxInfo "UPTIME_KUMA_HOST is already set in ##${UPTIME_KUMA_ENV_FILE}##, skipping 🦘"
else
  fxDotEnvSet "${UPTIME_KUMA_ENV_FILE}" UPTIME_KUMA_HOST 127.0.0.1
fi


fxTitle "Installing PM2..."
if [ -z "$(command -v pm2)" ]; then
  npm install -g pm2
else
  fxInfo "Already installed"
fi

UPTIME_KUMA_USER_HOME=$(fxGetUserHomePath webstackup)

if [ ! -d "${UPTIME_KUMA_USER_HOME}.pm2/modules/pm2-logrotate" ]; then
  sudo -u webstackup -H pm2 install pm2-logrotate
fi


fxTitle "Starting Uptime Kuma..."
## not a restart: PM2 would keep the start command of the previous release
sudo -u webstackup -H pm2 delete uptime-kuma > /dev/null 2>&1
sudo -u webstackup -H pm2 start ecosystem.config.js
sudo -u webstackup -H pm2 save


fxTitle "Starting PM2 at boot as webstackup..."
## PM2_HOME: or it would create an useless /root/.pm2
PM2_HOME="${UPTIME_KUMA_USER_HOME}.pm2" pm2 startup systemd -u webstackup --hp "${UPTIME_KUMA_USER_HOME}"

if ! systemctl is-active --quiet pm2-webstackup; then

  ## from the daemon started by this script to the one managed by systemd, the same way it happens at boot
  sudo -u webstackup -H pm2 kill
  systemctl start pm2-webstackup
fi


fxTitle "Waiting for Uptime Kuma..."
for UPTIME_KUMA_WAIT in {1..60}; do

  if curl -s -o /dev/null http://localhost:3001; then
    UPTIME_KUMA_READY=1
    break
  fi

  sleep 1
done

sudo -u webstackup -H pm2 list

if [ "${UPTIME_KUMA_READY}" != 1 ]; then
  fxCatastrophicError "Uptime Kuma isn't responding. Check the log: sudo -u webstackup -H pm2 logs uptime-kuma"
fi

fxOK "Uptime Kuma is ready on ##127.0.0.1:3001##"

fxInfo "To open it from another computer, it needs a reverse proxy. For example, Caddy:"
fxMessage "curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/caddy/install.sh | sudo bash"

fxWarning "First install? The first visitor creates the admin account. Do it now, on http://localhost:3001 via SSH tunnel:"
fxMessage "ssh -L 3001:127.0.0.1:3001 <user>@$(hostname -I | awk '{print $1}')"


fxEndFooter
