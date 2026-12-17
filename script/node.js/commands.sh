#!/usr/bin/env bash
### READY-TO-RUN, FULLY CUSTOMIZED NODE.JS COMMANDS BY WEBSTACKUP
#
# wsuNodeKillPortOwner
#
# NODEJS_PORT


## https://github.com/TurboLabIt/webstackup/blob/master/script/frameworks/commands.sh
function wsuNodeKillPortOwner()
{
  wsuKillPortOwner "${NODEJS_PORT}"
}
