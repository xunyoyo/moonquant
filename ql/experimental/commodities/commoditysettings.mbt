// Ported from QuantLib v1.44 ql/experimental/commodities/commoditysettings.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/commoditysettings.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
pub struct CommoditySettings {
  mut currency_ : @currency.Currency
  mut unit_of_measure_ : UnitOfMeasure
}

///|
let commodity_settings_instance : Ref[CommoditySettings?] = Ref(None)

///|
pub fn CommoditySettings::instance() -> CommoditySettings {
  match commodity_settings_instance.val {
    Some(settings) => settings
    None => {
      let settings : CommoditySettings = {
        currency_: @currencies.usd_currency(),
        unit_of_measure_: BarrelUnitOfMeasure::new().as_unit_of_measure(),
      }
      commodity_settings_instance.val = Some(settings)
      settings
    }
  }
}

///|
pub fn CommoditySettings::currency(
  self : CommoditySettings,
) -> @currency.Currency {
  self.currency_
}

///|
pub fn CommoditySettings::set_currency(
  self : CommoditySettings,
  currency : @currency.Currency,
) -> Unit {
  self.currency_ = currency
}

///|
pub fn CommoditySettings::unitOfMeasure(
  self : CommoditySettings,
) -> UnitOfMeasure {
  self.unit_of_measure_
}

///|
pub fn CommoditySettings::set_unit_of_measure(
  self : CommoditySettings,
  unit : UnitOfMeasure,
) -> Unit {
  self.unit_of_measure_ = unit
}
