#!/usr/bin/env bash
### AUTOMATIC MYSQL INSTALL BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/mysql/install.sh
#
# sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/mysql/install.sh | sudo MYSQL_VER=9.7 bash
#
# Based on: https://turbolab.it/1381

## bash-fx
if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "💿 MySQL installer"
rootCheck

fxTitle "Removing any old previous instance..."
## the old repo goes first: if it's broken, apt refuses to remove or install anything
rm -rf /etc/apt/sources.list.d/*mysql*

## noninteractive: the package asks whether to delete the databases, but the keyboard doesn't reach it when this script
## is piped into sudo, and killing the question counts as a "yes". The default answer is "no": use remove.sh to delete them
## quotes: without them, a mysql.sh in the current directory would be used as the name of the package to remove
DEBIAN_FRONTEND=noninteractive apt purge --auto-remove 'mysql*' -y
rm -rf /etc/mysql

## same check as the package: with any file in here, it doesn't create a new instance and it ignores the new root password
if [ -n "$(ls -A /var/lib/mysql 2>/dev/null)" ]; then

  WSU_MYSQL_DATA_KEPT=1
  fxImportantMessage "Existing databases found in /var/lib/mysql: they are kept, together with their users and passwords"

else

  WSU_MYSQL_DATA_KEPT=0
fi


fxTitle "Installing prerequisites..."
## without gpg (Ubuntu minimal) the key isn't imported, apt ignores the repo and installs the MySQL of the distribution
## 0 = always: the "apt purge" above has just rebuilt the file by which fxAptUpdate tells the age of the cache
fxAptUpdate 0
apt install curl gnupg2 ca-certificates lsb-release -y


fxTitle "Import an official signing key..."
rm -rf /usr/share/keyrings/*mysql*
curl https://raw.githubusercontent.com/TurboLabIt/webstackup/refs/heads/master/config/mysql/key.pgp | \
  gpg --dearmor | sudo tee /usr/share/keyrings/mysql.gpg >/dev/null


fxTitle "Selecting the version..."
if [ -z "${MYSQL_VER}" ]; then

  MYSQL_VER=9.7
  fxImportantMessage "MYSQL_VER is not set - defaulting to MySQL ${MYSQL_VER}"

else

  fxInfo "Selecting the configured MYSQL_VER version, MySQL ${MYSQL_VER}"
fi


fxTitle "Setting up the repo..."
## https://dev.mysql.com/doc/mysql-apt-repo-quick-guide/en/#apt-repo-fresh-install

WSU_MYSQL_APT_FILE=/etc/apt/sources.list.d/webstackup-mysql.sources

if [ "${MYSQL_VER}" = "5.7" ]; then

  WSU_MYSQL_LSB_RELEASE=bionic

  WSU_MYSQL_OS_VER_WARN="MySQL ${MYSQL_VER} is not available for new Ubuntu releases - Using repo for ${WSU_MYSQL_LSB_RELEASE}"
  fxImportantMessage "$WSU_MYSQL_OS_VER_WARN"
  echo "## $WSU_MYSQL_OS_VER_WARN" >> ${WSU_MYSQL_APT_FILE}

  WSU_MYSQL_OS_VER_WARN="Check: 22.04 http://repo.mysql.com/apt/ubuntu/dists/jammy/ vs 18.04 http://repo.mysql.com/apt/ubuntu/dists/bionic/"
  fxImportantMessage "$WSU_MYSQL_OS_VER_WARN"
  echo "## $WSU_MYSQL_OS_VER_WARN" >> ${WSU_MYSQL_APT_FILE}

else

  WSU_MYSQL_LSB_RELEASE=$(lsb_release -sc)
  fxInfo "Detected version: ${WSU_MYSQL_LSB_RELEASE}"
fi

if [ "${MYSQL_VER}" = "8.4" ] || [ "${MYSQL_VER}" = "9.7" ]; then
  MYSQL_VER=${MYSQL_VER}-lts
fi


## MySQL 8.0 only: it has no packages for Ubuntu 26.04, use the ones for 24.04
if [ "${MYSQL_VER}" = "8.0" ] && [ "${WSU_MYSQL_LSB_RELEASE}" = "resolute" ]; then
  WSU_MYSQL_LSB_RELEASE=noble
fi


cat <<EOF | sudo tee -a ${WSU_MYSQL_APT_FILE}
Types: deb deb-src
URIs: http://repo.mysql.com/apt/ubuntu/
Suites: $WSU_MYSQL_LSB_RELEASE
Components: mysql-${MYSQL_VER}
Signed-By: /usr/share/keyrings/mysql.gpg

Types: deb
URIs: http://repo.mysql.com/apt/ubuntu/
Suites: $WSU_MYSQL_LSB_RELEASE
Components: mysql-tools
Signed-By: /usr/share/keyrings/mysql.gpg
EOF

ls -la /etc/apt/sources.list.d/


fxTitle "Set up repository pinning to prefer our packages over distribution-provided ones..."
## a single "Pin:" line: apt ignores all of them but the last one
echo -e "Package: *\nPin: origin repo.mysql.com\nPin-Priority: 900\n" | sudo tee /etc/apt/preferences.d/99mysql
  
fxTitle "Generating a random MySQL root password..."
MYSQL_ROOT_PASSWORD="$(head /dev/urandom | tr -dc 'A-Za-z0-9' | head -c 19)"
debconf-set-selections <<< "mysql-community-server mysql-community-server/root-pass password ${MYSQL_ROOT_PASSWORD}"
debconf-set-selections <<< "mysql-community-server mysql-community-server/re-root-pass password ${MYSQL_ROOT_PASSWORD}"
debconf-set-selections <<< "mysql-community-server mysql-server/default-auth-override select"

fxTitle "Installing..."
fxAptUpdate 0
DEBIAN_FRONTEND=noninteractive apt install mysql-server mysql-client -y -qq
  
fxTitle "Enabling Webstackup custom config for MySQL..."
WSU_MYSQL_SOURCE_CONFIG=${WEBSTACKUP_INSTALL_DIR}config/mysql/mysql.cnf
WSU_MYSQL_DEST_CONFIG=/etc/mysql/mysql.conf.d/00-webstackup.cnf

if [ -f "$WSU_MYSQL_SOURCE_CONFIG" ]; then

  ## must cp: symlink is ignored (AppArmor), hardlink becomes stale after each pull (different inode)
  cp "$WSU_MYSQL_SOURCE_CONFIG" "${WSU_MYSQL_DEST_CONFIG}"

else
  
  curl -Lo "${WSU_MYSQL_DEST_CONFIG}" "https://raw.githubusercontent.com/TurboLabIt/webstackup/master/config/mysql/mysql.cnf"
fi

if [ "${MYSQL_VER}" = "5.7" ]; then

  fxTitle "Disabling incompatible MySQL ${MYSQL_VER} parameters..."
  sed -i 's|mysqlx = off|#mysqlx = off|g' "${WSU_MYSQL_DEST_CONFIG}"
  sed -i 's|mysqlx-bind-address|#mysqlx-bind-address|g' "${WSU_MYSQL_DEST_CONFIG}"

  ## prevent overwrite from webstackup update
  mv "$WSU_MYSQL_DEST_CONFIG" /etc/mysql/mysql.conf.d/00-webstackup-legacy.cnf
fi

chmod u=rw,go=r /etc/mysql/mysql.conf.d/*.cnf


MYSQL_CREDENTIALS_DIR="/etc/turbolab.it/"
MYSQL_CREDENTIALS_FULLPATH="${MYSQL_CREDENTIALS_DIR}mysql.conf"

if [ "${WSU_MYSQL_DATA_KEPT}" = 0 ]; then

  fxTitle "Saving MySQL root credentials to ${MYSQL_CREDENTIALS_FULLPATH}..."

  mkdir -p "$MYSQL_CREDENTIALS_DIR"
  echo "MYSQL_USER='root'" > "${MYSQL_CREDENTIALS_FULLPATH}"
  echo "MYSQL_PASSWORD='$MYSQL_ROOT_PASSWORD'" >> "${MYSQL_CREDENTIALS_FULLPATH}"
  echo "MYSQL_HOST=localhost" >> "${MYSQL_CREDENTIALS_FULLPATH}"

  chown root:root "${MYSQL_CREDENTIALS_FULLPATH}"
  chmod u=rw,go= "${MYSQL_CREDENTIALS_FULLPATH}"

  fxMessage "$(cat "${MYSQL_CREDENTIALS_FULLPATH}")"

else

  fxTitle "Keeping the existing MySQL root credentials..."
  MYSQL_ROOT_PASSWORD=

  if [ -f "${MYSQL_CREDENTIALS_FULLPATH}" ]; then

    source "${MYSQL_CREDENTIALS_FULLPATH}"
    MYSQL_ROOT_PASSWORD=${MYSQL_PASSWORD}
    fxInfo "The root password has not changed: ${MYSQL_CREDENTIALS_FULLPATH} is left as it is"

  else

    fxWarning "The root password has not changed, but ${MYSQL_CREDENTIALS_FULLPATH} doesn't exist: you must create it"
  fi
fi

fxTitle "Restarting MySQL"
service mysql restart
systemctl --no-pager status mysql

## MySQL 9.6+ only: MD5() and SHA1() are no longer built-in, but some apps use them in their queries (PrestaShop's newsletter module)
if [ -f /usr/lib/mysql/plugin/component_classic_hashing.so ]; then

  fxTitle "Enabling the MD5() and SHA1() SQL functions..."
  ## --password=, not -p: if the password is empty, -p asks for it
  WSU_MYSQL_ROOT=(mysql -u root --password="${MYSQL_ROOT_PASSWORD}" -h localhost)

  ## already enabled when the kept databases come from MySQL 9.6+
  "${WSU_MYSQL_ROOT[@]}" -e "SELECT MD5('webstackup');" 2>/dev/null || \
    "${WSU_MYSQL_ROOT[@]}" -e "INSTALL COMPONENT 'file://component_classic_hashing'; SELECT MD5('webstackup');"
fi

if [ -f /usr/local/turbolab.it/webstackup/config/cron/mysql ]; then
  cp /usr/local/turbolab.it/webstackup/config/cron/mysql /etc/cron.d/webstackup_mysql
fi

curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/mysql/mysqltuner.sh | sudo bash
