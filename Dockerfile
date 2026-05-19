FROM oraclelinux:7

ARG KERNEL_VERSION=6.1.54
ARG LIBTRACEEVENT_VERSION=1.7.2
ARG LIBTRACEFS_VERSION=1.7.0

# Базовые репы: EPEL + SCL (для devtoolset-11)
RUN yum -y install \
        oracle-epel-release-el7 \
        oracle-softwarecollection-release-el7 \
 && yum-config-manager --enable ol7_optional_latest ol7_developer_EPEL ol7_software_collections \
 && yum -y update \
 && yum -y groupinstall "Development Tools" \
 && yum -y install \
        devtoolset-11-toolchain \
        devtoolset-11-runtime \
        devtoolset-11-gcc \
        devtoolset-11-gcc-c++ \
        devtoolset-11-binutils \
        wget xz tar make git \
        rpm-build rpmdevtools \
        flex bison \
        pkgconfig \
        asciidoc xmlto \
        elfutils-devel elfutils-libelf-devel \
        zlib-devel \
        openssl-devel \
        slang-devel \
        libunwind-devel \
        audit-libs-devel \
        numactl-devel \
        perl-ExtUtils-Embed \
        python3-devel \
        binutils-devel \
        xz-devel \
        libzstd-devel \
        libcap-devel \
        pciutils-devel \
        java-1.8.0-openjdk-devel \
 && yum clean all \
 && test -f /opt/rh/devtoolset-11/enable

# rpmbuild дерево
RUN rpmdev-setuptree

WORKDIR /build

# ----- Сборка libtraceevent RPM -----
COPY rpm/libtraceevent.spec /root/rpmbuild/SPECS/
RUN source /opt/rh/devtoolset-11/enable \
 && BUILD_ID=$(date +%Y%m%d.%H%M%S) \
 && git clone --depth 1 --branch libtraceevent-${LIBTRACEEVENT_VERSION} \
        https://git.kernel.org/pub/scm/libs/libtrace/libtraceevent.git \
        libtraceevent-${LIBTRACEEVENT_VERSION} \
 && tar czf /root/rpmbuild/SOURCES/libtraceevent-${LIBTRACEEVENT_VERSION}.tar.gz \
        libtraceevent-${LIBTRACEEVENT_VERSION} \
 && rpmbuild -bb --define "build_id ${BUILD_ID}" /root/rpmbuild/SPECS/libtraceevent.spec \
 && rpm -ivh /root/rpmbuild/RPMS/x86_64/libtraceevent-${LIBTRACEEVENT_VERSION}-*.rpm \
             /root/rpmbuild/RPMS/x86_64/libtraceevent-devel-${LIBTRACEEVENT_VERSION}-*.rpm \
 && ldconfig

# ----- Сборка libtracefs RPM -----
COPY rpm/libtracefs.spec /root/rpmbuild/SPECS/
RUN source /opt/rh/devtoolset-11/enable \
 && BUILD_ID=$(date +%Y%m%d.%H%M%S) \
 && git clone --depth 1 --branch libtracefs-${LIBTRACEFS_VERSION} \
        https://git.kernel.org/pub/scm/libs/libtrace/libtracefs.git \
        libtracefs-${LIBTRACEFS_VERSION} \
 && tar czf /root/rpmbuild/SOURCES/libtracefs-${LIBTRACEFS_VERSION}.tar.gz \
        libtracefs-${LIBTRACEFS_VERSION} \
 && rpmbuild -bb --define "build_id ${BUILD_ID}" /root/rpmbuild/SPECS/libtracefs.spec \
 && rpm -ivh /root/rpmbuild/RPMS/x86_64/libtracefs-${LIBTRACEFS_VERSION}-*.rpm \
             /root/rpmbuild/RPMS/x86_64/libtracefs-devel-${LIBTRACEFS_VERSION}-*.rpm \
 && ldconfig

# ----- Готовим исходники ядра -----
RUN KERNEL_MAJOR="v$(echo ${KERNEL_VERSION} | cut -d. -f1).x" \
 && wget -q https://cdn.kernel.org/pub/linux/kernel/${KERNEL_MAJOR}/linux-${KERNEL_VERSION}.tar.xz \
        -O /root/rpmbuild/SOURCES/linux-${KERNEL_VERSION}.tar.xz

# perf.spec специально НЕ COPY-им сюда — будем брать с хоста через bind-mount /specs,
# чтобы итерации по spec'у не требовали docker build.
COPY rpm/perf.spec /root/rpmbuild/SPECS/perf.spec.default
COPY build-perf.sh /usr/local/bin/build-perf.sh
RUN chmod +x /usr/local/bin/build-perf.sh

VOLUME /output

ENV KERNEL_VERSION=${KERNEL_VERSION}

ENTRYPOINT ["/usr/local/bin/build-perf.sh"]
