// Ported from QuantLib v1.44 ql/experimental/commodities/energyswap.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/energyswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
/// Energy swap instrument with shared EnergyCommodity state.
pub struct EnergySwap {
  priv energy_commodity_base : EnergyCommodityBase
  priv calendar_ : @time.Calendar
  priv pay_currency_ : @currency.Currency
  priv receive_currency_ : @currency.Currency
  priv pricing_periods_ : PricingPeriods
  priv mut daily_positions_ : EnergyDailyPositions
  priv mut payment_cash_flows_ : CommodityCashFlows
}

///|
/// C++ passes the pricing-period container by value. Keep a private snapshot so
/// later changes to the caller's array cannot alter the swap.
fn copy_pricing_periods(pricing_periods : PricingPeriods) -> PricingPeriods {
  pricing_periods.copy()
}

///|
/// Return an independent snapshot for the C++ const-reference accessor.
fn copy_daily_positions(
  positions : EnergyDailyPositions,
) -> EnergyDailyPositions {
  let snapshot : EnergyDailyPositions = @sorted_map.SortedMap([])
  for date, position in positions.iter2() {
    snapshot.set(date, {
      date: position.date,
      quantityAmount: position.quantityAmount,
      payLegPrice: position.payLegPrice,
      receiveLegPrice: position.receiveLegPrice,
      riskDelta: position.riskDelta,
      unrealized: position.unrealized,
    })
  }
  snapshot
}

///|
/// Return an independent snapshot for the C++ const-reference accessor.
fn copy_payment_cash_flows(
  cash_flows : CommodityCashFlows,
) -> CommodityCashFlows {
  let snapshot : CommodityCashFlows = @sorted_map.SortedMap([])
  for date, cash_flow in cash_flows.iter2() {
    snapshot.set(date, cash_flow)
  }
  snapshot
}

///|
pub fn EnergySwap::new(
  calendar : @time.Calendar,
  pay_currency : @currency.Currency,
  receive_currency : @currency.Currency,
  pricing_periods : PricingPeriods,
  commodity_type : CommodityType,
  secondary_costs : SecondaryCosts?,
) -> EnergySwap raise @base.QlError {
  {
    energy_commodity_base: EnergyCommodityBase::new(
      commodity_type, secondary_costs,
    ),
    calendar_: calendar,
    pay_currency_: pay_currency,
    receive_currency_: receive_currency,
    pricing_periods_: copy_pricing_periods(pricing_periods),
    daily_positions_: @sorted_map.SortedMap([]),
    payment_cash_flows_: @sorted_map.SortedMap([]),
  }
}

///|
pub fn EnergySwap::calendar(self : EnergySwap) -> @time.Calendar {
  self.calendar_
}

///|
pub fn EnergySwap::payCurrency(self : EnergySwap) -> @currency.Currency {
  self.pay_currency_
}

///|
pub fn EnergySwap::receiveCurrency(self : EnergySwap) -> @currency.Currency {
  self.receive_currency_
}

///|
pub fn EnergySwap::pricingPeriods(self : EnergySwap) -> PricingPeriods {
  copy_pricing_periods(self.pricing_periods_)
}

///|
/// Returns an independent snapshot in date order (energyswap.hpp:48, D0384).
pub fn EnergySwap::daily_positions(self : EnergySwap) -> EnergyDailyPositions {
  copy_daily_positions(self.daily_positions_)
}

///|
pub fn EnergySwap::dailyPositions(self : EnergySwap) -> EnergyDailyPositions {
  self.daily_positions()
}

///|
/// D0384 represents the dailyPositions additional result in
/// energybasisswap.cpp:298 and energyvanillaswap.cpp:258 as six date-ordered vectors.
fn EnergySwap::store_pricing_results(self : EnergySwap, npv : Double) -> Unit {
  let dates = []
  let quantities = []
  let pay_prices = []
  let receive_prices = []
  let risk_deltas = []
  let unrealized = []
  for date, position in self.daily_positions_.iter2() {
    dates.push(date.serial_number().to_double())
    quantities.push(position.quantityAmount)
    pay_prices.push(position.payLegPrice)
    receive_prices.push(position.receiveLegPrice)
    risk_deltas.push(position.riskDelta)
    unrealized.push(if position.unrealized { 1.0 } else { 0.0 })
  }
  self.energy_commodity_base
  .commodity_base()
  .instrument_base()
  .set_results(
    @valuation.InstrumentResults::new(value=npv, additional_results={
      "dailyPositions.date": Vector(dates),
      "dailyPositions.quantityAmount": Vector(quantities),
      "dailyPositions.payLegPrice": Vector(pay_prices),
      "dailyPositions.receiveLegPrice": Vector(receive_prices),
      "dailyPositions.riskDelta": Vector(risk_deltas),
      "dailyPositions.unrealized": Vector(unrealized),
    }),
  )
}

///|
pub fn EnergySwap::paymentCashFlows(self : EnergySwap) -> CommodityCashFlows {
  copy_payment_cash_flows(self.payment_cash_flows_)
}

///|
/// C++ protected: clear results before a derived swap reprices.
pub fn EnergySwap::clear_daily_positions(self : EnergySwap) -> Unit {
  self.daily_positions_ = @sorted_map.SortedMap([])
}

///|
/// C++ protected: store one calculated daily position.
pub fn EnergySwap::set_daily_position(
  self : EnergySwap,
  date : @time.Date,
  position : EnergyDailyPosition,
) -> Unit {
  self.daily_positions_.set(date, {
    date: position.date,
    quantityAmount: position.quantityAmount,
    payLegPrice: position.payLegPrice,
    receiveLegPrice: position.receiveLegPrice,
    riskDelta: position.riskDelta,
    unrealized: position.unrealized,
  })
}

///|
/// C++ protected: clear results before a derived swap reprices.
pub fn EnergySwap::clear_payment_cash_flows(self : EnergySwap) -> Unit {
  self.payment_cash_flows_ = @sorted_map.SortedMap([])
}

///|
/// C++ protected: store one calculated payment cash flow.
pub fn EnergySwap::set_payment_cash_flow(
  self : EnergySwap,
  date : @time.Date,
  cash_flow : CommodityCashFlow,
) -> Unit {
  self.payment_cash_flows_.set(date, cash_flow)
}

///|
pub fn EnergySwap::commodityType(
  self : EnergySwap,
) -> CommodityType raise @base.QlError {
  @base.ql_require(!self.pricing_periods_.is_empty(), "no pricing periods")
  self.pricing_periods_[0].quantity().commodityType()
}

///|
pub fn EnergySwap::quantity(self : EnergySwap) -> Quantity raise @base.QlError {
  @base.ql_require(!self.pricing_periods_.is_empty(), "no pricing periods")
  let first_quantity = self.pricing_periods_[0].quantity()
  let mut total_quantity_amount = 0.0
  for pricing_period in self.pricing_periods_ {
    total_quantity_amount += pricing_period.quantity().amount()
  }
  Quantity::new(
    first_quantity.commodityType(),
    first_quantity.unitOfMeasure(),
    total_quantity_amount,
  )
}

///|
pub fn EnergySwap::isExpired(self : EnergySwap) -> Bool raise @base.QlError {
  if self.pricing_periods_.is_empty() {
    true
  } else {
    @observe.Event::has_occurred(
      @observe.SimpleEvent::new(
        self.pricing_periods_[self.pricing_periods_.length() - 1].paymentDate(),
      ),
    )
  }
}

///|
pub impl @observe.Observable for EnergySwap with fn node(self) {
  @valuation.InstrumentBase::node(
    Commodity::commodity_base(self).instrument_base(),
  )
}

///|
pub impl @valuation.Instrument for EnergySwap with fn base(self) {
  Commodity::commodity_base(self).instrument_base()
}

///|
pub impl @valuation.Instrument for EnergySwap with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl Commodity for EnergySwap with fn commodity_base(self) {
  self.energy_commodity_base.commodity_base()
}

///|
pub impl EnergyCommodity for EnergySwap with fn energy_commodity_base(self) {
  self.energy_commodity_base
}

///|
pub impl EnergyCommodity for EnergySwap with fn quantity(self) raise {
  EnergySwap::quantity(self)
}

///|
