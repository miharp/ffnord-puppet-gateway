# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::dhcpd::static' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }
      let(:title) { 'ffgc' }
      let(:params) { { static_git: 'https://git.example.net/ffgc/dhcp-static.git' } }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_vcsrepo('/etc/dhcp/statics/ffgc').that_notifies('Service[isc-dhcp-server]') }
      it { is_expected.to contain_concat__fragment('ffnord-dhcpd-static-ffgc').with_content("include \"/etc/dhcp/statics/ffgc/static.conf\";\n") }
      it { is_expected.to contain_cron('update-statics') }

      context 'with two static repositories' do
        let(:pre_condition) { "#{FfnordSpec::BASE_CLASS}\nffnord::dhcpd::static { 'ffki': static_git => 'https://git.example.net/ffki/dhcp-static.git' }" }

        it { is_expected.to compile.with_all_deps }
      end
    end
  end
end
