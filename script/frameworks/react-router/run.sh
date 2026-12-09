## the SSR build is served by a Node server, PORT from the env: the app's own server.js when it ships one
## (e.g. Express with `trust proxy`), the stock react-router-serve otherwise: the `npm start` of the default
## template, as created by node.js/react-router_new.sh. Both take the server build as their first argument.
## Unlike `react-router dev` (Vite's loadEnv), neither reads .env by itself, and sudo's
## env_reset strips every variable but the ones passed on its command line: --env-file makes
## node load the project .env (API_BASE_URL, APP_KEY, ...). The real env (PORT, NODE_ENV) wins
## over the file, like dotenv: https://nodejs.org/api/cli.html#--env-fileconfig
function wsuNodeRun()
{
  local WSU_NODE_ENV_FILE="${PROJECT_DIR}.env"
  local WSU_NODE_ENV_FILE_ARG=

  if [ -f "${WSU_NODE_ENV_FILE}" ]; then
    WSU_NODE_ENV_FILE_ARG="--env-file=${WSU_NODE_ENV_FILE}"
  else
    fxWarning "No ##${WSU_NODE_ENV_FILE}## found: the server will run with PORT and NODE_ENV only"
  fi

  ## .bin/react-router-serve is npm's link to the package bin (bin.js in React Router 7, bin.cjs in 8):
  ## started by node, not by its shebang, so that --env-file applies to it too
  local WSU_NODE_SERVER=server.js
  if [ ! -f "${PROJECT_DIR}${WSU_NODE_SERVER}" ]; then
    fxInfo "No ##${PROJECT_DIR}${WSU_NODE_SERVER}## found: using the stock react-router-serve"
    WSU_NODE_SERVER=node_modules/.bin/react-router-serve
  fi

  sudo -u $EXPECTED_USER -H PORT=$NODEJS_PORT NODE_ENV=$NODE_ENV node ${WSU_NODE_ENV_FILE_ARG} ${WSU_NODE_SERVER} build/server/index.js
}

source "${WEBSTACKUP_SCRIPT_DIR}node.js/run.sh"
