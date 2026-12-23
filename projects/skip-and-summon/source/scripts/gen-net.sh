#!/usr/bin/env sh
set -e
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT/net"
ZAP="${ZAP:-}"
if [ -z "$ZAP" ]; then
	if command -v zap >/dev/null 2>&1; then
		ZAP=zap
	elif [ -x "${HOME}/.rokit/bin/zap" ]; then
		ZAP="${HOME}/.rokit/bin/zap"
	else
		echo "zap not found; run rokit install" >&2
		exit 1
	fi
fi
"$ZAP" net.zap
echo "Generated common/shared/Net from net/net.zap"