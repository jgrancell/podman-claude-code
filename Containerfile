FROM ghcr.io/jgrancell/podman-arch-base:latest

# Supplied by the build for each platform; download.sh maps it to the release
# bucket's naming and selects the matching checksum.
ARG TARGETARCH

# The application user. Named here rather than assumed so that the onboarding
# marker below can be written to the right home with the right ownership
# without depending on what $HOME happens to be during a build step.
ARG APP_USER=arch

ENV CLAUDE_CODE_VERSION="2.1.183"

# One checksum per published platform binary. Both must be filled: an empty
# value fails the build rather than skipping verification, so adding a platform
# cannot quietly install an unverified binary.
ENV CLAUDE_CODE_CHECKSUM_AMD64="df3b409c5b25299df52c5ee81f64811dbdcb2e18c1beefe7f733c326f0a8cdce"
ENV CLAUDE_CODE_CHECKSUM_ARM64=""

ENV CLAUDE_URL_BASE="https://downloads.claude.ai/claude-code-releases"
ENV CLAUDE_CODE_OAUTH_TOKEN ""

#######################
## Claude Code Setup ##
#######################

# Left in /tmp deliberately rather than cleaned up: this is build tooling, and
# a container running this image mounts a tmpfs over /tmp, so nothing here is
# reachable at runtime.
COPY download.sh /tmp/claude-download

# Root for the whole setup, because /usr/local/bin is root's to write.
USER root

RUN /bin/bash /tmp/claude-download

# The home directory comes from the passwd database rather than from $HOME,
# which is not reliable in a step running as root, and the result is chowned
# back to the application user because the CLI writes its trust state into
# .claude.json at runtime. An image that pre-completes onboarding for one home
# is making an identity decision, so a downstream layer that sets a different
# HOME has to write its own marker.
RUN _home="$(getent passwd "${APP_USER}" | cut -d: -f6)" \
  && [ -n "${_home}" ] || { echo "No passwd entry for ${APP_USER}" >&2; exit 1; } \
  && printf '%s\n' '{"hasCompletedOnboarding":true,"installMethod":"native"}' > "${_home}/.claude.json" \
  && mkdir -p "${_home}/.claude" \
  && chown "${APP_USER}:${APP_USER}" "${_home}/.claude.json" "${_home}/.claude"

# Explicit rather than inherited, so the runtime user is a property of this
# image instead of whatever the base last set.
USER ${APP_USER}

ENTRYPOINT ["claude"]
