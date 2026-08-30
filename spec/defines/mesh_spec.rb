# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::mesh' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }
      let(:title) { 'ffgc' }
      let(:params) { FfnordSpec::MESH_PARAMS }

      it { is_expected.to compile.with_all_deps }

      it 'creates the bridge' do
        expect(subject).to contain_ffnord__bridge('ffgc').with_mesh_name('Freifunk Gotham City')
        expect(subject).to contain_file('/etc/network/interfaces.d/ffgc-bridge')
          .with_content(%r{^auto br-ffgc$})
          .with_content(%r{^  address fd35:f308:a922::ff00$})
          .with_content(%r{^  netmask 64$})
          .with_content(%r{^  post-up   /sbin/ip -6 route replace fd35:f308:a922::/64 dev \$IFACE table 42$})
          .with_content(%r{^  address 10.35.0.1$})
          .with_content(%r{^  netmask 255.255.224.0$})
          .with_content(%r{^  post-up   /sbin/ip route replace 10.35.0.0/19 dev \$IFACE table 42$})
        expect(subject).to contain_exec('ffnord-ifup-br-ffgc').with_unless('/sbin/ip link show dev br-ffgc')
        expect(subject).to contain_ffnord__bridge('ffgc').that_comes_before('Class[ffnord::dhcpd]')
        expect(subject).to contain_file('/etc/iptables.d/100-device-br-ffgc').with_content(%r{-j mesh-input$})
        expect(subject).to contain_file('/etc/iptables.d/800-mesh-forward-ACCEPT-br-ffgc')
          .with_content(%r{^ip46tables -A mesh-forward -o br-ffgc -j ACCEPT$})
        expect(subject).to contain_exec('vnstat-add-br-ffgc')
      end

      it 'creates the batman interface after the bridge' do
        expect(subject).to contain_ffnord__batman_adv__interface('ffgc')
          .with_mesh_mac('de:ad:be:ef:de:ad').with_mesh_hop_penalty(60).that_requires('Ffnord::Bridge[ffgc]')
        expect(subject).to contain_file('/etc/network/interfaces.d/ffgc-batman')
          .with_content(%r{^iface bat-ffgc inet6 manual$})
          .with_content(%r{^  pre-up    /sbin/ip link set dev \$IFACE master br-ffgc$})
          .with_content(%r{^  pre-up    /usr/sbin/batctl meshif \$IFACE it 5000$})
          .with_content(%r{^  pre-up    /sbin/ip link set address de:ad:be:ef:de:ad dev dummy-ffgc$})
          .with_content(%r{^  up        /usr/sbin/batctl meshif \$IFACE hop_penalty 60$})
        expect(subject).to contain_file('/etc/iptables.d/100-device-bat-ffgc').with_content(%r{-j bat-input$})
        expect(subject).to contain_file_line('ffnord-bashrc-batctl-ffgc')
      end

      it 'creates the fastd instance' do
        expect(subject).to contain_ffnord__fastd__instance('ffgc').with_mesh_code('ffgc').with_fastd_port(11_280)
        expect(subject).to contain_file('/etc/fastd/ffgc-mvpn/fastd.conf')
          .with_content(%r{^interface "ffgc-mvpn";$})
          .with_content(%r{^method "salsa2012\+umac";$})
          .with_content(%r{^bind any:11280;$})
          .with_content(%r{^mtu 1280;$})
          .with_content(%r{^status socket "/run/fastd-status.ffgc-mvpn.sock";$})
          .with_content(%r{^  ip link set address de:ad:be:ff:de:ad dev \$INTERFACE$})
          .with_content(%r{^  batctl meshif bat-ffgc interface add \$INTERFACE$})
          .without_content(%r{on verify})
        expect(subject).to contain_file('/etc/fastd/ffgc-mvpn/secret.conf')
          .with_mode('0600').with_show_diff(false)
          .with_content(sensitive("secret \"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef\";\n"))
        expect(subject).to contain_vcsrepo('/etc/fastd/ffgc-mvpn/peers').with_source('https://git.example.net/ffgc/peers.git')
        expect(subject).to contain_service('fastd@ffgc-mvpn').with_ensure('running').that_requires('Ffnord::Batman_adv::Interface[ffgc]')
        expect(subject).to contain_service('fastd@ffgc-mvpn').that_requires('Exec[ffnord-fastd-daemon-reload]')
        expect(subject).to contain_file('/etc/iptables.d/500-Allow-fastd-ffgc')
          .with_content(%r{^ip46tables -A wan-input -p udp -m udp --dport 11280 -j ACCEPT})
      end

      it 'allows the mesh to use ntp' do
        expect(subject).to contain_concat__fragment('ffnord-ntp-allow-ffgc')
          .with_content(%r{^restrict 10.35.0.0 mask 255.255.224.0 nomodify notrap nopeer$})
          .with_content(%r{^restrict -6 fd35:f308:a922:: mask ffff:ffff:ffff:ffff:: nomodify notrap nopeer$})
      end

      it 'configures the DHCP pool' do
        expect(subject).to contain_file('/etc/dhcp/ffnord.d/br-ffgc.conf')
          .with_content(%r{^subnet 10.35.0.0 netmask 255.255.224.0 \{$})
          .with_content(%r{^  range 10.35.0.2 10.35.0.254;$})
          .with_content(%r{^  range 10.35.1.1 10.35.1.254;$})
          .with_content(%r{^  option domain-name "ffgc";$})
          .with_content(%r{^  option domain-name-servers 10.35.0.1, 10.35.5.1;$})
          .with_content(%r{^  option routers 10.35.0.1;$})
        expect(subject).to contain_concat__fragment('ffnord-dhcpd-subnet-br-ffgc')
          .with_content("include \"/etc/dhcp/ffnord.d/br-ffgc.conf\";\n")
      end

      it 'announces the IPv6 prefix' do
        expect(subject).to contain_concat__fragment('ffnord-radvd-br-ffgc')
          .with_content(%r{^interface br-ffgc$})
          .with_content(%r{^  prefix fd35:f308:a922::/64$})
          .with_content(%r{^  RDNSS fd35:f308:a922::ff00$})
      end

      it 'lets bind9 serve the mesh' do
        expect(subject).to contain_concat__fragment('ffnord-named-acl-listen4-ffgc').with_content("  10.35.0.1;\n")
        expect(subject).to contain_concat__fragment('ffnord-named-acl-listen6-ffgc').with_content("  fd35:f308:a922::ff00;\n")
        expect(subject).to contain_concat__fragment('ffnord-named-acl-query-ffgc')
          .with_content("  10.35.0.0/19;\n  fd35:f308:a922::/64;\n")
      end

      it 'configures the bird tables and peerings' do
        expect(subject).to contain_file('/etc/bird/ffnord.d/10-mesh-ffgc.conf')
          .with_content(%r{^ipv4 table mesh_ffgc4;$})
          .with_content(%r{^  route 10.35.0.0/16 reject;$})
          .with_content(%r{^template bgp local_mesh_ffgc4 from local_mesh4 \{$})
          .with_content(%r{^  source address 10.35.0.1;$})
          .with_content(%r{^protocol bgp local_ffgc_gc_gw14 from local_mesh_ffgc4 \{$})
          .with_content(%r{^  neighbor 10.35.5.1 as 65035;$})
          .with_content(%r{^ipv6 table mesh_ffgc6;$})
          .with_content(%r{^  route fd35:f308:a922::/64 via "br-ffgc";$})
          .with_content(%r{^  neighbor fd35:f308:a922::ff01 as 65035;$})
          .that_notifies('Service[bird]')
      end

      it 'declares the alfred instance virtually' do
        expect(subject).not_to contain_service('alfred@ffgc')
      end

      context 'without DHCP ranges' do
        let(:params) { super().merge(dhcp_ranges: []) }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.not_to contain_file('/etc/dhcp/ffnord.d/br-ffgc.conf') }
        it { is_expected.not_to contain_concat__fragment('ffnord-dhcpd-subnet-br-ffgc') }
        it { is_expected.not_to contain_concat__fragment('ffnord-dhcpd-interface-br-ffgc') }
      end

      context 'with fastd_verify and a Sensitive secret' do
        let(:params) { super().merge(fastd_verify: 'true', fastd_secret: sensitive('cafe'), mesh_mtu: 1426) }

        it { is_expected.to contain_file('/etc/fastd/ffgc-mvpn/fastd.conf').with_content(%r{^on verify "true";$}).with_content(%r{^mtu 1426;$}) }
        it { is_expected.to contain_file('/etc/fastd/ffgc-mvpn/secret.conf').with_content(sensitive("secret \"cafe\";\n")) }
      end

      context 'with a different mesh_code than the title' do
        let(:title) { 'gotham' }
        let(:params) { super().merge(mesh_code: 'ffgc') }

        it { is_expected.to contain_ffnord__bridge('ffgc') }
      end

      context 'without bird' do
        let(:pre_condition) do
          <<~PUPPET
            class { 'ffnord':
              router_id        => '10.35.0.1',
              icvpn_as         => 65035,
              wan_devices      => ['eth0'],
              bird_ipv4_manage => false,
              bird_ipv6_manage => false,
            }
          PUPPET
        end

        it { is_expected.to compile.with_all_deps }
        it { is_expected.not_to contain_ffnord__bird__mesh('ffgc') }
      end

      context 'with an invalid mesh code' do
        let(:title) { 'FF-GC' }

        it { is_expected.to compile.and_raise_error(%r{Ffnord::Mesh_code}) }
      end

      context 'without the ffnord class' do
        let(:pre_condition) { '' }

        it { is_expected.to compile.and_raise_error(%r{requires the ffnord class}) }
      end
    end
  end
end
