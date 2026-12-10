// Ported from QuantLib v1.44 ql/experimental/commodities/unitofmeasure.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/unitofmeasure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
#derive(Eq)
pub(all) enum Type {
  Mass
  Volume
  Energy
  Quantity
}

///|
priv struct UnitOfMeasureData {
  name : String
  code : String
  unit_type : Type
  triangulation_unit : UnitOfMeasure
  rounding_ : @math.Rounding
}

///|
pub struct UnitOfMeasure {
  priv data : UnitOfMeasureData?
}

///|
let units_of_measure : Ref[Map[String, UnitOfMeasureData]] = Ref(
  Map([], capacity=0),
)

///|
pub fn UnitOfMeasure::new(
  name? : String,
  code? : String,
  unit_type? : Type,
) -> UnitOfMeasure raise @base.QlError {
  match (name, code, unit_type) {
    (None, None, None) => { data: None, }
    (Some(name), Some(code), Some(unit_type)) =>
      match units_of_measure.val.get(name) {
        Some(data) => { data: Some(data), }
        None => {
          let data : UnitOfMeasureData = {
            name,
            code,
            unit_type,
            triangulation_unit: { data: None, },
            rounding_: @math.Rounding::new(precision=0),
          }
          units_of_measure.val.set(name, data)
          { data: Some(data), }
        }
      }
    _ => @base.ql_fail("unit of measure fields must be provided together")
  }
}

///|
fn UnitOfMeasure::checked_data(
  self : UnitOfMeasure,
) -> UnitOfMeasureData raise @base.QlError {
  match self.data {
    Some(data) => data
    None => @base.ql_fail("empty unit of measure")
  }
}

///|
pub fn UnitOfMeasure::name(self : UnitOfMeasure) -> String raise @base.QlError {
  self.checked_data().name
}

///|
pub fn UnitOfMeasure::code(self : UnitOfMeasure) -> String raise @base.QlError {
  self.checked_data().code
}

///|
pub fn UnitOfMeasure::unit_type(
  self : UnitOfMeasure,
) -> Type raise @base.QlError {
  self.checked_data().unit_type
}

///|
pub fn UnitOfMeasure::empty(self : UnitOfMeasure) -> Bool {
  self.data is None
}

///|
pub fn UnitOfMeasure::rounding(
  self : UnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.checked_data().rounding_
}

///|
pub fn UnitOfMeasure::triangulation_unit_of_measure(
  self : UnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.checked_data().triangulation_unit
}

///|
pub impl Eq for UnitOfMeasure with fn equal(self, other) {
  let left_data : UnitOfMeasureData? = self.data
  let right_data : UnitOfMeasureData? = other.data
  match (left_data, right_data) {
    (Some(left), Some(right)) => left.code == right.code
    _ => false
  }
}

///|
pub impl Show for UnitOfMeasure with fn output(self, out) {
  match self.data {
    Some(data) => out.write_string(data.code)
    None => out.write_string("null unit of measure")
  }
}

///|
pub struct LotUnitOfMeasure {
  unit : UnitOfMeasure
}

///|
/// QuantLib's built-in Lot has its own static data outside the name registry.
let lot_unit_data : UnitOfMeasureData = {
  name: "Lot",
  code: "Lot",
  unit_type: Quantity,
  triangulation_unit: { data: None, },
  rounding_: @math.Rounding::new(precision=0),
}

///|
pub fn LotUnitOfMeasure::new() -> LotUnitOfMeasure {
  { unit: UnitOfMeasure::{ data: Some(lot_unit_data), }, }
}

///|
pub fn LotUnitOfMeasure::as_unit_of_measure(
  self : LotUnitOfMeasure,
) -> UnitOfMeasure {
  self.unit
}

///|
pub fn LotUnitOfMeasure::name(
  self : LotUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.name()
}

///|
pub fn LotUnitOfMeasure::code(
  self : LotUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.code()
}

///|
pub fn LotUnitOfMeasure::unit_type(
  self : LotUnitOfMeasure,
) -> Type raise @base.QlError {
  self.unit.unit_type()
}

///|
pub fn LotUnitOfMeasure::empty(self : LotUnitOfMeasure) -> Bool {
  self.unit.empty()
}

///|
pub fn LotUnitOfMeasure::rounding(
  self : LotUnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.unit.rounding()
}

///|
pub fn LotUnitOfMeasure::triangulation_unit_of_measure(
  self : LotUnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.unit.triangulation_unit_of_measure()
}
