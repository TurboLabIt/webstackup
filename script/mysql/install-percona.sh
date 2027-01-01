#!/usr/bin/env bash
### AUTOMATIC PERCONA INSTALLER BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/mysql/install-percona.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/mysql/install-percona.sh | sudo MYSQL_VER=8.4 bash
#
# 📚 https://docs.percona.com/percona-server/8.4/quickstart-apt.html

## bash-fx
if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "💿 Percona installer"
rootCheck

fxTitle "Removing any old previous instance..."
## noninteractive and quotes: the reasons are in install.sh. The existing databases are kept: use remove.sh to delete them
## percona-server*: without it, running this script again deletes the configuration of Percona, which doesn't start anymore
DEBIAN_FRONTEND=noninteractive apt purge --auto-remove 'mysql*' 'percona-server*' -y
rm -rf /etc/mysql

fxTitle "Installing..."
fxAptUpdate
sudo apt install curl gnupg2 lsb-release -y && \
  curl -Lo /tmp/percona-release_latest.generic_all.deb https://repo.percona.com/apt/percona-release_latest.generic_all.deb && \
  sudo apt install /tmp/percona-release_latest.generic_all.deb -y && \
  fxAptUpdate 0 && sudo percona-release setup ps-84-lts && sudo percona-release enable ps-84-lts release && \
  fxAptUpdate 0 && sudo DEBIAN_FRONTEND=noninteractive apt install percona-server-server -y

## noninteractive: nobody is asked for a root password. With no databases to keep, Percona lets the Linux root user in without it
fxImportantMessage "New installation: no root password, log in with \"sudo mysql\". Existing databases: the users and passwords have not changed"


fxTitle "Restarting MySQL"
service mysql restart
systemctl --no-pager status mysql

fxEndFooter
