#!/bin/zsh
cd -- "$(dirname -- "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! command -v node >/dev/null; then
  echo 'Node.js gerekli: https://nodejs.org adresinden LTS sürümünü kur.'
  read
  exit 1
fi
node server.js
