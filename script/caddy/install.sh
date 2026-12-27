#!/usr/bin/env bash
### AUTOMATIC CADDY INSTALLER BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/caddy/install.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/caddy/install.sh | sudo bash
#
# Caddy as the HTTPS reverse proxy of a single app running on the same server, i.e. Uptime Kuma.
# The certificate is managed by certbot, not by Caddy: request it first.
#
# Variables
# ---------
# CADDY_DOMAIN=monitor.my-app.com
# CADDY_PROXY_TARGET=127.0.0.1:3001
#
# Based on: https://caddyserver.com/docs/install#debian-ubuntu-raspbian

## bash-fx
if [ -z $(command -v curl) ]; then sudo apt update && sudo apt install curl -y; fi

if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "💿 Caddy installer"
rootCheck


fxTitle "📛 Enter the domain"
fxInfo "For example: \"monitor.my-app.com\""
while [ -z "$CADDY_DOMAIN" ]; do

  echo "🤖 Provide the domain"
  read -p ">> " CADDY_DOMAIN < /dev/tty

done

fxOK "OK, working on ##${CADDY_DOMAIN}##"


fxTitle "🎯 Enter the address of the app"
while [ -z "$CADDY_PROXY_TARGET" ]; do

  echo "🤖 Provide address:port or hit Enter for ##127.0.0.1:3001## (Uptime Kuma)"
  read -p ">> " CADDY_PROXY_TARGET < /dev/tty

  if [ -z "$CADDY_PROXY_TARGET" ]; then
    CADDY_PROXY_TARGET=127.0.0.1:3001
  fi

done

fxOK "OK, forwarding the requests to ##${CADDY_PROXY_TARGET}##"


fxTitle "🔏 Looking for the certificate..."
CADDY_CERT_DIR=/etc/letsencrypt/live/${CADDY_DOMAIN}/

if [ ! -f "${CADDY_CERT_DIR}fullchain.pem" ] || [ ! -f "${CADDY_CERT_DIR}privkey.pem" ]; then

  fxWarning "##${CADDY_CERT_DIR}## not found! Request the certificate, then run this script again"

  if [ -z "$(command -v certbot)" ] || [ -z "$(command -v acme-dns-client)" ]; then
    fxInfo "Install certbot and acme-dns-client:"
    fxMessage "curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/https/letsencrypt-install.sh | sudo bash"
  fi

  fxInfo "Request the certificate via DNS (it doesn't need any open port):"
  fxMessage "sudo acme-dns-client register -d ${CADDY_DOMAIN} -s https://auth.acme-dns.io"
  fxMessage "sudo certbot certonly --manual --preferred-challenges dns --manual-auth-hook acme-dns-client -d ${CADDY_DOMAIN}"

  fxCatastrophicError "Certificate not found"
fi

fxOK "${CADDY_CERT_DIR}"


## installing/updating WSU
WSU_DIR=/usr/local/turbolab.it/webstackup/
if [ -f "${WSU_DIR}setup-if-stale.sh" ]; then
  "${WSU_DIR}setup-if-stale.sh"
else
  curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/setup.sh | sudo bash
fi

source "${WSU_DIR}script/base.sh"


fxTitle "Installing prerequisites..."
fxAptUpdate
apt install curl gnupg2 ca-certificates -y


fxTitle "Importing the Caddy signing key..."
curl -fsSL https://dl.cloudsmith.io/public/caddy/stable/gpg.key | gpg --dearmor | sudo tee /usr/share/keyrings/caddy-stable-archive-keyring.gpg >/dev/null


fxTitle "Creating the apt source file..."
rm -f /etc/apt/sources.list.d/*caddy*
cat <<EOFREPO | sudo tee /etc/apt/sources.list.d/webstackup-caddy.sources
Types: deb
URIs: https://dl.cloudsmith.io/public/caddy/stable/deb/debian
Suites: any-version
Components: main
Signed-By: /usr/share/keyrings/caddy-stable-archive-keyring.gpg
EOFREPO

echo -e "Package: caddy\nPin: origin dl.cloudsmith.io\nPin-Priority: 900\n" | sudo tee /etc/apt/preferences.d/99caddy


fxTitle "apt install caddy..."
fxAptUpdate 0
apt install caddy -y

if [ -z "$(command -v caddy)" ]; then
  fxCatastrophicError "Caddy installation failed"
fi


## not /etc/caddy/Caddyfile: it belongs to the package, and zzupdate lets the upgrades replace it
CADDY_CONFIG_FILE=/etc/caddy/webstackup.caddyfile

fxTitle "Writing ##${CADDY_CONFIG_FILE}##..."
cat <<EOFCONFIG | sudo tee "${CADDY_CONFIG_FILE}"
{
	## the certificate is managed by certbot
	auto_https disable_certs

	## no HTTP/3: zzfirewall doesn't open UDP, and the public port may not be 443
	servers {
		protocols h1 h2
	}
}

${CADDY_DOMAIN} {
	tls /run/credentials/caddy.service/fullchain.pem /run/credentials/caddy.service/privkey.pem
	reverse_proxy ${CADDY_PROXY_TARGET}
}
EOFCONFIG


fxTitle "Customizing the service..."
mkdir -p /etc/systemd/system/caddy.service.d/
cat <<EOFSERVICE | sudo tee /etc/systemd/system/caddy.service.d/30-webstackup.conf
[Service]
## the caddy user can't read /etc/letsencrypt: systemd reads the certificate for it, at every start
LoadCredential=fullchain.pem:${CADDY_CERT_DIR}fullchain.pem
LoadCredential=privkey.pem:${CADDY_CERT_DIR}privkey.pem

ExecStart=
ExecStart=/usr/bin/caddy run --environ --config ${CADDY_CONFIG_FILE}
ExecReload=
ExecReload=/usr/bin/caddy reload --config ${CADDY_CONFIG_FILE} --force
EOFSERVICE

systemctl daemon-reload
systemctl enable caddy


fxTitle "Deploying the post-renewal hook..."
mkdir -p /etc/letsencrypt/renewal-hooks/deploy/
fxLink ${WEBSTACKUP_SCRIPT_DIR}https/certificate-renewal-action.sh /etc/letsencrypt/renewal-hooks/deploy/webstackup-certificate-renewal-action.sh


fxTitle "Restarting Caddy..."
if ! systemctl restart caddy; then

  journalctl -u caddy -n 20 --no-pager
  fxCatastrophicError "Caddy failed to start"
fi


fxTitle "Testing https://${CADDY_DOMAIN}/ on this server..."
CADDY_HTTP_STATUS=$(curl -s -o /dev/null -m 15 -w '%{http_code}' --resolve "${CADDY_DOMAIN}:443:127.0.0.1" "https://${CADDY_DOMAIN}/")

if [ "${CADDY_HTTP_STATUS}" = "000" ]; then
  fxCatastrophicError "No valid HTTPS response. Check the log: sudo journalctl -u caddy"
fi

if [ "${CADDY_HTTP_STATUS}" = "502" ]; then
  fxWarning "Caddy is working, but the app isn't responding on ##${CADDY_PROXY_TARGET}##"
else
  fxOK "It works! (HTTP ${CADDY_HTTP_STATUS})"
fi


fxEndFooter
