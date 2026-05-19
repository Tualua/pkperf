#!/bin/bash
set -euo pipefail

OUTPUT_DIR=/output

if [ ! -d "$OUTPUT_DIR" ]; then
    echo "ERROR: $OUTPUT_DIR не примонтирован." >&2
    echo "Запускайте так:" >&2
    echo "  docker run --rm -v \$PWD:/output perf-builder" >&2
    exit 1
fi

# Подсунуть нужный кернел-тарбол, если KERNEL_VERSION отличается от того,
# что запечён в образ.
KERNEL_TARBALL="/root/rpmbuild/SOURCES/linux-${KERNEL_VERSION}.tar.xz"
if [ ! -f "$KERNEL_TARBALL" ]; then
    echo "==> Версия ${KERNEL_VERSION} не запечена в образ, скачиваю..."
    KERNEL_MAJOR="v$(echo "${KERNEL_VERSION}" | cut -d. -f1).x"
    wget -q "https://cdn.kernel.org/pub/linux/kernel/${KERNEL_MAJOR}/linux-${KERNEL_VERSION}.tar.xz" \
        -O "$KERNEL_TARBALL"
fi

# Берём spec либо с примонтированного /specs (для итераций),
# либо запечённый в образ дефолтный.
if [ -f /specs/perf.spec ]; then
    echo "==> Использую /specs/perf.spec с хоста"
    cp /specs/perf.spec /root/rpmbuild/SPECS/perf.spec
else
    echo "==> Использую запечённый в образ perf.spec"
    cp /root/rpmbuild/SPECS/perf.spec.default /root/rpmbuild/SPECS/perf.spec
fi

# Версия в spec файле должна соответствовать KERNEL_VERSION
sed -i "s/^Version:.*/Version:        ${KERNEL_VERSION}/" \
    /root/rpmbuild/SPECS/perf.spec

# shellcheck disable=SC1091
source /opt/rh/devtoolset-11/enable

BUILD_ID="${BUILD_ID:-$(date +%Y%m%d.%H%M%S)}"

echo "==> Собираю perf RPM для ядра ${KERNEL_VERSION} (build_id=${BUILD_ID}, $(nproc) jobs)..."
rpmbuild -bb \
    --define "_smp_mflags -j$(nproc)" \
    --define "build_id ${BUILD_ID}" \
    /root/rpmbuild/SPECS/perf.spec

echo "==> Копирую RPM'ы в ${OUTPUT_DIR}/"
# Свежесобранный perf RPM
cp -f /root/rpmbuild/RPMS/x86_64/perf-${KERNEL_VERSION}-*.rpm "${OUTPUT_DIR}/"
# Библиотеки (запечены в образ)
cp -f /root/rpmbuild/RPMS/x86_64/libtraceevent-*.rpm "${OUTPUT_DIR}/"
cp -f /root/rpmbuild/RPMS/x86_64/libtracefs-*.rpm "${OUTPUT_DIR}/"

# Возвращаем владельца файлов
if [ -n "${HOST_UID:-}" ] && [ -n "${HOST_GID:-}" ]; then
    chown "${HOST_UID}:${HOST_GID}" "${OUTPUT_DIR}"/*.rpm
fi

echo "==> Готово:"
ls -lh "${OUTPUT_DIR}"/*.rpm

cat <<EOF

Раскатать на целевой машине:

    sudo rpm -ivh libtraceevent-*.rpm libtracefs-*.rpm perf-*.rpm

Удалить:

    sudo rpm -e perf libtracefs libtraceevent

Проверить:

    perf --version
    perf list | grep ^kvm:
EOF
