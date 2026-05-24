# TV Remote

Universal TV remote control for iPhone. Control LG WebOS, Samsung Tizen, Roku, and Android TV devices over your local Wi-Fi network.

## Supported TVs

| Brand | Protocol | Port |
|-------|----------|------|
| LG WebOS | WebSocket | 3000 |
| Samsung Tizen | WebSocket (SSL) | 8002 |
| Roku | HTTP REST (ECP) | 8060 |
| Android TV / Google TV | TCP | 6466 |

## Features

- **SSDP network discovery** — automatically finds TVs on your local network
- **Manual IP entry** — connect by IP address and port
- **Full remote controls** — D-pad, volume, channel, power, media playback
- **Wake-on-LAN** — power on supported TVs over the network
- **Dark theme** — designed for comfortable couch use
- **No ads, no tracking** — your TV, your network, your control

## Build

Requires Xcode 15+ or GitHub Actions macOS runner.

```bash
bash Scripts/build.sh
```

## Install

1. Download the IPA from GitHub Actions
2. Sideload with AltStore, SideStore, or Sideloadly
3. Ensure your iPhone and TV are on the same Wi-Fi network

## Requirements

- iOS 17+
- iPhone with Wi-Fi
- TV on the same local network
- TV must have network remote control enabled (check your TV settings)
