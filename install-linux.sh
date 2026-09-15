#!/bin/bash
# OpenFlux — установка на любой Linux (без привязки к дистрибутиву).
#
# Бинарь полностью статический (CGO_ENABLED=0): не нужны glibc/musl,
# пакетный менеджер и конкретный дистрибутив. Достаточно ядра Linux
# и ca-certificates для TLS (Yandex/MAX/Cups ходят по https/wss).
#
# Использование:
#   sudo ./install-linux.sh                        # автоопределение архитектуры
#   sudo ./install-linux.sh --bin dist/openflux-linux-arm64
#   sudo ./install-linux.sh --prefix /opt/openflux # другой префикс
#
# После установки:
#   openflux --client --url "DOC_URL" --socks5 :1080
#   openflux --exit-node --url "DOC_URL"
set -e

PREFIX="/usr/local"
BIN_SRC=""

while [ $# -gt 0 ]; do
    case "$1" in
        --bin) BIN_SRC="$2"; shift 2 ;;
        --prefix) PREFIX="$2"; shift 2 ;;
        -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
        *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    echo "Запустите под root: sudo $0" >&2
    exit 1
fi

# Автоопределение архитектуры
if [ -z "$BIN_SRC" ]; then
    ARCH="$(uname -m)"
    case "$ARCH" in
        x86_64|amd64)   BIN_SRC="dist/openflux-linux-amd64" ;;
        aarch64|arm64)  BIN_SRC="dist/openflux-linux-arm64" ;;
        armv7l)         BIN_SRC="dist/openflux-linux-armv7" ;;
        i386|i686)      BIN_SRC="dist/openflux-linux-386" ;;
        *) echo "Неизвестная архитектура: $ARCH. Укажите бинарь вручную: $0 --bin <файл>" >&2; exit 1 ;;
    esac
fi

if [ ! -f "$BIN_SRC" ]; then
    echo "Бинарь не найден: $BIN_SRC" >&2
    echo "Сначала соберите: ./build_linux.sh --all" >&2
    exit 1
fi

# Проверка ELF (защита от копирования бинаря под другую архитектуру)
MAGIC="$(head -c 4 "$BIN_SRC" | od -An -tx1 | tr -d ' \n')"
if [ "$MAGIC" != "7f454c46" ]; then
    echo "Файл $BIN_SRC не похож на Linux ELF-бинарь" >&2
    exit 1
fi

install -m 0755 "$BIN_SRC" "$PREFIX/bin/openflux"
echo "Установлено: $PREFIX/bin/openflux ($(du -h "$PREFIX/bin/openflux" | cut -f1))"

# Проверка CA-сертификатов (нужны для TLS транспортов)
if [ -f /etc/ssl/certs/ca-certificates.crt ] || [ -f /etc/pki/tls/certs/ca-bundle.crt ] || [ -f /etc/ssl/cert.pem ]; then
    echo "CA-сертификаты: OK"
else
    echo "ВНИМАНИЕ: CA-сертификаты не найдены. Установите их под ваш дистрибутив:"
    echo "  Debian/Ubuntu: apt install ca-certificates"
    echo "  Fedora/RHEL:   dnf install ca-certificates"
    echo "  Arch:          pacman -S ca-certificates"
    echo "  Alpine:        apk add ca-certificates"
fi

echo ""
"$PREFIX/bin/openflux" --help 2>&1 | head -5 || true
echo ""
echo "Готово. Примеры:"
echo "  openflux --client --url \"DOC_URL\" --socks5 :1080 --debug"
echo "  openflux --exit-node --transport cupsonline --debug"
echo "Автозапуск: см. contrib/systemd/ (systemd) или запускайте через nohup/tmux."
