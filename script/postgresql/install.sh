#!/usr/bin/env bash
### AUTOMATIC POSTGRESQL INSTALLER BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/postgresql/install.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/postgresql/install.sh | sudo POSTGRESQL_VER=19 bash
#
# Leave POSTGRESQL_VER out to install the latest version.
#
# Based on: https://www.postgresql.org/download/linux/ubuntu/

## bash-fx
if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "💿 PostgreSQL installer"
rootCheck


## installing/updating WSU
WSU_DIR=/usr/local/turbolab.it/webstackup/
if [ -f "${WSU_DIR}setup-if-stale.sh" ]; then
  "${WSU_DIR}setup-if-stale.sh"
else
  curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/setup.sh | sudo bash
fi

source "${WSU_DIR}script/base.sh"


## no "remove any old previous instance" step here: purging postgresql-NN drops its clusters, databases included


fxTitle "Installing prerequisites..."
fxAptUpdate
apt install curl ca-certificates gpg lsb-release -y


fxTitle "Import the official PostgreSQL signing key..."
## the official path: the file belongs to the postgresql-client-common package, so its updates keep the key current
install -d /usr/share/postgresql-common/pgdg
curl -fsSL -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc https://www.postgresql.org/media/keys/ACCC4CF8.asc


fxTitle "Verify that the downloaded file contains the proper key..."
gpg --show-key /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc


fxTitle "Adding the repo to APT..."
rm -rf /etc/apt/sources.list.d/*pgdg* /etc/apt/sources.list.d/*postgresql*
cat <<EOF | sudo tee /etc/apt/sources.list.d/webstackup-postgresql.sources
Types: deb
URIs: https://apt.postgresql.org/pub/repos/apt
Suites: $(lsb_release -cs)-pgdg
Architectures: $(dpkg --print-architecture)
Components: main
Signed-By: /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc
EOF

ls -la /etc/apt/sources.list.d/


fxTitle "Set up repository pinning to prefer our packages over distribution-provided ones..."
## a single "Pin:" line: apt ignores all of them but the last one
echo -e "Package: *\nPin: origin apt.postgresql.org\nPin-Priority: 900\n" | sudo tee /etc/apt/preferences.d/99postgresql

fxAptUpdate 0


fxTitle "Selecting the version..."
if [ -z "${POSTGRESQL_VER}" ]; then

  ## the newest major is the one the "postgresql" metapackage depends on. The metapackage itself
  ## is not installed: the next dist-upgrade after a new major release would install that one too
  POSTGRESQL_VER=$(apt-cache depends postgresql | awk -F 'postgresql-' '/Depends: postgresql-[0-9]+$/ { print $2; exit }')
  fxInfo "POSTGRESQL_VER is not set - selecting the latest version, PostgreSQL ${POSTGRESQL_VER}"

else

  fxInfo "Selecting the configured POSTGRESQL_VER version, PostgreSQL ${POSTGRESQL_VER}"
fi

if ! apt-cache show "postgresql-${POSTGRESQL_VER}" > /dev/null 2>&1; then
  fxCatastrophicError "PostgreSQL ##${POSTGRESQL_VER}## is not available. POSTGRESQL_VER is the major version only, e.g. 19"
fi


fxTitle "apt install postgresql-${POSTGRESQL_VER}..."
apt install postgresql-${POSTGRESQL_VER} -y


fxTitle "Checking the cluster..."
pg_lsclusters

## the package creates its "main" cluster only if no other cluster exists
WSU_POSTGRESQL_CLUSTER_DIR=/etc/postgresql/${POSTGRESQL_VER}/main/
if [ ! -d "${WSU_POSTGRESQL_CLUSTER_DIR}conf.d" ]; then
  fxCatastrophicError "No ##${POSTGRESQL_VER}/main## cluster: the package skips it when another cluster exists (see above). Upgrade that one (pg_upgradecluster) or create it (pg_createcluster ${POSTGRESQL_VER} main), then run this installer again"
fi


fxTitle "Listening on localhost only..."
fxLink "${WEBSTACKUP_CONFIG_DIR}postgresql/listen-localhost.conf" "${WSU_POSTGRESQL_CLUSTER_DIR}conf.d/30-webstackup-listen-localhost.conf"


fxTitle "Restarting PostgreSQL..."
service postgresql restart
systemctl --no-pager status postgresql@${POSTGRESQL_VER}-main


fxTitle "Testing..."
## admin access = the postgres OS user (peer authentication), no password needed
sudo -u postgres psql -c "SELECT version();"


fxTitle "Netstat..."
ss -lntp | grep -i postgres

fxEndFooter
