# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::firewall::service' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }
      let(:title) { 'web' }

      context 'with defaults' do
        it { is_expected.to compile.with_all_deps }

        it 'accepts the whole protocol without ports' do
          expect(subject).to contain_file('/etc/iptables.d/500-Allow-web')
            .with_content("# Allow service web\nip46tables -A mesh-input -p tcp -j ACCEPT -m comment --comment 'web'\n")
        end
      end

      context 'with ports on several zones and protocols' do
        let(:params) { { ports: [80, '8000-8010'], protos: %w[tcp udp], chains: %w[mesh wan], source: '192.0.2.1' } }

        it 'writes one rule per combination' do
          content = catalogue.resource('File', '/etc/iptables.d/500-Allow-web')[:content]
          expect(content.lines.grep(%r{^ip46tables}).size).to eq(8)
          expect(content).to include("ip46tables -A wan-input -p udp -m udp --dport 8000-8010 -s 192.0.2.1 -j ACCEPT -m comment --comment 'web'\n")
        end
      end

      context 'with rate limiting' do
        let(:params) { { ports: [22], rate_limit: true, rate_limit_seconds: 60, rate_limit_hitcount: 3 } }

        it { is_expected.to contain_file('/etc/iptables.d/500-Allow-web').with_content(%r{^rate_limit46 "web" 60 3 -A mesh-input -p tcp -m tcp --dport 22$}) }
      end

      context 'with an unknown protocol' do
        let(:params) { { protos: ['icmp'] } }

        it { is_expected.to compile.and_raise_error(%r{Ffnord::Firewall::Proto}) }
      end
    end
  end
end
