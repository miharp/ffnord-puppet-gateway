# Changelog

All notable changes to this project will be documented in this file.

## [1.0.0] - unreleased

Rewrite for OpenVox/Puppet 8 and Debian 12. The module follows the
[OpenVox module guide](https://docs.openvoxproject.org/openvox/latest/bgtm.html):
a single parameterised main class, private `install`/`config`/service
classes marked with `assert_private()`, typed parameters, OS specific
defaults in module Hiera data, `contain` and class based ordering,
puppet-strings documentation and rspec-puppet tests.

### Breaking changes

* Requires OpenVox/Puppet >= 8 and Debian 12. Dependencies are
  `puppetlabs-stdlib`, `puppetlabs-concat`, `puppetlabs-vcsrepo` and
  `puppetlabs-cron_core`; `puppetlabs-apt`, `saz-sudo` and
  `torrancew-account` are no longer needed.
* `ffnord::params` is replaced by parameters of the main class `ffnord`.
* `ffnord::mesh` uses the mesh code as title, `mesh_peerings` is a hash and
  `fastd_secret` is the key itself; `ffnord::fastd` is now
  `ffnord::fastd::instance`.
* `ffnord::icvpn::setup` → class `ffnord::icvpn`;
  `ffnord::vpn::provider::*` → class `ffnord::vpn`;
  `ffnord::uplink::ip` → class `ffnord::uplink`.
* bird 1 and bird6 are replaced by bird 2 with one configuration;
  generated files live in `/etc/bird/ffnord.d`.
* The maintenance state moved to `/var/lib/ffnord/maintenance` and is
  exposed as the `ffnord_maintenance` fact.
* The parser functions `ip_address`, `ip_prefix`, `ip_prefixlen` and
  `ip_netmask` are replaced by `ffnord::cidr`.
* The Sphinx documentation in `docs/` was replaced by README.md and the
  generated REFERENCE.md.

### Changed

* Configuration files that receive per mesh entries (`dhcpd.conf`,
  `radvd.conf`, `ntp.conf`, the bind9 access lists, `/etc/ffnord`) are
  assembled with `concat` instead of `file_line` and `sed`.
* Monitoring checks and etckeeper ignores are virtual resources realized by
  the monitoring/etckeeper classes instead of `defined()` checks.
* Services run as systemd instances: `fastd@<instance>`, `tinc@icvpn`,
  `openvpn@anonvpn`, `alfred@<mesh>`, `batadv-vis@<mesh>`.
* The helper scripts use `batctl meshif` (the batman-adv sysfs interface
  was removed from the kernel), `systemctl` and `netfilter-persistent`.
* `/etc/default/isc-dhcp-server` is managed so that only the IPv4 server
  runs, on the mesh bridges; Debian would otherwise also start a DHCPv6
  server that fails without a `subnet6`.
* icvpn-scripts is pinned to a Python 3 revision (2023-08-10); the old
  pin needed Python 2.
* Packages come from Debian main: fastd, batctl, alfred and tinc no longer
  need third party repositories or a source build.

### Added

* `ffnord::meshes` to declare meshes from Hiera.
* `ffnord::kernel_modules_manage` to skip loading kernel modules, e.g. in
  containers.
* Beaker acceptance tests (`spec/acceptance`) that apply a gateway with one
  mesh to a Debian 12 container; CI runs them via `gha-puppet/beaker.yml`.
* `ffnord::vpn` provider `generic` with `config_source`/`config_name`.
* Data types `Ffnord::Mesh_code`, `Ffnord::Interface`, `Ffnord::As`,
  `Ffnord::Peering`, `Ffnord::Dhcp_range`, `Ffnord::Port_range`,
  `Ffnord::Secret`, `Ffnord::Firewall::Chain`, `Ffnord::Firewall::Proto`.
* `check-services` is installed by the module.

## [0.1.0]

Puppet 3 module for Debian 7 and 8.
