# OpenFlux · Linux

[English](README.md) | **Русский**

TCP-туннель с подключаемыми транспортами для Linux. Пакеты передаются через публичные веб-сервисы (Yandex Docs, MAX Messenger, Cups.online), что делает трафик неотличимым от обычной работы приложения в браузере.

> Инструмент создан в исследовательских и образовательных целях. Автор не призывает к обходу блокировок и не несёт ответственности за сценарии использования. Тестируйте только на собственных машинах и сетях.

## Схема работы

```
Браузер/приложение -> SOCKS5 :1080 (клиент) -> Transport (Yandex/MAX/Cups) -> Exit Node -> Интернет
```

Клиент поднимает SOCKS5-прокси на `:1080`, заворачивает TCP-потоки в IP-пакеты userspace-стека (gVisor) и гонит их через выбранный транспорт. Выходная нода на VPS декапсулирует и пересылает пакеты в пункт назначения.

## Требования

- **Любой Linux** (Debian, Ubuntu, Fedora, Arch, Alpine, Raspberry Pi OS и т.д.), ядро 2.6.23+
- Go **1.26.4+** — только для сборки из исходников
- `ca-certificates` — для TLS (устанавливается `apt install ca-certificates` / `dnf install ca-certificates` / `apk add ca-certificates`)
- Готовые бинари не требуют ни glibc/musl, ни пакетного менеджера — они полностью статические

## Транспорты

| Транспорт | Канал передачи | Примечания |
|-----------|----------------|------------|
| `yandex` | Курсорные сообщения Yandex Docs (WebSocket) | **Рекомендуется.** Нужен публичный документ: клиент и нода используют один URL |
| `vyandex` | Новый редактор Volga | |
| `cupsonline` | Комнаты live-coding Cups.online (Centrifugo) | Нода создаёт комнаты и печатает base64-список для клиента. Комнаты публичные — используйте `--encryption-key-file` |
| `oneme` | WebRTC DataChannel MAX Messenger | Экспериментальный. Не используйте основной аккаунт MAX — возможны ограничения |

## Установка

### Вариант 1: готовый бинарь (рекомендуется)

Скачайте `openflux-linux-<arch>` со страницы **Releases** и установите:

```bash
sudo install -m 0755 openflux-linux-amd64 /usr/local/bin/openflux
```

Архитектура: `amd64` — ПК/серверы/VPS, `arm64` — Raspberry Pi 3/4/5 и ARM-VPS.

### Вариант 2: сборка из исходников

```bash
go mod tidy
go build -trimpath -o openflux .
```

Или через скрипт (собирает под хост или все архитектуры сразу):

```bash
./build_linux.sh          # под текущую архитектуру -> dist/
./build_linux.sh --all    # amd64 + arm64 (+ 386/armv7 best-effort)
./build_linux.sh --target arm64
```

Автоустановка под ваш дистрибутив:

```bash
sudo ./install-linux.sh   # автоопределение архитектуры, /usr/local/bin/openflux
```

## Использование

### Клиент (ваш компьютер)

```bash
openflux --client --transport yandex --url "https://docs.yandex.ru/..." --socks5 :1080 --debug
```

Затем укажите в браузере SOCKS5-прокси `localhost:1080`.

### Выходная нода (VPS)

Два режима:

- **proxy** (по умолчанию, рекомендуется) — каждое соединение терминируется локально и переоткрывается `net.Dial`. Без root, без iptables, работает на любом Linux.
- **raw** — пересылка сырых IP-пакетов через raw-сокет. Только Linux, нужен root + правило iptables на дроп RST.

```bash
# proxy-режим (обычный процесс, без привилегий):
openflux --exit-node --url "https://docs.yandex.ru/..." --debug

# raw-режим (root, точечный дроп RST):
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

# Клиент: вставьте base64 в --url
openflux --client --transport cupsonline --url "eyJyb29tcyI6WyI0YTFh...base64..." --socks5 :1080
```

Если не хотите, чтобы Cups.online видел содержимое, добавьте `--encryption-key-file <файл>` на обеих сторонах (AES-256-GCM, общий секрет).

## Автозапуск (systemd)

Скопируйте unit-файлы и настройте окружение:

```bash
sudo mkdir -p /etc/openflux
echo 'DOC_URL="https://docs.yandex.ru/..."' | sudo tee /etc/openflux/client.env
sudo cp contrib/systemd/openflux-client.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now openflux-client
```

Для ноды — аналогично с `openflux-exit.service` и `/etc/openflux/exit.env`.

## Docker

```bash
# клиент (SOCKS5 на 127.0.0.1:1080):
DOC_URL="https://docs.yandex.ru/..." docker compose --profile client up -d --build

# нода (с NET_RAW/NET_ADMIN внутри своего netns):
DOC_URL="https://docs.yandex.ru/..." docker compose --profile exit-node up -d --build
```

## Флаги

| Флаг | По умолчанию | Описание |
|------|--------------|----------|
| `--client` | | Запуск в режиме клиента |
| `--exit-node` | | Запуск в режиме ноды |
| `--socks5` | `:1080` | Адрес SOCKS5-прокси |
| `--url` | `http://#` | URL документа (Yandex) или base64-список комнат (Cups) |
| `--transport` | `yandex` | `yandex`, `vyandex`, `cupsonline`, `oneme` |
| `--mode` | `proxy` | Режим ноды: `proxy` (везде) или `raw` (Linux+root) |
| `--local-ip` | | Egress IP ноды (только raw) |
| `--maxToken`, `--maxUid` | | Авторизация MAX (transport `oneme`) |
| `--encryption-key-file` | | Прозрачное шифрование AES-256-GCM |
| `--debug` | `false` | Подробное логирование |

## Структура

```
├── main.go                 # CLI: клиент / выходная нода
├── transport/
│   ├── transport.go        # интерфейс Transport + базовая реализация
│   ├── compressor.go       # прозрачное сжатие LZ4
│   ├── encrypted.go        # AES-256-GCM шифрование со scrypt-ключом
│   ├── yandex/             # Yandex Docs
│   ├── oneme/              # MAX Messenger (WebRTC)
│   └── cupsonline/         # Cups.online (Centrifugo)
├── tunnel/
│   ├── tunnel.go           # ядро: userspace стек gVisor, proxy/raw режимы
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

## Лицензия

Проект распространяется под **GNU General Public License v3.0 or later**. Полный текст — в [LICENSE](LICENSE).
OpenFlux — форк одноимённого проекта. Третьесторонние лицензии — в [NOTICE](NOTICE).