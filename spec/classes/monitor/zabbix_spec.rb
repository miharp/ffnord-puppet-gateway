# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::monitor::zabbix' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS + FfnordSpec::MESH }
      let(:params) { { server: '10.35.31.1' } }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_package('zabbix-agent') }
      it { is_expected.to contain_service('zabbix-agent').with_ensure('running') }
      it { is_expected.to contain_file('/opt/bin/zabbix/scripts').with_source('puppet:///modules/ffnord/zabbix').with_recurse(true) }
      it { is_expected.to contain_file('/etc/sudoers.d/20-zabbix-ffnord').with_validate_cmd('/usr/sbin/visudo -cf %') }
      it { is_expected.to contain_file('/etc/iptables.d/500-Allow-zabbix').with_content(%r{--dport 10050 -s 10.35.31.1 -j ACCEPT}) }

      it 'points the agent at the server' do
        expect(subject).to contain_file('/etc/zabbix/zabbix_agentd.conf.d/gw_monitoring.conf')
          .with_content(%r{^Server=10.35.31.1$})
          .with_content(%r{^ServerActive=10.35.31.1$})
          .with_content(%r{^Hostname=#{os_facts[:networking]['fqdn']}$})
      end

      it 'realizes the checks of the services' do
        expect(subject).to contain_file('/etc/zabbix/zabbix_agentd.conf.d/userparameter_check-dns.conf')
          .with_content("UserParameter=check-dns_all,/opt/bin/zabbix/scripts/check-dns.sh all\n")
        expect(subject).to contain_file('/etc/zabbix/zabbix_agentd.conf.d/userparameter_ffgc_gwmode.conf')
          .with_content("UserParameter=batman-gateway-mode-enabled_ffgc,sudo /opt/bin/zabbix/scripts/batman-gateway-mode-enabled.sh ffgc\n")
        expect(subject).to contain_file('/etc/zabbix/zabbix_agentd.conf.d/userparameter_ffgc_free_dhcppool.conf')
          .with_content("UserParameter=dhcp-pool-usage_ffgc_free,/opt/bin/zabbix/scripts/dhcp-pool-usage.sh ffgc free\n")
        expect(subject).to contain_file('/etc/zabbix/zabbix_agentd.conf.d/userparameter_ffgc_fastdcons.conf')
          .with_content("UserParameter=fastd_connections_ffgc,sudo /opt/bin/zabbix/scripts/fastd_connections.sh ffgc ffgc\n")
        expect(subject).to contain_file('/etc/zabbix/zabbix_agentd.conf.d/userparameter_ffgc_used_dhcppool.conf')
          .with_content("UserParameter=dhcp-pool-usage_ffgc_used,/opt/bin/zabbix/scripts/dhcp-pool-usage.sh ffgc used\n")
        expect(subject).to contain_file('/etc/zabbix/zabbix_agentd.conf.d/userparameter_ip_conntrack_count.conf')
      end
    end
  end
end
