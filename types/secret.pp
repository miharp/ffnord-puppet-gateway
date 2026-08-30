# @summary A secret that may be passed plain or wrapped in `Sensitive`.
type Ffnord::Secret = Variant[String[1], Sensitive[String[1]]]
