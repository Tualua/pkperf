%global kernel_version %{version}

# Хост у нас точно знает что делает — отключим автоматическую проверку
# зависимостей перловых скриптов perf, иначе rpmbuild ругается на Perl/python
# bindings которые мы не используем.
%global __requires_exclude ^perl\\(.*\\)|^python\\(.*\\)$

# OL7 brp-python-bytecompile по умолчанию зовёт /usr/bin/python = Python 2.7,
# которая давится f-strings в скриптах perf 6.1. Перенаправляем на python3.6
# (он уже стоит — python3-devel в BuildRequires).
%global __brp_python_bytecompile /usr/lib/rpm/brp-python-bytecompile /usr/bin/python3
%global _python_bytecompile_errors_terminate_build 0

Name:           perf
Version:        6.1.54
Release:        1%{?dist}%{?build_id:.%{build_id}}
Summary:        Performance analysis tools for Linux (built from kernel %{kernel_version})

License:        GPLv2
URL:            https://www.kernel.org/
Source0:        linux-%{kernel_version}.tar.xz

BuildRequires:  gcc make flex bison pkgconfig
BuildRequires:  elfutils-devel elfutils-libelf-devel
BuildRequires:  zlib-devel openssl-devel slang-devel
BuildRequires:  libunwind-devel audit-libs-devel numactl-devel
BuildRequires:  perl-ExtUtils-Embed python3-devel
BuildRequires:  binutils-devel xz-devel libzstd-devel
BuildRequires:  libcap-devel pciutils-devel
BuildRequires:  libtraceevent-devel libtracefs-devel
BuildRequires:  devtoolset-11-toolchain devtoolset-11-gcc devtoolset-11-gcc-c++

Requires:       libtraceevent >= 1.5
Requires:       libtracefs >= 1.5

# Защита от случайной установки на хост, где perf уже идёт от штатного
# kernel-tools (RHCK) или kernel-uek-tools (UEK). Обе версии бинаря /usr/bin/perf
# не могут сосуществовать; этот Conflicts заставит yum/rpm явно сказать
# «уберите тот пакет», а не молча перетереть файл.
Conflicts:      kernel-tools
Conflicts:      kernel-uek-tools

%description
perf, собранный из исходников ядра %{kernel_version} с поддержкой libtraceevent
и libtracefs (нужны для 'perf kvm stat report' с разбором tracepoint-полей).

Целевая платформа: Oracle Linux 7 + кастомное ядро 6.1.54.

%prep
%setup -q -n linux-%{kernel_version}

%build
source /opt/rh/devtoolset-11/enable
cd tools/perf
make V=1 %{?_smp_mflags} \
    NO_LIBBPF=1 \
    NO_JVMTI=1 \
    WERROR=0 \
    prefix=%{_prefix} \
    libdir=%{_libdir} \
    perfexecdir=%{_libexecdir}/perf-core

%install
source /opt/rh/devtoolset-11/enable
cd tools/perf
make install \
    NO_LIBBPF=1 \
    NO_JVMTI=1 \
    WERROR=0 \
    prefix=%{_prefix} \
    libdir=%{_libdir} \
    perfexecdir=%{_libexecdir}/perf-core \
    DESTDIR=%{buildroot}

# Удаляем недособранную/отсутствующую документацию, чтобы %files не падал
rm -rf %{buildroot}%{_mandir}

# Тесты в проде не нужны — заодно убирает источник проблем
# с python-bytecompile.
rm -rf %{buildroot}%{_libexecdir}/perf-core/tests

# perf билдит свою копию libtraceevent-плагинов — это полные дубли того,
# что уже даёт пакет libtraceevent. Уносим, чтобы избежать конфликта файлов
# при одновременной установке.
rm -rf %{buildroot}%{_libdir}/traceevent

# Заголовки для написания dlfilter'ов в проде не нужны.
rm -rf %{buildroot}%{_includedir}/perf

%files
%{_bindir}/perf
%{_bindir}/trace
%{_libexecdir}/perf-core/
%{_datadir}/perf-core/
%{_datadir}/doc/perf-tip/
%{_sysconfdir}/bash_completion.d/perf

%changelog
* Mon May 18 2026 dsp <dsp@mvdnet.org> - 6.1.54-1
- perf built from mainline 6.1.54 kernel sources for OL7 host with custom 6.1.54 kernel
- target use case: profiling Windows VM with VFIO GPU passthrough
