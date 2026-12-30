%global _hardened_build 1

Name:           phantom-display
Version:        1.4.0
Release:        1%{?dist}
Summary:        Sunshine streaming add-on: headless virtual monitor for KDE Plasma

License:        MIT
URL:            https://github.com/nehrvim/phantom-display
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz

BuildRequires:  bash
BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf-pkg-config
BuildRequires:  wayland-devel

Requires:       bash
Requires:       coreutils
Requires:       grep
Requires:       libkscreen
Requires:       procps-ng
Requires:       python3
Requires:       sed
Requires:       systemd
Requires:       util-linux

Recommends:     kwin
Suggests:       Sunshine

%description
An add-on for Sunshine game streaming on KDE Plasma 6 (Wayland). It creates a
headless virtual monitor through the KDE screencast protocol and switches KWin
between the virtual output and the configured physical connector(s), so
Moonlight clients can stream even when no physical monitor is connected.

%prep
%autosetup

%build
%set_build_flags
%make_build

%check
%make_build check

%install
%make_install \
    PREFIX=%{_prefix} \
    SYSCONFDIR=%{_sysconfdir} \
    DATADIR=%{_datadir}

%files
%{_bindir}/%{name}
%{_bindir}/%{name}-headless
%config(noreplace) %{_sysconfdir}/%{name}.conf
%{_datadir}/applications/%{name}.kwin.desktop
%{_datadir}/%{name}/zkde-screencast-unstable-v1.xml
%license %{_datadir}/licenses/%{name}/LICENSE
%doc %{_datadir}/doc/%{name}/README.md
%doc %{_datadir}/doc/%{name}/sunshine-wayland.override.conf

%changelog
* Wed Dec 30 2026 Tibor Bukovics <tiborbukovics@users.noreply.github.com> - 1.4.0-1
- Initial Fedora package
