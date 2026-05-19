Name:           libtracefs
Version:        1.7.0
Release:        1%{?dist}%{?build_id:.%{build_id}}
Summary:        Library for accessing the Linux tracefs filesystem

License:        LGPLv2+ and GPLv2+
URL:            https://git.kernel.org/pub/scm/libs/libtrace/libtracefs.git
Source0:        libtracefs-%{version}.tar.gz

BuildRequires:  gcc make pkgconfig
BuildRequires:  asciidoc xmlto
BuildRequires:  libtraceevent-devel >= 1.5

%description
libtracefs — высокоуровневый API для работы с /sys/kernel/tracing.
Используется perf'ом для трейсинговых сценариев.

%package devel
Summary:        Development files for %{name}
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       libtraceevent-devel

%description devel
Заголовки и pkg-config для разработки с libtracefs.

%prep
%setup -q -n libtracefs-%{version}

%build
make %{?_smp_mflags} \
    prefix=%{_prefix} \
    libdir=%{_libdir}

%install
make install \
    prefix=%{_prefix} \
    libdir=%{_libdir} \
    DESTDIR=%{buildroot}

%post -p /sbin/ldconfig
%postun -p /sbin/ldconfig

%files
%{_libdir}/libtracefs.so.*

%files devel
%{_includedir}/tracefs/
%{_libdir}/libtracefs.so
%{_libdir}/libtracefs.a
%{_libdir}/pkgconfig/libtracefs.pc

%changelog
* Mon May 18 2026 dsp <dsp@mvdnet.org> - 1.7.0-1
- initial build for OL7 + custom 6.1.54 kernel host (VFIO GPU passthrough)
