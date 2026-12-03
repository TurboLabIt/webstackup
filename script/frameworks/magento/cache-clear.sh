#!/usr/bin/env bash
## Standard Magento cache-clearing routine by WEBSTACKUP
#
# How to:
#
# 1. Set your theme and language(s) in your project `script_begin.sh`:
#  MAGENTO_STATIC_CONTENT_DEPLOY="MyCompany/myTheme en_US it_IT fr_FR de_DE es_ES"
#
# 1. set `PROJECT_FRAMEWORK=magento` in your project `script_begin.sh`
#
# 1. Copy the "starter" script to your project directory with:
#   curl -Lo scripts/cache-clear.sh https://raw.githubusercontent.com/TurboLabIt/webstackup/master/my-app-template/scripts/cache-clear.sh && sudo chmod u=rwx,go=rx scripts/*.sh
#
# 1. You should now git commit your copy
#
# Tip: after the first `deploy.sh`, you can `zzcache` directly

fxHeader "🧙🧹 Magento cache-clear"

## kill the whole script on Ctrl+C
trap "exit" INT

showPHPVer

if [ -z "${MAGENTO_DIR}" ] || [ ! -d "${MAGENTO_DIR}" ]; then
  fxCatastrophicError "📁 MAGENTO_DIR not set"
fi

cd "$MAGENTO_DIR"


if [ "$1" = "fast" ]; then

  FAST_CACHE_CLEAR=1

else

  sudo chmod ugo=rwx "${MAGENTO_DIR}var/cache" -R
  sudo chmod ugo=rwx "${MAGENTO_DIR}pub/static/_cache" -R

  fxTitle "Deleting Magento own cron file (we provide our own)..."
  wsuMage cron:remove

  fxTitle "Consuming Magento cron queue..."
  wsuMage cron:run --group=consumers
fi


if [ "$1" != "fast" ] && [ "${APP_ENV}" != "dev" ]; then

  fxTitle "⚙️ Stopping services..."
  sudo nginx -t && sudo service nginx stop
  sudo service ${PHP_FPM} restart
fi


if [ -z "${FAST_CACHE_CLEAR}" ] && [ "${APP_ENV}" != "dev" ]; then

  ## Entering maintenance mode
  wsuMage maintenance:enable

  systemctl --all --type service | grep -q "varnish"
  if [ "$?" = 0 ]; then
    fxTitle "🔃 Restarting Varnish..."
    sudo service varnish restart
  fi

  ## Enable merge and minify
  wsuMage config:set dev/js/merge_files ${MAGENTO_CONFIG_DEV_JS_MERGE_FILES}
  wsuMage config:set dev/js/enable_js_bundling ${MAGENTO_CONFIG_DEV_JS_ENABLE_JS_BUNDLING}
  wsuMage config:set dev/js/minify_files ${MAGENTO_CONFIG_DEV_JS_MINIFY_FILES}
  wsuMage config:set dev/js/move_script_to_bottom ${MAGENTO_CONFIG_DEV_JS_MOVE_SCRIPT_TO_BOTTOM}
  wsuMage config:set dev/css/merge_css_files ${MAGENTO_CONFIG_DEV_CSS_MERGE_CSS_FILES}
  wsuMage config:set dev/css/minify_files ${MAGENTO_CONFIG_DEV_CSS_MINIFY_FILES}
  wsuMage config:set dev/template/minify_html ${MAGENTO_CONFIG_DEV_TEMPLATE_MINIFY_HTML}
fi


if [ -z "${FAST_CACHE_CLEAR}" ]; then

  fxTitle "Restoring the standard, unoptimized composer autoload files..."
  rm -f "${MAGENTO_DIR}vendor/composer/autoload_*.php"
  wsuComposer dump-autoload
fi


if [ -z "${FAST_CACHE_CLEAR}" ] && [ "${APP_ENV}" = "dev" ]; then

  ## Setting developer mode
  sudo rm -rf "${MAGENTO_DIR}generated/metadata/"*
  wsuMage deploy:mode:set developer --skip-compilation
  wsuMage deploy:mode:show

  ## Extending session life
  wsuMage config:set admin/security/session_lifetime 31536000

  ## Disable merge and minify
  wsuMage config:set dev/js/merge_files 0
  wsuMage config:set dev/js/enable_js_bundling 0
  wsuMage config:set dev/js/minify_files 0
  wsuMage config:set dev/css/merge_css_files 0
  wsuMage config:set dev/css/minify_files 0

  ##
  wsuN98MageRun cache:disable config layout block_html full_page

elif [ -z "${FAST_CACHE_CLEAR}" ]; then

  ## Setting PRODUCTION mode
  wsuMage deploy:mode:set production --skip-compilation
  wsuMage deploy:mode:show

  ## Extending session life
  wsuMage config:set admin/security/session_lifetime 86400
fi


if [ -z "${FAST_CACHE_CLEAR}" ]; then

  ## Passwords should never expire
  wsuMage config:set admin/security/password_lifetime ''

  ## main.WARNING: Session size of 336381 exceeded allowed session max size of xxx
  # https://github.com/magento/magento2/issues/33748
  wsuMage config:set system/security/max_session_size_admin 1024000
fi


fxTitle "🧹 Removing Magento folders..."
sudo rm -rf \
  "pub/static/frontend/" \
  "pub/static/adminhtml/" \
  "pub/static/_requirejs" \
  "pub/static/deployed_version.txt" \
  "var/cache/" \
  "var/page_cache/" \
  "generated/" \
  "var/view_preprocessed/" \
  "var/session/" \
  "var/di/"

wsuComposer install


## Adobe monthly isolated security patches
# https://experienceleague.adobe.com/en/docs/commerce-operations/release/planning/schedule
#
# Since mid-2026, Adobe ships monthly, non-cumulative "isolated security patch files" instead of
# cumulative -pN releases. They are root-relative git patches (paths such as `vendor/magento/module-quote/...`),
# built against the latest -p release of the line, so they must be re-applied after every
# `composer install` - and *before* the build commands below, since they also modify `etc/di.xml`
# files which `setup:di:compile` consumes.
#
# How to: download Adobe's patch (.zip archive) and ⚠️ copy the `*-CE.patch` file(s) ONLY into `<magento-root>/m2-hotfixes/`.
#
# ⚠️⚠️⚠️ When upgrading to a new version (-p<new-version> OR 2.<new-version>.<new-version>), you MUST DELETE the current
# content of m2-hotfixes. Do both on the SAME COMMIT
#
# ⚠️ Don't put this behind a `FAST_CACHE_CLEAR` check: `wsuComposer install` above always runs, so a fast
# deploy which happens to change composer.lock would reinstall the patched packages and silently leave
# vendor/ unpatched. The dry-runs below cost milliseconds, there is nothing to save by skipping them.
#
# To skip the patching, set `MAGENTO_DISABLE_APPLY_HOTFIX=1` in your project `script_begin.sh`
# (the patch status below still runs).
MAGENTO_HOTFIX_DIR="${MAGENTO_DIR}m2-hotfixes"
fxTitle "🩹 Applying Adobe hotfixes from ##${MAGENTO_HOTFIX_DIR}##..."

if [ "${MAGENTO_DISABLE_APPLY_HOTFIX}" = 1 ]; then

  fxInfo "MAGENTO_DISABLE_APPLY_HOTFIX is set, skipping 🦘"

elif [ -d "${MAGENTO_HOTFIX_DIR}" ]; then

  cd "${MAGENTO_DIR}"

  ## LC_ALL=C sort: Adobe's naming (`248p5-2026-07-001-CE.patch`) sorts chronologically
  readarray -t MAGENTO_HOTFIX_ARRAY < <(find "${MAGENTO_HOTFIX_DIR}" -maxdepth 1 -type f -name '*.patch' -printf '%f\n' | LC_ALL=C sort)

  if [ ${#MAGENTO_HOTFIX_ARRAY[@]} = 0 ]; then
    fxWarning "No *-CE.patch file found, nothing to apply"
  fi

  for MAGENTO_HOTFIX_FILE in "${MAGENTO_HOTFIX_ARRAY[@]}"; do

    MAGENTO_HOTFIX_FULLPATH="${MAGENTO_HOTFIX_DIR}/${MAGENTO_HOTFIX_FILE}"
    ## `--forward` is mandatory, don't drop it: without it `--batch` makes patch "Assume -R" on an
    ## already applied patch and exit 0, so both the checks below would succeed in *any* state and the
    ## patch would get silently REVERSED on an already patched installation. With `--forward` the two
    ## dry-runs are true opposites: forward succeeds only if nothing is applied yet, reverse only if
    ## everything is.
    ## `-r -` discards the .rej files: the failing hunks are reported on screen anyway and we don't
    ## want leftovers inside vendor/.
    MAGENTO_HOTFIX_CMD="sudo -u ${EXPECTED_USER} -H patch -p1 --batch --forward --no-backup-if-mismatch -r -"

    ## The content of the files on disk is the only reliable source of truth here: a marker file would
    ## keep claiming "already applied" after composer reinstalls just some of the patched packages.

    fxTitle "🩹 Applying: ${MAGENTO_HOTFIX_FILE}"
    if ${MAGENTO_HOTFIX_CMD} --dry-run < "${MAGENTO_HOTFIX_FULLPATH}" > /dev/null 2>&1; then

      ${MAGENTO_HOTFIX_CMD} < "${MAGENTO_HOTFIX_FULLPATH}"

    elif ${MAGENTO_HOTFIX_CMD} --dry-run --reverse < "${MAGENTO_HOTFIX_FULLPATH}" > /dev/null 2>&1; then

      fxInfo "${MAGENTO_HOTFIX_FILE}: already applied, skipping 🦘"

    else

      ## Neither fully applied nor cleanly applicable: usually composer reinstalled some (but not all)
      ## of the patched packages. The very same command heals it, since `--forward` skips the hunks
      ## already in place and applies the missing ones only. If it still fails, patch's own output is
      ## left on screen and the deploy goes on.
      fxWarning "${MAGENTO_HOTFIX_FILE}: partially applied or conflicting, trying to heal it..."
      ${MAGENTO_HOTFIX_CMD} < "${MAGENTO_HOTFIX_FULLPATH}"
    fi

  done

else

  fxWarning "Hotfixes dir not found!"
fi


## Adobe's Commerce Version Tool: it's shipped by the patch itself, so it exists only after applying it
fxTitle "🩹 Magento patch status..."
MAGENTO_PATCH_STATUS_EXE="${MAGENTO_DIR}vendor/bin/patch-status"

if [ -f "${MAGENTO_PATCH_STATUS_EXE}" ]; then

  sudo -u ${EXPECTED_USER} -H chmod u+x "${MAGENTO_PATCH_STATUS_EXE}"
  ## --no-cache: check against Adobe's current list (see magento/cli.sh)
  sudo -u ${EXPECTED_USER} -H XDEBUG_MODE=off ${PHP_CLI} "${MAGENTO_PATCH_STATUS_EXE}" --no-cache

else

  fxWarning "patch-status not found"
fi


wsuMage setup:db-schema:upgrade
wsuMage setup:upgrade


if [ -z "${FAST_CACHE_CLEAR}" ] && [ ! -z "${MAGENTO_MODULE_DISABLE}" ]; then

  fxTitle "Disabling module(s)..."
  fxStringToArray MAGENTO_MODULE_DISABLE_ARRAY "${MAGENTO_MODULE_DISABLE}"
  fxStringToArray MAGENTO_MODULE_ENABLE_ARRAY "${MAGENTO_MODULE_ENABLE}"

  for MOD_TO_DISABLE in "${MAGENTO_MODULE_DISABLE_ARRAY[@]}"; do

    ## a project keeps a module of the default list by adding it to MAGENTO_MODULE_ENABLE (see script_begin.sh)
    if fxInArray "${MOD_TO_DISABLE}" "${MAGENTO_MODULE_ENABLE_ARRAY[@]}"; then
      fxInfo "##${MOD_TO_DISABLE}## is in MAGENTO_MODULE_ENABLE, skipping 🦘"
      continue
    fi

    wsuMage module:disable --clear-static-content "${MOD_TO_DISABLE}"

  done

fi

wsuMage setup:di:compile
wsuMage setup:static-content:deploy --area adminhtml ${MAGENTO_STATIC_CONTENT_DEPLOY_ADMIN} --jobs 8 -f
wsuMage setup:static-content:deploy -t ${MAGENTO_STATIC_CONTENT_DEPLOY} --jobs 8 -f

wsuMage cache:flush


fxTitle "🐧 Setting permissions..."
sudo -b find var generated vendor pub/static pub/media app/etc -type f -exec chgrp www-data {} + > /dev/null 2>&1
sudo -b find var generated vendor pub/static pub/media app/etc -type d -exec chgrp www-data {} + > /dev/null 2>&1
sudo -b find var generated vendor pub/static pub/media app/etc -type f -exec chmod g+w {} + > /dev/null 2>&1
sudo -b find var generated vendor pub/static pub/media app/etc -type d -exec chmod g+ws {} + > /dev/null 2>&1


## Generating composer dump-autoload classmap
if [ -z "${FAST_CACHE_CLEAR}" ] && [ "${APP_ENV}" != "devvvvvv" ] && [ "${COMPOSER_SKIP_DUMP_AUTOLOAD}" != 1 ]; then

  ## https://getcomposer.org/doc/articles/autoloader-optimization.md
  wsuComposer dump-autoload --optimize
fi


if [ -z "${FAST_CACHE_CLEAR}" ] && [ "${APP_ENV}" != "dev" ]; then

  fxTitle "⚙️ Restarting services..."
  sudo service ${PHP_FPM} restart
  sudo nginx -t && sudo service nginx start

  wsuMage maintenance:disable

  systemctl --all --type service | grep -q "varnish"
  if [ "$?" = 0 ]; then
    fxTitle "🔃 Restarting Varnish..."
    sudo service varnish restart
  fi

else

  wsuOpcacheClear
fi


if [ -n "${CLOUDFLARE_API_KEY}" ] && [ -n "${CLOUDFLARE_ZONE_ID}" ]; then
  fxCloudFlareCacheClear "${CLOUDFLARE_API_KEY}" "${CLOUDFLARE_ZONE_ID}"
fi
