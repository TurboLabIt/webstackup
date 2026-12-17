fxHeader "🏗️ ${APP_NAME} build"

source "${WEBSTACKUP_SCRIPT_DIR}python/python_script_begin.sh"

## dev gets the development tools too (pytest, ...)
if [ "${APP_ENV}" != "dev" ]; then
  WSU_UV_NO_DEV="--no-dev"
fi

fxTitle "📦 uv sync..."
## --locked: install exactly what's in uv.lock. If pyproject.toml has changed since, it fails and leaves .venv untouched
sudo -u $EXPECTED_USER -H uv sync --locked ${WSU_UV_NO_DEV} --python "/usr/local/bin/python${PYTHON_VER}" ||
  fxCatastrophicError "uv sync failed! If uv.lock is missing or outdated, run ##uv lock## and commit it"
