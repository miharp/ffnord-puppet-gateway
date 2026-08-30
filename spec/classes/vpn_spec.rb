# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::vpn' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }

      context 'with hide.io' do
        let(:params) { { provider: 'hideio', server: 'nl-7.hide.io', port: 3478, user: 'wayne', password: sensitive('brucessecretpw') } }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.to contain_package('openvpn') }
        it { is_expected.to contain_service('openvpn@anonvpn').with_ensure('running') }
        it { is_expected.to contain_file('/etc/openvpn/anonvpn.conf').with_target('/etc/openvpn/hideio/hideio.conf').that_notifies('Service[openvpn@anonvpn]') }

        it 'renders the client configuration' do
          expect(subject).to contain_file('/etc/openvpn/hideio/hideio.conf')
            .with_content(%r{^remote nl-7.hide.io 3478$})
            .with_content(%r{^ca hideio/TrustedRoot.pem$})
            .with_content(%r{^up anonvpn-up.sh$})
          expect(subject).to contain_file('/etc/openvpn/hideio/password').with_mode('0600').with_content(sensitive("wayne\nbrucessecretpw\n"))
          expect(subject).to contain_file('/etc/openvpn/hideio/TrustedRoot.pem').with_source('puppet:///modules/ffnord/etc/openvpn/hideio.root.pem')
        end

        it 'watches the tunnel' do
          expect(subject).to contain_class('ffnord::checkgw').with_gw_interface('tun-anonvpn').with_gw_service('openvpn@anonvpn')
          expect(subject).to contain_concat__fragment('ffnord-field-GW_SERVICE').with_content("GW_SERVICE=openvpn@anonvpn\n")
          expect(subject).to contain_cron('check-gateway').that_requires('Class[ffnord::config]')
        end

        it 'masquerades the mesh traffic' do
          expect(subject).to contain_file('/etc/iptables.d/910-Masquerade-tun-anonvpn')
            .with_content("ip4tables -t nat -A POSTROUTING -o tun-anonvpn -j MASQUERADE\n")
          expect(subject).to contain_file('/etc/iptables.d/800-mesh-forward-ACCEPT-tun-anonvpn')
        end
      end

      context 'with PIA' do
        let(:params) { { provider: 'pia', server: 'nl.privateinternetaccess.com', port: 1198, user: 'p1234', password: 'secret' } }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.to contain_file('/etc/openvpn/pia/pia.conf').with_content(%r{^crl-verify pia/crl.rsa.2048.pem$}) }
        it { is_expected.to contain_file('/etc/openvpn/pia/ca.rsa.2048.crt') }
        it { is_expected.to contain_file('/etc/openvpn/pia/crl.rsa.2048.pem') }
        it { is_expected.to contain_file('/etc/openvpn/anonvpn.conf').with_target('/etc/openvpn/pia/pia.conf') }
      end

      context 'with a generic provider' do
        let(:params) { { provider: 'generic', config_source: 'puppet:///modules/profile/anonvpn', config_name: 'provider.conf' } }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.to contain_file('/etc/openvpn/generic/config').with_source('puppet:///modules/profile/anonvpn').with_recurse(true) }
        it { is_expected.to contain_file('/etc/openvpn/anonvpn.conf').with_target('/etc/openvpn/generic/config/provider.conf') }
      end

      context 'with hide.io but no credentials' do
        let(:params) { { provider: 'hideio', server: 'nl-7.hide.io' } }

        it { is_expected.to compile.and_raise_error(%r{requires server, port, user and password}) }
      end

      context 'with generic but no config_source' do
        let(:params) { { provider: 'generic' } }

        it { is_expected.to compile.and_raise_error(%r{requires config_source}) }
      end
    end
  end
end
