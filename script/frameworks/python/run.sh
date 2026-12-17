## `python3 -m my_app` runs my_app/__main__.py (or my_app.py): the app must have a module named after APP_NAME, with "_"
## in place of "-" (not allowed in Python names), and take the port from --port
## .venv/bin/python3: any other command in .venv/bin loses its executable bit when the permissions are reset
## -u: print() reaches the log file at once
function wsuPythonRun()
{
  sudo -u $EXPECTED_USER -H .venv/bin/python3 -u -m ${APP_NAME//-/_} --port $PYTHON_PORT
}

source "${WEBSTACKUP_SCRIPT_DIR}python/run.sh"
