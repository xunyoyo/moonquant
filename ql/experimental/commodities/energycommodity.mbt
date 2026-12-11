// Ported from QuantLib v1.44 ql/experimental/commodities/energycommodity.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/energycommodity.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
pub struct EnergyDailyPosition {
  mut date : @time.Date
  mut quantityAmount : Double
  mut payLegPrice : Double
  mut receiveLegPrice : Double
  mut riskDelta : Double
  mut unrealized : Bool
}

///|
pub fn EnergyDailyPosition::new(
  date : @time.Date,
  pay_leg_price : Double,
  receive_leg_price : Double,
  unrealized : Bool,
) -> EnergyDailyPosition {
  {
    date,
    quantityAmount: 0.0,
    payLegPrice: pay_leg_price,
    receiveLegPrice: receive_leg_price,
    riskDelta: 0.0,
    unrealized,
  }
}

///|
pub fn EnergyDailyPosition::set_date(
  self : EnergyDailyPosition,
  value : @time.Date,
) -> Unit {
  self.date = value
}

///|
pub fn EnergyDailyPosition::set_quantity_amount(
  self : EnergyDailyPosition,
  value : Double,
) -> Unit {
  self.quantityAmount = value
}

///|
pub fn EnergyDailyPosition::set_pay_leg_price(
  self : EnergyDailyPosition,
  value : Double,
) -> Unit {
  self.payLegPrice = value
}

///|
pub fn EnergyDailyPosition::set_receive_leg_price(
  self : EnergyDailyPosition,
  value : Double,
) -> Unit {
  self.receiveLegPrice = value
}

///|
pub fn EnergyDailyPosition::set_risk_delta(
  self : EnergyDailyPosition,
  value : Double,
) -> Unit {
  self.riskDelta = value
}

///|
pub fn EnergyDailyPosition::set_unrealized(
  self : EnergyDailyPosition,
  value : Bool,
) -> Unit {
  self.unrealized = value
}

///|
pub type EnergyDailyPositions = @sorted_map.SortedMap[
  @time.Date,
  EnergyDailyPosition,
]

///|
#derive(Eq, @debug.Debug)
pub(all) enum DeliverySchedule {
  Constant
  Window
  Hourly
  Daily
  Weekly
  Monthly
  Quarterly
  Yearly
}

///|
#derive(Eq, @debug.Debug)
pub(all) enum QuantityPeriodicity {
  Absolute
  PerHour
  PerDay
  PerWeek
  PerMonth
  PerQuarter
  PerYear
}

///|
#derive(Eq, @debug.Debug)
pub(all) enum PaymentSchedule {
  WindowSettlement
  MonthlySettlement
  QuarterlySettlement
  YearlySettlement
}

///|
pub struct EnergyCommodityArguments {
  mut currency : @currency.Currency
  mut unitOfMeasure : UnitOfMeasure
}

///|
pub fn EnergyCommodityArguments::new() -> EnergyCommodityArguments raise @base.QlError {
  { currency: Default::default(), unitOfMeasure: UnitOfMeasure::new(), }
}

///|
pub impl @valuation.PricingEngineArguments for EnergyCommodityArguments with fn validate(
  _self,
) {
  ()
}

///|
pub struct EnergyCommodityResults {
  instrument_results : @valuation.InstrumentResults
  mut npv : Double
  mut currency : @currency.Currency
  mut unitOfMeasure : UnitOfMeasure
}

///|
pub fn EnergyCommodityResults::new() -> EnergyCommodityResults raise @base.QlError {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    npv: @base.null(),
    currency: Default::default(),
    unitOfMeasure: UnitOfMeasure::new(),
  }
}

///|
pub fn EnergyCommodityResults::npv(self : EnergyCommodityResults) -> Double {
  self.npv
}

///|
pub fn EnergyCommodityResults::set_npv(
  self : EnergyCommodityResults,
  value : Double,
) -> Unit {
  self.npv = value
}

///|
pub impl @valuation.PricingEngineResults for EnergyCommodityResults with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(self.instrument_results)
}

///|
pub impl @valuation.InstrumentEngineResults for EnergyCommodityResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
/// Typed engine family corresponding to C++ `EnergyCommodity::engine`.
pub(open) trait EnergyCommodityEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    EnergyCommodityArguments,
    EnergyCommodityResults,
  ]
}

///|
pub struct EnergyCommodityBase {
  commodity_base : CommodityBase
  commodity_type_ : CommodityType
}

///|
pub fn EnergyCommodityBase::new(
  commodity_type : CommodityType,
  secondary_costs : SecondaryCosts?,
) -> EnergyCommodityBase raise @base.QlError {
  {
    commodity_base: CommodityBase::new(secondary_costs),
    commodity_type_: commodity_type,
  }
}

///|
pub fn EnergyCommodityBase::commodity_base(
  self : EnergyCommodityBase,
) -> CommodityBase {
  self.commodity_base
}

///|
pub fn EnergyCommodityBase::commodityType(
  self : EnergyCommodityBase,
) -> CommodityType {
  self.commodity_type_
}

///|
pub(open) trait EnergyCommodity: Commodity {
  fn energy_commodity_base(Self) -> EnergyCommodityBase
  fn quantity(Self) -> Quantity raise @base.QlError
  fn commodityType(Self) -> CommodityType = _
  fn setup_arguments(Self, EnergyCommodityArguments) -> Unit raise = _
  fn fetch_results(Self, EnergyCommodityResults) -> Unit raise = _
  fn set_pricing_engine(Self, &EnergyCommodityEngine) -> Unit raise @base.QlError = _
}

///|
impl EnergyCommodity with fn commodityType(self) {
  self.energy_commodity_base().commodityType()
}

///|
impl EnergyCommodity with fn setup_arguments(_self, _arguments) {
  ()
}

///|
impl EnergyCommodity with fn fetch_results(self, results) raise {
  @valuation.InstrumentBase::set_results(
    Commodity::commodity_base(self).instrument_base(),
    results.instrument_results,
  )
}

///|
/// Binds a typed energy engine to this commodity. The family trait supplies
/// the compile-time engine type corresponding to C++ `EnergyCommodity::engine`.
impl EnergyCommodity with fn set_pricing_engine(self, engine) raise {
  let binding = @valuation.EngineBinding::new(
    engine,
    EnergyCommodityEngine::core(engine),
    fn(arguments) raise { self.setup_arguments(arguments) },
    fn(results) raise { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
/// Converts a commodity unit. This is protected in C++ and public for derived
/// commodities to reuse, following K0016.
pub fn EnergyCommodityBase::calculateUomConversionFactor(
  _self : EnergyCommodityBase,
  commodity_type : CommodityType,
  from_unit : UnitOfMeasure,
  to_unit : UnitOfMeasure,
) -> Double raise @base.QlError {
  if from_unit != to_unit {
    UnitOfMeasureConversionManager::instance()
    .lookup(commodity_type, from_unit, to_unit)
    .conversionFactor()
  } else {
    1.0
  }
}

///|
/// Converts a currency. This is protected in C++ and public for derived
/// commodities to reuse, following K0016.
pub fn EnergyCommodityBase::calculateFxConversionFactor(
  _self : EnergyCommodityBase,
  from_currency : @currency.Currency,
  to_currency : @currency.Currency,
  evaluation_date : @time.Date,
) -> Double raise @base.QlError {
  if from_currency != to_currency {
    let rate = @money.ExchangeRateManager::instance().lookup(
      from_currency,
      to_currency,
      date=evaluation_date,
    )
    if from_currency == rate.target() {
      1.0 / rate.rate()
    } else {
      rate.rate()
    }
  } else {
    1.0
  }
}

///|
/// Computes the commodity unit cost in the configured base currency and unit.
pub fn EnergyCommodityBase::calculateUnitCost(
  self : EnergyCommodityBase,
  commodity_type : CommodityType,
  unit_cost : CommodityUnitCost,
  evaluation_date : @time.Date,
) -> Double raise @base.QlError {
  let amount = unit_cost.amount()
  if amount.value() != 0.0 {
    let settings = CommoditySettings::instance()
    let uom_factor = self.calculateUomConversionFactor(
      commodity_type,
      unit_cost.unitOfMeasure(),
      settings.unitOfMeasure(),
    )
    let fx_factor = self.calculateFxConversionFactor(
      amount.currency(),
      settings.currency(),
      evaluation_date,
    )
    amount.value() * uom_factor * fx_factor
  } else {
    0.0
  }
}

///|
/// Recalculates the protected secondary-cost amounts in the configured currency.
pub fn EnergyCommodityBase::calculateSecondaryCostAmounts(
  self : EnergyCommodityBase,
  commodity_type : CommodityType,
  total_quantity_value : Double,
  evaluation_date : @time.Date,
) -> Unit raise @base.QlError {
  let commodity_base = self.commodity_base
  commodity_base.clear_secondary_cost_amounts()
  match commodity_base.secondary_costs() {
    None => ()
    Some(costs) =>
      try {
        let base_currency = CommoditySettings::instance().currency()
        for name, cost in costs {
          match cost {
            UnitCost(unit_cost) => {
              let value = self.calculateUnitCost(
                  commodity_type, unit_cost, evaluation_date,
                ) *
                total_quantity_value
              commodity_base.set_secondary_cost_amount(
                name,
                @money.Money::new(base_currency, value),
              )
            }
            Amount(amount) => {
              let factor = self.calculateFxConversionFactor(
                amount.currency(),
                base_currency,
                evaluation_date,
              )
              commodity_base.set_secondary_cost_amount(
                name,
                @money.Money::new(base_currency, amount.value() * factor),
              )
            }
            Other(_) => ()
          }
        }
      } catch {
        error =>
          @base.ql_fail("error calculating secondary costs: " + error.message())
      }
  }
}
