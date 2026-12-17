fxHeader "🚀 ${APP_NAME} run"

## the start command is framework-specific: frameworks/<framework>/run.sh defines wsuNodeRun() and then sources this file
if ! declare -F wsuNodeRun > /dev/null; then
  fxCatastrophicError "node.js/run.sh: wsuNodeRun() is undefined. Define it in frameworks/${PROJECT_FRAMEWORK}/run.sh before sourcing this script"
fi

source "${WEBSTACKUP_SCRIPT_DIR}node.js/build.sh"

wsuRunServer wsuNodeRun "${NODEJS_PORT}" "${PROJECT_DIR}var/log/node-run.log"
