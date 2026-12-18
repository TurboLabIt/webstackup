### AUTOMATIC PRESTASHOP SETUP BY WEBSTACKUP
## This script must be sourced! Example: https://github.com/TurboLabIt/webstackup/blob/master/my-app-template/scripts/prestashop-install.sh
##
## Based on: https://devdocs.prestashop-project.org/9/basics/installation/advanced/install-from-cli/

### Variables:
# APP_NAME=
# PROJECT_DIR=
# WEBROOT_DIR=
# EXPECTED_USER=
# SITE_URL=
#
# MYSQL_USER=
# MYSQL_PASSWORD=
# MYSQL_HOST=
# MYSQL_DB_NAME=
#
# PRESTASHOP_SITE_NAME=
# PRESTASHOP_LANGUAGE=it
# PRESTASHOP_COUNTRY=it
# PRESTASHOP_TIMEZONE=Europe/Rome
#
# PRESTASHOP_ADMIN_EMAIL=
# PRESTASHOP_ADMIN_NEW_SLUG=
#
# PRESTASHOP_PARENT_THEME=hummingbird | classic
# PRESTASHOP_REMOVE_MODULES=<null> | "module1 module2"
# PRESTASHOP_INSTALL_DEMO_DATA=<null> | 1
# PRESTASHOP_VERSION=<null> | 9.x.y

fxHeader "🆕 PrestaShop create new instance"
rootCheck
expectedUserSetCheck


if [ -z "${APP_NAME}" ] || [ -z "${PROJECT_DIR}" ] || [ -z "${WEBROOT_DIR}" ] || [ -z "${SITE_URL}" ] || \
   [ -z "${MYSQL_USER}" ] || [ -z "${MYSQL_PASSWORD}" ] || [ -z "${MYSQL_HOST}" ] || [ -z "${MYSQL_DB_NAME}" ] || \
   [ -z "${PRESTASHOP_SITE_NAME}" ] || [ -z "${PRESTASHOP_LANGUAGE}" ] || [ -z "${PRESTASHOP_COUNTRY}" ] || [ -z "${PRESTASHOP_TIMEZONE}" ] || \
   [ -z "${PRESTASHOP_ADMIN_EMAIL}" ] || [ -z "${PRESTASHOP_ADMIN_NEW_SLUG}" ] || [ -z "${PRESTASHOP_PARENT_THEME}" ] \
   ; then

  fxCatastrophicError "PrestaShop installer can't run with these variables undefined:
  APP_NAME:                  ##${APP_NAME}##
  PROJECT_DIR:               ##${PROJECT_DIR}##
  WEBROOT_DIR:               ##${WEBROOT_DIR}##
  SITE_URL:                  ##${SITE_URL}##

  MYSQL_USER:                ##${MYSQL_USER}##
  MYSQL_PASSWORD:            ##$(fxPasswordHide "${MYSQL_PASSWORD}")##
  MYSQL_HOST:                ##${MYSQL_HOST}##
  MYSQL_DB_NAME:             ##${MYSQL_DB_NAME}##

  PRESTASHOP_SITE_NAME:      ##${PRESTASHOP_SITE_NAME}##
  PRESTASHOP_LANGUAGE:       ##${PRESTASHOP_LANGUAGE}##
  PRESTASHOP_COUNTRY:        ##${PRESTASHOP_COUNTRY}##
  PRESTASHOP_TIMEZONE:       ##${PRESTASHOP_TIMEZONE}##

  PRESTASHOP_ADMIN_EMAIL:    ##${PRESTASHOP_ADMIN_EMAIL}##
  PRESTASHOP_ADMIN_NEW_SLUG: ##${PRESTASHOP_ADMIN_NEW_SLUG}##
  PRESTASHOP_PARENT_THEME:   ##${PRESTASHOP_PARENT_THEME}##"
fi


fxTitle "🔢 PrestaShop version check..."
if [ -z "${PRESTASHOP_VERSION}" ]; then

  fxInfo "No specific version of PrestaShop requested (good!) - I'm going to install the latest 9.x"

elif [[ "${PRESTASHOP_VERSION}" != 9.* ]]; then

  fxCatastrophicError "PrestaShop ver. ${PRESTASHOP_VERSION} requested, but this installer works with 9.x.y only"

else

  fxWarning "PrestaShop ver. ${PRESTASHOP_VERSION} requested"
fi

if [ -z "$(command -v jq)" ]; then
  fxAptUpdate && apt install jq -y
fi

## the 9.x packages are not on GitHub: the official list is this one
WSU_PRESTASHOP_API_URL=https://api.prestashop-project.org/prestashop

## the same PrestaShop version can be repackaged: the highest distribution_version wins
WSU_PRESTASHOP_RELEASE=$(curl -sS --fail "${WSU_PRESTASHOP_API_URL}" | jq -r --arg requested "${PRESTASHOP_VERSION}" '
  def numbers: split("-")[0] | split(".") | map(tonumber);
  map(select(if $requested == "" then .stability == "stable" and (.version | startswith("9.")) else .version == $requested end))
  | max_by([(.version | numbers), (.distribution_version // "0" | numbers)])
  | select(. != null)
  | "\(.version) \(.zip_md5) \(.zip_download_url)"
')

if [ -z "${WSU_PRESTASHOP_RELEASE}" ]; then
  fxCatastrophicError "Cannot find the package of PrestaShop ##${PRESTASHOP_VERSION}## in ${WSU_PRESTASHOP_API_URL}"
fi

read -r WSU_PRESTASHOP_VERSION WSU_PRESTASHOP_ZIP_MD5 WSU_PRESTASHOP_ZIP_URL <<< "${WSU_PRESTASHOP_RELEASE}"
fxOK "PrestaShop ${WSU_PRESTASHOP_VERSION}"


CURRENT_DIR_BACKUP=$(pwd)

fxTitle "⏬ Downloading ##${WSU_PRESTASHOP_ZIP_URL}##..."
WSU_TMP_DIR=/tmp/wsu-prestashop-new/
rm -rf "${WSU_TMP_DIR}"
mkdir -p "${WSU_TMP_DIR}"
curl -Lo "${WSU_TMP_DIR}package.zip" "${WSU_PRESTASHOP_ZIP_URL}"

if ! echo "${WSU_PRESTASHOP_ZIP_MD5}  ${WSU_TMP_DIR}package.zip" | md5sum -c; then
  fxCatastrophicError "The downloaded file is broken (wrong MD5)"
fi


fxTitle "📦 Unpacking to ##${WEBROOT_DIR}##..."
## straight to its final path: the installer creates absolute symlinks, which a "build in /tmp, then move" would break
## package.zip is just a wrapper: the shop is in the prestashop.zip inside of it
unzip -q "${WSU_TMP_DIR}package.zip" prestashop.zip -d "${WSU_TMP_DIR}"
unzip -q -o "${WSU_TMP_DIR}prestashop.zip" -d "${WEBROOT_DIR}"
rm -rf "${WSU_TMP_DIR}"


fxTitle "🧹 Removing the unwanted modules..."
## the installer installs every module it finds in modules/
if [ ! -z "${PRESTASHOP_REMOVE_MODULES}" ]; then

  for WSU_PRESTASHOP_MODULE in ${PRESTASHOP_REMOVE_MODULES}; do
    rm -rf "${WEBROOT_DIR}modules/${WSU_PRESTASHOP_MODULE}"
    fxOK "${WSU_PRESTASHOP_MODULE}"
  done

else

  fxInfo "Skipped (no module to remove) 🦘"
fi


fxTitle "🎨 Preparing ${APP_NAME} theme directory (child of ${PRESTASHOP_PARENT_THEME})..."
## https://devdocs.prestashop-project.org/9/themes/reference/template-inheritance/parent-child-feature/
WSU_PRESTASHOP_THEME_DIR=${WEBROOT_DIR}themes/${APP_NAME}/
mkdir -p "${WSU_PRESTASHOP_THEME_DIR}config" "${WSU_PRESTASHOP_THEME_DIR}assets/css" "${WSU_PRESTASHOP_THEME_DIR}assets/js"

cat <<EOF > "${WSU_PRESTASHOP_THEME_DIR}config/theme.yml"
parent: ${PRESTASHOP_PARENT_THEME}
name: ${APP_NAME}
display_name: ${APP_NAME}
version: 1.0.0
assets:
  use_parent_assets: true
EOF

## PrestaShop loads these two files by itself, after the ones of the parent theme
echo "/* ${APP_NAME} */" > "${WSU_PRESTASHOP_THEME_DIR}assets/css/custom.css"
echo "/* ${APP_NAME} */" > "${WSU_PRESTASHOP_THEME_DIR}assets/js/custom.js"


fxTitle "🗑️ Dropping the ps_ tables of the previous installation (if any)..."
## the installer drops them by itself, but only after loading some data from them, and then it crashes:
# "Translator::setLocale(): Argument #1 ($locale) must be of type string, null given"
wsuMysql "${MYSQL_DB_NAME}" -e "
  SET FOREIGN_KEY_CHECKS = 0;
  SET SESSION group_concat_max_len = 1000000;
  SELECT IFNULL(CONCAT('DROP TABLE ', GROUP_CONCAT('\`', table_name, '\`')), 'DO 0') INTO @wsu_drop
    FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name LIKE 'ps\\_%';
  PREPARE wsu_drop FROM @wsu_drop;
  EXECUTE wsu_drop;"


fxTitle "🛒 Running the PrestaShop installer..."
chown -R "${EXPECTED_USER}:www-data" "${WEBROOT_DIR}"
cd "${WEBROOT_DIR}"

WSU_PRESTASHOP_DOMAIN=${SITE_URL#*://}
WSU_PRESTASHOP_DOMAIN=${WSU_PRESTASHOP_DOMAIN%%/*}
WSU_PRESTASHOP_FIRST_ADMIN_PASSWORD=$(fxPasswordGenerator)

## digits and underscores are not allowed in the name of the admin
WSU_PRESTASHOP_FIRST_ADMIN_NAME=$(logname | tr -cd '[:alpha:]')

## without --fixtures, the demo data are installed
WSU_PRESTASHOP_FIXTURES=0
if [ "${PRESTASHOP_INSTALL_DEMO_DATA}" = 1 ]; then
  WSU_PRESTASHOP_FIXTURES=1
fi

## ⚠️ the installer truncates each value at the first = | or ` (it matters if you chose your own MySQL password)
sudo -u $EXPECTED_USER -H XDEBUG_MODE=off ${PHP_CLI} install/index_cli.php \
  --domain="${WSU_PRESTASHOP_DOMAIN}" \
  --ssl=1 \
  --db_server="${MYSQL_HOST}" \
  --db_name="${MYSQL_DB_NAME}" \
  --db_user="${MYSQL_USER}" \
  --db_password="${MYSQL_PASSWORD}" \
  --name="${PRESTASHOP_SITE_NAME}" \
  --language="${PRESTASHOP_LANGUAGE}" \
  --country="${PRESTASHOP_COUNTRY}" \
  --timezone="${PRESTASHOP_TIMEZONE}" \
  --firstname="${WSU_PRESTASHOP_FIRST_ADMIN_NAME}" \
  --lastname="${WSU_PRESTASHOP_FIRST_ADMIN_NAME}" \
  --email="${PRESTASHOP_ADMIN_EMAIL}" \
  --password="${WSU_PRESTASHOP_FIRST_ADMIN_PASSWORD}" \
  --theme="${APP_NAME}" \
  --fixtures="${WSU_PRESTASHOP_FIXTURES}"

## on an unsupported PHP version, the installer does nothing but still exits with 0
if [ "$?" != 0 ] || [ ! -f "${WEBROOT_DIR}app/config/parameters.php" ]; then
  fxCatastrophicError "PrestaShop NOT installed! The reason is in the output of the installer, right above"
fi


fxTitle "🕵️ Moving the admin panel to /${PRESTASHOP_ADMIN_NEW_SLUG}..."
## the installer renames admin/ to a random name, such as admin123abcdefghijklmnop/
mv "${WEBROOT_DIR}admin"[0-9]* "${WEBROOT_DIR}${PRESTASHOP_ADMIN_NEW_SLUG}"

if [ ! -f "${WEBROOT_DIR}${PRESTASHOP_ADMIN_NEW_SLUG}/index.php" ]; then
  fxCatastrophicError "Cannot find the directory of the admin panel in ##${WEBROOT_DIR}##"
fi

## up to 9.1, the installer doesn't remove itself
rm -rf "${WEBROOT_DIR}install"

## replace the absolute symlinks to vendor/ with relative ones, so that the directory can be copied to staging and prod
sudo -u $EXPECTED_USER -H XDEBUG_MODE=off ${PHP_CLI} bin/console assets:install "${PRESTASHOP_ADMIN_NEW_SLUG}" --symlink --relative --env=prod


fxTitle "📝 Stamping the admin path into nginx.conf and README.md..."
## both come from my-app-template with /secret-admin-slug
for WSU_PRESTASHOP_FILE in config/custom/nginx.conf README.md; do

  if [ -f "${PROJECT_DIR}${WSU_PRESTASHOP_FILE}" ]; then
    fxReplaceContentInFile "${PROJECT_DIR}${WSU_PRESTASHOP_FILE}" "secret-admin-slug" "${PRESTASHOP_ADMIN_NEW_SLUG}"
  else
    fxInfo "No ${WSU_PRESTASHOP_FILE}, skipping 🦘"
  fi
done


fxTitle "📧 Sending the emails via SMTP to localhost..."
## the default method (sendmail) needs proc_open(): it's going to be allowed below, but on this server only
sudo -u $EXPECTED_USER -H XDEBUG_MODE=off ${PHP_CLI} bin/console prestashop:config set PS_MAIL_METHOD --value=2 --env=prod
sudo -u $EXPECTED_USER -H XDEBUG_MODE=off ${PHP_CLI} bin/console prestashop:config set PS_MAIL_SERVER --value=localhost --env=prod


fxTitle "📧 Disabling STARTTLS in Postfix..."
## PrestaShop always verifies the certificate of the SMTP server, and the one from Postfix is self-signed.
## New servers get this from https://github.com/TurboLabIt/webstackup/blob/master/config/postfix/main.cf_extras.conf
if [ -z "$(command -v postconf)" ]; then

  fxWarning "Postfix is not installed: PrestaShop can't send emails!"

elif [ "$(postconf -h smtpd_tls_security_level 2> /dev/null)" = "none" ]; then

  fxInfo "Already disabled, skipping 🦘"

elif [ "$(postconf -h inet_interfaces 2> /dev/null)" != "loopback-only" ]; then

  fxWarning "Postfix is not listening on localhost only, so I'm leaving it alone: please check if PrestaShop can send emails"

else

  postconf -e "smtpd_tls_security_level = none"
  service postfix reload
fi


fxTitle "🔓 Allowing proc_open() and the like in PHP-FPM ${PHP_VER}..."
fxWarning "This applies to every site of this server using PHP ${PHP_VER}"
rm -f "/etc/php/${PHP_VER}/fpm/conf.d/30-webstackup-no-exec.ini"


## https://github.com/TurboLabIt/webstackup/blob/master/script/frameworks/prestashop/pre-deploy.sh
source "${WEBSTACKUP_SCRIPT_DIR}frameworks/prestashop/pre-deploy.sh"


fxTitle "♻️ Applying the new PHP-FPM and Nginx config..."
service ${PHP_FPM} reload
nginx -t && service nginx reload


cd "${PROJECT_DIR}"


fxTitle "Adding .gitignore for PrestaShop..."
## https://github.com/TurboLabIt/webdev-gitignore/blob/master/.gitignore_prestashop
if ! grep -q "### PrestaShop webdev-gitignore" "${PROJECT_DIR}.gitignore"; then

  curl -o "${PROJECT_DIR}.gitignore_prestashop_temp" https://raw.githubusercontent.com/TurboLabIt/webdev-gitignore/master/.gitignore_prestashop
  sed -i "s/my-app/${APP_NAME}/g" "${PROJECT_DIR}.gitignore_prestashop_temp"
  ## modules are PHP classes: no dashes in their name
  sed -i "s/myapp/$(fxAlphanumOnly "${APP_NAME}")/g" "${PROJECT_DIR}.gitignore_prestashop_temp"
  echo "" >> "${PROJECT_DIR}.gitignore"
  cat "${PROJECT_DIR}.gitignore_prestashop_temp" >> "${PROJECT_DIR}.gitignore"
  rm -f "${PROJECT_DIR}.gitignore_prestashop_temp"

else

  fxInfo "Skipped (.gitignore for PrestaShop is already there) 🦘"
fi


fxSetWebPermissions "${EXPECTED_USER}" "${PROJECT_DIR}"
chmod g+w "${WEBROOT_DIR}" -R


bash "${SCRIPT_DIR}cache-clear.sh"


fxTitle "The PrestaShop instance is ready"
fxMessage "Your admin email is:    ${PRESTASHOP_ADMIN_EMAIL}"
fxMessage "Your admin password is: ${WSU_PRESTASHOP_FIRST_ADMIN_PASSWORD}"
echo ""
echo "Please login at ${SITE_URL%/}/${PRESTASHOP_ADMIN_NEW_SLUG}"


cd "${CURRENT_DIR_BACKUP}"
