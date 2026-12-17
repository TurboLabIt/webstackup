## the Python version of the project, like .php-version. uv reads this file too
PYTHON_VERSION_FILE="${PROJECT_DIR}.python-version"

fxTitle "🐍 Python version from ##${PYTHON_VERSION_FILE}##"
if [ ! -s "${PYTHON_VERSION_FILE}" ]; then
  fxCatastrophicError "File missing or empty! Create it with the Python version the project needs, for example 3.15"
fi

PYTHON_VER="$(head -n 1 "${PYTHON_VERSION_FILE}")"
echo "${PYTHON_VER}"


## system-wide, so that zzupdate keeps it patched: uv alone would download a private copy into the home of $EXPECTED_USER
if [ ! -x "/usr/local/bin/uv" ] || [ ! -x "/usr/local/bin/python${PYTHON_VER}" ]; then
  sudo PYTHON_VER="${PYTHON_VER}" bash "${WEBSTACKUP_SCRIPT_DIR}python/install.sh" || fxCatastrophicError "Python ##${PYTHON_VER}## installation failed"
fi

fxTitle "🤹 Python in use"
"/usr/local/bin/python${PYTHON_VER}" --version


fxTitle "🚪 PYTHON_PORT"
if [ -z "${PYTHON_PORT}" ]; then
  fxCatastrophicError "PYTHON_PORT is undefined! Set it in ##${SCRIPT_DIR}script_begin.sh##"
fi

echo "${PYTHON_PORT}"
