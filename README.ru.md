<div align="center">

# ⚡ OpenFlux · Linux

**TCP-туннель с подключаемыми транспортами. Статические бинари — работает на любом Linux.**

[![Go](https://img.shields.io/badge/Go-1.26-00ADD8?logo=go&logoColor=white)](https://go.dev/)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/qqqwv72/openflux-linux)](https://github.com/qqqwv72/openflux-linux/releases)
[![Downloads](https://img.shields.io/github/downloads/qqqwv72/openflux-linux/total)](https://github.com/qqqwv72/openflux-linux/releases)
[![CI](https://github.com/qqqwv72/openflux-linux/actions/workflows/build.yml/badge.svg)](https://github.com/qqqwv72/openflux-linux/actions)
[![Platform: Linux](https://img.shields.io/badge/platform-Linux-black?logo=linux&logoColor=white)]()

*Образовательный и исследовательский инструмент. Используйте только на собственных сетях.*

</div>

---

## 📖 Оглавление

- [Зачем OpenFlux](#-зачем-openflux)
- [Быстрый старт](#-быстрый-старт)
- [Транспорты](#-транспорты)
- [Установка](#-установка)
- [Использование](#-использование)
  - [Клиент](#клиент)
  - [Выходная нода](#выходная-нода)
  - [Транспорт Cups.online](#транспорт-cupsonline)
- [Автозапуск (systemd)](#-автозапуск-systemd)
- [Docker](#-docker)
- [Флаги](#-флаги)
- [Структура проекта](#-структура-проекта)
- [Как это работает](#-как-это-работает)
- [Безопасность и приватность](#-безопасность-и-приватность)
- [Планы (Roadmap)](#-планы-roadmap)
- [Участие в разработке](#-участие-в-разработке)
- [Лицензия](#-лицензия)

---

## 🚀 Зачем OpenFlux?

- **Работает на любом Linux** — полностью статические бинари (`CGO_ENABLED=0`): без glibc/musl, без пакетного менеджера, без привязки к дистрибутиву.
- **4 статических бинаря** для `amd64`, `arm64`, `386`, `armv7` — собираются и публикуются в Releases автоматически.
- **Подключаемые транспорты** — TCP поверх Yandex Docs, MAX Messenger или Cups.online; трафик выглядит как обычная сессия в браузере.
- **Root не нужен по умолчанию** — выходная нода в *proxy*-режиме работает как обычный непривилегированный процесс.
- **Опциональное сквозное шифрование** — AES-256-GCM по общему секрету: провайдер канала видит только шифротекст.
- **Один бинарь** — один файл выполняет и роль SOCKS5-клиента, и роль выходной ноды.

---

## ⚙️ Как это работает

```
Браузер/приложение ──SOCKS5 :1080──▸ Клиент ──Transport──▸ Выходная нода ──▸ Интернет
                                        │  стек gVisor        │  стек gVisor
                                        │  LZ4 + AES-GCM      │  net.Dial (proxy)
                                        ▼                     ▼
```

Клиент заворачивает TCP-потоки в IP-пакеты **пользовательского сетевого стека (gVisor)**,
сжимает их (LZ4), при желании шифрует (AES-256-GCM) и отправляет через WebSocket-канал
выбранного транспорта. Выходная нода на VPS декапсулирует и заново открывает каждое
соединение обычным `net.Dial` — самый быстрый и надёжный путь без ядра и root.

---

## 🧩 Транспорты

| Транспорт | Канал передачи | Статус | Примечания |
|-----------|----------------|:------:|------------|
| `yandex`   | Курсорные сообщения Yandex Docs (WebSocket) | ✅ стабильный | **Рекомендуется.** Публичный URL документа у клиента и ноды |
| `vyandex`  | Новый редактор Volga | ✅ стабильный | Вариант `yandex` для нового редактора |
| `cupsonline` | Комнаты live-coding Cups.online (Centrifugo) | ⚠️ экспериментальный | Нода создаёт комнаты и печатает base64-список. Комнаты публичные — включайте шифрование |
| `oneme`    | WebRTC DataChannel MAX Messenger | ⚠️ экспериментальный | Не используйте основной аккаунт MAX — возможны ограничения |

---

## 📦 Установка

### Вариант 1 — готовый бинарь (рекомендуется)

Скачайте `openflux-linux-<arch>` со страницы [Releases](https://github.com/qqqwv72/openflux-linux/releases):

| Файл | Устройство |
|------|------------|
| `openflux-linux-amd64` | ПК, серверы, VPS |
| `openflux-linux-arm64` | Raspberry Pi 3/4/5, ARM-VPS |
| `openflux-linux-386` | 32-битные x86 машины |
| `openflux-linux-armv7` | 32-битный ARM (старые Pi/платы) |

```bash
sudo install -m 0755 openflux-linux-amd64 /usr/local/bin/openflux
openflux --version
```

### Вариант 2 — сборка из исходников

```bash
git clone https://github.com/qqqwv72/openflux-linux.git && cd openflux-linux
go mod tidy
go build -trimpath -o openflux .
```

Или через скрипт (хост, все архитектуры, либо одну):

```bash
./build_linux.sh            # под хост            → dist/
./build_linux.sh --all      # amd64+arm64+386+armv7 → dist/
./build_linux.sh --target arm64
```

Автоустановка под ваш дистрибутив:

```bash
sudo ./install-linux.sh     # определяет архитектуру, ставит в /usr/local/bin/openflux
```

---

## 🛠️ Использование

### Клиент

```bash
openflux --client --transport yandex --url "https://docs.yandex.ru/..." --socks5 :1080 --debug
```

Укажите в браузере SOCKS5-прокси `localhost:1080`.

### Выходная нода

Два режима:

- **`proxy`** *(по умолчанию, рекомендуется)* — каждое соединение терминируется локально и переоткрывается через `net.Dial`. Без root, без iptables, работает везде.
- **`raw`** — пересылка сырых IP-пакетов через raw-сокет. Только Linux + root, нужно правило дропа RST.

```bash
# proxy-режим — обычный непривилегированный процесс:
openflux --exit-node --url "https://docs.yandex.ru/..." --debug

# raw-режим — root, точечный дроп RST:
sudo openflux --exit-node --mode raw --local-ip 203.0.113.10 --url "https://docs.yandex.ru/..." --debug
sudo iptables -A OUTPUT -p tcp --tcp-flags RST RST -s 203.0.113.10 -j DROP
```

### Транспорт Cups.online

```bash
# Выходная нода создаёт комнаты и печатает base64-список:
openflux --exit-node --transport cupsonline --debug
# === COPY THIS TO CLIENT ===
# eyJyb29tcyI6WyI0YTFh...base64...
# ===========================

# Клиент — вставьте base64 в --url:
openflux --client --transport cupsonline --url "eyJyb29tcyI6WyI0YTFh...base64..." --socks5 :1080
```

Добавьте `--encryption-key-file <файл>` **на обеих сторонах**, чтобы Cups.online не видел содержимое.

---

## 🔄 Автозапуск (systemd)

```bash
sudo mkdir -p /etc/openflux
echo 'DOC_URL="https://docs.yandex.ru/..."' | sudo tee /etc/openflux/client.env
sudo cp contrib/systemd/openflux-client.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now openflux-client
```

Для ноды — аналогично с `openflux-exit.service` и `/etc/openflux/exit.env`.

---

## 🐳 Docker

```bash
# клиент (SOCKS5 на 127.0.0.1:1080):
DOC_URL="https://docs.yandex.ru/..." docker compose --profile client up -d --build

# нода (NET_RAW/NET_ADMIN внутри своего netns):
DOC_URL="https://docs.yandex.ru/..." docker compose --profile exit-node up -d --build
```

---

## 🏳️ Флаги

| Флаг | По умолчанию | Описание |
|------|--------------|----------|
| `--client` | | Запуск в режиме клиента |
| `--exit-node` | | Запуск в режиме ноды |
| `--socks5` | `:1080` | Адрес SOCKS5-прокси |
| `--url` | `http://#` | URL документа (Yandex) или base64-список комнат (Cups) |
| `--transport` | `yandex` | `yandex`, `vyandex`, `cupsonline`, `oneme` |
| `--mode` | `proxy` | Режим ноды: `proxy` (везде) или `raw` (Linux + root) |
| `--local-ip` | | Egress IP ноды (только raw) |
| `--maxToken` / `--maxUid` | | Авторизация MAX (`oneme`) |
| `--encryption-key-file` | | Прозрачное шифрование AES-256-GCM |
| `--debug` | `false` | Подробное логирование |
| `--version` | | Вывести версию и выйти |

---

## 📁 Структура проекта

```
├── main.go                 # CLI: клиент / выходная нода
├── transport/
│   ├── transport.go        # интерфейс Transport + базовая реализация
│   ├── compressor.go       # прозрачное сжатие LZ4
│   ├── encrypted.go        # AES-256-GCM (ключи из scrypt)
│   ├── yandex/             # Yandex Docs
│   ├── oneme/              # MAX Messenger (WebRTC)
│   └── cupsonline/         # Cups.online (Centrifugo)
├── tunnel/
│   ├── tunnel.go           # пользовательский стек gVisor, proxy/raw режимы
│   ├── endpoint.go         # виртуальный NIC
│   └── rawsocket_linux.go  # raw-режим (Linux, root)
├── socks5/                 # SOCKS5-сервер
├── network/                # контрольные суммы, разбор пакетов
├── utils/                  # логирование, SafeGo
├── contrib/systemd/        # unit-файлы автозапуска
├── build_linux.sh          # кроссплатформенная сборка
├── install-linux.sh        # установка на любой дистрибутив
├── Dockerfile              # один образ, две роли
└── docker-compose.yml      # профили client / exit-node
```

---

## 🔐 Безопасность и приватность

- **Шифрование транспорта опционально, но рекомендуется.** Без `--encryption-key-file` оператор канала
  (Yandex / Cups) может читать туннелируемый трафик. Ключи выводятся через `scrypt`,
  на каждое направление — отдельный ключ (HMAC), на пакет — случайный nonce и ограниченное анти-replay окно.
- **SOCKS5-сервер не имеет авторизации** — держите его на localhost (`:1080`).
- **Экспериментальные транспорты** (`cupsonline`, `oneme`) лучше использовать со включённым шифрованием.

---

## 🗺️ Планы (Roadmap)

- [x] Linux-only форк, 4 статических бинаря, CI-релизы
- [ ] UDP / DNS через туннель
- [ ] IPv6 в пользовательском стеке
- [ ] Встроенная авторизация SOCKS5 / ACL
- [ ] Статистика в Prometheus/JSON
- [ ] Новые транспорты — легко через интерфейс `Transport`

---

## 🤝 Участие в разработке

1. Сделайте форк репозитория
2. Реализуйте **Transport** (`transport/transport.go`, 6 методов) или исправьте баг
3. Зарегистрируйте его в `switch`-блоке в `main.go`
4. Откройте pull request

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

## 📄 Лицензия

Проект распространяется под **GNU General Public License v3.0 or later** — полный текст в [LICENSE](LICENSE).
Третьесторонние лицензии — в [NOTICE](NOTICE).

**OpenFlux · Linux** — Linux-ориентированный форк проекта **OpenFlux**. Все кредиты, код и комментарии
принадлежат оригинальным авторам — им отдельное спасибо. 🫡