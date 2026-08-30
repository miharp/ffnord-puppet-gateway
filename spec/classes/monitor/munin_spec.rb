# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::monitor::munin' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }
      let(:params) { { allowed_server: '10.35.31.1' } }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_package('munin-node') }
      it { is_expected.to contain_package('vnstat') }
      it { is_expected.to contain_service('munin-node').with_ensure('running') }
      it { is_expected.to contain_exec("vnstat-add-#{os_facts[:networking]['primary']}") }
      it { is_expected.to contain_file("/etc/munin/plugins/vnstat_#{os_facts[:networking]['primary']}_monthly_rxtx").with_ensure('link') }
      it { is_expected.to contain_file('/etc/munin/plugins/udp-statistics').with_ensure('link') }

      it 'renders munin-node.conf' do
        expect(subject).to contain_file('/etc/munin/munin-node.conf')
          .with_content(%r{^host_name #{os_facts[:networking]['fqdn']}$})
          .with_content(%r{^cidr_allow 10.35.31.1/32$})
          .with_content(%r{^host \*$})
      end

      context 'with an explicit interface and bind address' do
        let(:params) { super().merge(interface: 'ens3', bind_address: '10.35.0.1') }

        it { is_expected.to contain_file('/etc/munin/plugins/vnstat_ens3_monthly_rxtx') }
        it { is_expected.to contain_file('/etc/munin/plugin-conf.d/vnstat').with_content("[vnstat_ens3_monthly_rxtx]\nenv.estimate 1\n") }
        it { is_expected.to contain_file('/etc/munin/munin-node.conf').with_content(%r{^host 10.35.0.1$}) }
      end
    end
  end
end
