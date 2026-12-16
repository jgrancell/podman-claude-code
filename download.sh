#!/bin/bash

set -euo pipefail

# Claude Code publishes one binary per platform, so both the URL and the
# checksum are per-architecture. TARGETARCH is set by the build for each
# platform (linux/amd64 -> amd64, linux/arm64 -> arm64) and has to be mapped to
# the release bucket's own naming, which spells amd64 as "x64".
case "${TARGETARCH:?TARGETARCH is unset; pass --platform or set it explicitly}" in
  amd64)
    _slug="linux-x64"
    _expected="${CLAUDE_CODE_CHECKSUM_AMD64:-}"
    ;;
  arm64)
    _slug="linux-arm64"
    _expected="${CLAUDE_CODE_CHECKSUM_ARM64:-}"
    ;;
  *)
    printf 'Unsupported TARGETARCH: %s\n' "${TARGETARCH}" >&2
    exit 1
    ;;
esac

# Checked before the download rather than after it, because an empty expected
# value would otherwise reach the comparison below and report a confusing
# mismatch instead of the real problem. A missing checksum must fail the build;
# it must never fall through to installing an unverified binary.
if [[ -z "${_expected}" ]]; then
  printf 'No checksum recorded for %s at version %s.\n' "${_slug}" "${CLAUDE_CODE_VERSION}" >&2
  printf 'Refusing to install an unverified binary. Record the sha256 first.\n' >&2
  exit 1
fi

# Downloaded to a temporary path and only installed once verified, so a failed
# verification can never leave a binary at the destination. The build would
# discard the layer anyway, but the ordering is the part worth being explicit
# about in a script whose whole job is provenance.
_tmp="$(mktemp)"
curl -fsSL -o "${_tmp}" "${CLAUDE_URL_BASE}/${CLAUDE_CODE_VERSION}/${_slug}/claude"

_actual="$(sha256sum "${_tmp}" | cut -d' ' -f1)"

if [[ "${_actual}" != "${_expected}" ]]; then
  printf 'Checksum match failed for %s!\n' "${_slug}" >&2
  printf '  Expected: %s\n' "${_expected}" >&2
  printf '  Actual:   %s\n' "${_actual}" >&2
  exit 1
fi

# Installed to /usr/local/bin rather than under $HOME so that HOME stays a
# policy a downstream image can set freely: a layer choosing its own user and
# home directory does not move the CLI with it. Root-owned and 0755, so the
# running user can execute it and cannot replace it.
install -o root -g root -m 0755 "${_tmp}" /usr/local/bin/claude
