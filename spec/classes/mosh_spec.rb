# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::mosh' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_package('mosh') }
      it { is_expected.to contain_file('/etc/iptables.d/500-Allow-mosh').with_content(%r{^ip46tables -A wan-input -p udp -m udp --dport 60000-61000 -j ACCEPT}) }
    end
  end
end
