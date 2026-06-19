FROM ghcr.io/jgrancell/podman-arch-base:latest
ENV CLAUDE_CODE_VERSION="2.1.183"
ENV CLAUDE_CODE_CHECKSUM="df3b409c5b25299df52c5ee81f64811dbdcb2e18c1beefe7f733c326f0a8cdce"
ENV CLAUDE_URL_BASE="https://downloads.claude.ai/claude-code-releases"
ENV CLAUDE_CODE_OAUTH_TOKEN ""

#######################
## Claude Code Setup ##
#######################

COPY --chown=arch:arch download.sh claude-download

RUN /bin/bash ./claude-download \
  && echo '{"hasCompletedOnboarding":true,"installMethod":"native"}' > "${HOME}/.claude.json" \
  && mkdir -p "$HOME/.claude"

ENTRYPOINT ["claude"]
