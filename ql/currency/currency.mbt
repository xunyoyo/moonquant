// Ported from QuantLib v1.44 ql/currency.hpp.
// Ported from QuantLib v1.44 ql/currency.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Decillion Pty(Ltd)
// Copyright (C) 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
priv struct CurrencyData {
  name : String
  code : String
  numeric_code : Int32
  symbol : String
  fraction_symbol : String
  fractions_per_unit : Int32
  rounding : @math.Rounding
  triangulation_currency : Currency
  minor_unit_codes : @sorted_set.SortedSet[String]
}

///|
pub struct Currency {
  priv data : CurrencyData?
}

///|
pub impl Default for Currency with fn default() {
  { data: None, }
}

///|
pub fn Currency::new(
  name : String,
  code : String,
  numeric_code : Int32,
  symbol : String,
  fraction_symbol : String,
  fractions_per_unit : Int32,
  rounding : @math.Rounding,
  triangulation_currency~ : Currency = Default::default(),
  minor_unit_codes~ : ArrayView[String] = [],
) -> Currency {
  let data : CurrencyData = {
    name,
    code,
    numeric_code,
    symbol,
    fraction_symbol,
    fractions_per_unit,
    rounding,
    triangulation_currency,
    minor_unit_codes: @sorted_set.SortedSet(minor_unit_codes),
  }
  { data: Some(data), }
}

///|
pub fn Currency::empty(self : Currency) -> Bool {
  self.data is None
}

///|
fn Currency::checked_data(self : Currency) -> CurrencyData raise @base.QlError {
  @base.ql_require(!self.empty(), "no currency data provided")
  self.data.unwrap()
}

///|
pub fn Currency::name(self : Currency) -> String raise @base.QlError {
  self.checked_data().name
}

///|
pub fn Currency::code(self : Currency) -> String raise @base.QlError {
  self.checked_data().code
}

///|
pub fn Currency::numeric_code(self : Currency) -> Int32 raise @base.QlError {
  self.checked_data().numeric_code
}

///|
pub fn Currency::symbol(self : Currency) -> String raise @base.QlError {
  self.checked_data().symbol
}

///|
pub fn Currency::fraction_symbol(self : Currency) -> String raise @base.QlError {
  self.checked_data().fraction_symbol
}

///|
pub fn Currency::fractions_per_unit(
  self : Currency,
) -> Int32 raise @base.QlError {
  self.checked_data().fractions_per_unit
}

///|
pub fn Currency::rounding(
  self : Currency,
) -> @math.Rounding raise @base.QlError {
  self.checked_data().rounding
}

///|
pub fn Currency::triangulation_currency(
  self : Currency,
) -> Currency raise @base.QlError {
  self.checked_data().triangulation_currency
}

///|
pub fn Currency::minor_unit_codes(
  self : Currency,
) -> Array[String] raise @base.QlError {
  self.checked_data().minor_unit_codes.to_array()
}

///|
pub impl Eq for Currency with fn equal(self, other) {
  match (self.data, other.data) {
    (None, None) => true
    (Some(left), Some(right)) => left.name == right.name
    _ => false
  }
}

///|
pub impl Show for Currency with fn output(self, logger) {
  match self.data {
    Some(data) => logger.write_string(data.code)
    None => logger.write_string("null currency")
  }
}
