#!/usr/bin/env bash
### Generic, framework-related commands
function wsuSourceFrameworkScript()
{
  if [ -z "${PROJECT_FRAMEWORK}" ]; then
    fxCatastrophicError "wsuSourceFrameworkScript: a defined PROJECT_FRAMEWORK is required"
  fi
  
  if [ -z "$1" ]; then
    fxCatastrophicError "wsuSourceFrameworkScript: provide the script to source"
  fi
  
  local RUNNABLE="${WEBSTACKUP_SCRIPT_DIR}frameworks/${PROJECT_FRAMEWORK}/${1}.sh"
  if [ -f "${RUNNABLE}" ]; then
  
    ## shift down the arguments to handle `wsuSourceFrameworkScript maintenance on`
    shift
    source ${RUNNABLE}
    
  else
  
    fxInfo "No $(basename ${RUNNABLE} .sh) script available for your ##${PROJECT_FRAMEWORK}## framework"
  fi
}


## Kill whatever is listening on a port, so that the server about to start can bind it.
## Typical owners: a previous instance of the same app (a run.sh left in a detached terminal, the systemd unit
## while run.sh is started by hand, a watch.sh forgotten in an IDE terminal, ...).
## SIGTERM first, so that the app shuts down gracefully (Strapi closes its DB connections on it), SIGKILL after
## the grace period. `strapi develop` is a Node cluster: the listening socket belongs to the primary and the
## worker exits by itself when the primary dies (IPC channel closed), so killing the listening PID is enough.
# $1: port
function wsuKillPortOwner()
{
  local WSU_PORT=$1
  fxTitle "🚪 Checking port ##${WSU_PORT}##..."

  if [ -z "${WSU_PORT}" ]; then
    fxCatastrophicError "wsuKillPortOwner: provide the port"
  fi

  ## -H: no header. `ss -p` reveals the owner of other users' sockets only as root
  local WSU_PORT_PIDS=$(sudo ss -ltnpH "sport = :${WSU_PORT}" | grep -oE "pid=[0-9]+" | cut -d= -f2 | sort -u)
  if [ -z "${WSU_PORT_PIDS}" ]; then
    fxOK "Port ##${WSU_PORT}## is free"
    return 0
  fi

  local PID
  for PID in ${WSU_PORT_PIDS}; do

    ## who started it: sudo hides the human behind root/EXPECTED_USER, but the systemd unit doesn't lie:
    ## a login session scope means someone started it by hand, a .service means systemd did
    local PID_USER=$(ps -o user= -p "${PID}")
    local PID_CMD=$(ps -o args= -p "${PID}")
    local PID_SINCE=$(ps -o lstart= -p "${PID}")
    local PID_CWD=$(sudo readlink -f "/proc/${PID}/cwd" 2>/dev/null)
    local PID_UNIT=$(ps -o unit= -p "${PID}" | tr -d ' ')
    local PID_STARTED_BY
    case "${PID_UNIT}" in
      session-*.scope)
        local SESSION_ID=${PID_UNIT#session-}
        SESSION_ID=${SESSION_ID%.scope}
        local SESSION_USER=$(loginctl show-session "${SESSION_ID}" -p Name --value 2>/dev/null)
        PID_STARTED_BY="##${SESSION_USER:-${PID_USER}}## from login session ##${PID_UNIT}##"
        ;;
      *.service)
        PID_STARTED_BY="systemd unit ##${PID_UNIT}##"
        ;;
      *)
        PID_STARTED_BY="##${PID_USER}##"
        ;;
    esac

    fxWarning "Killing PID ##${PID}## (##${PID_CMD}##): listening on port ##${WSU_PORT}##, running as ##${PID_USER}## in ##${PID_CWD}## since ${PID_SINCE}, started by ${PID_STARTED_BY}"

    ## python/watch.sh: the file watcher doesn't listen on the port, but it would start the app again at the next edit
    local PID_WATCHER=$(ps -o ppid= -p "${PID}" | tr -d ' ')
    if ps -ww -o args= -p "${PID_WATCHER}" 2>/dev/null | grep -q "watchfiles"; then
      fxWarning "Killing its file watcher too: PID ##${PID_WATCHER}##"
    else
      PID_WATCHER=
    fi

    sudo kill -TERM "${PID}" ${PID_WATCHER} 2>/dev/null
  done

  ## grace period for the graceful shutdown. A free port is not enough: uvicorn closes it at once, but then it keeps on
  ## serving the open requests (an SSE stream can last for minutes), and a single-instance app is still holding its lock
  local WSU_KILL_GRACE_SECONDS=10
  local i
  for (( i = 0; i < WSU_KILL_GRACE_SECONDS; i++ )); do
    if [ -z "$(sudo ss -ltnH "sport = :${WSU_PORT}")" ] && ! ps -p "${WSU_PORT_PIDS//$'\n'/,}" > /dev/null; then
      fxOK "Port ##${WSU_PORT}## is now free"
      return 0
    fi
    sleep 1
  done

  fxWarning "Still running after ${WSU_KILL_GRACE_SECONDS} seconds: sending SIGKILL..."
  for PID in ${WSU_PORT_PIDS}; do
    sudo kill -KILL "${PID}" 2>/dev/null
  done
  sleep 1

  if [ -n "$(sudo ss -ltnH "sport = :${WSU_PORT}")" ]; then
    fxCatastrophicError "Port ##${WSU_PORT}## is still busy: $(sudo ss -ltnpH "sport = :${WSU_PORT}")"
  fi

  fxOK "Port ##${WSU_PORT}## is now free"
}


## Run the server and wait for it to end: the last step of node.js/run.sh and python/run.sh
# $1: function that starts the server
# $2: port
# $3: log file
function wsuRunServer()
{
  local WSU_RUN_LOG=$3
  fxTitle "📜 Log file"
  echo "${WSU_RUN_LOG}"
  sudo touch "${WSU_RUN_LOG}"
  sudo chown www-data:www-data "${WSU_RUN_LOG}"
  sudo chmod 664 "${WSU_RUN_LOG}"

  ## a previous instance (a run.sh left in a detached terminal, the systemd unit while run.sh is started by hand, ...)
  ## would make this one fail with EADDRINUSE: kill it. After the build on purpose: it keeps serving in the meantime
  wsuKillPortOwner "$2"

  fxTitle "🏃 Starting the server..."
  ## stdout+stderr go to both the console and the log file.
  ## tee -a appends, so logrotate's copytruncate works without leaving NUL gaps.
  ## tee -i ignores Ctrl+C: the server must be the one to stop (the signal is relayed to it by sudo);
  ## tee then exits by itself when the server closes the pipe, after flushing the last lines.
  "$1" 2>&1 | tee -ai "${WSU_RUN_LOG}"
  local WSU_RUN_EXIT_CODE=${PIPESTATUS[0]}

  ## scripts/script_end.sh ends with a bare `exit`, which reports success whatever happened here: a crash must
  ## reach systemd as a failure, or `Restart=on-failure` never fires. 143 (SIGTERM) is no crash: systemd doesn't
  ## restart on it either, and wsuKillPortOwner uses it to take over the port from a running instance
  if [ "${WSU_RUN_EXIT_CODE}" != 0 ] && [ "${WSU_RUN_EXIT_CODE}" != 143 ]; then

    fxWarning "The server exited with code ##${WSU_RUN_EXIT_CODE}##"
    removeLock "${LOCKFILE}"
    fxEndFooter failure
    exit "${WSU_RUN_EXIT_CODE}"
  fi
}
