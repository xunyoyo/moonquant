// Ported from QuantLib v1.44 ql/experimental/commodities/energyvanillaswap.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/energyvanillaswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
/// State corresponding to the protected members of EnergyVanillaSwap.
pub struct EnergyVanillaSwapBase {
  energy_swap : EnergySwap
  pay_receive_ : Int32
  fixed_price_ : @money.Money
  fixed_price_unit_of_measure_ : UnitOfMeasure
  index_ : CommodityIndex
  pay_leg_term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
  receive_leg_term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
  discount_term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub struct EnergyVanillaSwap {
  base_ : EnergyVanillaSwapBase
}

///|
pub(open) trait EnergyVanillaSwapInstrument: EnergyCommodity {
  fn energy_vanilla_swap_base(Self) -> EnergyVanillaSwapBase
  fn fixedPrice(Self) -> @money.Money
  fn fixedPriceUnitOfMeasure(Self) -> UnitOfMeasure
  fn index(Self) -> CommodityIndex
  fn payReceive(Self) -> Int32
}

///|
pub fn EnergyVanillaSwap::new(
  payer : Bool,
  calendar : @time.Calendar,
  fixed_price : @money.Money,
  fixed_price_unit_of_measure : UnitOfMeasure,
  index : CommodityIndex,
  pay_currency : @currency.Currency,
  receive_currency : @currency.Currency,
  pricing_periods : PricingPeriods,
  commodity_type : CommodityType,
  secondary_costs : SecondaryCosts?,
  pay_leg_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  receive_leg_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  discount_term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> EnergyVanillaSwap raise @base.QlError {
  {
    base_: EnergyVanillaSwapBase::new(
      payer, calendar, fixed_price, fixed_price_unit_of_measure, index, pay_currency,
      receive_currency, pricing_periods, commodity_type, secondary_costs, pay_leg_term_structure,
      receive_leg_term_structure, discount_term_structure,
    ),
  }
}

///|
/// Initializes the protected state for derived instruments.
pub fn EnergyVanillaSwapBase::new(
  payer : Bool,
  calendar : @time.Calendar,
  fixed_price : @money.Money,
  fixed_price_unit_of_measure : UnitOfMeasure,
  index : CommodityIndex,
  pay_currency : @currency.Currency,
  receive_currency : @currency.Currency,
  pricing_periods : PricingPeriods,
  commodity_type : CommodityType,
  secondary_costs : SecondaryCosts?,
  pay_leg_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  receive_leg_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  discount_term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> EnergyVanillaSwapBase raise @base.QlError {
  @base.ql_require(!pricing_periods.is_empty(), "no pricing periods")
  let energy_swap = EnergySwap::new(
    calendar, pay_currency, receive_currency, pricing_periods, commodity_type, secondary_costs,
  )
  @observe.Node::register_with(
    @valuation.Instrument::base(energy_swap).node(),
    @observe.Observable::node(index),
  )
  {
    energy_swap,
    pay_receive_: if payer {
      1
    } else {
      0
    },
    fixed_price_: copy_commodity_money(fixed_price),
    fixed_price_unit_of_measure_: fixed_price_unit_of_measure,
    index_: index,
    pay_leg_term_structure_: pay_leg_term_structure,
    receive_leg_term_structure_: receive_leg_term_structure,
    discount_term_structure_: discount_term_structure,
  }
}

///|
pub fn EnergyVanillaSwap::isExpired(
  self : EnergyVanillaSwap,
) -> Bool raise @base.QlError {
  let periods = self.base_.energy_swap.pricing_periods_
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(periods[periods.length() - 1].end_date()),
  )
}

///|
pub fn EnergyVanillaSwap::payReceive(self : EnergyVanillaSwap) -> Int32 {
  self.base_.pay_receive_
}

///|
pub fn EnergyVanillaSwap::fixedPrice(self : EnergyVanillaSwap) -> @money.Money {
  // K0033 preserves the const-reference accessor with an independent copy.
  copy_commodity_money(self.base_.fixed_price_)
}

///|
pub fn EnergyVanillaSwap::fixedPriceUnitOfMeasure(
  self : EnergyVanillaSwap,
) -> UnitOfMeasure {
  self.base_.fixed_price_unit_of_measure_
}

///|
pub fn EnergyVanillaSwap::index(self : EnergyVanillaSwap) -> CommodityIndex {
  self.base_.index_
}

///|
pub impl EnergyVanillaSwapInstrument for EnergyVanillaSwap with fn energy_vanilla_swap_base(
  self,
) {
  self.base_
}

///|
pub impl EnergyVanillaSwapInstrument for EnergyVanillaSwap with fn fixedPrice(
  self,
) {
  self.fixedPrice()
}

///|
pub impl EnergyVanillaSwapInstrument for EnergyVanillaSwap with fn fixedPriceUnitOfMeasure(
  self,
) {
  self.fixedPriceUnitOfMeasure()
}

///|
pub impl EnergyVanillaSwapInstrument for EnergyVanillaSwap with fn index(self) {
  self.index()
}

///|
pub impl EnergyVanillaSwapInstrument for EnergyVanillaSwap with fn payReceive(
  self,
) {
  self.payReceive()
}

///|
/// The accessors below preserve EnergySwap's inherited public surface.
pub fn EnergyVanillaSwap::calendar(self : EnergyVanillaSwap) -> @time.Calendar {
  EnergySwap::calendar(self.base_.energy_swap)
}

///|
pub fn EnergyVanillaSwap::commodityType(
  self : EnergyVanillaSwap,
) -> CommodityType raise @base.QlError {
  EnergySwap::commodityType(self.base_.energy_swap)
}

///|
pub fn EnergyVanillaSwap::daily_positions(
  self : EnergyVanillaSwap,
) -> EnergyDailyPositions {
  self.base_.energy_swap.daily_positions()
}

///|
pub fn EnergyVanillaSwap::dailyPositions(
  self : EnergyVanillaSwap,
) -> EnergyDailyPositions {
  self.daily_positions()
}

///|
pub fn EnergyVanillaSwap::payCurrency(
  self : EnergyVanillaSwap,
) -> @currency.Currency {
  EnergySwap::payCurrency(self.base_.energy_swap)
}

///|
pub fn EnergyVanillaSwap::receiveCurrency(
  self : EnergyVanillaSwap,
) -> @currency.Currency {
  EnergySwap::receiveCurrency(self.base_.energy_swap)
}

///|
pub fn EnergyVanillaSwap::pricingPeriods(
  self : EnergyVanillaSwap,
) -> PricingPeriods {
  EnergySwap::pricingPeriods(self.base_.energy_swap)
}

///|
pub fn EnergyVanillaSwap::paymentCashFlows(
  self : EnergyVanillaSwap,
) -> CommodityCashFlows {
  EnergySwap::paymentCashFlows(self.base_.energy_swap)
}

///|
pub fn EnergyVanillaSwap::quantity(
  self : EnergyVanillaSwap,
) -> Quantity raise @base.QlError {
  EnergySwap::quantity(self.base_.energy_swap)
}

///|
pub impl EnergyCommodity for EnergyVanillaSwap with fn energy_commodity_base(
  self,
) {
  EnergyCommodity::energy_commodity_base(self.base_.energy_swap)
}

///|
pub impl EnergyCommodity for EnergyVanillaSwap with fn quantity(self) raise {
  self.quantity()
}

///|
pub impl Commodity for EnergyVanillaSwap with fn commodity_base(self) {
  EnergyCommodity::energy_commodity_base(self).commodity_base()
}

///|
pub impl @observe.Observable for EnergyVanillaSwap with fn node(self) {
  @valuation.InstrumentBase::node(
    Commodity::commodity_base(self).instrument_base(),
  )
}

///|
pub impl @valuation.Instrument for EnergyVanillaSwap with fn base(self) {
  Commodity::commodity_base(self).instrument_base()
}

///|
pub impl @valuation.Instrument for EnergyVanillaSwap with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for EnergyVanillaSwap with fn perform_calculations(
  self,
) raise {
  self.base_.perform_calculations()
}

///|
/// C++ protected calculation available to derived swaps.
pub fn EnergyVanillaSwapBase::perform_calculations(
  self : EnergyVanillaSwapBase,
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
fn EnergyVanillaSwapBase::calculate_swap(
  self : EnergyVanillaSwapBase,
) -> Unit raise @base.QlError {
  let energy_swap = self.energy_swap
  let base = EnergyCommodity::energy_commodity_base(energy_swap)
  let commodity_base = base.commodity_base()
  let instrument = commodity_base.instrument_base()
  let periods = energy_swap.pricing_periods_
  let index = self.index_
  check_energy_swap_index(commodity_base, index, "")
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
  let fixed_uom_factor = base.calculateUomConversionFactor(
    periods[0].quantity().commodityType(),
    self.fixed_price_unit_of_measure_,
    base_unit,
  )
  let index_uom_factor = base.calculateUomConversionFactor(
    index.commodityType(),
    index.unitOfMeasure(),
    base_unit,
  )
  let fixed_fx_factor = base.calculateFxConversionFactor(
    self.fixed_price_.currency(),
    base_currency,
    evaluation_date,
  )
  let index_fx_factor = base.calculateFxConversionFactor(
    index.currency(),
    base_currency,
    evaluation_date,
  )
  let pay_currency = EnergySwap::payCurrency(energy_swap)
  let receive_currency = EnergySwap::receiveCurrency(energy_swap)
  let pay_fx_factor = base.calculateFxConversionFactor(
    base_currency,
    if self.pay_receive_ > 0 {
      pay_currency
    } else {
      receive_currency
    },
    evaluation_date,
  )
  let receive_fx_factor = base.calculateFxConversionFactor(
    base_currency,
    if self.pay_receive_ > 0 {
      receive_currency
    } else {
      pay_currency
    },
    evaluation_date,
  )

  let last_quote_date = index.lastQuoteDate()
  if last_quote_date < evaluation_date.sub_days(1) {
    CommodityBase::add_pricing_error(
      commodity_base,
      Warning,
      "index [" +
      index.name() +
      "] has last quote date of " +
      Show::to_string(@time.iso_date(last_quote_date)),
    )
  }

  let mut total_quantity = 0.0
  let mut npv = 0.0
  for period in periods {
    @base.ql_require(period.quantity().amount() != 0.0, "quantity is zero")
    let start_date = EnergySwap::calendar(energy_swap).adjust(
      period.start_date(),
    )
    let mut day_count = 0
    let mut date = start_date
    while date <= period.end_date() {
      let quote = if date <= last_quote_date {
        index.fixing(date)
      } else {
        index.forwardPrice(date)
      }
      if quote == 0.0 {
        CommodityBase::add_pricing_error(
          commodity_base,
          Warning,
          "pay quote value for curve [" +
          index.name() +
          "] is 0 for date " +
          Show::to_string(@time.iso_date(date)),
        )
      }
      @base.ql_require(
        !@base.is_null(quote),
        "curve [" +
        index.name() +
        "] missing value for pricing date: " +
        Show::to_string(date),
      )
      let fixed_value = self.fixed_price_.value() *
        fixed_uom_factor *
        fixed_fx_factor
      let floating_value = quote * index_uom_factor * index_fx_factor
      let pay_price = if self.pay_receive_ > 0 {
        fixed_value
      } else {
        floating_value
      }
      let receive_price = if self.pay_receive_ > 0 {
        floating_value
      } else {
        fixed_value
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
    let pmt_fx_factor = if discounted_delta * self.pay_receive_.to_double() > 0 {
      pay_fx_factor
    } else {
      receive_fx_factor
    }
    let pmt_currency = if discounted_delta * self.pay_receive_.to_double() > 0 {
      receive_currency
    } else {
      pay_currency
    }
    let pmt_discount_factor = if discounted_delta > 0 {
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
