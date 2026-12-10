// Ported from QuantLib v1.44 ql/experimental/commodities/petroleumunitsofmeasure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
/// Each QuantLib petroleum unit owns static data shared by its instances.
fn petroleum_unit_of_measure(
  name : String,
  code : String,
  unit_type : Type,
  triangulation_unit : UnitOfMeasure,
) -> UnitOfMeasure {
  {
    data: Some({
      name,
      code,
      unit_type,
      triangulation_unit,
      rounding_: @math.Rounding::new(precision=0),
    }),
  }
}

///|
let barrel_unit : UnitOfMeasure = petroleum_unit_of_measure(
  "Barrels",
  "BBL",
  Volume,
  { data: None, },
)

///|
pub struct BarrelUnitOfMeasure {
  unit : UnitOfMeasure
}

///|
pub fn BarrelUnitOfMeasure::new() -> BarrelUnitOfMeasure {
  { unit: barrel_unit, }
}

///|
let metric_tonne_unit : UnitOfMeasure = petroleum_unit_of_measure(
  "Metric Tonnes",
  "MT",
  Mass,
  { data: None, },
)

///|
pub struct MTUnitOfMeasure {
  unit : UnitOfMeasure
}

///|
pub fn MTUnitOfMeasure::new() -> MTUnitOfMeasure {
  { unit: metric_tonne_unit, }
}

///|
let thousand_barrels_unit : UnitOfMeasure = petroleum_unit_of_measure(
  "1000 Barrels",
  "MB",
  Volume,
  barrel_unit,
)

///|
pub struct MBUnitOfMeasure {
  unit : UnitOfMeasure
}

///|
pub fn MBUnitOfMeasure::new() -> MBUnitOfMeasure {
  { unit: thousand_barrels_unit, }
}

///|
let gallon_unit : UnitOfMeasure = petroleum_unit_of_measure(
  "US Gallons",
  "GAL",
  Volume,
  barrel_unit,
)

///|
pub struct GallonUnitOfMeasure {
  unit : UnitOfMeasure
}

///|
pub fn GallonUnitOfMeasure::new() -> GallonUnitOfMeasure {
  { unit: gallon_unit, }
}

///|
let litre_unit : UnitOfMeasure = petroleum_unit_of_measure(
  "Litres",
  "l",
  Volume,
  barrel_unit,
)

///|
pub struct LitreUnitOfMeasure {
  unit : UnitOfMeasure
}

///|
pub fn LitreUnitOfMeasure::new() -> LitreUnitOfMeasure {
  { unit: litre_unit, }
}

///|
let kilolitre_unit : UnitOfMeasure = petroleum_unit_of_measure(
  "Kilolitres",
  "kl",
  Volume,
  barrel_unit,
)

///|
pub struct KilolitreUnitOfMeasure {
  unit : UnitOfMeasure
}

///|
pub fn KilolitreUnitOfMeasure::new() -> KilolitreUnitOfMeasure {
  { unit: kilolitre_unit, }
}

///|
let tokyo_kilolitre_unit : UnitOfMeasure = petroleum_unit_of_measure(
  "Tokyo Kilolitres",
  "KL_tk",
  Volume,
  barrel_unit,
)

///|
pub struct TokyoKilolitreUnitOfMeasure {
  unit : UnitOfMeasure
}

///|
pub fn TokyoKilolitreUnitOfMeasure::new() -> TokyoKilolitreUnitOfMeasure {
  { unit: tokyo_kilolitre_unit, }
}

///|
pub fn BarrelUnitOfMeasure::as_unit_of_measure(
  self : BarrelUnitOfMeasure,
) -> UnitOfMeasure {
  self.unit
}

///|
pub fn MTUnitOfMeasure::as_unit_of_measure(
  self : MTUnitOfMeasure,
) -> UnitOfMeasure {
  self.unit
}

///|
pub fn MBUnitOfMeasure::as_unit_of_measure(
  self : MBUnitOfMeasure,
) -> UnitOfMeasure {
  self.unit
}

///|
pub fn GallonUnitOfMeasure::as_unit_of_measure(
  self : GallonUnitOfMeasure,
) -> UnitOfMeasure {
  self.unit
}

///|
pub fn LitreUnitOfMeasure::as_unit_of_measure(
  self : LitreUnitOfMeasure,
) -> UnitOfMeasure {
  self.unit
}

///|
pub fn KilolitreUnitOfMeasure::as_unit_of_measure(
  self : KilolitreUnitOfMeasure,
) -> UnitOfMeasure {
  self.unit
}

///|
pub fn TokyoKilolitreUnitOfMeasure::as_unit_of_measure(
  self : TokyoKilolitreUnitOfMeasure,
) -> UnitOfMeasure {
  self.unit
}

///|
pub fn BarrelUnitOfMeasure::name(
  self : BarrelUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.name()
}

///|
pub fn BarrelUnitOfMeasure::code(
  self : BarrelUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.code()
}

///|
pub fn BarrelUnitOfMeasure::unit_type(
  self : BarrelUnitOfMeasure,
) -> Type raise @base.QlError {
  self.unit.unit_type()
}

///|
pub fn BarrelUnitOfMeasure::empty(self : BarrelUnitOfMeasure) -> Bool {
  self.unit.empty()
}

///|
pub fn BarrelUnitOfMeasure::rounding(
  self : BarrelUnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.unit.rounding()
}

///|
pub fn BarrelUnitOfMeasure::triangulation_unit_of_measure(
  self : BarrelUnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.unit.triangulation_unit_of_measure()
}

///|
pub fn MTUnitOfMeasure::name(
  self : MTUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.name()
}

///|
pub fn MTUnitOfMeasure::code(
  self : MTUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.code()
}

///|
pub fn MTUnitOfMeasure::unit_type(
  self : MTUnitOfMeasure,
) -> Type raise @base.QlError {
  self.unit.unit_type()
}

///|
pub fn MTUnitOfMeasure::empty(self : MTUnitOfMeasure) -> Bool {
  self.unit.empty()
}

///|
pub fn MTUnitOfMeasure::rounding(
  self : MTUnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.unit.rounding()
}

///|
pub fn MTUnitOfMeasure::triangulation_unit_of_measure(
  self : MTUnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.unit.triangulation_unit_of_measure()
}

///|
pub fn MBUnitOfMeasure::name(
  self : MBUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.name()
}

///|
pub fn MBUnitOfMeasure::code(
  self : MBUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.code()
}

///|
pub fn MBUnitOfMeasure::unit_type(
  self : MBUnitOfMeasure,
) -> Type raise @base.QlError {
  self.unit.unit_type()
}

///|
pub fn MBUnitOfMeasure::empty(self : MBUnitOfMeasure) -> Bool {
  self.unit.empty()
}

///|
pub fn MBUnitOfMeasure::rounding(
  self : MBUnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.unit.rounding()
}

///|
pub fn MBUnitOfMeasure::triangulation_unit_of_measure(
  self : MBUnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.unit.triangulation_unit_of_measure()
}

///|
pub fn GallonUnitOfMeasure::name(
  self : GallonUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.name()
}

///|
pub fn GallonUnitOfMeasure::code(
  self : GallonUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.code()
}

///|
pub fn GallonUnitOfMeasure::unit_type(
  self : GallonUnitOfMeasure,
) -> Type raise @base.QlError {
  self.unit.unit_type()
}

///|
pub fn GallonUnitOfMeasure::empty(self : GallonUnitOfMeasure) -> Bool {
  self.unit.empty()
}

///|
pub fn GallonUnitOfMeasure::rounding(
  self : GallonUnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.unit.rounding()
}

///|
pub fn GallonUnitOfMeasure::triangulation_unit_of_measure(
  self : GallonUnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.unit.triangulation_unit_of_measure()
}

///|
pub fn LitreUnitOfMeasure::name(
  self : LitreUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.name()
}

///|
pub fn LitreUnitOfMeasure::code(
  self : LitreUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.code()
}

///|
pub fn LitreUnitOfMeasure::unit_type(
  self : LitreUnitOfMeasure,
) -> Type raise @base.QlError {
  self.unit.unit_type()
}

///|
pub fn LitreUnitOfMeasure::empty(self : LitreUnitOfMeasure) -> Bool {
  self.unit.empty()
}

///|
pub fn LitreUnitOfMeasure::rounding(
  self : LitreUnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.unit.rounding()
}

///|
pub fn LitreUnitOfMeasure::triangulation_unit_of_measure(
  self : LitreUnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.unit.triangulation_unit_of_measure()
}

///|
pub fn KilolitreUnitOfMeasure::name(
  self : KilolitreUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.name()
}

///|
pub fn KilolitreUnitOfMeasure::code(
  self : KilolitreUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.code()
}

///|
pub fn KilolitreUnitOfMeasure::unit_type(
  self : KilolitreUnitOfMeasure,
) -> Type raise @base.QlError {
  self.unit.unit_type()
}

///|
pub fn KilolitreUnitOfMeasure::empty(self : KilolitreUnitOfMeasure) -> Bool {
  self.unit.empty()
}

///|
pub fn KilolitreUnitOfMeasure::rounding(
  self : KilolitreUnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.unit.rounding()
}

///|
pub fn KilolitreUnitOfMeasure::triangulation_unit_of_measure(
  self : KilolitreUnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.unit.triangulation_unit_of_measure()
}

///|
pub fn TokyoKilolitreUnitOfMeasure::name(
  self : TokyoKilolitreUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.name()
}

///|
pub fn TokyoKilolitreUnitOfMeasure::code(
  self : TokyoKilolitreUnitOfMeasure,
) -> String raise @base.QlError {
  self.unit.code()
}

///|
pub fn TokyoKilolitreUnitOfMeasure::unit_type(
  self : TokyoKilolitreUnitOfMeasure,
) -> Type raise @base.QlError {
  self.unit.unit_type()
}

///|
pub fn TokyoKilolitreUnitOfMeasure::empty(
  self : TokyoKilolitreUnitOfMeasure,
) -> Bool {
  self.unit.empty()
}

///|
pub fn TokyoKilolitreUnitOfMeasure::rounding(
  self : TokyoKilolitreUnitOfMeasure,
) -> @math.Rounding raise @base.QlError {
  self.unit.rounding()
}

///|
pub fn TokyoKilolitreUnitOfMeasure::triangulation_unit_of_measure(
  self : TokyoKilolitreUnitOfMeasure,
) -> UnitOfMeasure raise @base.QlError {
  self.unit.triangulation_unit_of_measure()
}
