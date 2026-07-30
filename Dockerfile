FROM ubuntu:24.04

LABEL maintainer="JP Lew"
LABEL description="Xvfb + Chrome + AT-SPI + cua-driver stack for 24/7 AI browser automation"

ENV DEBIAN_FRONTEND=noninteractive
ENV DISPLAY=:99
ENV NO_AT_BRIDGE=0

# Core packages: display, WM, accessibility, VNC, tools
RUN apt-get update && apt-get install -y --no-install-recommends \
    xvfb \
    x11vnc \
    novnc \
    websockify \
    openbox \
    at-spi2-core \
    dbus-x11 \
    x11-apps \
    x11-utils \
    xdotool \
    python3 \
    python3-gi \
    gir1.2-atspi-2.0 \
    imagemagick \
    dconf-cli \
    wget \
    curl \
    ca-certificates \
    fonts-liberation \
    fonts-noto-color-emoji \
    libatk-bridge2.0-0 \
    libgtk-3-0 \
    libnss3 \
    libxss1 \
    libasound2t64 \
    xdg-utils \
    && rm -rf /var/lib/apt/lists/*

# Google Chrome .deb (NOT snap — snap doesn't work in Docker)
RUN wget -q -O /tmp/chrome.deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
    && apt-get update \
    && apt-get install -y --no-install-recommends /tmp/chrome.deb \
    && rm -f /tmp/chrome.deb \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user for Chrome
RUN useradd -m -s /bin/bash agent
USER agent
WORKDIR /home/agent

# Chrome profile directory (mount as volume for persistent logins)
RUN mkdir -p /home/agent/browser-profile

# Copy entrypoint
COPY --chown=agent:agent entrypoint.sh /home/agent/entrypoint.sh
RUN chmod +x /home/agent/entrypoint.sh

# Ports: noVNC (6080), VNC (5900)
EXPOSE 6080 5900

# Health check: verify Xvfb is running
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
    CMD xdpyinfo -display :99 > /dev/null 2>&1 || exit 1

ENTRYPOINT ["/home/agent/entrypoint.sh"]
