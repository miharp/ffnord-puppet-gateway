# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::alfred' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS + FfnordSpec::MESH }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_package('alfred') }
      it { is_expected.to contain_file('/etc/default/ffnord-alfred').with_content(%r{^ALFRED_OPTS=$}) }
      it { is_expected.to contain_file('/etc/systemd/system/alfred@.service').that_notifies('Exec[ffnord-alfred-daemon-reload]') }
      it { is_expected.to contain_vcsrepo('/opt/alfred-announce').with_revision('b31922fd53d2796b69ac4bd260ad837a200d0d5f') }
      it { is_expected.to contain_cron('alfred-announce') }
      it { is_expected.to contain_file('/etc/iptables.d/500-Allow-alfred').with_content(%r{-A bat-input -p udp -m udp --dport 16962}) }

      it 'starts an instance per mesh' do
        expect(subject).to contain_ffnord__alfred__instance('ffgc')
        expect(subject).to contain_service('alfred@ffgc').with_ensure('running').that_requires('Ffnord::Batman_adv::Interface[ffgc]')
        expect(subject).to contain_service('batadv-vis@ffgc').with_enable(true)
      end

      context 'as master' do
        let(:params) { { master: true } }

        it { is_expected.to contain_file('/etc/default/ffnord-alfred').with_content(%r{^ALFRED_OPTS=-m$}) }
      end
    end
  end
end
