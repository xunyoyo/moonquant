// Ported from QuantLib v1.44 ql/experimental/commodities/unitofmeasureconversion.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/unitofmeasureconversion.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall
// Copyright (C) 2009 StatPro Italia srl

///|
#derive(Eq, @debug.Debug)
pub(all) enum UnitOfMeasureConversionType {
  Direct
  Derived
}

///|
pub struct UnitOfMeasureConversion {
  commodity_type_ : CommodityType
  source_ : UnitOfMeasure
  target_ : UnitOfMeasure
  conversion_factor_ : Double
  type_ : UnitOfMeasureConversionType
  code_ : String
  chain_ : (UnitOfMeasureConversion, UnitOfMeasureConversion)?
}

///|
pub impl Default for UnitOfMeasureConversion with fn default() {
  {
    commodity_type_: { data: None, },
    source_: { data: None, },
    target_: { data: None, },
    conversion_factor_: 0.0,
    type_: Direct,
    code_: "",
    chain_: None,
  }
}

///|
pub fn UnitOfMeasureConversion::new(
  commodity_type : CommodityType,
  source : UnitOfMeasure,
  target : UnitOfMeasure,
  conversion_factor : Double,
) -> UnitOfMeasureConversion raise @base.QlError {
  {
    commodity_type_: commodity_type,
    source_: source,
    target_: target,
    conversion_factor_: conversion_factor,
    type_: Direct,
    code_: commodity_type.name() + source.code() + target.code(),
    chain_: None,
  }
}

///|
pub fn UnitOfMeasureConversion::source(
  self : UnitOfMeasureConversion,
) -> UnitOfMeasure {
  self.source_
}

///|
pub fn UnitOfMeasureConversion::target(
  self : UnitOfMeasureConversion,
) -> UnitOfMeasure {
  self.target_
}

///|
pub fn UnitOfMeasureConversion::commodityType(
  self : UnitOfMeasureConversion,
) -> CommodityType {
  self.commodity_type_
}

///|
pub fn UnitOfMeasureConversion::type_(
  self : UnitOfMeasureConversion,
) -> UnitOfMeasureConversionType {
  self.type_
}

///|
pub fn UnitOfMeasureConversion::conversionFactor(
  self : UnitOfMeasureConversion,
) -> Double {
  self.conversion_factor_
}

///|
pub fn UnitOfMeasureConversion::code(self : UnitOfMeasureConversion) -> String {
  self.code_
}

///|
pub fn UnitOfMeasureConversion::convert(
  self : UnitOfMeasureConversion,
  quantity : Quantity,
) -> Quantity raise @base.QlError {
  match (self.type_, self.chain_) {
    (Direct, _) =>
      if quantity.unitOfMeasure() == self.source_ {
        Quantity::new(
          quantity.commodityType(),
          self.target_,
          quantity.amount() * self.conversion_factor_,
        )
      } else if quantity.unitOfMeasure() == self.target_ {
        Quantity::new(
          quantity.commodityType(),
          self.source_,
          quantity.amount() / self.conversion_factor_,
        )
      } else {
        @base.ql_fail("direct conversion not applicable")
      }
    (Derived, Some((first, second))) =>
      if quantity.unitOfMeasure() == first.source_ ||
        quantity.unitOfMeasure() == first.target_ {
        second.convert(first.convert(quantity))
      } else if quantity.unitOfMeasure() == second.source_ ||
        quantity.unitOfMeasure() == second.target_ {
        first.convert(second.convert(quantity))
      } else {
        @base.ql_fail("derived conversion factor not applicable")
      }
    _ => @base.ql_fail("unknown conversion-factor type")
  }
}

///|
pub fn UnitOfMeasureConversion::chain(
  first : UnitOfMeasureConversion,
  second : UnitOfMeasureConversion,
) -> UnitOfMeasureConversion raise @base.QlError {
  let mut source = first.source_
  let mut target = second.target_
  let factor = if first.source_ == second.source_ {
    source = first.target_
    target = second.target_
    second.conversion_factor_ / first.conversion_factor_
  } else if first.source_ == second.target_ {
    source = first.target_
    target = second.source_
    1.0 / (first.conversion_factor_ * second.conversion_factor_)
  } else if first.target_ == second.source_ {
    source = first.source_
    target = second.target_
    first.conversion_factor_ * second.conversion_factor_
  } else if first.target_ == second.target_ {
    source = first.source_
    target = second.source_
    first.conversion_factor_ / second.conversion_factor_
  } else {
    @base.ql_fail("conversion factors not chainable")
  }
  {
    commodity_type_: { data: None, },
    source_: source,
    target_: target,
    conversion_factor_: factor,
    type_: Derived,
    code_: "",
    chain_: Some((first, second)),
  }
}
