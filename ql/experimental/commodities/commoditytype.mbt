// Ported from QuantLib v1.44 `ql/experimental/commodities/commoditytype.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
priv struct Data {
  name : String
  code : String
}

///|
let commodity_types : Ref[Map[String, Data]] = Ref(Map([], capacity=0))

///|
struct CommodityType {
  data : Data?
}

///|
/// Creates an empty placeholder or a commodity identified by name and code.
pub fn CommodityType::new(
  name? : String,
  code? : String,
) -> CommodityType raise @base.QlError {
  match (name, code) {
    (None, None) => CommodityType::{ data: None, }
    (Some(name), Some(code)) =>
      match commodity_types.val.get(code) {
        Some(data) => CommodityType::{ data: Some(data), }
        None => {
          let data = Data::{ name, code, }
          commodity_types.val.set(code, data)
          CommodityType::{ data: Some(data), }
        }
      }
    _ => @base.ql_fail("commodity name and code must be provided together")
  }
}

///|
/// Returns the commodity code.
pub fn CommodityType::code(self : CommodityType) -> String raise @base.QlError {
  match self.data {
    Some(data) => data.code
    None => @base.ql_fail("empty commodity type has no code")
  }
}

///|
/// Returns the commodity name.
pub fn CommodityType::name(self : CommodityType) -> String raise @base.QlError {
  match self.data {
    Some(data) => data.name
    None => @base.ql_fail("empty commodity type has no name")
  }
}

///|
/// Reports whether this is an empty placeholder.
pub fn CommodityType::empty(self : CommodityType) -> Bool {
  self.data is None
}

///|
pub impl Eq for CommodityType with fn equal(self, other) {
  match (self.data, other.data) {
    (Some(left), Some(right)) => left.code == right.code
    _ => false
  }
}

///|
pub impl Show for CommodityType with fn output(self, logger) {
  match self.data {
    Some(data) => logger.write_string(data.code)
    None => logger.write_string("null commodity type")
  }
}

///|
struct NullCommodityType {
  commodity : CommodityType
}

///|
/// Creates the null commodity type with code and name `<NULL>`.
pub fn NullCommodityType::new() -> NullCommodityType raise @base.QlError {
  { commodity: CommodityType::new(name="<NULL>", code="<NULL>"), }
}

///|
pub fn NullCommodityType::code(
  self : NullCommodityType,
) -> String raise @base.QlError {
  self.commodity.code()
}

///|
pub fn NullCommodityType::name(
  self : NullCommodityType,
) -> String raise @base.QlError {
  self.commodity.name()
}

///|
pub fn NullCommodityType::empty(self : NullCommodityType) -> Bool {
  self.commodity.empty()
}

///|
/// Views this null type as its `CommodityType` base value.
pub fn NullCommodityType::as_commodity_type(
  self : NullCommodityType,
) -> CommodityType {
  self.commodity
}

///|
pub impl Eq for NullCommodityType with fn equal(self, other) {
  self.commodity == other.commodity
}

///|
pub impl Show for NullCommodityType with fn output(self, logger) {
  Show::output(self.commodity, logger)
}
