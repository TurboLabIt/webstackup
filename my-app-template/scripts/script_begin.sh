#!/usr/bin/env bash
# 🪄 Based on https://github.com/TurboLabIt/webstackup/blob/master/my-app-template/scripts/script_begin.sh

APP_NAME="my-app"
PROJECT_FRAMEWORK=my-app-framework
MAGENTO_STATIC_CONTENT_DEPLOY="MyCompany/my-app en_US it_IT fr_FR de_DE en_GB es_ES"
PIMCORE_ECOMMERECE_BUNDLE_ENABLED=1
## Node.js version for the builds: `n` switches to it before each one (26 = latest 26.x, 26.15.0 = exactly that one).
## Without it, they run on whatever `n` installed last, which apt never updates. NODEJS_VER in webstackup.conf is for the server installer only
NODEJS_VER=26
## Node.js apps only (react-router, strapi): the port the app listens on behind Nginx, set by my-app-template
## Keep it in sync with $proxy_pass_target in config/custom/nginx.conf (and with PORT in .env for Strapi)
NODEJS_PORT=my-app-node-port
## Python apps only: the port the app listens on behind Nginx, set by my-app-template. The app is started with
## `python3 -m ${APP_NAME} --port ${PYTHON_PORT}`. Keep it in sync with $proxy_pass_target in config/custom/nginx.conf
PYTHON_PORT=my-app-python-port
ZZ_CMD_SUFFIX=0
## Cloudflare cache purge: CLOUDFLARE_API_KEY and CLOUDFLARE_ZONE_ID are secrets, set them in /etc/turbolab.it/cloudflare-my-app.conf


## https://github.com/TurboLabIt/webstackup/blob/master/script/filesystem/script_begin_start.sh
source "/usr/local/turbolab.it/webstackup/script/filesystem/script_begin_start.sh"

USERS_TEMPLATE_PATH="${PRIVGEN_DIR}operations/accounts/my-company/"

## Environment variables and checks
if [ "$APP_ENV" = "prod" ]; then

  EMOJI=rocket
  SITE_URL=https://my-app.com

elif [ "$APP_ENV" = "staging" ]; then

  EMOJI=cat
  SITE_URL=https://next.my-app.com
fi
