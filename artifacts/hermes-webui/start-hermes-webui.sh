#!/usr/bin/env bash
set -e

HERMES_ENV="/home/runner/hermes-env"
WEBUI_DIR="/home/runner/hermes-webui"
SCRIPT_DIR="/home/runner/workspace/artifacts/hermes-webui"
SITE_PACKAGES="$HERMES_ENV/lib/python3.11/site-packages"

export HERMES_WEBUI_HOST="127.0.0.1"
export HERMES_WEBUI_PORT="8787"
export HERMES_WEBUI_AGENT_DIR="$SITE_PACKAGES"
export HERMES_HOME="/home/runner/.hermes"
export PYTHONPATH="$SITE_PACKAGES:${PYTHONPATH:-}"

echo "[start] Iniciando hermes-webui na porta 8787..."
"$HERMES_ENV/bin/python" "$WEBUI_DIR/server.py" &
BACKEND_PID=$!

sleep 2

echo "[start] Iniciando proxy na porta ${PORT:-24206}..."
"$HERMES_ENV/bin/python" "$SCRIPT_DIR/proxy.py"
