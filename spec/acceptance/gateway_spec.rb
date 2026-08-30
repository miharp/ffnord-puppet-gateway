# frozen_string_literal: true

require 'spec_helper_acceptance'

# A gateway for one community with the features that work inside a
# container: no batman-adv (needs the kernel module), no ICVPN/VPN/uplink
# (need real peers). Kernel module loading is disabled for the same reason.
MANIFEST = <<~PUPPET
  class { 'ffnord':
    router_id             => '10.35.0.1',
    icvpn_as              => 65035,
    wan_devices           => ['eth0'],
    kernel_modules_manage => false,
  }

  ffnord::mesh { 'ffgc':
    mesh_name       => 'Freifunk Gotham City',
    mesh_as         => 65035,
    mesh_mac        => 'de:ad:be:ef:de:ad',
    vpn_mac         => 'de:ad:be:ff:de:ad',
    range_ipv4      => '10.35.0.0/16',
    mesh_ipv4       => '10.35.0.1/19',
    mesh_ipv6       => 'fd35:f308:a922::ff00/64',
    mesh_peerings   => {
      'gc-gw1' => { 'ipv4' => '10.35.5.1', 'ipv6' => 'fd35:f308:a922::ff01' },
    },
    fastd_peers_git => 'file:///srv/git/peers.git',
    fastd_secret    => Sensitive('e01979fd6121d9000b5eb096a2aa277c9f14ab0c6edbc8bddf2f8a8633305e41'), # fastd --generate-key, test only
    fastd_port      => 11280,
    dhcp_ranges     => ['10.35.0.2 10.35.0.254'],
    dns_servers     => ['10.35.5.1'],
  }

  ffnord::named::zone { 'ffgc':
    zone_git     => 'file:///srv/git/dns.git',
    exclude_meta => 'gothamcity',
  }

  ffnord::dhcpd::static { 'ffgc':
    static_git => 'file:///srv/git/dhcp-static.git',
  }

  class { 'ffnord::monitor::nrpe':
    allowed_hosts => ['10.35.31.1'],
  }

  class { 'ffnord::monitor::zabbix':
    server => '10.35.31.1',
  }

  class { 'ffnord::monitor::munin':
    allowed_server => '10.35.31.1',
  }

  class { 'ffnord::nullmailer':
    adminaddr     => 'noc@example.test',
    defaultdomain => 'example.test',
    remotes       => ['mx.example.test smtp'],
  }

  include ffnord::etckeeper
  include ffnord::mosh
  include ffnord::rsyslog
PUPPET

describe 'ffnord' do
  it_behaves_like 'an idempotent resource' do
    let(:manifest) { MANIFEST }
  end

  describe 'the mesh bridge' do
    describe interface('br-ffgc') do
      it { is_expected.to exist }
      it { is_expected.to have_ipv4_address('10.35.0.1/19') }
      it { is_expected.to have_ipv6_address('fd35:f308:a922::ff00/64') }
    end

    describe command('ip -4 route show table 42') do
      its(:stdout) { is_expected.to match(%r{^10\.35\.0\.0/19 dev br-ffgc}) }
    end

    describe command('ip rule show') do
      its(:stdout) { is_expected.to match(%r{31000:\s+from all iif br-ffgc lookup (42|mesh)}) }
    end
  end

  describe 'the services' do
    %w[isc-dhcp-server radvd named bird ntpsec fastd@ffgc-mvpn netfilter-persistent vnstat
       nagios-nrpe-server zabbix-agent munin-node nullmailer rsyslog cron].each do |unit|
      describe service(unit) do
        it { is_expected.to be_enabled }
        it { is_expected.to be_running }
      end
    end

    describe port(53) do
      it { is_expected.to be_listening.on('10.35.0.1').with('tcp') }
    end

    # fastd binds the dual stack socket "*:11280", which serverspec's
    # port matcher does not recognise as UDP.
    describe command('ss -ulnp') do
      its(:stdout) { is_expected.to match(%r{:11280\s.*"fastd"}) }
    end

    [5666, 10_050].each do |agent_port|
      describe port(agent_port) do
        it { is_expected.to be_listening.with('tcp') }
      end
    end
  end

  describe 'DNS' do
    describe command('named-checkconf /etc/bind/named.conf') do
      its(:exit_status) { is_expected.to eq 0 }
    end

    describe command('dig +short @10.35.0.1 gw.ffgc.test A') do
      its(:stdout) { is_expected.to match(%r{^10\.35\.0\.1$}) }
    end

    # update-meta rendered the forward zones of the other communities
    describe file('/etc/bind/named.conf.icvpn-meta') do
      its(:content) { is_expected.to match(%r{zone "ffhh\.?"}) }
      its(:content) { is_expected.not_to match(%r{zone "gothamcity"}) }
    end
  end

  describe 'DHCP' do
    describe file('/etc/dhcp/dhcpd.conf') do
      its(:content) { is_expected.to match(%r{^include "/etc/dhcp/ffnord.d/br-ffgc.conf";$}) }
      its(:content) { is_expected.to match(%r{^include "/etc/dhcp/statics/ffgc/static.conf";$}) }
    end

    describe file('/etc/default/isc-dhcp-server') do
      its(:content) { is_expected.to match(%r{^INTERFACESv4=" br-ffgc"$}) }
      its(:content) { is_expected.to match(%r{^INTERFACESv6=""$}) }
    end

    describe command('dhcpd -t -cf /etc/dhcp/dhcpd.conf') do
      its(:exit_status) { is_expected.to eq 0 }
    end
  end

  describe 'bird' do
    describe command('birdc show protocols') do
      its(:exit_status) { is_expected.to eq 0 }
      its(:stdout) { is_expected.to match(%r{^kernel_mesh4\s+Kernel\s+mesh4\s+up}) }
      its(:stdout) { is_expected.to match(%r{^static_ffgc4\s+Static\s+mesh_ffgc4\s+up}) }
      its(:stdout) { is_expected.to match(%r{^local_ffgc_gc_gw14\s+BGP}) }
    end
  end

  describe 'fastd' do
    describe file('/etc/fastd/ffgc-mvpn/peers/gc-node1') do
      it { is_expected.to be_file }
    end

    describe command('fastd --config /etc/fastd/ffgc-mvpn/fastd.conf --verify-config') do
      its(:exit_status) { is_expected.to eq 0 }
    end

    describe command('FASTD_SOCKET=/run/fastd-status.ffgc-mvpn.sock fastd-query connections') do
      its(:stdout) { is_expected.to match(%r{^0$}) }
    end
  end

  describe 'the firewall' do
    describe command('build-firewall') do
      its(:exit_status) { is_expected.to eq 0 }
    end

    describe command('iptables -S mesh-input') do
      its(:stdout) { is_expected.to match(%r{-A mesh-input -p udp -m udp --dport 53 .* -j ACCEPT}) }
    end

    describe command('iptables -S wan-input') do
      its(:stdout) { is_expected.to match(%r{-A wan-input -p udp -m udp --dport 11280 .* -j ACCEPT}) }
      its(:stdout) { is_expected.to match(%r{-A wan-input -s 10\.0\.0\.0/8 -j DROP}) }
    end

    describe command('iptables -S input') do
      its(:stdout) { is_expected.to match(%r{-A input -i eth0 -j wan-input}) }
      its(:stdout) { is_expected.to match(%r{-A input -i br-ffgc -j mesh-input}) }
    end
  end

  describe 'monitoring' do
    describe file('/etc/nagios/nrpe.d/check_fastd_ffgc.cfg') do
      its(:content) { is_expected.to match(%r{check_procs -c 1:1 -w 1:1 -C fastd -a "ffgc-mvpn"}) }
    end

    describe command('/usr/lib/nagios/plugins/check_procs -c 1:1 -w 1:1 -C named') do
      its(:exit_status) { is_expected.to eq 0 }
    end

    describe command('sudo -u zabbix sudo /opt/bin/zabbix/scripts/ip_conntrack_max.sh') do
      its(:exit_status) { is_expected.to eq 0 }
      its(:stdout) { is_expected.to match(%r{^\d+$}) }
    end
  end

  describe 'the helper scripts' do
    describe command('check-services') do
      its(:exit_status) { is_expected.to eq 0 }
      its(:stdout) { is_expected.to match(%r{Maintenance is OFF}) }
      its(:stdout) { is_expected.to match(%r{ok.*isc-dhcp-server is running}) }
    end

    describe command('update-zones pull && update-statics pull && update-fastd-keys pull') do
      its(:exit_status) { is_expected.to eq 0 }
    end

    describe command('maintenance status') do
      its(:stdout) { is_expected.to match(%r{Maintenance is off}) }
    end
  end

  describe 'etckeeper' do
    describe file('/etc/.gitignore') do
      its(:content) { is_expected.to match(%r{^fastd/ffgc-mvpn/peers$}) }
    end

    describe command('git -C /etc status --porcelain fastd/ffgc-mvpn/peers') do
      its(:stdout) { is_expected.to be_empty }
    end
  end

  context 'in maintenance mode' do
    before(:all) { shell('maintenance on') }
    after(:all) { shell('maintenance off') }

    it 'stops DHCP and router advertisements' do
      expect(shell('maintenance status').stdout).to match(%r{Maintenance is on})
      expect(shell('systemctl is-active isc-dhcp-server', acceptable_exit_codes: [3]).stdout).to match(%r{inactive})
      expect(shell('systemctl is-active radvd', acceptable_exit_codes: [3]).stdout).to match(%r{inactive})
    end

    it 'is respected by Puppet through the ffnord_maintenance fact' do
      expect(shell('puppet facts show ffnord_maintenance').stdout).to match(%r{true})
      apply_manifest(MANIFEST, catch_changes: true)
      expect(shell('systemctl is-active isc-dhcp-server', acceptable_exit_codes: [3]).stdout).to match(%r{inactive})
    end
  end

  describe 'leaving maintenance mode' do
    describe command('maintenance off && sleep 1 && systemctl is-active isc-dhcp-server radvd') do
      its(:exit_status) { is_expected.to eq 0 }
    end
  end
end
