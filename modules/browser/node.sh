#!/bin/sh
# check: Node.js 18 or later is installed. install: Ubuntu's nodejs and npm.
set -eu
case "${1:-}" in
  check)
    command -v node >/dev/null 2>&1 || exit 1
    major=$(node -p 'process.versions.node.split(".")[0]')
    [ "$major" -ge 18 ]
    ;;
  install)
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -q
    apt-get install -y -q nodejs npm
    ;;
  *) echo "usage: node.sh check|install" >&2; exit 2 ;;
esac
