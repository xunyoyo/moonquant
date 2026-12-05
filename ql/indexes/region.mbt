// Ported from QuantLib v1.44 ql/indexes/region.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2014 StatPro Italia srl
//
// Ported from QuantLib v1.44 ql/indexes/region.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2014 StatPro Italia srl

///|
/// Geographical or economic region used to identify inflation applicability.
pub(all) enum Region {
  CustomRegion(String, String)
  AustraliaRegion
  EURegion
  FranceRegion
  UKRegion
  USRegion
  ZARegion
}

///|
fn Region::name_and_code(self : Region) -> (String, String) {
  match self {
    CustomRegion(name, code) => (name, code)
    AustraliaRegion => ("Australia", "AU")
    EURegion => ("EU", "EU")
    FranceRegion => ("France", "FR")
    UKRegion => ("UK", "UK")
    USRegion => ("USA", "US")
    ZARegion => ("South Africa", "ZA")
  }
}

///|
/// Returns the region's name.
pub fn Region::name(self : Region) -> String {
  let (name, _) = self.name_and_code()
  name
}

///|
/// Returns the region's code.
pub fn Region::code(self : Region) -> String {
  let (_, code) = self.name_and_code()
  code
}

///|
/// Compares regions by name, following QuantLib's region equality operators.
pub impl Eq for Region with fn equal(self, other) {
  self.name() == other.name()
}
