FROM ghcr.io/jgrancell/podman-arch-base:latest
ENV CLAUDE_CODE_VERSION="2.1.183"
ENV CLAUDE_CODE_CHECKSUM="df3b409c5b25299df52c5ee81f64811dbdcb2e18c1beefe7f733c326f0a8cdce"
ENV CLAUDE_URL_BASE="https://downloads.claude.ai/claude-code-releases"
ENV CLAUDE_CODE_OAUTH_TOKEN ""

#######################
## Claude Code Setup ##
#######################

RUN bash <<'EOF'
curl -fsSL -o "$HOME/.local/bin/claude" "${CLAUDE_URL_BASE}/${CLAUDE_CODE_VERSION}/linux-x64/claude"

_actual=$(sha256sum "$HOME/.local/bin/claude" | cut -d' ' -f1)

if [[ "${_actual}" != "${CLAUDE_CODE_CHECKSUM}" ]]; then
    echo "Checksum match failed!"
    echo "  Expected: ${CLAUDE_CODE_CHECKSUM}"
    echo "  Actual:   ${_actual}"
    exit 1
fi

chmod +x "$HOME/.local/bin/claude"
EOF

## Copying config repo into container
COPY --chown=arch:arch claude /home/arch/.claude

RUN echo '{"hasCompletedOnboarding":true,"installMethod":"native"}' > /home/arch/.claude.json

ENTRYPOINT ["/home/arch/.local/bin/claude"]
