# frozen_string_literal: true

# Whether the gateway is in maintenance mode. The state is written by the
# `maintenance` command to /var/lib/ffnord/maintenance (0 = off, otherwise
# the Unix timestamp when it was switched on).
Facter.add(:ffnord_maintenance) do
  confine { File.exist?('/var/lib/ffnord/maintenance') }
  setcode do
    File.read('/var/lib/ffnord/maintenance').strip.to_i.positive?
  end
end
