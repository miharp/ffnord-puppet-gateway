# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::icvpn' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }
      let(:params) do
        {
          tinc_name: 'gothamcity1',
          tinc_private_key: sensitive("-----BEGIN RSA PRIVATE KEY-----\nx\n-----END RSA PRIVATE KEY-----\n"),
          ipv4_address: '10.207.0.1',
          ipv6_address: 'fec0::a:cf:0:35',
          exclude_peerings: ['gothamcity'],
        }
      end

      it { is_expected.to compile.with_all_deps }

      it 'configures tinc' do
        expect(subject).to contain_package('tinc')
        expect(subject).to contain_vcsrepo('/etc/tinc/icvpn').with_source('https://github.com/freifunk/icvpn.git')
        expect(subject).to contain_file('/etc/tinc/icvpn/tinc.conf').with_content(%r{^Name = gothamcity1$})
        expect(subject).to contain_file('/etc/tinc/icvpn/rsa_key.priv').with_mode('0600')
                                                                       .with_content(sensitive("-----BEGIN RSA PRIVATE KEY-----\nx\n-----END RSA PRIVATE KEY-----\n"))
        expect(subject).to contain_file('/etc/tinc/icvpn/tinc-up')
          .with_content(%r{^/sbin/ip -4 addr add dev \$INTERFACE 10.207.0.1/16$})
          .with_content(%r{^/sbin/ip -6 addr add dev \$INTERFACE fec0::a:cf:0:35/96 preferred_lft 0$})
        expect(subject).to contain_service('tinc@icvpn').with_ensure('running').that_subscribes_to('File[/etc/tinc/icvpn/tinc.conf]')
        expect(subject).to contain_exec('ffnord-icvpn-post-merge').with_unless('/bin/grep -q ConnectTo /etc/tinc/icvpn/tinc.conf')
        expect(subject).to contain_file('/etc/iptables.d/500-Allow-tincd')
          .with_content(%r{^ip46tables -A wan-input -p tcp -m tcp --dport 655})
          .with_content(%r{^ip46tables -A wan-input -p udp -m udp --dport 655})
      end

      it 'configures the bird templates' do
        expect(subject).to contain_file('/etc/bird/ffnord.d/10-icvpn-template.conf')
          .with_content(%r{^template bgp icvpn4 \{$})
          .with_content(%r{^  local as 65035;$})
          .with_content(%r{^  source address 10.207.0.1;$})
          .with_content(%r{^template bgp icvpn6 \{$})
          .with_content(%r{^  source address fec0::a:cf:0:35;$})
          .that_notifies('Exec[ffnord-update-meta]')
        expect(subject).to contain_file('/etc/bird/ffnord.d/20-icvpn-peers4.conf').with_replace(false)
      end

      it 'tells update-meta about the ICVPN' do
        expect(subject).to contain_concat__fragment('ffnord-field-ICVPN').with_content("ICVPN=1\n")
        expect(subject).to contain_concat__fragment('ffnord-field-ICVPN_EXCLUDE').with_content("ICVPN_EXCLUDE=( gothamcity )\n")
      end

      context 'with an explicit AS' do
        let(:params) { super().merge(icvpn_as: 65_099) }

        it { is_expected.to contain_file('/etc/bird/ffnord.d/10-icvpn-template.conf').with_content(%r{^  local as 65099;$}) }
      end

      context 'without bird' do
        let(:pre_condition) { "class { 'ffnord': router_id => '10.35.0.1', icvpn_as => 65035, wan_devices => ['eth0'], bird_ipv4_manage => false, bird_ipv6_manage => false }" }

        it { is_expected.to compile.and_raise_error(%r{needs bird}) }
      end
    end
  end
end
