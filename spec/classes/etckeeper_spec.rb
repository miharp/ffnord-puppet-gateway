# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::etckeeper' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS + FfnordSpec::MESH }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_package('etckeeper') }
      it { is_expected.to contain_file('/etc/.gitignore').with_replace(false) }
      it { is_expected.to contain_file_line('etckeeper-ignore-dotfiles').with_line('.*').that_comes_before('Package[etckeeper]') }

      it 'ignores the fastd peers of the mesh' do
        expect(subject).to contain_ffnord__etckeeper__ignore('/etc/fastd/ffgc-mvpn/peers')
        expect(subject).to contain_file_line('etckeeper-ignore-/etc/fastd/ffgc-mvpn/peers').with_line('fastd/ffgc-mvpn/peers')
      end
    end
  end
end
