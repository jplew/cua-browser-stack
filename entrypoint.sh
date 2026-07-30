#!/bin/bash
set -e

echo "=== CUA Browser Stack starting ==="
echo "Display: $DISPLAY"

# --- 1. Start Xvfb virtual display ---
echo "[1/7] Starting Xvfb :99 (1920x1080x24)..."
Xvfb :99 -screen 0 1920x1080x24 -ac +extension GLX +render -noreset &
XVFB_PID=$!
sleep 2

# Verify display
if ! xdpyinfo -display :99 > /dev/null 2>&1; then
    echo "FATAL: Xvfb failed to start"
    exit 1
fi
echo "  Xvfb running (PID $XVFB_PID)"

# --- 2. Start dbus session bus ---
echo "[2/7] Starting dbus session..."
eval $(dbus-launch --sh-syntax)
export DBUS_SESSION_BUS_ADDRESS
export DBUS_SESSION_BUS_PID
echo "  DBUS=$DBUS_SESSION_BUS_ADDRESS"

# --- 3. Start AT-SPI accessibility bus ---
echo "[3/7] Starting AT-SPI registry..."
/usr/libexec/at-spi2-registryd &
sleep 1

# Enable accessibility via dconf
dconf write /org/gnome/desktop/interface/toolkit-accessibility true 2>/dev/null || true

# --- 4. Start window manager ---
echo "[4/7] Starting openbox..."
openbox &
sleep 1

# --- 5. Get AT-SPI bus address (CRITICAL: must be before Chrome) ---
echo "[5/7] Resolving AT-SPI bus address..."
ATSPI_BUS=$(dbus-send --session --dest=org.a11y.Bus --type=method_call \
    --print-reply /org/a11y/bus org.a11y.Bus.GetAddress 2>&1 | \
    grep string | sed 's/.*string "\(.*\)"/\1/')

if [ -z "$ATSPI_BUS" ]; then
    echo "WARNING: Could not resolve AT-SPI bus address. Chrome accessibility may not work."
else
    export AT_SPI_BUS_ADDRESS="$ATSPI_BUS"
    echo "  AT_SPI_BUS_ADDRESS=$AT_SPI_BUS_ADDRESS"
fi

# --- 6. Start VNC + noVNC for human monitoring ---
echo "[6/7] Starting VNC (5900) + noVNC (6080)..."
x11vnc -display :99 -forever -nopw -listen 0.0.0.0 -shared -rfbport 5900 &
sleep 1
websockify --web /usr/share/novnc 6080 localhost:5900 &
sleep 1
echo "  noVNC available at http://localhost:6080/vnc.html"

# --- 7. Launch Chrome ---
CHROME_URL="${CHROME_START_URL:-https://example.com}"
CHROME_FLAGS="${CHROME_EXTRA_FLAGS:-}"

echo "[7/7] Launching Google Chrome → $CHROME_URL"
google-chrome \
    --no-sandbox \
    --disable-gpu \
    --disable-software-rasterizer \
    --no-first-run \
    --no-default-browser-check \
    --force-renderer-accessibility \
    --enable-accessibility \
    --user-data-dir=/home/agent/browser-profile \
    --window-size=1920,1080 \
    --start-maximized \
    $CHROME_FLAGS \
    "$CHROME_URL" &
CHROME_PID=$!
echo "  Chrome running (PID $CHROME_PID)"

echo ""
echo "=== CUA Browser Stack ready ==="
echo "  Display:    :99 (1920x1080)"
echo "  VNC:        vnc://localhost:5900"
echo "  noVNC:      http://localhost:6080/vnc.html"
echo "  AT-SPI:     $AT_SPI_BUS_ADDRESS"
echo "  Chrome PID: $CHROME_PID"
echo ""
echo "Monitoring: ssh -L 6080:localhost:6080 <host> → open http://localhost:6080/vnc.html"
echo ""

# Keep container alive — wait on Xvfb
wait $XVFB_PID
