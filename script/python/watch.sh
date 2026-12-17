fxHeader "👀 ${APP_NAME} watch"

## the watch command is framework-specific: frameworks/<framework>/watch.sh defines wsuPythonWatch() and then sources this file
if ! declare -F wsuPythonWatch > /dev/null; then
  fxCatastrophicError "python/watch.sh: wsuPythonWatch() is undefined. Define it in frameworks/${PROJECT_FRAMEWORK}/watch.sh before sourcing this script"
fi

source "${WEBSTACKUP_SCRIPT_DIR}python/build.sh"

## same as run.sh: a forgotten watch.sh or run.sh on the same port would make this one fail with EADDRINUSE
wsuKillPortOwner "${PYTHON_PORT}"

fxTitle "👀 watching..."
wsuPythonWatch
