# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::fastd::instance' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS + FfnordSpec::MESH }
      let(:title) { 'ffgc-old' }
      let(:params) do
        {
          mesh_code: 'ffgc',
          vpn_mac: 'de:ad:be:fe:de:ad',
          mesh_mtu: 1426,
          fastd_secret: 'cafe',
          fastd_port: 10_000,
          fastd_peers_git: 'https://git.example.net/ffgc/peers-old.git',
          fastd_methods: ['null+salsa2012+umac'],
          fastd_log_level: 'info',
        }
      end

      it { is_expected.to compile.with_all_deps }

      it 'shares the batman interface of the mesh' do
        expect(subject).to contain_file('/etc/fastd/ffgc-old-mvpn/fastd.conf')
          .with_content(%r{^log to syslog as "fastd-ffgc-old-mvpn" level info;$})
          .with_content(%r{^method "null\+salsa2012\+umac";$})
          .with_content(%r{^bind any:10000;$})
          .with_content(%r{^  ifup bat-ffgc$})
        expect(subject).to contain_service('fastd@ffgc-old-mvpn').that_requires('Ffnord::Batman_adv::Interface[ffgc]')
        expect(subject).to contain_file_line('ffnord-bashrc-fastd-query-ffgc-old')
          .with_line("alias fastd-query-ffgc-old='FASTD_SOCKET=/run/fastd-status.ffgc-old-mvpn.sock fastd-query'")
      end

      it { is_expected.to contain_file('/etc/iptables.d/500-Allow-fastd-ffgc-old').with_content(%r{--dport 10000}) }

      context 'with a too long name' do
        let(:title) { 'ffgc-verylongname' }

        it { is_expected.to compile.and_raise_error(%r{Ffnord::Interface}) }
      end
    end
  end
end
