// Ported from QuantLib v1.44 ql/pricingengines/forward/forwardengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Forward engine that reprices a vanilla option from its strike reset date.
pub struct ForwardVanillaEngine {
  core : @valuation.GenericEngine[
    @options.ForwardOptionArguments[@valuation.OptionArguments],
    @instruments.OneAssetOptionResults,
  ]
  process : @equity.GeneralizedBlackScholesProcess
  make_original_engine : (@equity.GeneralizedBlackScholesProcess) -> &@instruments.OneAssetOptionEngine raise
}

///|
pub fn ForwardVanillaEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  make_original_engine~ : (@equity.GeneralizedBlackScholesProcess) -> &@instruments.OneAssetOptionEngine raise,
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @options.ForwardOptionArguments::for_vanilla(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Node::register_with(
    @observe.Observable::node(core),
    @observe.Observable::node(process),
  )
  { core, process, make_original_engine, }
}

///|
pub fn ForwardVanillaEngine::calculate(self : Self) -> Unit raise {
  let original_results = self.calculate_original()
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  let reset_date = arguments.reset_date.unwrap()
  let original_values = original_results.instrument_results
  let original_greeks = original_results.greeks
  let original_more_greeks = original_results.more_greeks
  let disc_q = self.process.dividend_yield().get().discount(reset_date)
  let value = disc_q * original_values.value.unwrap_or(@base.null())
  results.instrument_results.set_values(value~)
  match (original_greeks.delta, original_more_greeks.strike_sensitivity) {
    (Some(delta), Some(strike_sensitivity)) =>
      results.greeks.set_delta(
        Some(
          disc_q * (delta + arguments.moneyness.unwrap() * strike_sensitivity),
        ),
      )
    _ => ()
  }
  results.greeks.set_gamma(Some(0.0))
  let dividend = self.process.dividend_yield().get()
  let dividend_dc = @curvebase.TermStructure::day_counter(dividend)
  let reset_time = @curvebase.TermStructure::day_counter(
    self.process.risk_free_rate().get(),
  ).year_fraction(
    @curvebase.TermStructure::reference_date(
      self.process.risk_free_rate().get(),
    ),
    reset_date,
  )
  results.greeks.set_theta(
    Some(
      dividend
      .zero_rate_date(
        reset_date,
        dividend_dc,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate() *
      value,
    ),
  )
  match original_greeks.vega {
    Some(vega) => results.greeks.set_vega(Some(disc_q * vega))
    None => ()
  }
  match original_greeks.rho {
    Some(rho) => results.greeks.set_rho(Some(disc_q * rho))
    None => ()
  }
  match original_greeks.dividend_rho {
    Some(rho) =>
      results.greeks.set_dividend_rho(Some(-reset_time * value + disc_q * rho))
    None => ()
  }
}

///|
fn ForwardVanillaEngine::calculate_original(
  self : Self,
) -> @instruments.OneAssetOptionResults raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.core)
  let results = @valuation.GenericEngine::get_results(self.core)
  @valuation.PricingEngineResults::reset(results)
  @valuation.PricingEngineArguments::validate(arguments)
  let base_arguments = arguments.base_arguments
  let payoff = match base_arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("wrong payoff given")
  }
  let reset_date = arguments.reset_date.unwrap()
  let exercise = base_arguments.exercise.unwrap()
  let spot = self.process.state_variable().get()
  @base.ql_require(spot.value() > 0.0, "negative or null underlying given")
  let reset_payoff = @instruments.PlainVanillaPayoff::new(
    @instruments.TypePayoff::option_type(payoff),
    arguments.moneyness.unwrap() * self.process.state_variable().get().value(),
  )
  let dividend_curve = @yield.ImpliedTermStructure::new(
    self.process.dividend_yield(),
    reset_date,
  )
  let risk_free_curve = @yield.ImpliedTermStructure::new(
    self.process.risk_free_rate(),
    reset_date,
  )
  let black_volatility = @equityfx.ImpliedVolTermStructure::new(
    self.process.black_volatility(),
    reset_date,
  )
  let dividend_handle = @observe.Handle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  dividend_handle.link_to(Some(dividend_curve))
  let risk_free_handle = @observe.Handle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  risk_free_handle.link_to(Some(risk_free_curve))
  let volatility_handle = @observe.Handle::new(fn(
    curve : &@equityfx.BlackVolTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  volatility_handle.link_to(Some(black_volatility))
  let forward_process = @equity.GeneralizedBlackScholesProcess::new(
    self.process.state_variable(),
    dividend_handle,
    risk_free_handle,
    volatility_handle,
  )
  let original_engine = (self.make_original_engine)(forward_process)
  @valuation.AbstractPricingEngine::reset(original_engine)
  let original_core = @instruments.OneAssetOptionEngine::core(original_engine)
  let original_arguments = original_core.get_arguments()
  original_arguments.set_payoff(Some(reset_payoff))
  original_arguments.set_exercise(Some(exercise))
  @valuation.PricingEngineArguments::validate(original_arguments)
  @valuation.AbstractPricingEngine::calculate(original_engine)
  original_core.get_results()
}

///|
pub impl @observe.Observable for ForwardVanillaEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for ForwardVanillaEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for ForwardVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.ForwardVanillaOptionEngine for ForwardVanillaEngine with fn core(
  self,
) {
  self.core
}
