#!/usr/bin/env bash
# Қазіргі деректер қорының бүтіндік хэшін шығарады
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"
fingerprint
