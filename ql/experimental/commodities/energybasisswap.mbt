// Ported from QuantLib v1.44 ql/experimental/commodities/energybasisswap.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/energybasisswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
/// State corresponding to the protected members of EnergyBasisSwap.
pub struct EnergyBasisSwapBase {
  energy_swap : EnergySwap
  spread_index_ : CommodityIndex?
  pay_index_ : CommodityIndex
  receive_index_ : CommodityIndex
  spread_to_pay_leg_ : Bool
  basis_ : CommodityUnitCost
  pay_leg_term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
  receive_leg_term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
  discount_term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub struct EnergyBasisSwap {
  base_ : EnergyBasisSwapBase
}

///|
pub(open) trait EnergyBasisSwapInstrument: EnergyCommodity {
  fn energy_basis_swap_base(Self) -> EnergyBasisSwapBase
  fn basis(Self) -> CommodityUnitCost
  fn payIndex(Self) -> CommodityIndex
  fn receiveIndex(Self) -> CommodityIndex
}

///|
pub fn EnergyBasisSwap::new(
  calendar : @time.Calendar,
  spread_index : CommodityIndex?,
  pay_index : CommodityIndex,
  receive_index : CommodityIndex,
  spread_to_pay_leg : Bool,
  pay_currency : @currency.Currency,
  receive_currency : @currency.Currency,
  pricing_periods : PricingPeriods,
  basis : CommodityUnitCost,
  commodity_type : CommodityType,
  secondary_costs : SecondaryCosts?,
  pay_leg_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  receive_leg_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  discount_term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> EnergyBasisSwap raise @base.QlError {
  {
    base_: EnergyBasisSwapBase::new(
      calendar, spread_index, pay_index, receive_index, spread_to_pay_leg, pay_currency,
      receive_currency, pricing_periods, basis, commodity_type, secondary_costs,
      pay_leg_term_structure, receive_leg_term_structure, discount_term_structure,
    ),
  }
}

///|
/// Initializes the protected state for derived instruments.
pub fn EnergyBasisSwapBase::new(
  calendar : @time.Calendar,
  spread_index : CommodityIndex?,
  pay_index : CommodityIndex,
  receive_index : CommodityIndex,
  spread_to_pay_leg : Bool,
  pay_currency : @currency.Currency,
  receive_currency : @currency.Currency,
  pricing_periods : PricingPeriods,
  basis : CommodityUnitCost,
  commodity_type : CommodityType,
  secondary_costs : SecondaryCosts?,
  pay_leg_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  receive_leg_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  discount_term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> EnergyBasisSwapBase raise @base.QlError {
  @base.ql_require(!pricing_periods.is_empty(), "no payment dates")
  let energy_swap = EnergySwap::new(
    calendar, pay_currency, receive_currency, pricing_periods, commodity_type, secondary_costs,
  )
  let node = @valuation.Instrument::base(energy_swap).node()
  if spread_index is Some(index) {
    @observe.Node::register_with(node, @observe.Observable::node(index))
  }
  @observe.Node::register_with(node, @observe.Observable::node(pay_index))
  @observe.Node::register_with(node, @observe.Observable::node(receive_index))
  {
    energy_swap,
    spread_index_: spread_index,
    pay_index_: pay_index,
    receive_index_: receive_index,
    spread_to_pay_leg_: spread_to_pay_leg,
    basis_: basis,
    pay_leg_term_structure_: pay_leg_term_structure,
    receive_leg_term_structure_: receive_leg_term_structure,
    discount_term_structure_: discount_term_structure,
  }
}

///|
pub fn EnergyBasisSwap::basis(self : EnergyBasisSwap) -> CommodityUnitCost {
  self.base_.basis_
}

///|
pub fn EnergyBasisSwap::payIndex(self : EnergyBasisSwap) -> CommodityIndex {
  self.base_.pay_index_
}

///|
pub fn EnergyBasisSwap::receiveIndex(self : EnergyBasisSwap) -> CommodityIndex {
  self.base_.receive_index_
}

///|
pub impl EnergyBasisSwapInstrument for EnergyBasisSwap with fn energy_basis_swap_base(
  self,
) {
  self.base_
}

///|
pub impl EnergyBasisSwapInstrument for EnergyBasisSwap with fn basis(self) {
  self.basis()
}

///|
pub impl EnergyBasisSwapInstrument for EnergyBasisSwap with fn payIndex(self) {
  self.payIndex()
}

///|
pub impl EnergyBasisSwapInstrument for EnergyBasisSwap with fn receiveIndex(
  self,
) {
  self.receiveIndex()
}

///|
pub fn EnergyBasisSwap::calendar(self : EnergyBasisSwap) -> @time.Calendar {
  EnergySwap::calendar(self.base_.energy_swap)
}

///|
pub fn EnergyBasisSwap::commodityType(
  self : EnergyBasisSwap,
) -> CommodityType raise @base.QlError {
  EnergySwap::commodityType(self.base_.energy_swap)
}

///|
pub fn EnergyBasisSwap::daily_positions(
  self : EnergyBasisSwap,
) -> EnergyDailyPositions {
  self.base_.energy_swap.daily_positions()
}

///|
pub fn EnergyBasisSwap::dailyPositions(
  self : EnergyBasisSwap,
) -> EnergyDailyPositions {
  self.daily_positions()
}

///|
pub fn EnergyBasisSwap::payCurrency(
  self : EnergyBasisSwap,
) -> @currency.Currency {
  EnergySwap::payCurrency(self.base_.energy_swap)
}

///|
pub fn EnergyBasisSwap::receiveCurrency(
  self : EnergyBasisSwap,
) -> @currency.Currency {
  EnergySwap::receiveCurrency(self.base_.energy_swap)
}

///|
pub fn EnergyBasisSwap::pricingPeriods(
  self : EnergyBasisSwap,
) -> PricingPeriods {
  EnergySwap::pricingPeriods(self.base_.energy_swap)
}

///|
pub fn EnergyBasisSwap::paymentCashFlows(
  self : EnergyBasisSwap,
) -> CommodityCashFlows {
  EnergySwap::paymentCashFlows(self.base_.energy_swap)
}

///|
pub fn EnergyBasisSwap::quantity(
  self : EnergyBasisSwap,
) -> Quantity raise @base.QlError {
  EnergySwap::quantity(self.base_.energy_swap)
}

///|
pub impl EnergyCommodity for EnergyBasisSwap with fn energy_commodity_base(self) {
  EnergyCommodity::energy_commodity_base(self.base_.energy_swap)
}

///|
pub impl EnergyCommodity for EnergyBasisSwap with fn quantity(self) raise {
  self.quantity()
}

///|
pub impl Commodity for EnergyBasisSwap with fn commodity_base(self) {
  EnergyCommodity::energy_commodity_base(self).commodity_base()
}

///|
pub impl @observe.Observable for EnergyBasisSwap with fn node(self) {
  @valuation.InstrumentBase::node(
    Commodity::commodity_base(self).instrument_base(),
  )
}

///|
pub impl @valuation.Instrument for EnergyBasisSwap with fn base(self) {
  Commodity::commodity_base(self).instrument_base()
}

///|
pub fn EnergyBasisSwap::isExpired(
  self : EnergyBasisSwap,
) -> Bool raise @base.QlError {
  self.base_.energy_swap.isExpired()
}

///|
pub impl @valuation.Instrument for EnergyBasisSwap with fn is_expired(self) raise {
  self.isExpired()
}

///|
fn check_energy_swap_index(
  commodity_base : CommodityBase,
  index : CommodityIndex,
  missing_forward_prices : String,
) -> Unit raise @base.QlError {
  if index.empty() {
    let missing_quotes = "index [" + index.name() + "] does not have any quotes"
    match index.forwardCurve() {
      Some(curve) if !curve.empty() =>
        commodity_base.add_pricing_error(
          Warning,
          missing_quotes + "; using forward prices from [" + curve.name() + "]",
        )
      _ => @base.ql_fail(missing_quotes + missing_forward_prices)
    }
  }
}

///|
fn swap_period_values(
  positions : EnergyDailyPositions,
  start_date : @time.Date,
  end_date : @time.Date,
  average_quantity : Double,
) -> (Double, Double) {
  let mut pay_value = 0.0
  let mut receive_value = 0.0
  if positions.get(start_date) is Some(_) {
    for _, position in positions.range(low=start_date, high=end_date) {
      position.quantityAmount = average_quantity
      position.riskDelta = (-position.payLegPrice + position.receiveLegPrice) *
        average_quantity
      pay_value += -position.payLegPrice * average_quantity
      receive_value += position.receiveLegPrice * average_quantity
    }
  }
  (pay_value, receive_value)
}

///|
pub impl @valuation.Instrument for EnergyBasisSwap with fn perform_calculations(
  self,
) raise {
  self.base_.perform_calculations()
}

///|
/// C++ protected calculation available to derived swaps.
pub fn EnergyBasisSwapBase::perform_calculations(
  self : EnergyBasisSwapBase,
) -> Unit raise @base.QlError {
  self.calculate_swap() catch {
    error => {
      Commodity::commodity_base(self.energy_swap).add_pricing_error(
        Error,
        error.message(),
      )
      raise error
    }
  }
}

///|
fn EnergyBasisSwapBase::calculate_swap(
  self : EnergyBasisSwapBase,
) -> Unit raise @base.QlError {
  let energy_swap = self.energy_swap
  let base = EnergyCommodity::energy_commodity_base(energy_swap)
  let commodity_base = base.commodity_base()
  let instrument = commodity_base.instrument_base()
  let periods = energy_swap.pricing_periods_
  let pay_index = self.pay_index_
  let receive_index = self.receive_index_
  check_energy_swap_index(commodity_base, pay_index, " or forward prices")
  check_energy_swap_index(commodity_base, receive_index, " or forward prices")
  instrument.set_results(@valuation.InstrumentResults::new(value=0.0))
  energy_swap.clear_daily_positions()
  energy_swap.clear_payment_cash_flows()
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let settings = CommoditySettings::instance()
  let base_currency = settings.currency()
  let base_unit = settings.unitOfMeasure()
  let quantity_uom_factor = base.calculateUomConversionFactor(
    periods[0].quantity().commodityType(),
    base_unit,
    periods[0].quantity().unitOfMeasure(),
  )
  let pay_uom_factor = base.calculateUomConversionFactor(
    pay_index.commodityType(),
    pay_index.unitOfMeasure(),
    base_unit,
  )
  let receive_uom_factor = base.calculateUomConversionFactor(
    receive_index.commodityType(),
    receive_index.unitOfMeasure(),
    base_unit,
  )
  let pay_index_fx = base.calculateFxConversionFactor(
    pay_index.currency(),
    base_currency,
    evaluation_date,
  )
  let receive_index_fx = base.calculateFxConversionFactor(
    receive_index.currency(),
    base_currency,
    evaluation_date,
  )
  let pay_currency = EnergySwap::payCurrency(energy_swap)
  let receive_currency = EnergySwap::receiveCurrency(energy_swap)
  let pay_leg_fx = base.calculateFxConversionFactor(
    base_currency, pay_currency, evaluation_date,
  )
  let receive_leg_fx = base.calculateFxConversionFactor(
    base_currency, receive_currency, evaluation_date,
  )
  let basis_uom_factor = base.calculateUomConversionFactor(
    periods[0].quantity().commodityType(),
    self.basis_.unitOfMeasure(),
    base_unit,
  )
  let basis_fx_factor = base.calculateFxConversionFactor(
    base_currency,
    self.basis_.amount().currency(),
    evaluation_date,
  )
  let basis_value = self.basis_.amount().value() *
    basis_uom_factor *
    basis_fx_factor

  let last_pay_date = pay_index.lastQuoteDate()
  let last_receive_date = receive_index.lastQuoteDate()
  if last_pay_date < evaluation_date.sub_days(1) {
    CommodityBase::add_pricing_error(
      commodity_base,
      Warning,
      "index [" +
      pay_index.name() +
      "] has last quote date of " +
      Show::to_string(@time.iso_date(last_pay_date)),
    )
  }
  if last_receive_date < evaluation_date.sub_days(1) {
    CommodityBase::add_pricing_error(
      commodity_base,
      Warning,
      "index [" +
      receive_index.name() +
      "] has last quote date of " +
      Show::to_string(@time.iso_date(last_receive_date)),
    )
  }
  let last_quote_date = if last_pay_date <= last_receive_date {
    last_pay_date
  } else {
    last_receive_date
  }

  let mut total_quantity = 0.0
  let mut npv = 0.0
  for period in periods {
    let start_date = EnergySwap::calendar(energy_swap).adjust(
      period.start_date(),
    )
    let mut date = start_date
    let mut day_count = 0
    while date <= period.end_date() {
      let pay_quote = if date <= last_quote_date {
        pay_index.fixing(date)
      } else {
        pay_index.forwardPrice(date)
      }
      let receive_quote = if date <= last_quote_date {
        receive_index.fixing(date)
      } else {
        receive_index.forwardPrice(date)
      }
      if pay_quote == 0.0 {
        CommodityBase::add_pricing_error(
          commodity_base,
          Warning,
          "pay quote value for curve [" +
          pay_index.name() +
          "] is 0 for date " +
          Show::to_string(@time.iso_date(date)),
        )
      }
      if receive_quote == 0.0 {
        CommodityBase::add_pricing_error(
          commodity_base,
          Warning,
          "receive quote value for curve [" +
          receive_index.name() +
          "] is 0 for date " +
          Show::to_string(@time.iso_date(date)),
        )
      }
      @base.ql_require(
        !@base.is_null(pay_quote),
        "curve [" +
        pay_index.name() +
        "] missing value for pricing date: " +
        Show::to_string(date),
      )
      @base.ql_require(
        !@base.is_null(receive_quote),
        "curve [" +
        receive_index.name() +
        "] missing value for pricing date: " +
        Show::to_string(date),
      )
      let mut pay_price = pay_quote * pay_uom_factor * pay_index_fx
      let mut receive_price = receive_quote *
        receive_uom_factor *
        receive_index_fx
      if self.spread_to_pay_leg_ {
        pay_price += basis_value
      } else {
        receive_price += basis_value
      }
      energy_swap.daily_positions_.set(
        date,
        EnergyDailyPosition::new(
          date,
          pay_price,
          receive_price,
          date > evaluation_date,
        ),
      )
      day_count += 1
      date = EnergySwap::calendar(energy_swap).advance(date, 1, @time.Days)
    }

    let period_quantity = period.quantity().amount() * quantity_uom_factor
    total_quantity += period_quantity
    let avg_quantity = if day_count == 0 {
      0.0
    } else {
      period_quantity / day_count.to_double()
    }
    let (pay_value, receive_value) = swap_period_values(
      energy_swap.daily_positions_,
      start_date,
      period.end_date(),
      avg_quantity,
    )

    let mut discount_factor = 1.0
    let mut pay_discount_factor = 1.0
    let mut receive_discount_factor = 1.0
    if period.paymentDate() >= evaluation_date.add_days(2) {
      discount_factor = @yield.YieldTermStructure::discount(
        @observe.Handle::get(self.discount_term_structure_),
        period.paymentDate(),
      )
      pay_discount_factor = @yield.YieldTermStructure::discount(
        @observe.Handle::get(self.pay_leg_term_structure_),
        period.paymentDate(),
      )
      receive_discount_factor = @yield.YieldTermStructure::discount(
        @observe.Handle::get(self.receive_leg_term_structure_),
        period.paymentDate(),
      )
    }
    let undiscounted_delta = receive_value + pay_value
    let discounted_delta = receive_value * receive_discount_factor +
      pay_value * pay_discount_factor
    let pmt_fx_factor = if discounted_delta > 0.0 {
      pay_leg_fx
    } else {
      receive_leg_fx
    }
    let pmt_currency = if discounted_delta > 0.0 {
      receive_currency
    } else {
      pay_currency
    }
    let pmt_discount_factor = if discounted_delta > 0.0 {
      receive_discount_factor
    } else {
      pay_discount_factor
    }
    EnergySwap::set_payment_cash_flow(
      energy_swap,
      period.paymentDate(),
      CommodityCashFlow::new(
        period.paymentDate(),
        @money.Money::new(base_currency, undiscounted_delta * discount_factor),
        @money.Money::new(base_currency, undiscounted_delta),
        @money.Money::new(pmt_currency, discounted_delta * pmt_fx_factor),
        @money.Money::new(pmt_currency, undiscounted_delta * pmt_fx_factor),
        discount_factor,
        pmt_discount_factor,
        period.paymentDate() <= evaluation_date,
      ),
    )
    base.calculateSecondaryCostAmounts(
      periods[0].quantity().commodityType(),
      total_quantity,
      evaluation_date,
    )
    npv += discounted_delta
    instrument.set_npv(npv)
  }
  @base.ql_require(!energy_swap.payment_cash_flows_.is_empty(), "no cashflows")
  for _, amount in CommodityBase::secondary_cost_amounts(commodity_base).iter2() {
    npv -= amount.value()
  }
  energy_swap.store_pricing_results(npv)
}
