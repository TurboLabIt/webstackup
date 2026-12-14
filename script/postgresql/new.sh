#!/usr/bin/env bash
### GUIDED PostgreSQL USER CREATION BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/postgresql/new.sh
#
# Unattended: bash new.sh my-app my-app auto my-app
#
# Variables (arguments, in this order)
# ---------
# NEW_POSTGRESQL_APP_NAME=my-app
# NEW_POSTGRESQL_USER=my-app
# NEW_POSTGRESQL_PASSWORD=auto
# NEW_POSTGRESQL_DB_NAME=my-app

source "/usr/local/turbolab.it/webstackup/script/base.sh"

fxHeader "🐘 PostgreSQL new database access"
rootCheck


function wsuPostgresqlAdmin()
{
  ## the postgres OS user is the PostgreSQL superuser (peer authentication), no password needed
  sudo -u postgres psql -X -v ON_ERROR_STOP=1 "$@"
}


fxTitle "🐘 Checking the local PostgreSQL..."
wsuPostgresqlAdmin -tAc "SELECT version();"
if [ "$?" != 0 ]; then
  fxCatastrophicError "Local PostgreSQL not available. Install it with ${WEBSTACKUP_SCRIPT_DIR}postgresql/install.sh"
fi


if [ ! -z "$1" ]; then
  NEW_POSTGRESQL_APP_NAME=$1
fi

if [ ! -z "$2" ]; then
  NEW_POSTGRESQL_USER=$2
fi

if [ ! -z "$3" ]; then
  NEW_POSTGRESQL_PASSWORD=$3
fi

if [ ! -z "$4" ]; then
  NEW_POSTGRESQL_DB_NAME=$4
fi


fxTitle "🖥️ APP_NAME"
fxInfo "For example: \"turbolab_it\" or \"my-amazing-shop\""
fxWarning "Lowercase letters [a-z] and numbers [0-9] only!"
while [ -z "$NEW_POSTGRESQL_APP_NAME" ]; do

  echo "🤖 Provide the APP_NAME"
  read -p ">> " NEW_POSTGRESQL_APP_NAME  < /dev/tty

done

NEW_POSTGRESQL_APP_NAME=$(echo "$NEW_POSTGRESQL_APP_NAME" | tr '[:upper:]' '[:lower:]')
NEW_POSTGRESQL_APP_NAME=${NEW_POSTGRESQL_APP_NAME// /-}

fxOK "Got it, APP_NAME is ##$NEW_POSTGRESQL_APP_NAME##"


fxTitle "🧔 Username"

## generating a candidate USER_NAME
NEW_POSTGRESQL_USER_DEFAULT=${NEW_POSTGRESQL_APP_NAME}

while [ -z "$NEW_POSTGRESQL_USER" ]; do

  echo "🤖 Provide the PostgreSQL username or hit Enter for ##${NEW_POSTGRESQL_USER_DEFAULT}##"
  read -p ">> " NEW_POSTGRESQL_USER  < /dev/tty
  if [ -z "$NEW_POSTGRESQL_USER" ]; then
    NEW_POSTGRESQL_USER=$NEW_POSTGRESQL_USER_DEFAULT
  fi

done

fxOK "Ack, the PostgreSQL username is ##$NEW_POSTGRESQL_USER##"


fxTitle "🔑 Password"

## generating a candidate password
if [ "$NEW_POSTGRESQL_PASSWORD" = "auto" ]; then
  NEW_POSTGRESQL_PASSWORD="$(fxPasswordGenerator)"
fi

while [ -z "$NEW_POSTGRESQL_PASSWORD" ]; do

  echo "🤖 Provide the password (leave blank for autogeneration)"
  read -p ">> " NEW_POSTGRESQL_PASSWORD  < /dev/tty
  if [ -z "$NEW_POSTGRESQL_PASSWORD" ]; then
    NEW_POSTGRESQL_PASSWORD="$(fxPasswordGenerator)"
  fi

done

fxOK "OK, ##$NEW_POSTGRESQL_PASSWORD##"


fxTitle "🧺 Database name"

## generating a candidate DBNAME
NEW_POSTGRESQL_DB_NAME_DEFAULT=${NEW_POSTGRESQL_APP_NAME}

while [ -z "$NEW_POSTGRESQL_DB_NAME" ]; do

  echo "🤖 Provide the database name or hit Enter for ##${NEW_POSTGRESQL_DB_NAME_DEFAULT}##"
  read -p ">> " NEW_POSTGRESQL_DB_NAME  < /dev/tty
  if [ -z "$NEW_POSTGRESQL_DB_NAME" ]; then
    NEW_POSTGRESQL_DB_NAME=$NEW_POSTGRESQL_DB_NAME_DEFAULT
  fi

done

fxOK "Sounds good! The database will be named ##$NEW_POSTGRESQL_DB_NAME##"


fxTitle "🚀 Preview..."
fxMessage "AppName:            ##$NEW_POSTGRESQL_APP_NAME##"
fxMessage "User:               ##$NEW_POSTGRESQL_USER##"
fxMessage "Password:           ##$NEW_POSTGRESQL_PASSWORD##"
fxMessage "PostgreSQL server:  ##localhost##"
fxMessage "DB Name:            ##$NEW_POSTGRESQL_DB_NAME##"

fxCountdown 5
echo ""


## psql variables: :"name" is quoted as an identifier, :'name' as a string
fxTitle "🧔 Creating the user..."
## CREATEDB: like the MySQL grant on the APP_NAME_* databases, the app can create its own extra ones (e.g. for testing)
wsuPostgresqlAdmin -v new_user="${NEW_POSTGRESQL_USER}" -v new_password="${NEW_POSTGRESQL_PASSWORD}" <<'SQL'
CREATE ROLE :"new_user" WITH LOGIN CREATEDB PASSWORD :'new_password';
SQL
fxExitOnNonZero "$?"


fxTitle "🧺 Creating the database..."
## the user owns it: full privileges, public schema included.
## REVOKE: by default every user can connect to every database; now only the owner can, as with MySQL
wsuPostgresqlAdmin -v new_user="${NEW_POSTGRESQL_USER}" -v new_db="${NEW_POSTGRESQL_DB_NAME}" <<'SQL'
CREATE DATABASE :"new_db" OWNER :"new_user" ENCODING 'UTF8' TEMPLATE template0;
REVOKE ALL ON DATABASE :"new_db" FROM PUBLIC;
SQL
fxExitOnNonZero "$?"


POSTGRESQL_CREDENTIALS_FILE=/etc/turbolab.it/postgresql-${NEW_POSTGRESQL_APP_NAME}.conf
fxTitle "💾 Storing PostgreSQL credentials to ${POSTGRESQL_CREDENTIALS_FILE}..."
mkdir -p /etc/turbolab.it
cat <<EOF > "${POSTGRESQL_CREDENTIALS_FILE}"
POSTGRESQL_USER=${NEW_POSTGRESQL_USER}
POSTGRESQL_PASSWORD='${NEW_POSTGRESQL_PASSWORD}'
POSTGRESQL_HOST=localhost
POSTGRESQL_DB_NAME=${NEW_POSTGRESQL_DB_NAME}
EOF

fxOK "ℹ Credentials saved to ${POSTGRESQL_CREDENTIALS_FILE}"
cat "${POSTGRESQL_CREDENTIALS_FILE}"


fxTitle "🧪 Testing..."
PGPASSWORD="${NEW_POSTGRESQL_PASSWORD}" psql -X -h localhost -U "${NEW_POSTGRESQL_USER}" -d "${NEW_POSTGRESQL_DB_NAME}" -c "SELECT current_user, current_database();"

fxEndFooter
