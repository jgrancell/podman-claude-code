FROM ghcr.io/jgrancell/podman-arch-base:latest

# Supplied by the build for each platform; download.sh maps it to the release
# bucket's naming and selects the matching checksum.
ARG TARGETARCH

# The application user. Named here rather than assumed so that the onboarding
# marker below can be written to the right home with the right ownership
# without depending on what $HOME happens to be during a build step.
ARG APP_USER=arch

ENV CLAUDE_CODE_VERSION="2.1.326"

# One checksum per published platform binary, recorded 2026-12-16 for 2.1.326.
# Both must be filled: an empty value fails the build rather than skipping
# verification, so adding a platform cannot quietly install an unverified
# binary. A version bump changes BOTH values -- they are per version as well as
# per platform, so carrying one forward is a silent way to break the other.
ENV CLAUDE_CODE_CHECKSUM_AMD64="b6b3647d981130dc44fc670846ae97b6cde531ffb667cf9c4d17cfcafb38cb37"
ENV CLAUDE_CODE_CHECKSUM_ARM64="98d56f6ffe53469767a74864a38eaf359d62ef557a8de1b1ad524d61a66ec119"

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
