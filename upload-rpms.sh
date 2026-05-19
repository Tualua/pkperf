#!/bin/bash
set -euo pipefail

# Заливает все *.rpm из указанного каталога в Nexus YUM-репу.
#
# Использование:
#   ./upload-rpms.sh [каталог-с-rpm]   # по умолчанию ./rpms
#
# Переменные окружения (берутся из .env рядом со скриптом):
#   NEXUS_URL        — например https://repo.minecolo.io
#   NEXUS_REPO       — имя репы в Nexus (например playkey)
#   NEXUS_USER       — логин
#   NEXUS_PASSWORD   — пароль
#   NEXUS_PATH       — путь внутри репы (по умолчанию 7/x86_64),
#                      соответствует layout'у Oracle Linux 7 yum.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RPM_DIR="${1:-${SCRIPT_DIR}/rpms}"

# Грузим .env
ENV_FILE="${SCRIPT_DIR}/.env"
if [ -f "$ENV_FILE" ]; then
    set -a
    # shellcheck disable=SC1090
    source "$ENV_FILE"
    set +a
fi

: "${NEXUS_URL:?NEXUS_URL не задан (.env или env)}"
: "${NEXUS_REPO:?NEXUS_REPO не задан}"
: "${NEXUS_USER:?NEXUS_USER не задан}"
: "${NEXUS_PASSWORD:?NEXUS_PASSWORD не задан}"
NEXUS_PATH="${NEXUS_PATH:-7/x86_64}"

if [ ! -d "$RPM_DIR" ]; then
    echo "ERROR: каталог $RPM_DIR не существует" >&2
    exit 1
fi

shopt -s nullglob
RPMS=("$RPM_DIR"/*.rpm)
shopt -u nullglob

if [ ${#RPMS[@]} -eq 0 ]; then
    echo "ERROR: в $RPM_DIR нет ни одного .rpm" >&2
    exit 1
fi

BASE_URL="${NEXUS_URL%/}/repository/${NEXUS_REPO}/${NEXUS_PATH}"

echo "==> Заливаю ${#RPMS[@]} RPM(ов) в ${BASE_URL}"
echo

FAILED=0
SKIPPED=0
UPLOADED=0
for rpm in "${RPMS[@]}"; do
    name="$(basename "$rpm")"
    size="$(du -h "$rpm" | cut -f1)"
    printf '  %-65s (%s) ... ' "$name" "$size"

    # Сначала HEAD — если артефакт уже есть, пропускаем (Nexus 3 с
    # запрещённым redeploy всё равно бы вернул 400).
    head_code=$(curl -sS -o /dev/null -w '%{http_code}' \
        --user "${NEXUS_USER}:${NEXUS_PASSWORD}" \
        --head \
        "${BASE_URL}/${name}" || true)

    if [ "$head_code" = "200" ]; then
        echo "SKIP (уже есть)"
        SKIPPED=$((SKIPPED + 1))
        continue
    fi

    # -sS → тихо, но ошибки в stderr
    # -w '%{http_code}' — печатает код в stdout
    http_code=$(curl -sS -o /tmp/upload-rpm.out -w '%{http_code}' \
        --user "${NEXUS_USER}:${NEXUS_PASSWORD}" \
        --upload-file "$rpm" \
        -H 'Content-Type: application/x-rpm' \
        "${BASE_URL}/${name}" || true)

    case "$http_code" in
        200|201|204)
            echo "OK [$http_code]"
            UPLOADED=$((UPLOADED + 1))
            ;;
        *)
            echo "FAIL [$http_code]"
            echo "    --- ответ сервера ---"
            sed 's/^/    /' /tmp/upload-rpm.out || true
            echo "    ---------------------"
            FAILED=$((FAILED + 1))
            ;;
    esac
done

rm -f /tmp/upload-rpm.out

echo
echo "==> Итого: залито $UPLOADED, пропущено $SKIPPED, ошибок $FAILED."
if [ $FAILED -eq 0 ]; then
    echo
    echo "Подключить репу на целевой машине:"
    echo "  sudo tee /etc/yum.repos.d/playkey.repo <<EOF"
    echo "  [playkey]"
    echo "  name=Playkey internal"
    echo "  baseurl=${NEXUS_URL%/}/repository/${NEXUS_REPO}/${NEXUS_PATH%/x86_64}/\\\$basearch"
    echo "  enabled=1"
    echo "  gpgcheck=0"
    echo "  EOF"
    echo
    echo "  sudo yum install perf libtraceevent libtracefs"
else
    echo "==> $FAILED из ${#RPMS[@]} не залилось." >&2
    exit 1
fi
