#!/usr/bin/env bash
## Standard PrestaShop cache-clearing routine by WEBSTACKUP
#
# How to:
#
# 1. set `PROJECT_FRAMEWORK=prestashop` in your project `script_begin.sh`
#
# 1. Copy the "starter" script to your project directory with:
#   curl -Lo scripts/cache-clear.sh https://raw.githubusercontent.com/TurboLabIt/webstackup/master/my-app-template/scripts/cache-clear.sh && sudo chmod u=rwx,go=rx scripts/*.sh
#
# 1. You should now git commit your copy
#
# Tip: after the first `deploy.sh`, you can `zzcache` directly

fxHeader "🛒🧹 PrestaShop cache-clear"

showPHPVer

if [ -z "${WEBROOT_DIR}" ] || [ ! -d "${WEBROOT_DIR}" ]; then
  fxCatastrophicError "📁 WEBROOT_DIR not set"
fi

if [ "$1" = "fast" ]; then
  FAST_CACHE_CLEAR=1
fi


cd "$WEBROOT_DIR"


fxTitle "Setting var/logs permissions..."
sudo chmod ugo= "${WEBROOT_DIR}var/logs" -R
sudo chmod ugo=rwX "${WEBROOT_DIR}var/logs" -R


fxTitle "Temporary open permissions on cache..."
sudo chmod ugo=rwx "${WEBROOT_DIR}var/cache" -R


## composer install
# the official PrestaShop package comes with vendor/, but without composer.json: nothing to install
if [ -z "${FAST_CACHE_CLEAR}" ] && [ -n "$(ls "${COMPOSER_JSON_FULLPATH}" "${PROJECT_DIR}composer.json" "${WEBROOT_DIR}composer.json" 2> /dev/null)" ]; then
  wsuComposer install --ignore-platform-req=php
fi


if [ -z "${FAST_CACHE_CLEAR}" ] && [ "${APP_ENV}" != "dev" ]; then

  fxTitle "⚙️ Stopping services..."
  sudo nginx -t && sudo service nginx stop
  sudo service ${PHP_FPM} restart
fi


cd "$WEBROOT_DIR"


fxTitle "🧹 Removing the PrestaShop cache folder content..."
CACHE_DIRS=(
  "${WEBROOT_DIR}var/cache"
  "${WEBROOT_DIR}cache/smarty/compile"
  "${WEBROOT_DIR}cache/smarty/cache"
  "${WEBROOT_DIR}cache/cachefs"
)

# Add theme asset caches
for theme_cache in "${WEBROOT_DIR}"themes/*/assets/cache; do
  [ -d "$theme_cache" ] && CACHE_DIRS+=("$theme_cache")
done

for cache_dir in "${CACHE_DIRS[@]}"; do

  if [ -d "$cache_dir" ]; then

    fxInfo "$cache_dir"
    sudo find "$cache_dir" -mindepth 1 -maxdepth 1 ! -name ".gitignore" ! -name "CACHEDIR.TAG" ! -name "index.php" -exec rm -rf {} +
  fi

done


fxTitle "🌊 Symfony cache:clear..."
## without --env=prod, this would work on the cache of the dev env, which the site doesn't use
sudo -u www-data -H XDEBUG_MODE=off ${PHP_CLI} bin/console cache:clear --env=prod


## migrate
if [ -z "${FAST_CACHE_CLEAR}" ] && [ -f "${SCRIPT_DIR}migrate.sh" ]; then

  bash "${SCRIPT_DIR}migrate.sh"

elif [ -z "${FAST_CACHE_CLEAR}" ]; then

  fxTitle "🚚 Migrating..."

  if [ ! -d "${WEBROOT_DIR}vendor/doctrine/doctrine-migrations-bundle" ]; then
    fxWarning "Doctrine Migrations not installed: nothing to migrate"
  else
    sudo -u www-data -H XDEBUG_MODE=off ${PHP_CLI} bin/console doctrine:migrations:migrate --no-interaction
  fi
fi


fxTitle "👮 Setting final permissions on var/cache..."
sudo chown webstackup:www-data "${WEBROOT_DIR}var/cache" -R
sudo chmod ugo= "${WEBROOT_DIR}var/cache" -R
sudo chmod ug=rwX,o=rX "${WEBROOT_DIR}var/cache" -R
sudo chmod g+s "${WEBROOT_DIR}var/cache"


## build
if [ -z "${FAST_CACHE_CLEAR}" ] && [ -f "${SCRIPT_DIR}build.sh" ]; then
  bash "${SCRIPT_DIR}build.sh" || touch "${WSU_BUILD_FAILED_FLAG}"
fi


if [ -z "${FAST_CACHE_CLEAR}" ] && [ "${APP_ENV}" != "dev" ]; then

  fxTitle "⚙️ Restarting services..."
  sudo service ${PHP_FPM} restart
  sudo nginx -t && sudo service nginx start
fi


if [ "$APP_ENV" = "dev" ]; then

  fxTitle "chown dev..."
  sudo chown $(logname):www-data "${WEBROOT_DIR}" -R
  sudo chmod ugo= "${WEBROOT_DIR}" -R
  sudo chmod ugo=rwx "${WEBROOT_DIR}" -R
fi


fxTitle "🧹 Cleaning..."
sudo rm -rf /tmp/symfony
sudo rm -rf /tmp/prestashop-cache


fxTitle "Final status..."
ls -ld "${WEBROOT_DIR}var"
ls -la "${WEBROOT_DIR}var/cache"


if [ -n "${CLOUDFLARE_API_KEY}" ] && [ -n "${CLOUDFLARE_ZONE_ID}" ]; then
  fxCloudFlareCacheClear "${CLOUDFLARE_API_KEY}" "${CLOUDFLARE_ZONE_ID}"
fi
