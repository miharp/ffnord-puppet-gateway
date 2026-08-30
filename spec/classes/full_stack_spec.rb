# frozen_string_literal: true

require 'spec_helper'

# Everything together, to catch duplicate declarations between the features.
describe 'ffnord::mosh' do
  on_supported_os.each do |os, os_facts|
    context "on #{os} with every feature" do
      let(:facts) { os_facts }
      let(:pre_condition) do
        <<~PUPPET
          #{FfnordSpec::BASE_CLASS}
          ffnord::mesh { 'ffgc': #{FfnordSpec.attributes(FfnordSpec::MESH_PARAMS)} }
          ffnord::mesh { 'ffki': #{FfnordSpec.attributes(FfnordSpec::MESH_PARAMS.merge(mesh_mac: 'de:ad:be:ef:de:ae', vpn_mac: 'de:ad:be:ff:de:ae', range_ipv4: '10.116.0.0/16', mesh_ipv4: '10.116.128.1/18', mesh_ipv6: 'fda1:384a:74de:4242::ff00/64', fastd_port: 10_000, dhcp_ranges: ['10.116.128.2 10.116.129.254']))} }
          class { 'ffnord::icvpn':
            tinc_name        => 'gothamcity1',
            tinc_private_key => 'key',
            ipv4_address     => '10.207.0.1',
            ipv6_address     => 'fec0::a:cf:0:35',
          }
          class { 'ffnord::vpn':
            provider => 'hideio',
            server   => 'nl-7.hide.io',
            port     => 3478,
            user     => 'wayne',
            password => 'secret',
          }
          class { 'ffnord::alfred': master => true }
          class { 'ffnord::monitor::nrpe': allowed_hosts => ['10.35.31.1'] }
          class { 'ffnord::monitor::zabbix': server => '10.35.31.1' }
          class { 'ffnord::monitor::munin': allowed_server => '10.35.31.1' }
          class { 'ffnord::nullmailer':
            adminaddr     => 'noc@example.net',
            defaultdomain => 'example.net',
            remotes       => ['mx.example.net smtp'],
          }
          include ffnord::etckeeper
          include ffnord::mosh
          include ffnord::rsyslog
          ffnord::named::zone { 'ffgc': zone_git => 'https://git.example.net/ffgc/dns.git', exclude_meta => 'gothamcity' }
          ffnord::dhcpd::static { 'ffgc': static_git => 'https://git.example.net/ffgc/dhcp-static.git' }
          ffnord::fastd::instance { 'ffgc-old':
            mesh_code       => 'ffgc',
            vpn_mac         => 'de:ad:be:fe:de:ad',
            fastd_secret    => 'cafe',
            fastd_port      => 10001,
            fastd_peers_git => 'https://git.example.net/ffgc/peers.git',
          }
        PUPPET
      end

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_service('fastd@ffgc-mvpn') }
      it { is_expected.to contain_service('fastd@ffki-mvpn') }
      it { is_expected.to contain_service('fastd@ffgc-old-mvpn') }
      it { is_expected.to contain_service('alfred@ffki') }
      it { is_expected.to contain_file('/etc/nagios/nrpe.d/check_tinc_icvpn.cfg') }
      it { is_expected.to contain_file('/etc/nagios/nrpe.d/check_openvpn_anonvpn.cfg') }
      it { is_expected.to contain_file_line('etckeeper-ignore-/etc/tinc/icvpn') }
      it { is_expected.to contain_file('/etc/bird/ffnord.d/10-mesh-ffki.conf').with_content(%r{^  route 10.116.0.0/16 reject;$}) }
    end
  end
end
