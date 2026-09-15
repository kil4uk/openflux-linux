#!/bin/bash
# OpenFlux — универсальная сборка под Linux (без привязки к дистрибутиву).
#
# Почему это работает на любом дистрибутиве:
#   CGO_ENABLED=0  -> полностью статический бинарь, нет зависимости от glibc/musl
#   -trimpath -ldflags="-s -w" -> воспроизводимая сборка
#   proxy-режим exit-ноды по умолчанию -> не нужны root, iptables, raw-сокеты
#
# Использование:
#   ./build_linux.sh                 # сборка под текущую архитектуру в ./dist/
#   ./build_linux.sh --all           # + кросс-сборка amd64 + arm64 (+386/arm по возможности)
#   ./build_linux.sh --target arm64  # только конкретная архитектура
#
# Готовые бинари: ./dist/openflux-linux-<arch> — можно копировать на любое
# Linux-устройство (Ubuntu, Debian, Fedora, Arch, Alpine, Raspberry Pi OS и т.д.)
# Требуется только: ядро Linux 2.6.23+ и ca-certificates для TLS.
set -e

cd "$(dirname "$0")"

APP="openflux"
OUTDIR="dist"
VERSION="$(git rev-parse --short HEAD 2>/dev/null || echo dev)"
LDFLAGS="-s -w -X main.version=${VERSION}"

build_one() {
    local arch="$1"       # amd64, arm64, 386, arm
    local goarm="${2:-}"  # 6, 7 для arm
    local out="${OUTDIR}/${APP}-linux-${arch}${goarm:+v${goarm}}"

    echo "==> linux/${arch}${goarm:+/v${goarm}} -> ${out}"
    env CGO_ENABLED=0 GOOS=linux GOARCH="${arch}" ${goarm:+GOARM=${goarm}} \
        go build -trimpath -ldflags="${LDFLAGS}" -o "${out}" .
    echo "    OK: $(du -h "${out}" | cut -f1)"
}

mkdir -p "${OUTDIR}"

MODE="host"
TARGET=""

for arg in "$@"; do
    case "$arg" in
        --all) MODE="all" ;;
        --target) MODE="single-next" ;;
        amd64|arm64|386|arm) TARGET="$arg"; MODE="single" ;;
        *) if [ "$MODE" = "single-next" ]; then TARGET="$arg"; MODE="single"; fi ;;
    esac
done

if [ "$MODE" = "single" ] && [ -n "$TARGET" ]; then
    case "$TARGET" in
        arm) build_one arm 7 ;;
        *) build_one "$TARGET" ;;
    esac
    echo "Done: ${OUTDIR}/${APP}-linux-${TARGET}*"
    exit 0
fi

if [ "$MODE" = "all" ]; then
    # Основные: покрывают ~99% устройств (ПК, серверы, VPS, Raspberry Pi 3/4/5, Orange Pi)
    build_one amd64
    build_one arm64
    # Опциональные 32-битные (gVisor/pion могут не собраться — не фатально)
    set +e
    build_one 386 || echo "    SKIP 386: не поддерживается зависимостями (нормально)"
    build_one arm 7 || echo "    SKIP armv7: не поддерживается зависимостями (нормально)"
    set -e
    echo ""
    echo "Done. Файлы в ${OUTDIR}/ — разложите по устройствам:"
    ls -lh "${OUTDIR}/"
    exit 0
fi

# По умолчанию: сборка под хост-архитектуру
HOST_ARCH="$(go env GOARCH)"
echo "Host arch: ${HOST_ARCH}"
case "$HOST_ARCH" in
    amd64|arm64) build_one "$HOST_ARCH" ;;
    *) echo "Хост ${HOST_ARCH} необычный, собираю amd64+arm64..."; build_one amd64; build_one arm64 ;;
esac
echo "Done: ${OUTDIR}/"
ls -lh "${OUTDIR}/"
