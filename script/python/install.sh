#!/usr/bin/env bash
### AUTOMATIC PYTHON INSTALLER BY WEBSTACKUP
# https://github.com/TurboLabIt/webstackup/tree/master/script/python/install.sh
#
# sudo apt update && sudo apt install curl -y && curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/python/install.sh | sudo PYTHON_VER=3.15 bash
#
# Leave PYTHON_VER out to install the latest version. Run it again with another PYTHON_VER to add that one too.
#
# Python's developers publish no APT repo, and Ubuntu's own Python lags behind:
# uv installs the official CPython releases (Astral's builds), system-wide.
#
# Based on: https://docs.astral.sh/uv/getting-started/installation/ | https://docs.astral.sh/uv/concepts/python-versions/

## bash-fx
if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready

fxHeader "💿 Python installer"
rootCheck


## system-wide: uv's per-user layout (~/.local/bin, ~/.local/share/uv/python) moved to /usr/local
export UV_PYTHON_INSTALL_DIR=/usr/local/share/uv/python
export UV_PYTHON_BIN_DIR=/usr/local/bin


fxTitle "Installing uv..."
## the official installer, which also updates uv: each uv release knows a frozen list of Python versions
curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin UV_NO_MODIFY_PATH=1 sh
uv --version


fxTitle "Installing Python..."
## --upgrade: a re-run moves to the latest patch release, and python3.X stays on the minor-version directory
## that virtual environments follow ("uv python upgrade" would point it to the patch directory instead)
if [ -z "${PYTHON_VER}" ]; then

  fxInfo "PYTHON_VER is not set - installing the latest version"
  ## --no-config: a .python-version file in the current directory would pick the version
  uv python install --upgrade --no-config

else

  fxInfo "Installing the configured PYTHON_VER version, Python ${PYTHON_VER}"
  uv python install --upgrade "${PYTHON_VER}"
fi

fxExitOnNonZero "$?"


fxTitle "Installed versions..."
uv python list --only-installed
ls -la /usr/local/bin/python3*


fxTitle "Testing..."
"$(uv python find --no-config --managed-python ${PYTHON_VER})" --version

fxEndFooter
