Name:           libtraceevent
Version:        1.7.2
Release:        1%{?dist}%{?build_id:.%{build_id}}
Summary:        Library for parsing ftrace event format files

License:        LGPLv2+ and GPLv2+
URL:            https://git.kernel.org/pub/scm/libs/libtrace/libtraceevent.git
Source0:        libtraceevent-%{version}.tar.gz

BuildRequires:  gcc make pkgconfig
BuildRequires:  asciidoc xmlto

%description
libtraceevent — библиотека парсинга бинарного формата событий ftrace и perf.
Нужна perf'у для расшифровки полей tracepoint'ов (kvm_exit.exit_reason и т.п.).

%package devel
Summary:        Development files for %{name}
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Заголовки и pkg-config для разработки с libtraceevent.

%prep
%setup -q -n libtraceevent-%{version}

%build
make %{?_smp_mflags} \
    prefix=%{_prefix} \
    libdir=%{_libdir}

%install
make install \
    prefix=%{_prefix} \
    libdir=%{_libdir} \
    DESTDIR=%{buildroot}
make install_plugins \
    prefix=%{_prefix} \
    libdir=%{_libdir} \
    DESTDIR=%{buildroot} || :

%post -p /sbin/ldconfig
%postun -p /sbin/ldconfig

%files
%{_libdir}/libtraceevent.so.*
%dir %{_libdir}/traceevent
%dir %{_libdir}/traceevent/plugins
%{_libdir}/traceevent/plugins/*.so

%files devel
%{_includedir}/traceevent/
%{_libdir}/libtraceevent.so
%{_libdir}/libtraceevent.a
%{_libdir}/pkgconfig/libtraceevent.pc

%changelog
* Mon May 18 2026 dsp <dsp@mvdnet.org> - 1.7.2-1
- initial build for OL7 + custom 6.1.54 kernel host (VFIO GPU passthrough)
