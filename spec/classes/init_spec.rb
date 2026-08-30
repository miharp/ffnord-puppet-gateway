# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:params) { FfnordSpec::BASE_PARAMS }

      it { is_expected.to compile.with_all_deps }

      it 'contains the private classes in order' do
        expect(subject).to contain_class('ffnord::install').that_comes_before('Class[ffnord::config]')
        expect(subject).to contain_class('ffnord::config').that_comes_before('Class[ffnord::firewall]')
        expect(subject).to contain_class('ffnord::firewall').that_comes_before('Class[ffnord::ntp]')
        %w[ntp batman_adv fastd dhcpd radvd named meta bird].each do |c|
          expect(subject).to contain_class("ffnord::#{c}")
        end
      end

      it 'installs the base packages from Hiera' do
        expect(subject).to contain_package('git').with_ensure('installed')
        expect(subject).to contain_package('bridge-utils')
        expect(subject).to contain_package('python3-yaml')
      end

      it 'writes /etc/ffnord with the bird flags' do
        expect(subject).to contain_concat('/etc/ffnord').with_ensure_newline(true)
        expect(subject).to contain_concat__fragment('ffnord-field-INCLUDE_BIRD4').with_content("INCLUDE_BIRD4=true\n")
        expect(subject).to contain_concat__fragment('ffnord-field-INCLUDE_BIRD6').with_content("INCLUDE_BIRD6=true\n")
      end

      it 'tunes the kernel' do
        expect(subject).to contain_file('/etc/modules-load.d/ffnord.conf').with_content("nf_conntrack\nbatman-adv\ndummy\n")
        expect(subject).to contain_file('/etc/sysctl.d/60-ffnord-conntrack.conf').with_content("net.netfilter.nf_conntrack_max=32768\n")
        expect(subject).to contain_file('/etc/sysctl.d/60-ffnord-routing.conf')
          .with_content(%r{^net\.netfilter\.nf_conntrack_tcp_timeout_established=1200$})
          .with_content(%r{^net\.core\.rmem_max=12582912$})
          .with_content(%r{^net\.core\.netdev_max_backlog=5000$})
        expect(subject).to contain_exec('ffnord-modules-load').that_comes_before('File[/etc/sysctl.d/60-ffnord-routing.conf]')
        expect(subject).to contain_exec('ffnord-sysctl-routing').with_refreshonly(true)
        expect(subject).to contain_file('/etc/iptables.d/000-file-value-conntrack_hashsize')
          .with_content("set_value /sys/module/nf_conntrack/parameters/hashsize 32768\n")
      end

      it 'prepares the network' do
        expect(subject).to contain_file_line('ffnord-interfaces-source').with_line('source /etc/network/interfaces.d/*')
        expect(subject).to contain_file_line('ffnord-rt_tables-mesh').with_line('42 mesh')
      end

      it 'sets up the firewall with the wan devices' do
        expect(subject).to contain_package('iptables-persistent')
        expect(subject).to contain_service('netfilter-persistent').with_ensure('running')
        expect(subject).to contain_file('/etc/iptables.d/001-CHAINS').with_source('puppet:///modules/ffnord/etc/iptables.d/001-CHAINS')
        expect(subject).to contain_file('/etc/iptables.d/200-block-ranges').with_replace(false)
        expect(subject).to contain_file('/etc/iptables.d/200-block-bcp38').with_ensure('file')
        expect(subject).to contain_file('/etc/iptables.d/500-Allow-sshd')
          .with_content(%r{^rate_limit46 "sshd" 60 3 -A wan-input -p tcp -m tcp --dport 22$})
          .with_content(%r{^ip46tables -A mesh-input -p tcp -m tcp --dport 22 -j ACCEPT})
        expect(subject).to contain_file('/etc/iptables.d/500-Allow-SSH').with_ensure('absent')
        expect(subject).to contain_ffnord__firewall__device('eth0').with_chain('wan')
        expect(subject).to contain_file('/etc/iptables.d/100-device-eth0')
          .with_content(%r{^ip46tables -A input -i eth0 -j wan-input$})
      end

      it 'configures ntpsec' do
        expect(subject).to contain_package('ntpsec')
        expect(subject).to contain_concat('/etc/ntpsec/ntp.conf').that_notifies('Service[ntpsec]')
        expect(subject).to contain_concat__fragment('ffnord-ntp-base')
          .with_content(%r{^driftfile /var/lib/ntpsec/ntp.drift$})
          .with_content(%r{^server ptbtime1.ptb.de iburst$})
          .with_content(%r{^restrict default kod nomodify notrap nopeer noquery$})
        expect(subject).to contain_file('/etc/iptables.d/500-Allow-ntpd')
          .with_content(%r{^rate_limit46 "ntpd" 3600 10 -A mesh-input -p udp -m udp --dport 123$})
          .with_content(%r{^ip46tables -A mesh-input -p udp -m udp --dport 123 -j ACCEPT -m comment --comment 'ntpd'$})
      end

      it 'overrides the fastd unit to keep dashes in instance names' do
        expect(subject).to contain_file('/etc/systemd/system/fastd@.service.d/ffnord.conf')
          .with_content(%r{^ExecStart=/usr/bin/fastd --syslog-level info --syslog-ident fastd@%i -c /etc/fastd/%i/fastd.conf$})
          .that_notifies('Exec[ffnord-fastd-daemon-reload]')
      end

      it 'configures the DHCP server' do
        expect(subject).to contain_package('isc-dhcp-server')
        expect(subject).to contain_concat('/etc/dhcp/dhcpd.conf')
        expect(subject).to contain_concat__fragment('ffnord-dhcpd-base')
          .with_content(%r{^default-lease-time 60;$})
          .with_content(%r{^max-lease-time 300;$})
        expect(subject).to contain_service('isc-dhcp-server').with_ensure('running')
        expect(subject).to contain_concat('/etc/default/isc-dhcp-server').with_ensure_newline(false).that_notifies('Service[isc-dhcp-server]')
        expect(subject).to contain_concat__fragment('ffnord-dhcpd-defaults-header').with_content(%r{INTERFACESv4="$})
        expect(subject).to contain_concat__fragment('ffnord-dhcpd-defaults-footer').with_content("\"\nINTERFACESv6=\"\"\n")
      end

      it 'configures bind9' do
        expect(subject).to contain_package('bind9')
        expect(subject).to contain_file('/etc/bind/named.conf').that_notifies('Service[named]')
        expect(subject).to contain_file('/etc/bind/named.conf.icvpn-meta').with_replace(false)
        expect(subject).to contain_concat__fragment('ffnord-named-acl-listen4-open').with_content("acl ffnord_listen4 {\n  127.0.0.1;\n")
        expect(subject).to contain_service('named').with_restart('/usr/sbin/rndc reload')
      end

      it 'configures bird 2' do
        expect(subject).to contain_package('bird2')
        expect(subject).to contain_file('/etc/bird/ffnord.d').with_purge(true).with_ignore('*icvpn-peers*')
        expect(subject).to contain_file('/etc/bird/bird.conf')
          .with_content(%r{^router id 10.35.0.1;$})
          .with_content(%r{^ipv4 table mesh4;$})
          .with_content(%r{^ipv6 table mesh6;$})
          .with_content(%r{^protocol kernel kernel_mesh4 \{$})
          .with_content(%r{^include "/etc/bird/ffnord.d/\*.conf";$})
        expect(subject).to contain_service('bird').with_restart('/usr/sbin/birdc configure')
      end

      it 'keeps the icvpn meta data' do
        expect(subject).to contain_vcsrepo('/var/lib/icvpn-meta')
        expect(subject).to contain_vcsrepo('/opt/icvpn-scripts').with_revision('054b0f00c15f95f8aaa1faf21cc211873fa313d1')
        expect(subject).to contain_exec('ffnord-update-meta').with_refreshonly(true)
        expect(subject).to contain_cron('update-icvpn-meta')
      end

      it 'does not realize the monitoring checks' do
        expect(subject).not_to contain_file('/etc/nagios/nrpe.d/check_dhcpd.cfg')
        expect(subject).not_to contain_file('/etc/zabbix/zabbix_agentd.conf.d/userparameter_check-dns.conf')
      end

      context 'with meshes' do
        let(:params) { super().merge(meshes: { 'ffgc' => FfnordSpec::MESH_PARAMS }) }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.to contain_ffnord__mesh('ffgc').with_mesh_name('Freifunk Gotham City') }
        it { is_expected.to contain_service('fastd@ffgc-mvpn') }
      end

      context 'without bird' do
        let(:params) { super().merge(bird_ipv4_manage: false, bird_ipv6_manage: false) }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.not_to contain_class('ffnord::bird') }
        it { is_expected.to contain_concat__fragment('ffnord-field-INCLUDE_BIRD4').with_content("INCLUDE_BIRD4=false\n") }
      end

      context 'with only IPv6 routing' do
        let(:params) { super().merge(bird_ipv4_manage: false) }

        it { is_expected.to contain_file('/etc/bird/bird.conf').without_content(%r{^ipv4 table mesh4;$}).with_content(%r{^ipv6 table mesh6;$}) }
      end

      context 'in maintenance mode' do
        let(:facts) { os_facts.merge(ffnord_maintenance: true) }

        it { is_expected.to contain_service('isc-dhcp-server').with_ensure('stopped') }
        it { is_expected.to contain_service('radvd').with_ensure('stopped') }
        it { is_expected.to contain_service('named').with_ensure('running') }
      end

      context 'without kernel module management' do
        let(:params) { super().merge(kernel_modules_manage: false) }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.not_to contain_file('/etc/modules-load.d/ffnord.conf') }
        it { is_expected.not_to contain_exec('ffnord-modules-load') }
        it { is_expected.to contain_exec('ffnord-sysctl-conntrack').with_command('/usr/sbin/sysctl -e -p /etc/sysctl.d/60-ffnord-conntrack.conf') }
      end

      context 'with maintenance => true' do
        let(:params) { super().merge(maintenance: true) }

        it { is_expected.to contain_file('/var/lib/ffnord/maintenance').with_replace(false).with_content("1\n") }
      end

      context 'with custom tuning' do
        let(:params) { super().merge(conntrack_max: 65_536, max_backlog: 10_000) }

        it { is_expected.to contain_file('/etc/sysctl.d/60-ffnord-conntrack.conf').with_content("net.netfilter.nf_conntrack_max=65536\n") }
        it { is_expected.to contain_file('/etc/sysctl.d/60-ffnord-routing.conf').with_content(%r{^net\.core\.netdev_max_backlog=10000$}) }
      end

      context 'without router_id' do
        let(:params) { FfnordSpec::BASE_PARAMS.reject { |k, _| k == :router_id } }

        it { is_expected.to compile.and_raise_error(%r{router_id}) }
      end
    end
  end
end
