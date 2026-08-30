# ffnord - Puppet module for Freifunk gateways

[![CI](https://github.com/ffnord/ffnord-puppet-gateway/actions/workflows/ci.yml/badge.svg)](https://github.com/ffnord/ffnord-puppet-gateway/actions/workflows/ci.yml)
[![License](https://img.shields.io/github/license/ffnord/ffnord-puppet-gateway.svg)](LICENSE)

This module turns a Debian host into a gateway for one or more Freifunk
communities in the FFNord family (Kiel, Lübeck, ...). For every mesh it sets
up a bridge, a [batman-adv](https://www.open-mesh.org/projects/batman-adv)
interface, a [fastd](https://fastd.readthedocs.io/) instance for the nodes,
DHCP, DNS, NTP and router advertisements, and BGP peerings with the other
gateways of the community. Optional features connect the gateway to the
[Inter City VPN](https://github.com/freifunk/icvpn), route the mesh traffic
through an anonymising VPN or a GRE uplink, and add monitoring agents.

Version 1.0.0 is a rewrite for OpenVox 8 and Debian 12; see
[Upgrading from 0.x](#upgrading-from-0x) if you are coming from the
Puppet 3 era module.

## Table of contents

* [Setup](#setup)
* [Usage](#usage)
  * [A gateway for one community](#a-gateway-for-one-community)
  * [Inter City VPN](#inter-city-vpn)
  * [Uplink: anonymising VPN or GRE tunnels](#uplink-anonymising-vpn-or-gre-tunnels)
  * [Zones and static leases from git](#zones-and-static-leases-from-git)
  * [Monitoring and extras](#monitoring-and-extras)
* [Operating a gateway](#operating-a-gateway)
* [Reference](#reference)
* [Upgrading from 0.x](#upgrading-from-0x)
* [Development](#development)

## Setup

Requirements:

* Debian 12 (bookworm) with the stock kernel (batman-adv is built in).
* OpenVox or Puppet 8 with the dependencies listed in
  [metadata.json](metadata.json): `puppetlabs-stdlib`, `puppetlabs-concat`,
  `puppetlabs-vcsrepo` and `puppetlabs-cron_core`.
* The host name must be fully qualified (`hostname -f`).

The module manages `/etc/network/interfaces.d`, `/etc/iptables.d` and the
configuration of bird 2, bind9, isc-dhcp-server, radvd, ntpsec and fastd.
It does not manage the WAN interfaces of the host.

## Usage

### A gateway for one community

The main class carries the settings of the host; meshes are declared with
`ffnord::mesh`, most conveniently through the `meshes` parameter from Hiera:

```yaml
ffnord::router_id: 10.35.0.1
ffnord::icvpn_as: 65035
ffnord::wan_devices:
  - eth0
ffnord::meshes:
  ffgc:
    mesh_name: Freifunk Gotham City
    mesh_as: 65035
    mesh_mac: 'de:ad:be:ef:de:ad'
    vpn_mac: 'de:ad:be:ff:de:ad'
    range_ipv4: 10.35.0.0/16
    mesh_ipv4: 10.35.0.1/19
    mesh_ipv6: 'fd35:f308:a922::ff00/64'
    mesh_peerings:
      gc-gw1:
        ipv4: 10.35.5.1
        ipv6: 'fd35:f308:a922::ff01'
    fastd_peers_git: https://git.example.net/ffgc/peers.git
    fastd_secret: ENC[PKCS7,...]   # hiera-eyaml, 64 hex characters from `fastd --generate-key`
    fastd_port: 11280
    dhcp_ranges:
      - 10.35.0.2 10.35.0.254
    dns_servers:
      - 10.35.5.1
```

```puppet
include ffnord
```

The same in Puppet code, with the mesh declared directly:

```puppet
class { 'ffnord':
  router_id   => '10.35.0.1',
  icvpn_as    => 65035,
  wan_devices => ['eth0'],
}

ffnord::mesh { 'ffgc':
  mesh_name       => 'Freifunk Gotham City',
  mesh_as         => 65035,
  mesh_mac        => 'de:ad:be:ef:de:ad',
  vpn_mac         => 'de:ad:be:ff:de:ad',
  range_ipv4      => '10.35.0.0/16',
  mesh_ipv4       => '10.35.0.1/19',
  mesh_ipv6       => 'fd35:f308:a922::ff00/64',
  fastd_peers_git => 'https://git.example.net/ffgc/peers.git',
  fastd_secret    => Sensitive('...'),
  fastd_port      => 11280,
  dhcp_ranges     => ['10.35.0.2 10.35.0.254'],
}
```

What this creates for mesh `ffgc`:

| Component | Managed as |
|-----------|------------|
| Bridge `br-ffgc` with the gateway addresses, routed via kernel table 42 | `/etc/network/interfaces.d/ffgc-bridge` |
| batman-adv interface `bat-ffgc`, MAC pinned by `dummy-ffgc` | `/etc/network/interfaces.d/ffgc-batman` |
| fastd instance `ffgc-mvpn`, peers pulled from git every 5 minutes | `/etc/fastd/ffgc-mvpn`, `fastd@ffgc-mvpn.service` |
| DHCP pool | `/etc/dhcp/ffnord.d/br-ffgc.conf` |
| Router advertisements with the RDNSS of the gateway | `/etc/radvd.conf` |
| bind9 listening on the mesh addresses, answering the mesh networks | `/etc/bind/named.conf.ffnord-acls` |
| ntpsec answering the mesh networks | `/etc/ntpsec/ntp.conf` |
| bird tables `mesh_ffgc4`/`mesh_ffgc6` and iBGP sessions to `mesh_peerings` | `/etc/bird/ffnord.d/10-mesh-ffgc.conf` |
| Firewall zone `mesh` for the bridge, `bat` for the batman interface, fastd port on `wan` | `/etc/iptables.d/` |

A second fastd instance for the same mesh (for example on another port
during a migration) is an `ffnord::fastd::instance`.

### Inter City VPN

```puppet
class { 'ffnord::icvpn':
  tinc_name        => 'gothamcity1',
  tinc_private_key => Sensitive(lookup('icvpn::private_key')),
  ipv4_address     => '10.207.0.1',
  ipv6_address     => 'fec0::a:cf:0:35',
  exclude_peerings => ['gothamcity'],
}
```

This checks out the [icvpn](https://github.com/freifunk/icvpn) repository
for tinc, and generates the BGP sessions to all other communities from
[icvpn-meta](https://github.com/freifunk/icvpn-meta) with `update-meta`,
which also runs hourly from cron. The forward zones of all communities are
added to bind9 by the same script, whether or not `ffnord::icvpn` is used.

### Uplink: anonymising VPN or GRE tunnels

Mesh traffic leaves the host either through an OpenVPN provider
(`ffnord::vpn`) or through GRE tunnels with a BGP default route
(`ffnord::uplink`). The two are mutually exclusive.

```puppet
class { 'ffnord::vpn':
  provider => 'hideio',           # hideio, pia or generic
  server   => 'nl-7.hide.io',
  port     => 3478,
  user     => 'wayne',
  password => Sensitive('brucessecretpw'),
}
```

```puppet
class { 'ffnord::uplink':
  nat_network    => '198.51.100.8/29',
  tunnel_network => '192.0.2.0/24',
  tunnels        => {
    'hamburg1' => {
      local_public_ip  => '203.0.113.5',
      remote_public_ip => '203.0.113.99',
      local_ipv4       => '192.0.2.2/30',
      remote_ip        => '192.0.2.1',
      remote_as        => 65001,
    },
  },
}
```

Both install `check-gateway`, which pings `ffnord::gw_control_ips` every
minute and switches the batman gateway mode, DHCP and router
advertisements off while the uplink is down.

### Zones and static leases from git

```puppet
ffnord::named::zone { 'ffgc':
  zone_git     => 'https://git.example.net/ffgc/dns.git',   # must contain ffgc.conf
  exclude_meta => 'gothamcity',                             # skip the icvpn-meta forwarder
}

ffnord::dhcpd::static { 'ffgc':
  static_git => 'https://git.example.net/ffgc/dhcp-static.git',  # must contain static.conf
}
```

Both repositories are pulled every 30 minutes; a git `post-merge` hook
reloads the service when they change. Paths inside the files must be
absolute (`/etc/bind/zones/ffgc/...`, `/etc/dhcp/statics/ffgc/...`).

### Monitoring and extras

```puppet
class { 'ffnord::monitor::nrpe':   allowed_hosts  => ['10.35.31.1'] }
class { 'ffnord::monitor::zabbix': server         => '10.35.31.1' }
class { 'ffnord::monitor::munin':  allowed_server => '10.35.31.1' }

class { 'ffnord::alfred': master => true }   # A.L.F.R.E.D. + batadv-vis per mesh
class { 'ffnord::nullmailer':
  adminaddr     => 'noc@example.net',
  defaultdomain => 'example.net',
  remotes       => ['mx.example.net smtp --port=587 --starttls'],
}
include ffnord::etckeeper
include ffnord::mosh
include ffnord::rsyslog
```

The NRPE and Zabbix checks for fastd, dhcpd, bind9, radvd, bird, tinc and
OpenVPN are declared by the respective classes and only materialise when
the monitoring class is declared.

## Operating a gateway

**Firewall.** Rules are shell snippets in `/etc/iptables.d`. They are not
applied by Puppet; run `build-firewall` after a Puppet run to load and
persist them. Local block lists go into `/etc/iptables.d/200-block-ranges`,
which Puppet creates once and never overwrites.

**Maintenance mode.** `maintenance on` switches the batman gateway mode
off and stops DHCP and router advertisements, so clients move to another
gateway after their lease expires; `maintenance off` reverts,
`maintenance status` shows the state. The state lives in
`/var/lib/ffnord/maintenance` and survives Puppet runs: while it is set,
Puppet keeps isc-dhcp-server and radvd stopped (via the
`ffnord_maintenance` fact). `ffnord::maintenance => true` starts a fresh
host in maintenance mode.

**Status.** `check-services` prints the gateway mode of every mesh and the
state of all services. `fastd-query-<mesh>` (an alias per fastd instance)
queries the fastd status socket, e.g. `fastd-query-ffgc peers name gc-node1`.

**Helper scripts.** `update-fastd-keys`, `update-zones`, `update-statics`
and `update-meta` take `pull` (fetch, used from cron) or `reload`
(rebuild and reload, used from git hooks).

## Reference

See [REFERENCE.md](REFERENCE.md) for all classes, defined types, the
`ffnord::cidr` function and the data types. Public entry points:

* `ffnord`, `ffnord::mesh`, `ffnord::fastd::instance`
* `ffnord::icvpn`, `ffnord::vpn`, `ffnord::uplink`, `ffnord::uplink::tunnel`
* `ffnord::named::zone`, `ffnord::dhcpd::static`
* `ffnord::alfred`, `ffnord::etckeeper`, `ffnord::mosh`, `ffnord::nullmailer`, `ffnord::rsyslog`
* `ffnord::monitor::nrpe`, `ffnord::monitor::zabbix`, `ffnord::monitor::munin`
* `ffnord::firewall::service`, `ffnord::firewall::device`, `ffnord::firewall::forward`, `ffnord::firewall::set_value`

Operating system specific package and service names live in the module's
Hiera data (`data/os/Debian.yaml`, `data/os/Debian/12.yaml`) and can be
overridden from your own hierarchy.

## Upgrading from 0.x

The 0.x module targeted Puppet 3 on Debian 7/8. Version 1.0.0 keeps the
design (one `ffnord::mesh` per community, the file based firewall, the
helper scripts) but changes the interface:

* `class { 'ffnord::params': ... }` is gone; its parameters moved to the
  main class `ffnord` (`include_bird4` → `bird_ipv4_manage`,
  `include_bird6` → `bird_ipv6_manage`, `gw_control_ips` is an array,
  `maintenance` is a boolean, `debian_mirror` and `batman_version` were
  removed).
* `ffnord::mesh` uses the mesh code as title, takes `mesh_peerings` as a
  hash instead of a YAML file path and `fastd_secret` as the key itself
  instead of a path to a key file.
* `ffnord::icvpn::setup` became the class `ffnord::icvpn`;
  `ffnord::vpn::provider::{hideio,pia,generic}` became `ffnord::vpn` with a
  `provider` parameter; `ffnord::uplink::ip` became `ffnord::uplink`.
* `ffnord::fastd` became `ffnord::fastd::instance`; `ffnord::monitor::nrpe`
  takes `allowed_hosts` as an array; `ffnord::monitor::zabbix` takes
  `server`; `ffnord::monitor::munin` takes `allowed_server`.
* bird and bird6 are replaced by a single bird 2 daemon; the ICVPN peers
  are generated into `/etc/bird/ffnord.d`.
* The maintenance state moved from `/etc/ffnord` to
  `/var/lib/ffnord/maintenance`; the scripts use `batctl meshif` and
  systemd units (`fastd@`, `tinc@icvpn`, `openvpn@anonvpn`, `alfred@`).
* The functions `ip_address`, `ip_prefix`, `ip_prefixlen` and
  `ip_netmask` are replaced by `ffnord::cidr`.

## Development

The module uses the [Vox Pupuli](https://voxpupuli.org/) test tooling:

```console
bundle install
bundle exec rake validate lint check rubocop   # static checks
bundle exec rake parallel_spec                 # unit tests
bundle exec rake strings:generate:reference    # regenerate REFERENCE.md
```

Acceptance tests apply a complete gateway to a Debian 12 container with
[beaker](https://github.com/voxpupuli/beaker) and check the running
services, bird, bind9, the firewall and the maintenance mode. They need
Docker (or Podman with `BEAKER_HYPERVISOR=container_podman`):

```console
BEAKER_SETFILE=debian12-64 BEAKER_PUPPET_COLLECTION=openvox8 bundle exec rake beaker
BEAKER_SETFILE=debian12-AARCH64 BEAKER_PUPPET_COLLECTION=openvox8 bundle exec rake beaker   # on arm64 hosts
```

`BEAKER_DESTROY=no` keeps the container for inspection. Containers cannot
load kernel modules, so the acceptance manifest sets
`kernel_modules_manage => false` and does not cover batman-adv, ICVPN,
the VPN or the GRE uplink.

Pull requests are welcome at
<https://github.com/ffnord/ffnord-puppet-gateway>.
