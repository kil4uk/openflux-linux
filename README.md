<div align="center">

# ⚡ OpenFlux · Linux

**TCP tunnel with pluggable transports. Static binaries — runs on any Linux.**

[![Go](https://img.shields.io/badge/Go-1.26-00ADD8?logo=go&logoColor=white)](https://go.dev/)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/qqqwv72/openflux-linux)](https://github.com/qqqwv72/openflux-linux/releases)
[![Downloads](https://img.shields.io/github/downloads/qqqwv72/openflux-linux/total)](https://github.com/qqqwv72/openflux-linux/releases)
[![CI](https://github.com/qqqwv72/openflux-linux/actions/workflows/build.yml/badge.svg)](https://github.com/qqqwv72/openflux-linux/actions)
[![Platform: Linux](https://img.shields.io/badge/platform-Linux-black?logo=linux&logoColor=white)]()

*Educational and research tool. Use only on networks you own.*

</div>

---

## 📖 Table of Contents

- [Why OpenFlux](#-why-openflux)
- [Quick start](#-quick-start)
- [Transports](#-transports)
- [Installation](#-installation)
- [Usage](#-usage)
  - [Client](#client)
  - [Exit node](#exit-node)
  - [Cups.online transport](#cupsonline-transport)
- [Autostart (systemd)](#-autostart-systemd)
- [Docker](#-docker)
- [Flags](#-flags)
- [Project structure](#-project-structure)
- [How it works](#-how-it-works)
- [Security & privacy](#-security--privacy)
- [Roadmap](#-roadmap)
- [Contributing](#-contributing)
- [License](#-license)

---

## 🚀 Why OpenFlux?

- **Works on any Linux** — fully static binaries (`CGO_ENABLED=0`): no glibc/musl, no package manager, no distro lock-in.
- **4 static binaries** for `amd64`, `arm64`, `386`, `armv7` — built and released automatically by CI.
- **Pluggable transports** — carry TCP over Yandex Docs, MAX Messenger or Cups.online; traffic looks like an ordinary browser session.
- **No root by default** — exit node runs in *proxy* mode as a normal unprivileged process.
- **Optional end-to-end encryption** — AES-256-GCM with a shared secret, so the transport provider only sees ciphertext.
- **One-binary design** — a single file is both SOCKS5 client and exit node.

---

## ⚙️ How it works

```
Browser / app ──SOCKS5 :1080──▸ Client ──Transport──▸ Exit Node ──▸ Internet
                                  │  gVisor stack     │  gVisor stack
                                  │  LZ4 + AES-GCM    │  net.Dial (proxy)
                                  ▼                    ▼
```

The client wraps TCP flows into IP packets of a **userspace network stack (gVisor)**,
compresses them (LZ4), optionally encrypts (AES-256-GCM) and ships them over the
chosen transport's websocket channel. The exit node on a VPS decapsulates and
re-originates each connection with a plain `net.Dial` — the fastest, most reliable
path with zero kernel/root involvement.

---

## 🧩 Transports

| Transport | Channel | Status | Notes  |
|-----------|---------|:------:|--------|
| `yandex`   | Yandex Docs cursor messages (WebSocket) | ✅ stable | **Recommended.** Public doc URL shared by client & node |
| `vyandex`  | New Volga editor | ✅ stable | New-editor variant of `yandex` |
| `cupsonline` | Cups.online live-coding rooms (Centrifugo) | ⚠️ experimental | Node creates rooms and prints a base64 list. Rooms are public — use the encryption flag |
| `oneme`    | MAX Messenger WebRTC DataChannel | ⚠️ experimental | Avoid your primary MAX account; restrictions are possible |

---

## 📦 Installation

### Option 1 — grab a binary (recommended)

Download `openflux-linux-<arch>` from [Releases](https://github.com/qqqwv72/openflux-linux/releases):

| File | Device |
|------|--------|
| `openflux-linux-amd64` | Desktops, servers, VPS |
| `openflux-linux-arm64` | Raspberry Pi 3/4/5, ARM VPS |
| `openflux-linux-386` | 32-bit x86 machines |
| `openflux-linux-armv7` | 32-bit ARM (older Pi/boards) |

```bash
sudo install -m 0755 openflux-linux-amd64 /usr/local/bin/openflux
openflux --version
```

### Option 2 — build from source

```bash
git clone https://github.com/qqqwv72/openflux-linux.git && cd openflux-linux
go mod tidy
go build -trimpath -o openflux .
```

Or with the build script (host arch, all archs, or one target):

```bash
./build_linux.sh           # host arch        → dist/
./build_linux.sh --all     # amd64+arm64+386+armv7 → dist/
./build_linux.sh --target arm64
```

Automated install for your distro:

```bash
sudo ./install-linux.sh    # detects arch, installs to /usr/local/bin/openflux
```

---

## 🛠️ Usage

### Client

```bash
openflux --client --transport yandex --url "https://docs.yandex.ru/..." --socks5 :1080 --debug
```

Point your browser to SOCKS5 proxy `localhost:1080`.

### Exit node

Two modes:

- **`proxy`** *(default, recommended)* — every connection is terminated locally and re-originated via `net.Dial`. No root, no iptables, works everywhere.
- **`raw`** — raw IP packets through a raw socket. Linux + root only, needs a scoped RST-drop rule.

```bash
# proxy mode — ordinary unprivileged process:
openflux --exit-node --url "https://docs.yandex.ru/..." --debug

# raw mode — root, scoped RST drop:
sudo openflux --exit-node --mode raw --local-ip 203.0.113.10 --url "https://docs.yandex.ru/..." --debug
sudo iptables -A OUTPUT -p tcp --tcp-flags RST RST -s 203.0.113.10 -j DROP
```

### Cups.online transport

```bash
# Exit node creates rooms and prints the base64 list:
openflux --exit-node --transport cupsonline --debug
# === COPY THIS TO CLIENT ===
# eyJyb29tcyI6WyI0YTFh...base64...
# ===========================

# Client — paste the base64 into --url:
openflux --client --transport cupsonline --url "eyJyb29tcyI6WyI0YTFh...base64..." --socks5 :1080
```

Add `--encryption-key-file <file>` on **both sides** to keep data private from Cups.online.

---

## 🔄 Autostart (systemd)

```bash
sudo mkdir -p /etc/openflux
echo 'DOC_URL="https://docs.yandex.ru/..."' | sudo tee /etc/openflux/client.env
sudo cp contrib/systemd/openflux-client.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now openflux-client
```

Exit node: repeat with `openflux-exit.service` and `/etc/openflux/exit.env`.

---

## 🐳 Docker

```bash
# client (SOCKS5 on 127.0.0.1:1080):
DOC_URL="https://docs.yandex.ru/..." docker compose --profile client up -d --build

# exit node (NET_RAW/NET_ADMIN confined to its own netns):
DOC_URL="https://docs.yandex.ru/..." docker compose --profile exit-node up -d --build
```

---

## 🏳️ Flags

| Flag | Default | Description |
|------|---------|-------------|
| `--client` | | Run as client |
| `--exit-node` | | Run as exit node |
| `--socks5` | `:1080` | SOCKS5 listen address |
| `--url` | `http://#` | Document URL (Yandex) or base64 room list (Cups) |
| `--transport` | `yandex` | `yandex`, `vyandex`, `cupsonline`, `oneme` |
| `--mode` | `proxy` | Node mode: `proxy` (everywhere) or `raw` (Linux + root) |
| `--local-ip` | | Node egress IP (raw mode only) |
| `--maxToken` / `--maxUid` | | MAX auth (`oneme` transport) |
| `--encryption-key-file` | | Transparent AES-256-GCM encryption |
| `--debug` | `false` | Verbose packet-level logging |
| `--version` | | Print version and exit |

---

## 📁 Project structure

```
├── main.go                 # CLI: client / exit node
├── transport/
│   ├── transport.go        # Transport interface + base implementation
│   ├── compressor.go       # transparent LZ4 compression
│   ├── encrypted.go        # AES-256-GCM encryption (scrypt-derived keys)
│   ├── yandex/             # Yandex Docs transport
│   ├── oneme/              # MAX Messenger transport (WebRTC)
│   └── cupsonline/         # Cups.online transport (Centrifugo)
├── tunnel/
│   ├── tunnel.go           # userspace gVisor stack, proxy/raw modes
│   ├── endpoint.go         # virtual NIC
│   └── rawsocket_linux.go  # raw mode (Linux, root)
├── socks5/                 # SOCKS5 server
├── network/                # checksums, packet parsing
├── utils/                  # logging, SafeGo
├── contrib/systemd/        # autostart units
├── build_linux.sh          # cross-build script
├── install-linux.sh        # distro-agnostic installer
├── Dockerfile              # one image, two roles
└── docker-compose.yml      # client / exit-node profiles
```

---

## 🔐 Security & privacy

- **Transport encryption is optional but recommended.** Without `--encryption-key-file` the channel
  operator (Yandex / Cups) can read the traffic you tunnel. Key derivation uses `scrypt`,
  per-direction keys (HMAC), a random nonce per packet and a bounded anti-replay window.
- **SOCKS5 server has no authentication** — keep it bound to localhost (`:1080`).
- **Experimental transports** (`cupsonline`, `oneme`) are best used with encryption enabled.

---

## 🗺️ Roadmap

- [x] Linux-only fork, 4 static binaries, CI releases
- [ ] UDP / DNS support over the tunnel
- [ ] IPv6 in the userspace stack
- [ ] Built-in SOCKS5 auth / ACL
- [ ] Prometheus/JSON statistics endpoint
- [ ] New transports — easy via the `Transport` interface

---

## 🤝 Contributing

1. Fork the repo
2. Implement a **Transport** (`transport/transport.go`, 6 methods) or fix a bugs
3. Register it in the `switch` block in `main.go`
4. Open a pull request

```go
type Transport interface {
    Start() error
    Stop() error
    Send(data []byte) error
    Receive(callback func([]byte))
    IsConnected() bool
    Stats() TransportStats
}
```

---

## 📄 License

Licensed under the **GNU General Public License v3.0 or later** — see [LICENSE](LICENSE).
Third-party licenses are listed in [NOTICE](NOTICE).

**OpenFlux · Linux** is a Linux-focused fork of the upstream **OpenFlux** project —
all credits, comments and thanks to its original authors. 🫡