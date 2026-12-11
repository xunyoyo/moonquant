// Ported from QuantLib v1.44 ql/experimental/callablebonds/blackcallablebondengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/callablebonds/blackcallablebondengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Allen Kuo

///|
pub struct BlackCallableFixedRateBondEngine {
  priv core : @valuation.GenericEngine[
    CallableBondArguments,
    CallableBondResults,
  ]
  priv volatility : @observe.Handle[&CallableBondVolatilityStructure]
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv node : @observe.Node
}

///|
pub fn BlackCallableFixedRateBondEngine::new(
  forward_yield_volatility : @observe.Handle[&@quotes.Quote],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let volatility = CallableBondConstantVolatility::with_settlement_days_quote(
    0,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    forward_yield_volatility,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let volatility_handle = @observe.Handle::new(fn(
    value : &CallableBondVolatilityStructure,
  ) {
    @observe.Observable::node(value)
  })
  volatility_handle.link_to(Some(volatility))
  BlackCallableFixedRateBondEngine::with_volatility(
    volatility_handle, discount_curve,
  )
}

///|
pub fn BlackCallableFixedRateBondEngine::with_volatility(
  volatility : @observe.Handle[&CallableBondVolatilityStructure],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    CallableBondArguments::new(),
    CallableBondResults::new(),
  )
  let node = @observe.Observable::node(core)
  node.register_with(@observe.Observable::node(volatility))
  node.register_with(@observe.Observable::node(discount_curve))
  { core, volatility, discount_curve, node, }
}

///|
fn BlackCallableFixedRateBondEngine::spot_income(
  self : Self,
  arguments : CallableBondArguments,
) -> Double raise @base.QlError {
  let settlement = arguments.bond_arguments.settlement_date
  let option_maturity = arguments.callability_dates[0]
  let flows = arguments.bond_arguments.cashflows
  let mut income = 0.0
  for i = 0; i < flows.length() - 1; i = i + 1 {
    let flow = flows[i]
    if !flow.has_occurred(ref_date=settlement, include_ref_date=Some(false)) {
      if flow.has_occurred(
          ref_date=option_maturity,
          include_ref_date=Some(false),
        ) {
        income = income +
          @core.CashFlow::amount(flow) *
          @yield.YieldTermStructure::discount(
            self.discount_curve.get(),
            @observe.Event::date(flow),
          )
      } else {
        break
      }
    }
  }
  income /
  @yield.YieldTermStructure::discount(self.discount_curve.get(), settlement)
}

///|
fn BlackCallableFixedRateBondEngine::forward_price_volatility(
  self : Self,
  arguments : CallableBondArguments,
) -> Double raise @base.QlError {
  let exercise_date = arguments.callability_dates[0]
  let flows = arguments.bond_arguments.cashflows
  let forward_npv = @core.CashFlows::npv(
    flows,
    self.discount_curve.get(),
    include_settlement_date_flows=Some(false),
    settlement_date=exercise_date,
  )
  let frequency = if arguments.frequency == @time.NoFrequency ||
    arguments.frequency == @time.Once {
    @time.Annual
  } else {
    arguments.frequency
  }
  let forward_yield = @core.CashFlows::yield_rate(
    flows,
    forward_npv,
    arguments.payment_day_counter,
    @curvebase.Compounded,
    frequency,
    include_settlement_date_flows=Some(false),
    settlement_date=exercise_date,
  )
  let forward_rate = @curvebase.InterestRate::from_rate(
    forward_yield,
    arguments.payment_day_counter,
    @curvebase.Compounded,
    frequency,
  )
  let forward_duration = @core.CashFlows::duration(
    flows,
    forward_rate,
    @core.Modified,
    include_settlement_date_flows=Some(false),
    settlement_date=exercise_date,
  )
  let cash_strike = arguments.callability_prices[0] *
    arguments.face_amount /
    100.0
  let volatility = self.volatility.get()
  let reference_date = @curvebase.TermStructure::reference_date(volatility)
  let day_counter = @curvebase.TermStructure::day_counter(volatility)
  let exercise_time = day_counter.year_fraction(reference_date, exercise_date)
  let maturity_time = day_counter.year_fraction(
    reference_date,
    arguments.redemption_date,
  )
  let yield_volatility = CallableBondVolatilityStructure::volatility_time_length(
    volatility,
    exercise_time,
    maturity_time - exercise_time,
    cash_strike,
  )
  yield_volatility * forward_duration * forward_yield
}

///|
pub fn BlackCallableFixedRateBondEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  @base.ql_require(
    arguments.put_call_schedule.length() == 1,
    "Must have exactly one call/put date to use Black Engine",
  )
  let settlement = arguments.bond_arguments.settlement_date
  let exercise_date = arguments.callability_dates[0]
  @base.ql_require(
    exercise_date >= settlement,
    "must have exercise Date >= settlement Date",
  )
  let flows = arguments.bond_arguments.cashflows
  let value = @core.CashFlows::npv(
    flows,
    self.discount_curve.get(),
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
  let reference_date = @curvebase.TermStructure::reference_date(
    self.discount_curve.get(),
  )
  let npv = @core.CashFlows::npv(
    flows,
    self.discount_curve.get(),
    include_settlement_date_flows=Some(false),
    settlement_date=reference_date,
    npv_date=reference_date,
  )
  let discount = @yield.YieldTermStructure::discount(
    self.discount_curve.get(),
    exercise_date,
  )
  let fwd_cash_price = (value - self.spot_income(arguments)) / discount
  let cash_strike = arguments.callability_prices[0] *
    arguments.face_amount /
    100.0
  let call = arguments.put_call_schedule[0].type_() == @rates_options.Call
  let option_type = if call { @valuation.Call } else { @valuation.Put }
  let price_volatility = self.forward_price_volatility(arguments)
  let volatility = self.volatility.get()
  let day_counter = @curvebase.TermStructure::day_counter(volatility)
  let volatility_reference = @curvebase.TermStructure::reference_date(
    volatility,
  )
  let exercise_time = day_counter.year_fraction(
    volatility_reference, exercise_date,
  )
  let discount_to_settlement = discount /
    @yield.YieldTermStructure::discount(self.discount_curve.get(), settlement)
  let option_value = @formulas.black_formula(
    option_type,
    cash_strike,
    fwd_cash_price,
    price_volatility * exercise_time.sqrt(),
  )
  let signed_option = if call { -option_value } else { option_value }
  results.bond_results.instrument_results.set_values(
    value=npv + signed_option * discount,
  )
  results.bond_results.settlement_value = Some(
    value + signed_option * discount_to_settlement,
  )
}

///|
pub impl CallableBondEngine for BlackCallableFixedRateBondEngine with fn core(
  self,
) {
  self.core
}

///|
pub impl @observe.Observable for BlackCallableFixedRateBondEngine with fn node(
  self,
) {
  self.node
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCallableFixedRateBondEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCallableFixedRateBondEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub struct BlackCallableZeroCouponBondEngine {
  priv base : BlackCallableFixedRateBondEngine
}

///|
pub fn BlackCallableZeroCouponBondEngine::new(
  forward_yield_volatility : @observe.Handle[&@quotes.Quote],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: BlackCallableFixedRateBondEngine::new(
      forward_yield_volatility, discount_curve,
    ),
  }
}

///|
pub fn BlackCallableZeroCouponBondEngine::with_volatility(
  volatility : @observe.Handle[&CallableBondVolatilityStructure],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  {
    base: BlackCallableFixedRateBondEngine::with_volatility(
      volatility, discount_curve,
    ),
  }
}

///|
pub fn BlackCallableZeroCouponBondEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  self.base.calculate()
}

///|
pub impl CallableBondEngine for BlackCallableZeroCouponBondEngine with fn core(
  self,
) {
  self.base.core
}

///|
pub impl @observe.Observable for BlackCallableZeroCouponBondEngine with fn node(
  self,
) {
  self.base.node
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCallableZeroCouponBondEngine with fn reset(
  self,
) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BlackCallableZeroCouponBondEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
