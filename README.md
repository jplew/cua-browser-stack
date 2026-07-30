# CUA Browser Stack

Dockerized **Xvfb + Google Chrome + AT-SPI + VNC** stack for 24/7 AI browser automation on Linux.

Built for [cua-driver](https://github.com/trycua/cua) / Hermes Agent computer-use — gives an AI agent a virtual screen it can screenshot, read via accessibility tree, and drive with mouse/keyboard input.

## Quick Start

```bash
docker compose up -d
```

Then monitor the browser from any device on your network:

```
http://<host-ip>:6080/vnc.html
```

Or tunnel securely:

```bash
ssh -L 6080:localhost:6080 user@host
# → open http://localhost:6080/vnc.html
```

## What's Inside

| Component | Purpose |
|---|---|
| **Xvfb :99** | Virtual framebuffer (1920×1080) — the "screen" |
| **Google Chrome** | Browser (non-snap .deb, with accessibility enabled) |
| **AT-SPI** | Accessibility tree — lets cua-driver detect UI elements by role/name |
| **openbox** | Minimal window manager (required for AT-SPI) |
| **x11vnc + noVNC** | Human monitoring via browser or VNC client |
| **xdotool** | Programmatic mouse/keyboard input |

## Configuration

| Env var | Default | Description |
|---|---|---|
| `CHROME_START_URL` | `https://example.com` | URL to open on startup |
| `CHROME_EXTRA_FLAGS` | _(empty)_ | Additional Chrome flags |

## Persistent Logins

Chrome's profile is stored in a Docker volume (`chrome-profile`). Logins, cookies, and session state survive container restarts.

To reset: `docker volume rm cua-browser-stack_chrome-profile`

## Architecture

```
┌─────────────────────────────────────────┐
│  Docker Container                       │
│                                         │
│  ┌──────────┐    ┌──────────────────┐   │
│  │  Xvfb    │◄──►│  Google Chrome   │   │
│  │  :99     │    │  (AT-SPI enabled)│   │
│  └────┬─────┘    └──────────────────┘   │
│       │                                 │
│  ┌────┴────┐    ┌──────────────────┐   │
│  │ x11vnc  │◄──►│  noVNC (6080)    │   │
│  │ (5900)  │    │  human monitoring│   │
│  └─────────┘    └──────────────────┘   │
│                                         │
│  ┌──────────────────────────────────┐   │
│  │  AT-SPI bus (accessibility tree) │   │
│  │  cua-driver connects here        │   │
│  └──────────────────────────────────┘   │
└─────────────────────────────────────────┘
```

## Use with cua-driver

cua-driver (or any X11 + AT-SPI automation tool) can connect to this stack:

- **Screenshots:** `xwd -display :99 -root` or XGetImage
- **Element detection:** AT-SPI bus at `/run/user/1000/at-spi/bus`
- **Input:** xdotool or XSendEvent

If running cua-driver on the same host, use `docker exec` or share the X socket.

## Validated On

- AWS EC2 t3.medium, Ubuntu 24.04, ca-west-1 (2026-07-31)
- Capture → click → type → capture loop: ✅ passed
- AT-SPI tree: full Chrome UI hierarchy (frame, panels, toolbars, buttons)

## Key Pitfalls (learned the hard way)

1. **Never use snap Chromium** — cgroup isolation blocks X display access. This image uses Google Chrome .deb.
2. **AT_SPI_BUS_ADDRESS must be set before Chrome launches** — the entrypoint handles this automatically.
3. **`--no-first-run` is required** — otherwise a welcome dialog blocks the UI.
4. **`dconf` must be installed** — Ubuntu server doesn't ship it; without it, `toolkit-accessibility` stays false and Chrome won't register with AT-SPI.

## License

MIT
