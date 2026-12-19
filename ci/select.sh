#!/usr/bin/env bash
set -eu
# Fail closed if only some team components have been integrated.
if [[ -f app/main.py && -f requirements.txt && -d tests && -f Dockerfile ]]; then
  echo "context=."
elif [[ -e app || -e requirements.txt || -e tests || -e Dockerfile || "$1" == refs/heads/main ]]; then
  echo "Real release requires app/main.py, requirements.txt, tests/ and Dockerfile." >&2
  exit 1
else
  echo "context=ci/demo"
fi
