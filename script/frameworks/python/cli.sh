## Run a command with the Python of the project, as the right user
#
# Examples:
#   scripts/cli.sh -m my_app.import_catalog
#   scripts/cli.sh manage.py migrate
fxHeader "🐍 Python CLI"

## https://github.com/TurboLabIt/webstackup/blob/master/script/python/python_script_begin.sh
source "${WEBSTACKUP_SCRIPT_DIR}python/python_script_begin.sh"

sudo -u $EXPECTED_USER -H .venv/bin/python3 "$@"
