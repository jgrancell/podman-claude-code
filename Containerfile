# Debian rather than Arch, because the official Arch container image is
# x86_64-only upstream and this image has to run natively on arm64. Measured
# 2026-12-16: ghcr.io/jgrancell/podman-arch-base:latest is a single manifest
# annotated amd64, so an arm64 build cannot start from it. debian:bookworm-slim
# is a real manifest list covering linux/amd64 and linux/arm64.
#
# Tracked by tag rather than pinned by digest, deliberately. The provenance
# this image owes its consumers is the CLI binary's, and that is pinned hard:
# an exact version plus a sha256 per platform, verified before install. The OS
# layer underneath wants the opposite property -- a digest pin would freeze
# libc and openssl at build time and ship known-vulnerable packages until
# somebody remembered to bump it.
ARG DEBIAN_BASE=docker.io/library/debian:bookworm-slim

####################
## Fetch the CLI  ##
####################
# A separate stage so that curl never reaches the runtime image. An image whose
# purpose is to constrain what a session can do should not ship a general
# purpose HTTP client it only needed at build time.

FROM ${DEBIAN_BASE} AS fetch

# Provided by the build for each --platform; download.sh maps it to the release
# bucket's naming and selects the matching checksum.
ARG TARGETARCH

ENV CLAUDE_CODE_VERSION="2.1.326"

# One checksum per published platform binary, recorded 2026-12-16 for 2.1.326.
# Both must be filled: an empty value fails the build rather than skipping
# verification, so adding a platform cannot quietly install an unverified
# binary. A version bump changes BOTH values -- they are per version as well as
# per platform, so carrying one forward is a silent way to break the other.
ENV CLAUDE_CODE_CHECKSUM_AMD64="b6b3647d981130dc44fc670846ae97b6cde531ffb667cf9c4d17cfcafb38cb37"
ENV CLAUDE_CODE_CHECKSUM_ARM64="98d56f6ffe53469767a74864a38eaf359d62ef557a8de1b1ad524d61a66ec119"

ENV CLAUDE_URL_BASE="https://downloads.claude.ai/claude-code-releases"

RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl \
  && rm -rf /var/lib/apt/lists/*

COPY download.sh /tmp/claude-download
RUN /bin/bash /tmp/claude-download

####################
## Runtime image  ##
####################

FROM ${DEBIAN_BASE}

# The application user. Named and numbered here rather than assumed, so the
# onboarding marker below lands in the right home with the right ownership
# without depending on what $HOME happens to be during a build step. A derived
# image is free to add its own user; this one only guarantees that the default
# is not root.
ARG APP_USER=claude
ARG APP_UID=1000

# ca-certificates for TLS at runtime; git because the CLI's core behaviour
# assumes a working git. Everything beyond that belongs to a derived image:
# this layer is the pinned runtime and nothing more.
RUN apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates git \
  && rm -rf /var/lib/apt/lists/*

# /usr/local/bin rather than under $HOME, so HOME stays a policy a derived
# image can set freely: choosing a different user and home does not move the
# CLI with it. Root-owned, so the running user can execute the binary and
# cannot replace it.
COPY --from=fetch --chown=root:root /usr/local/bin/claude /usr/local/bin/claude

# The home directory is read back from the passwd database rather than assumed,
# and the onboarding artifacts are chowned to the application user because the
# CLI writes its trust state into .claude.json at runtime. Pre-completing
# onboarding is itself an identity decision, so a derived image that sets a
# different HOME has to write its own marker.
RUN useradd --create-home --uid "${APP_UID}" --shell /bin/bash "${APP_USER}" \
  && _home="$(getent passwd "${APP_USER}" | cut -d: -f6)" \
  && [ -n "${_home}" ] || { echo "No passwd entry for ${APP_USER}" >&2; exit 1; } \
  && printf '%s\n' '{"hasCompletedOnboarding":true,"installMethod":"native"}' > "${_home}/.claude.json" \
  && mkdir -p "${_home}/.claude" \
  && chown -R "${APP_USER}:${APP_USER}" "${_home}/.claude.json" "${_home}/.claude"

# Explicit rather than inherited, so the runtime user is a property of this
# image instead of whatever a base last set.
USER ${APP_USER}

ENTRYPOINT ["claude"]
