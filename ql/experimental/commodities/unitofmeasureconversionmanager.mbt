// Ported from QuantLib v1.44 ql/experimental/commodities/unitofmeasureconversionmanager.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/unitofmeasureconversionmanager.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall
// Copyright (C) 2009 StatPro Italia srl

///|
pub struct UnitOfMeasureConversionManager {
  priv data_ : Array[UnitOfMeasureConversion]
}

///|
let conversion_manager_instance : Ref[UnitOfMeasureConversionManager?] = Ref(
  None,
)

///|
pub fn UnitOfMeasureConversionManager::instance() -> UnitOfMeasureConversionManager raise @base.QlError {
  match conversion_manager_instance.val {
    Some(manager) => manager
    None => {
      let manager = { data_: [], }
      conversion_manager_instance.val = Some(manager)
      manager.add_known_conversion_factors()
      manager
    }
  }
}

///|
fn conversions_match(
  conversion : UnitOfMeasureConversion,
  commodity_type : CommodityType,
  source : UnitOfMeasure,
  target : UnitOfMeasure,
) -> Bool {
  conversion.commodityType() == commodity_type &&
  (
    (conversion.source() == source && conversion.target() == target) ||
    (conversion.source() == target && conversion.target() == source)
  )
}

///|
pub fn UnitOfMeasureConversionManager::add(
  self : UnitOfMeasureConversionManager,
  conversion : UnitOfMeasureConversion,
) -> Unit {
  let mut existing = -1
  for index, item in self.data_ {
    if conversions_match(
        item,
        conversion.commodityType(),
        conversion.source(),
        conversion.target(),
      ) {
      existing = index
      break
    }
  }
  if existing >= 0 {
    ignore(self.data_.remove(existing))
  }
  self.data_.push(conversion)
}

///|
pub fn UnitOfMeasureConversionManager::clear(
  self : UnitOfMeasureConversionManager,
) -> Unit raise @base.QlError {
  self.data_.clear()
  self.add_known_conversion_factors()
}

///|
fn UnitOfMeasureConversionManager::add_known_conversion_factors(
  self : UnitOfMeasureConversionManager,
) -> Unit raise @base.QlError {
  let commodity = NullCommodityType::new().as_commodity_type()
  self.add(
    UnitOfMeasureConversion::new(
      commodity,
      MBUnitOfMeasure::new().as_unit_of_measure(),
      BarrelUnitOfMeasure::new().as_unit_of_measure(),
      1000.0,
    ),
  )
  self.add(
    UnitOfMeasureConversion::new(
      commodity,
      BarrelUnitOfMeasure::new().as_unit_of_measure(),
      GallonUnitOfMeasure::new().as_unit_of_measure(),
      42.0,
    ),
  )
  self.add(
    UnitOfMeasureConversion::new(
      commodity,
      GallonUnitOfMeasure::new().as_unit_of_measure(),
      MBUnitOfMeasure::new().as_unit_of_measure(),
      42000.0,
    ),
  )
  self.add(
    UnitOfMeasureConversion::new(
      commodity,
      LitreUnitOfMeasure::new().as_unit_of_measure(),
      GallonUnitOfMeasure::new().as_unit_of_measure(),
      3.78541,
    ),
  )
  self.add(
    UnitOfMeasureConversion::new(
      commodity,
      BarrelUnitOfMeasure::new().as_unit_of_measure(),
      LitreUnitOfMeasure::new().as_unit_of_measure(),
      158.987,
    ),
  )
  self.add(
    UnitOfMeasureConversion::new(
      commodity,
      KilolitreUnitOfMeasure::new().as_unit_of_measure(),
      BarrelUnitOfMeasure::new().as_unit_of_measure(),
      6.28981,
    ),
  )
  self.add(
    UnitOfMeasureConversion::new(
      commodity,
      TokyoKilolitreUnitOfMeasure::new().as_unit_of_measure(),
      BarrelUnitOfMeasure::new().as_unit_of_measure(),
      6.28981,
    ),
  )
}

///|
pub fn UnitOfMeasureConversionManager::lookup(
  self : UnitOfMeasureConversionManager,
  commodity_type : CommodityType,
  source : UnitOfMeasure,
  target : UnitOfMeasure,
  type_~ : UnitOfMeasureConversionType = Derived,
) -> UnitOfMeasureConversion raise @base.QlError {
  if type_ == Direct {
    self.direct_lookup(commodity_type, source, target)
  } else {
    let source_link = source.triangulation_unit_of_measure()
    if !source_link.empty() {
      if source_link == target {
        self.direct_lookup(commodity_type, source, source_link)
      } else {
        UnitOfMeasureConversion::chain(
          self.direct_lookup(commodity_type, source, source_link),
          self.lookup(commodity_type, source_link, target),
        )
      }
    } else {
      let target_link = target.triangulation_unit_of_measure()
      if !target_link.empty() {
        if source == target_link {
          self.direct_lookup(commodity_type, target_link, target)
        } else {
          UnitOfMeasureConversion::chain(
            self.lookup(commodity_type, source, target_link),
            self.direct_lookup(commodity_type, target_link, target),
          )
        }
      } else {
        self.smart_lookup(commodity_type, source, target, [])
      }
    }
  }
}

///|
fn UnitOfMeasureConversionManager::direct_lookup(
  self : UnitOfMeasureConversionManager,
  commodity_type : CommodityType,
  source : UnitOfMeasure,
  target : UnitOfMeasure,
) -> UnitOfMeasureConversion raise @base.QlError {
  for conversion in self.data_ {
    if conversions_match(conversion, commodity_type, source, target) {
      return conversion
    }
  }
  @base.ql_fail(
    "no direct conversion available from " +
    commodity_type.code() +
    " " +
    source.code() +
    " to " +
    target.code(),
  )
}

///|
fn UnitOfMeasureConversionManager::smart_lookup(
  self : UnitOfMeasureConversionManager,
  commodity_type : CommodityType,
  source : UnitOfMeasure,
  target : UnitOfMeasure,
  forbidden : Array[String],
) -> UnitOfMeasureConversion raise @base.QlError {
  self.direct_lookup(commodity_type, source, target) catch {
    _ => {
      let blocked = forbidden.copy()
      blocked.push(source.code())
      for conversion in self.data_ {
        if conversion.commodityType() == commodity_type &&
          (conversion.source() == source || conversion.target() == source) {
          let other = if source == conversion.source() {
            conversion.target()
          } else {
            conversion.source()
          }
          if !blocked.contains(other.code()) {
            try {
              let tail = self.smart_lookup(
                commodity_type, other, target, blocked,
              )
              return UnitOfMeasureConversion::chain(conversion, tail)
            } catch {
              _ => ()
            }
          }
        }
      }
      @base.ql_fail(
        "no conversion available for " +
        commodity_type.code() +
        " from " +
        source.code() +
        " to " +
        target.code(),
      )
    }
  }
}
