# @summary Short lower case code of a community, e.g. `ffgc`.
#
# It is used in interface names (`br-<code>`, `bat-<code>`,
# `dummy-<code>`), so it is limited to eight characters.
type Ffnord::Mesh_code = Pattern[/\A[a-z][a-z0-9]{1,7}\z/]
