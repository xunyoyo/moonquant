// Ported from QuantLib v1.44 ql/experimental/commodities/commoditypricinghelpers.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/commoditypricinghelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
/// Stateless commodity pricing helper functions from QuantLib.
pub struct CommodityPricingHelper {}

///|
pub fn CommodityPricingHelper::new() -> CommodityPricingHelper {
  CommodityPricingHelper::{ }
}

///|
pub fn CommodityPricingHelper::calculateUomConversionFactor(
  commodity_type : CommodityType,
  from_unit_of_measure : UnitOfMeasure,
  to_unit_of_measure : UnitOfMeasure,
) -> Double raise @base.QlError {
  if to_unit_of_measure != from_unit_of_measure {
    UnitOfMeasureConversionManager::instance()
    .lookup(commodity_type, from_unit_of_measure, to_unit_of_measure)
    .conversionFactor()
  } else {
    1.0
  }
}

///|
pub fn CommodityPricingHelper::calculateFxConversionFactor(
  from_currency : @currency.Currency,
  to_currency : @currency.Currency,
  evaluation_date : @time.Date,
) -> Double raise @base.QlError {
  if from_currency != to_currency {
    let exchange_rate = @money.ExchangeRateManager::instance().lookup(
      from_currency,
      to_currency,
      date=evaluation_date,
      type_=@money.Direct,
    )
    if from_currency != exchange_rate.source() {
      1.0 / exchange_rate.rate()
    } else {
      exchange_rate.rate()
    }
  } else {
    1.0
  }
}

///|
pub fn CommodityPricingHelper::calculateUnitCost(
  commodity_type : CommodityType,
  unit_cost : CommodityUnitCost,
  base_currency : @currency.Currency,
  base_unit_of_measure : UnitOfMeasure,
  evaluation_date : @time.Date,
) -> Double raise @base.QlError {
  let amount = unit_cost.amount()
  if amount.value() != 0.0 {
    let uom_factor = CommodityPricingHelper::calculateUomConversionFactor(
      commodity_type,
      unit_cost.unitOfMeasure(),
      base_unit_of_measure,
    )
    let fx_factor = CommodityPricingHelper::calculateFxConversionFactor(
      amount.currency(),
      base_currency,
      evaluation_date,
    )
    amount.value() * uom_factor * fx_factor
  } else {
    0.0
  }
}

///|
pub fn CommodityPricingHelper::createPricingPeriods(
  start_date : @time.Date,
  end_date : @time.Date,
  quantity : Quantity,
  delivery_schedule : DeliverySchedule,
  qty_periodicity : QuantityPeriodicity,
  payment_term : PaymentTerm,
  pricing_periods : PricingPeriods,
) -> Unit raise @base.QlError {
  if delivery_schedule == Monthly {
    let period_quantity = if qty_periodicity == PerMonth {
      quantity
    } else {
      @base.ql_fail("Invalid period quantity/pricing period combination.")
    }
    let mut period_start_date = start_date
    while period_start_date < end_date {
      let period_end_date = @time.Date::sub_days(
        @time.Date::add_period(
          period_start_date,
          @time.Period::new(1, @time.Months),
        ),
        1,
      )
      let payment_date = payment_term.get_payment_date(period_end_date)
      pricing_periods.push(
        PricingPeriod::new(
          period_start_date, period_end_date, payment_date, period_quantity,
        ),
      )
      period_start_date = period_end_date.add_days(1)
    }
  } else if delivery_schedule == Daily {
    @base.ql_require(
      qty_periodicity == PerDay,
      "Invalid period quantity/pricing period combination.",
    )
    let mut period_start_date = start_date
    while period_start_date < end_date {
      let period_end_date = @time.Date::sub_days(
        @time.Date::add_period(
          period_start_date,
          @time.Period::new(1, @time.Months),
        ),
        1,
      )
      let period_quantity = quantity.multiply(
        period_end_date.days_since(period_start_date).to_double(),
      )
      let payment_date = payment_term.get_payment_date(period_end_date)
      pricing_periods.push(
        PricingPeriod::new(
          period_start_date, period_end_date, payment_date, period_quantity,
        ),
      )
      period_start_date = period_end_date.add_days(1)
    }
  }
}
