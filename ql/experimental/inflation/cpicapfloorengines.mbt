// Ported from QuantLib v1.44 ql/experimental/inflation/cpicapfloorengines.hpp.
// Ported from QuantLib v1.44 ql/experimental/inflation/cpicapfloorengines.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Chris Kenyon

///|
/// State shared with derived engines. The surface handle is protected in C++.
pub(all) struct InterpolatingCPICapFloorEngineBase {
  core : @valuation.GenericEngine[
    @rates_options.CPICapFloorArguments,
    @valuation.InstrumentResults,
  ]
  mut price_surface : @observe.Handle[&CPICapFloorTermPriceSurface]
}

///|
pub fn InterpolatingCPICapFloorEngineBase::new(
  price_surface : @observe.Handle[&CPICapFloorTermPriceSurface],
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @rates_options.CPICapFloorArguments::new(),
    @valuation.InstrumentResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(price_surface),
  )
  { core, price_surface, }
}

///|
/// Prices CPI caps and floors from a surface after adjusting for the contract lag.
pub struct InterpolatingCPICapFloorEngine {
  priv base : InterpolatingCPICapFloorEngineBase
}

///|
pub(open) trait InterpolatingCPICapFloorEngineBehavior: @rates_options.CPICapFloorEngine {
  fn engine_base(Self) -> InterpolatingCPICapFloorEngineBase
  fn name(Self) -> String = _
}

///|
impl InterpolatingCPICapFloorEngineBehavior with fn name(_self) {
  "InterpolatingCPICapFloorEngine"
}

///|
pub fn InterpolatingCPICapFloorEngine::new(
  price_surface : @observe.Handle[&CPICapFloorTermPriceSurface],
) -> Self raise @base.QlError {
  { base: InterpolatingCPICapFloorEngineBase::new(price_surface), }
}

///|
pub fn InterpolatingCPICapFloorEngine::name(self : Self) -> String {
  InterpolatingCPICapFloorEngineBehavior::name(self)
}

///|
pub fn InterpolatingCPICapFloorEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  self.base.calculate()
}

///|
/// Implements the base calculation for use by derived engines.
pub fn InterpolatingCPICapFloorEngineBase::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  let arguments = self.core.get_arguments()
  // Null C++ arguments are unavailable in MoonBit and report a QlError.
  guard arguments.observation_lag is Some(observation_lag) else {
    @base.ql_fail("InterpolatingCPICapFloorEngine: missing observation lag")
  }
  let surface = self.price_surface.get()
  let lag_diff = observation_lag.sub_checked(surface.observation_lag())
  if !lag_diff.greater_equal(@time.Period::new(0, @time.Months)) {
    @base.ql_fail(
      "InterpolatingCPICapFloorEngine: lag difference must be non-negative: {lag_diff.format_short()}",
    )
  }
  let effective_maturity = arguments.pay_date.sub_period(lag_diff)
  let price = fn(date) raise @base.QlError {
    match arguments.type_ {
      Some(@valuation.Call) => surface.cap_price(date, arguments.strike)
      _ => surface.floor_price(date, arguments.strike)
    }
  }
  let npv = match arguments.observation_interpolation {
    @inflation_term.AsIndex => price(effective_maturity)
    interpolation => {
      guard arguments.index is Some(index) else {
        @base.ql_fail("InterpolatingCPICapFloorEngine: missing inflation index")
      }
      let (period_start, period_end) = @inflation_term.inflation_period(
        effective_maturity,
        @inflation_term.InflationIndex::frequency(index),
      )
      let price_start = price(period_start)
      if interpolation == @inflation_term.Flat {
        price_start
      } else {
        let next_period_start = period_end.add_days(1)
        let price_end = price(next_period_start)
        price_start +
        (price_end - price_start) *
        effective_maturity.days_since(period_start).to_double() /
        next_period_start.days_since(period_start).to_double()
      }
    }
  }
  let results = self.core.get_results()
  results.set_values(
    value=npv,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
pub impl InterpolatingCPICapFloorEngineBehavior for InterpolatingCPICapFloorEngine with fn engine_base(
  self,
) {
  self.base
}

///|
pub impl @rates_options.CPICapFloorEngine for InterpolatingCPICapFloorEngine with fn core(
  self,
) {
  self.base.core
}

///|
pub impl @observe.Observable for InterpolatingCPICapFloorEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl @valuation.AbstractPricingEngine for InterpolatingCPICapFloorEngine with fn reset(
  self,
) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for InterpolatingCPICapFloorEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
