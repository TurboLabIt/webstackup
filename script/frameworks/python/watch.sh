## the same command as run.sh, started again by watchfiles whenever a .py file changes
## https://watchfiles.helpmanual.io/cli/
function wsuPythonWatch()
{
  sudo -u $EXPECTED_USER -H uvx watchfiles --filter python ".venv/bin/python3 -m ${APP_NAME//-/_} --port $PYTHON_PORT"
}

source "${WEBSTACKUP_SCRIPT_DIR}python/watch.sh"
