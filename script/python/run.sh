fxHeader "🚀 ${APP_NAME} run"

## the start command is framework-specific: frameworks/<framework>/run.sh defines wsuPythonRun() and then sources this file
if ! declare -F wsuPythonRun > /dev/null; then
  fxCatastrophicError "python/run.sh: wsuPythonRun() is undefined. Define it in frameworks/${PROJECT_FRAMEWORK}/run.sh before sourcing this script"
fi

source "${WEBSTACKUP_SCRIPT_DIR}python/build.sh"

wsuRunServer wsuPythonRun "${PYTHON_PORT}" "${PROJECT_DIR}var/log/python-run.log"
