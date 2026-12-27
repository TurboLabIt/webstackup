#!/usr/bin/env bash
### ACME-DNS-CLIENT INSTALLER BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/https/acme-dns-client-install.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/https/acme-dns-client-install.sh | sudo bash
#
# It lets certbot validate the domains via DNS. It doesn't touch certbot, nor the existing certificates.
#
# Based on: https://github.com/acme-dns/acme-dns-client

## bash-fx
if [ -z $(command -v curl) ]; then sudo apt update && sudo apt install curl -y; fi

if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "💿 acme-dns-client installer"
rootCheck


## https://github.com/acme-dns/acme-dns-client/releases/latest
URL="https://github.com/acme-dns/acme-dns-client/releases/download/v0.3/acme-dns-client_0.3_linux_$(fxGetCpuArch).tar.gz"
fxInfo "Downloading ${URL} ..."
curl -Lo /tmp/acme-dns-client.tar.gz "${URL}"

fxTitle "Installing acme-dns-client...."
tar -zxf /tmp/acme-dns-client.tar.gz -C /usr/local/bin/ acme-dns-client
rm -f /tmp/acme-dns-client.tar.gz
chown root:root /usr/local/bin/acme-dns-client
chmod u=rwx,go=rx /usr/local/bin/acme-dns-client


fxEndFooter
