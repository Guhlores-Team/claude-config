#!/usr/bin/env bash
# Runs OpenAI Codex next to Claude Code, on the user's ChatGPT subscription.
#   codex.sh setup                 install the pinned version and default settings
#   codex.sh status                is it signed in?
#   codex.sh login                 print a link and a one-time code, then wait for the user
#   codex.sh review <report> [dir] read-only; the task comes on standard input
#   codex.sh build  <report> [dir] may change files in [dir], never commits
set -uo pipefail

VERSION="0.178.0"
CONFIG="${CODEX_HOME:-$HOME/.codex}/config.toml"
# Claude's cloud machines send traffic through a proxy with its own certificate.
[ -f /root/.ccr/ca-bundle.crt ] && export SSL_CERT_FILE=/root/.ccr/ca-bundle.crt
export NO_COLOR=1

setup() {
  if ! command -v codex >/dev/null 2>&1; then
    command -v npm >/dev/null 2>&1 || { echo "Codex needs Node and npm."; return 1; }
    npm install -g "@openai/codex@$VERSION" >/dev/null 2>&1 || { echo "Codex could not be installed."; return 1; }
  fi
  if [ ! -e "$CONFIG" ]; then
    mkdir -p "$(dirname "$CONFIG")"
    printf 'model = "gpt-6.3-astra"\nmodel_reasoning_effort = "high"\n' > "$CONFIG"
  fi
  codex --version
}

run() {
  local sandbox="$1" report="${2:?usage: codex.sh review|build <report> [dir] < task}" dir="${3:-$PWD}"
  codex login status >/dev/null 2>&1 || { echo "Codex is not signed in: run codex.sh login"; return 2; }
  mkdir -p "$(dirname "$report")"
  codex exec -s "$sandbox" --ephemeral -C "$dir" -o "$report" - > "$report.log" 2>&1
  local code=$?
  if [ "$code" -ne 0 ]; then tail -n 20 "$report.log"; else cat "$report"; fi
  return "$code"
}

case "${1:-}" in
  setup) setup ;;
  status) codex login status ;;
  login) codex login --device-auth ;;
  review) shift; run read-only "$@" ;;
  build) shift; run workspace-write "$@" ;;
  *) sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 64 ;;
esac
