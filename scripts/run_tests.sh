#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${WATTUP_API_BASE:-http://localhost:9876/api}"

echo "Running tests against: ${BASE_URL}"
echo "Note: Backend must be running and DB must be loaded."

export WATTUP_API_BASE="${BASE_URL}"

pytest back-end/tests
pytest cli-client/tests
