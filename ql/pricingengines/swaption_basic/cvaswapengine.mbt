// Ported from QuantLib v1.44 ql/pricingengines/swap/cvaswapengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swap/cvaswapengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Jose Aparicio

///|
/// Bilateral default adjustment for a vanilla swap. Exposure is priced with
/// swaptions and is assumed independent of default.
pub struct CounterpartyAdjSwapEngine {
  priv core : @valuation.GenericEngine[
    @swapbase.FixedVsFloatingSwapArguments,
    @swapbase.FixedVsFloatingSwapResults,
  ]
  priv base_swap_engine : @swapbase.DiscountingSwapEngine
  priv swaption_engine : @observe.Handle[&@valuation.AbstractPricingEngine]
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv counterparty_curve : @observe.Handle[
    &@credit.DefaultProbabilityTermStructure,
  ]
  priv counterparty_recovery_rate : Double
  priv investor_curve : @observe.Handle[
    &@credit.DefaultProbabilityTermStructure,
  ]
  priv investor_recovery_rate : Double
}

///|
/// Creates the engine with a relinkable swaption pricing engine. An omitted
/// or empty investor curve is replaced with a near-zero flat hazard curve.
pub fn CounterpartyAdjSwapEngine::new(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  swaption_engine : @observe.Handle[&@valuation.AbstractPricingEngine],
  counterparty_curve : @observe.Handle[&@credit.DefaultProbabilityTermStructure],
  counterparty_recovery_rate : Double,
  investor_curve? : @observe.Handle[&@credit.DefaultProbabilityTermStructure],
  investor_recovery_rate~ : Double = 0.999,
) -> Self raise @base.QlError {
  let base_swap_engine = @swapbase.DiscountingSwapEngine::new(discount_curve~)
  make_counterparty_adj_swap_engine(
    base_swap_engine,
    swaption_engine,
    discount_curve,
    counterparty_curve,
    counterparty_recovery_rate,
    investor_curve,
    investor_recovery_rate,
    Some(@observe.Observable::node(swaption_engine)),
  )
}

///|
/// Creates the engine with a constant Black swaption volatility.
pub fn CounterpartyAdjSwapEngine::with_constant_vol(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  black_vol : Double,
  counterparty_curve : @observe.Handle[&@credit.DefaultProbabilityTermStructure],
  counterparty_recovery_rate : Double,
  investor_curve? : @observe.Handle[&@credit.DefaultProbabilityTermStructure],
  investor_recovery_rate~ : Double = 0.999,
) -> Self raise @base.QlError {
  let base_swap_engine = @swapbase.DiscountingSwapEngine::new(discount_curve~)
  let swaption_engine = BlackSwaptionEngine::with_constant_vol(
    discount_curve, black_vol,
  )
  make_counterparty_adj_swap_engine(
    base_swap_engine,
    cva_swaption_engine_handle(swaption_engine),
    discount_curve,
    counterparty_curve,
    counterparty_recovery_rate,
    investor_curve,
    investor_recovery_rate,
    None,
  )
}

///|
/// Creates the engine with an observable Black swaption volatility quote.
pub fn CounterpartyAdjSwapEngine::with_quote(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  black_vol : @observe.Handle[&@quotes.Quote],
  counterparty_curve : @observe.Handle[&@credit.DefaultProbabilityTermStructure],
  counterparty_recovery_rate : Double,
  investor_curve? : @observe.Handle[&@credit.DefaultProbabilityTermStructure],
  investor_recovery_rate~ : Double = 0.999,
) -> Self raise @base.QlError {
  let base_swap_engine = @swapbase.DiscountingSwapEngine::new(discount_curve~)
  let swaption_engine = BlackSwaptionEngine::with_quote(
    discount_curve, black_vol,
  )
  make_counterparty_adj_swap_engine(
    base_swap_engine,
    cva_swaption_engine_handle(swaption_engine),
    discount_curve,
    counterparty_curve,
    counterparty_recovery_rate,
    investor_curve,
    investor_recovery_rate,
    Some(@observe.Observable::node(black_vol)),
  )
}

///|
fn cva_swaption_engine_handle(
  engine : &@valuation.AbstractPricingEngine,
) -> @observe.Handle[&@valuation.AbstractPricingEngine] raise @base.QlError {
  let handle = @observe.Handle::new(engine => @observe.Observable::node(engine))
  handle.link_to(Some(engine))
  handle
}

///|
fn make_counterparty_adj_swap_engine(
  base_swap_engine : @swapbase.DiscountingSwapEngine,
  swaption_engine : @observe.Handle[&@valuation.AbstractPricingEngine],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  counterparty_curve : @observe.Handle[&@credit.DefaultProbabilityTermStructure],
  counterparty_recovery_rate : Double,
  investor_curve : @observe.Handle[&@credit.DefaultProbabilityTermStructure]?,
  investor_recovery_rate : Double,
  exposure_source : @observe.Node?,
) -> CounterpartyAdjSwapEngine raise @base.QlError {
  let investor_curve = match investor_curve {
    Some(curve) if !curve.empty() => curve
    _ => {
      let day_counter = @curvebase.TermStructure::day_counter(
        counterparty_curve.get(),
      )
      let calendar = @time.Calendar::new(
        implementation=Some(@time.NullCalendar::new()),
      )
      let flat = @credit.FlatHazardRate::with_settlement_days(
        0,
        calendar,
        @quotes.Value(1.0e-12),
        day_counter,
      )
      let handle : @observe.Handle[&@credit.DefaultProbabilityTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      handle.link_to(Some(flat))
      handle
    }
  }
  let core = @valuation.GenericEngine::new(
    @swapbase.FixedVsFloatingSwapArguments::new(),
    @swapbase.FixedVsFloatingSwapResults::new(),
  )
  let node = @observe.Observable::node(core)
  node.register_with(@observe.Observable::node(discount_curve))
  node.register_with(@observe.Observable::node(counterparty_curve))
  node.register_with(@observe.Observable::node(investor_curve))
  if exposure_source is Some(source) {
    node.register_with(source)
  }
  {
    core,
    base_swap_engine,
    swaption_engine,
    discount_curve,
    counterparty_curve,
    counterparty_recovery_rate,
    investor_curve,
    investor_recovery_rate,
  }
}

///|
pub impl @swapbase.FixedVsFloatingSwapEngine for CounterpartyAdjSwapEngine with fn core(
  self,
) {
  self.core
}

///|
pub impl @observe.Observable for CounterpartyAdjSwapEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for CounterpartyAdjSwapEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for CounterpartyAdjSwapEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
fn bind_cva_swaption_engine(
  swaption : @rates_options.Swaption,
  engine : &@valuation.AbstractPricingEngine,
) -> Unit raise @base.QlError {
  match @rates_options.as_swaption_engine(engine) {
    Some(typed_engine) => swaption.set_pricing_engine(typed_engine)
    None => {
      // QuantLib reports the incompatible arguments during NPV, after expiry
      // is checked and the installed pricing engine is reset.
      let binding = @valuation.EngineBinding::new(
        engine,
        @valuation.GenericEngine::new(
          @rates_options.SwaptionArguments::new(),
          @valuation.InstrumentResults::new(),
        ),
        _ => @base.ql_require(false, "wrong argument type"),
        _ => (),
      )
      @valuation.Instrument::set_pricing_engine(swaption, Some(binding))
    }
  }
}

///|
fn make_cva_swaption(
  swap_type : @swapbase.SwapType,
  nominal : Double,
  strike : Double,
  index : @indexes.IborIndex,
  start : @time.Date,
  maturity : @time.Date,
) -> @rates_options.Swaption raise {
  let tenor = @time.Period::new(maturity.days_since(start), @time.Days)
  let swap = @coupons_swaps.MakeVanillaSwap::new(tenor, index)
    .with_fixed_rate(strike)
    .with_type(swap_type)
    .with_nominal(nominal)
    .with_effective_date(start)
    .with_termination_date(maturity)
    .build()
  @rates_options.Swaption::new(swap, @valuation.EuropeanExercise::new(start))
}

///|
/// Calculates the bilateral credit-adjusted NPV and approximate fair rate.
pub fn CounterpartyAdjSwapEngine::calculate(self : Self) -> Unit raise {
  @base.ql_require(
    !self.discount_curve.empty(),
    "no discount term structure set",
  )
  @base.ql_require(
    !self.counterparty_curve.empty(),
    "no ctpty default term structure set",
  )
  @base.ql_require(!self.swaption_engine.empty(), "no swap option engine set")
  let arguments = self.core.get_arguments()
  @base.ql_require(
    !@base.is_null(arguments.nominal),
    "non-constant nominals are not supported yet",
  )
  let price_date = @curvebase.TermStructure::reference_date(
    self.counterparty_curve.get(),
  )
  let fixed_pay_dates = arguments.fixed_pay_dates
  let mut next_fixed = 0
  while next_fixed < fixed_pay_dates.length() &&
        fixed_pay_dates[next_fixed] < price_date {
    next_fixed += 1
  }

  // The typed discounting engine provides the Swap arguments and results (K0035).
  let base_core = @swapbase.SwapEngine::core(self.base_swap_engine)
  let base_arguments = base_core.get_arguments()
  base_arguments.legs = arguments.legs.map(leg => leg.copy())
  base_arguments.payer = arguments.payer.copy()
  self.base_swap_engine.calculate()

  guard arguments.legs is [[first_fixed, ..], ..] &&
    @core.as_fixed_rate_coupon(first_fixed) is Some(fixed_coupon) else {
    return @base.ql_require(false, "dynamic cast of fixed leg coupon failed.")
  }
  let base_rate = fixed_coupon.rate()
  let base_results = base_core.get_results()
  let fixed_npv = base_results.leg_npv[0]
  let floating_npv = base_results.leg_npv[1]
  let base_fair_rate = -base_rate * floating_npv / fixed_npv
  let base_npv = base_results.instrument_results.value.unwrap_or(@base.null())
  let reversed_type = match arguments.swap_type {
    @swapbase.Payer => @swapbase.Receiver
    @swapbase.Receiver => @swapbase.Payer
  }

  let mut cum_option_value = 0.0
  let mut cum_put_value = 0.0
  let mut swaplet_start = price_date
  for i in next_fixed..<fixed_pay_dates.length() {
    guard arguments.legs is [_, [first_floating, ..], ..] &&
      @coupons_swaps.as_floating_rate_coupon(first_floating) is Some(coupon) else {
      return @base.ql_require(
        false, "dynamic cast of floating leg coupon failed.",
      )
    }
    // cvaswapengine.cpp:156-159 casts the index on the floating coupon (K0053).
    guard @indexes.InterestRateIndex::as_ibor_index(
        @coupons_swaps.FloatingRateCoupon::index(coupon),
      )
      is Some(index) else {
      return @base.ql_require(
        false, "dynamic cast of floating leg index failed.",
      )
    }
    let maturity = fixed_pay_dates[fixed_pay_dates.length() - 1]
    let swaption = make_cva_swaption(
      arguments.swap_type,
      arguments.nominal,
      base_fair_rate,
      index,
      swaplet_start,
      maturity,
    )
    let put_swaption = make_cva_swaption(
      reversed_type,
      arguments.nominal,
      base_fair_rate,
      index,
      swaplet_start,
      maturity,
    )
    bind_cva_swaption_engine(swaption, self.swaption_engine.get())
    bind_cva_swaption_engine(put_swaption, self.swaption_engine.get())
    let interval_end = fixed_pay_dates[i]
    cum_option_value += @valuation.Instrument::npv(swaption) *
      self.counterparty_curve
      .get()
      .default_probability_between_dates(swaplet_start, interval_end)
    cum_put_value += @valuation.Instrument::npv(put_swaption) *
      self.investor_curve
      .get()
      .default_probability_between_dates(swaplet_start, interval_end)
    swaplet_start = interval_end
  }

  let cva = (1.0 - self.counterparty_recovery_rate) * cum_option_value
  let dva = (1.0 - self.investor_recovery_rate) * cum_put_value
  let results = self.core.get_results()
  let instrument_results = results.swap_results.instrument_results
  instrument_results.set_values(
    value=base_npv - cva + dva,
    error_estimate?=instrument_results.error_estimate,
    valuation_date?=instrument_results.valuation_date,
  )
  results.fair_rate = -base_rate * (floating_npv - cva + dva) / fixed_npv
}
