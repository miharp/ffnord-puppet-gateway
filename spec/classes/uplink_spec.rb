# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::uplink' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }
      let(:params) do
        {
          nat_network: '198.51.100.8/29',
          tunnel_network: '192.0.2.0/24',
          tunnels: {
            'hamburg1' => {
              'local_public_ip' => '203.0.113.5',
              'remote_public_ip' => '203.0.113.99',
              'local_ipv4' => '192.0.2.2/30',
              'remote_ip' => '192.0.2.1',
              'remote_as' => 65_001,
            },
          },
        }
      end

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_class('ffnord::checkgw') }
      it { is_expected.to contain_ffnord__uplink__tunnel('hamburg1').with_remote_as(65_001) }

      it 'configures the NAT address on dummy0' do
        expect(subject).to contain_file('/etc/network/interfaces.d/dummy0')
          .with_content(%r{^  address 198.51.100.8$})
          .with_content(%r{^  netmask 255.255.255.248$})
        expect(subject).to contain_file('/etc/iptables.d/910-Masquerade-uplink')
          .with_content("ip4tables -t nat -A POSTROUTING -o uplink-+ ! -d 192.0.2.0/24 -j SNAT --to 198.51.100.8\n")
        expect(subject).to contain_file('/etc/iptables.d/910-Clamp-mss')
      end

      it 'announces the NAT range via BGP' do
        expect(subject).to contain_file('/etc/bird/ffnord.d/10-uplink.conf')
          .with_content(%r{^  route 198.51.100.8/29 reject;$})
          .with_content(%r{^  local as 65035;$})
      end

      it 'sets no uplink interface for check-gateway' do
        expect(subject).to contain_concat__fragment('ffnord-field-GW_INTERFACE').with_content("GW_INTERFACE=\n")
        expect(subject).to contain_concat__fragment('ffnord-field-GW_CONTROL_IP').with_content("GW_CONTROL_IP=( 138.201.16.163 )\n")
      end

      context 'without IPv4 routing' do
        let(:pre_condition) { "class { 'ffnord': router_id => '10.35.0.1', icvpn_as => 65035, wan_devices => ['eth0'], bird_ipv4_manage => false }" }

        it { is_expected.to compile.and_raise_error(%r{bird_ipv4_manage}) }
      end
    end
  end
end
