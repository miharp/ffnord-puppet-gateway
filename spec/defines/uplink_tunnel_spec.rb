# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::uplink::tunnel' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) do
        <<~PUPPET
          #{FfnordSpec::BASE_CLASS}
          class { 'ffnord::uplink':
            nat_network    => '198.51.100.8/29',
            tunnel_network => '192.0.2.0/24',
          }
        PUPPET
      end
      let(:title) { 'hamburg-1' }
      let(:params) do
        {
          local_public_ip: '203.0.113.5',
          remote_public_ip: '203.0.113.99',
          local_ipv4: '192.0.2.2/30',
          remote_ip: '192.0.2.1',
          remote_as: 65_001,
        }
      end

      it { is_expected.to compile.with_all_deps }

      it 'creates the GRE interface' do
        expect(subject).to contain_file('/etc/network/interfaces.d/uplink-hamburg-1')
          .with_content(%r{^  address 192.0.2.2$})
          .with_content(%r{^  netmask 255.255.255.252$})
          .with_content(%r{^  pre-up    /sbin/ip tunnel add \$IFACE mode gre local 203.0.113.5 remote 203.0.113.99 ttl 255 \|\| true$})
          .with_content(%r{^  post-up   /sbin/ip link set \$IFACE mtu 1426$})
        expect(subject).to contain_exec('ffnord-ifup-uplink-hamburg-1').with_unless('/sbin/ifquery --state uplink-hamburg-1')
      end

      it 'peers with the remote end' do
        expect(subject).to contain_file('/etc/bird/ffnord.d/20-uplink-hamburg-1.conf')
          .with_content(%r{^protocol bgp uplink_hamburg_1 from uplink \{$})
          .with_content(%r{^  source address 192.0.2.2;$})
          .with_content(%r{^  neighbor 192.0.2.1 as 65001;$})
          .that_notifies('Service[bird]')
      end

      it 'opens the firewall for GRE from the remote end' do
        expect(subject).to contain_file('/etc/iptables.d/500-Allow-gre-hamburg-1')
          .with_content(%r{^ip46tables -A wan-input -p gre -s 203.0.113.99 -j ACCEPT})
        expect(subject).to contain_file('/etc/iptables.d/800-mesh-forward-ACCEPT-uplink-hamburg-1')
      end

      context 'without ffnord::uplink' do
        let(:pre_condition) { FfnordSpec::BASE_CLASS }

        it { is_expected.to compile.and_raise_error(%r{requires the ffnord::uplink class}) }
      end
    end
  end
end
