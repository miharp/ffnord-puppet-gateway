# @summary Firewall zone: `mesh` (bridges, tunnels), `wan` (uplink devices) or `bat` (batman interfaces).
type Ffnord::Firewall::Chain = Enum['mesh', 'wan', 'bat']
