#!/usr/bin/env bash
# 🪄 Based on https://github.com/TurboLabIt/webstackup/blob/master/my-app-template/scripts/prestashop-install.sh

source $(dirname $(readlink -f $0))/script_begin.sh

PRESTASHOP_SITE_NAME="My App Name"
SITE_URL=https://my-app.com/
## the currency depends on the country
PRESTASHOP_LANGUAGE=it
PRESTASHOP_COUNTRY=it
PRESTASHOP_TIMEZONE=Europe/Rome
PRESTASHOP_ADMIN_EMAIL=admin@my-app.com
PRESTASHOP_ADMIN_NEW_SLUG=my-app$(date +"%Y")
## hummingbird|classic (the default theme of PrestaShop 9.0 was classic). Your own theme, themes/my-app, is a child of this one
PRESTASHOP_PARENT_THEME=hummingbird
## Commercial modules of the official package NOT to install (you can always add them later, from the marketplace).
## ps_checkout, ps_mbo (marketplace) and ps_accounts (required by both) are commercial too, but they are going to be installed
PRESTASHOP_REMOVE_MODULES="klaviyopsautomation ps_ask_ai ps_classic_edition ps_eventbus ps_facebook ps_mcp_server ps_mcp_tools psshipping psxmarketingwithgoogle"
## <null>|1
PRESTASHOP_INSTALL_DEMO_DATA=
## it's recommended to leave PRESTASHOP_VERSION= commented or empty to get the latest 9.x version.
## But, if you need a specific PrestaShop version, set it here 👇🏻 (9.x only)
#PRESTASHOP_VERSION=9.x.y

source "/etc/turbolab.it/mysql-${APP_NAME}.conf"

sudo rm -rf "${WEBROOT_DIR}"*
source ${WEBSTACKUP_SCRIPT_DIR}frameworks/prestashop/new.sh

source "${SCRIPT_DIR}/script_end.sh"
