#!/bin/bash

set -euo pipefail

curl -fsSL -o "${HOME}/.local/bin/claude" "${CLAUDE_URL_BASE}/${CLAUDE_CODE_VERSION}/linux-x64/claude"

_actual=$(sha256sum "${HOME}/.local/bin/claude" | cut -d' ' -f1)

if [[ "${_actual}" != "${CLAUDE_CODE_CHECKSUM}" ]]; then
    echo "Checksum match failed!"
    echo "  Expected: ${CLAUDE_CODE_CHECKSUM}"
    echo "  Actual:   ${_actual}"
    exit 1
fi

chmod +x "${HOME}/.local/bin/claude"
