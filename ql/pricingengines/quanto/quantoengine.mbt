// Ported from QuantLib v1.44 ql/pricingengines/quanto/quantoengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Operations on the instrument's argument type used by the C++ template.
pub(open) trait QuantoArguments: @valuation.PricingEngineArguments {
  fn create() -> Self
  fn payoff(Self) -> &@valuation.Payoff?
  fn exercise(Self) -> &@valuation.Exercise?
  fn assign_from(Self, Self, &@instruments.StrikedTypePayoff) -> Unit raise
}

///|
pub impl QuantoArguments for @valuation.OptionArguments with fn create() {
  @valuation.OptionArguments::new()
}

///|
pub impl QuantoArguments for @valuation.OptionArguments with fn payoff(self) {
  self.payoff
}

///|
pub impl QuantoArguments for @valuation.OptionArguments with fn exercise(self) {
  self.exercise
}

///|
pub impl QuantoArguments for @valuation.OptionArguments with fn assign_from(
  self,
  source,
  _,
) {
  self.set_payoff(source.payoff)
  self.set_exercise(source.exercise)
}

///|
pub impl QuantoArguments for @options.BarrierOptionArguments with fn create() {
  @options.BarrierOptionArguments::new()
}

///|
pub impl QuantoArguments for @options.BarrierOptionArguments with fn payoff(
  self,
) {
  match self.payoff {
    Some(payoff) => Some(payoff)
    None => None
  }
}

///|
pub impl QuantoArguments for @options.BarrierOptionArguments with fn exercise(
  self,
) {
  self.exercise
}

///|
pub impl QuantoArguments for @options.BarrierOptionArguments with fn assign_from(
  self,
  source,
  _,
) raise {
  // BarrierOption owns the public writer for these arguments.
  match
    (
      source.payoff,
      source.exercise,
      source.barrier_type,
      source.barrier,
      source.rebate,
    ) {
    (Some(payoff), Some(exercise), Some(kind), Some(barrier), Some(rebate)) =>
      @options.BarrierOption::new(kind, barrier, rebate, payoff, exercise).setup_arguments(
        self,
      )
    _ => @valuation.PricingEngineArguments::validate(source)
  }
}

///|
pub impl QuantoArguments for @options.ForwardOptionArguments[
  @valuation.OptionArguments,
] with fn create() {
  @options.ForwardOptionArguments::for_vanilla()
}

///|
pub impl QuantoArguments for @options.ForwardOptionArguments[
  @valuation.OptionArguments,
] with fn payoff(self) {
  self.base_arguments.payoff
}

///|
pub impl QuantoArguments for @options.ForwardOptionArguments[
  @valuation.OptionArguments,
] with fn exercise(self) {
  self.base_arguments.exercise
}

///|
pub impl QuantoArguments for @options.ForwardOptionArguments[
  @valuation.OptionArguments,
] with fn assign_from(self, source, striked) raise {
  match
    (
      source.base_arguments.payoff,
      source.base_arguments.exercise,
      source.moneyness,
      source.reset_date,
    ) {
    (Some(payoff), Some(exercise), Some(moneyness), Some(reset_date)) => {
      @options.ForwardVanillaOption::new(
        moneyness, reset_date, striked, exercise,
      ).setup_arguments(self)
      self.base_arguments.set_payoff(Some(payoff))
    }
    _ => @valuation.PricingEngineArguments::validate(source)
  }
}

///|
pub struct QuantoEngine[A] {
  core : @valuation.GenericEngine[
    A,
    @options.QuantoOptionResults[@instruments.OneAssetOptionResults],
  ]
  process : @equity.GeneralizedBlackScholesProcess
  foreign_risk_free_rate : @observe.Handle[&@yield.YieldTermStructure]
  exchange_rate_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure]
  correlation : @observe.Handle[&@quotes.Quote]
  priv prepare_engine : (@equity.GeneralizedBlackScholesProcess) -> (
    &@valuation.AbstractPricingEngine,
    @valuation.GenericEngine[A, @instruments.OneAssetOptionResults],
  ) raise
}

///|
/// The factory and its instrument-family core accessor represent the underlying
/// engine template parameter. Each calculation constructs a fresh engine.
pub fn[A : QuantoArguments, E : @valuation.AbstractPricingEngine] QuantoEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  foreign_risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  exchange_rate_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  correlation : @observe.Handle[&@quotes.Quote],
  make_engine : (@equity.GeneralizedBlackScholesProcess) -> E raise,
  core_of : (E) -> @valuation.GenericEngine[
    A,
    @instruments.OneAssetOptionResults,
  ],
) -> QuantoEngine[A] raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    A::create(),
    @options.QuantoOptionResults::new(@instruments.OneAssetOptionResults::new()),
  )
  let engine_node = @observe.Observable::node(core)
  engine_node.register_with(@observe.Observable::node(process))
  engine_node.register_with(@observe.Observable::node(foreign_risk_free_rate))
  engine_node.register_with(@observe.Observable::node(exchange_rate_volatility))
  engine_node.register_with(@observe.Observable::node(correlation))
  {
    core,
    process,
    foreign_risk_free_rate,
    exchange_rate_volatility,
    correlation,
    prepare_engine: fn(adjusted_process) raise {
      let engine = make_engine(adjusted_process)
      @valuation.AbstractPricingEngine::reset(engine)
      (engine, core_of(engine))
    },
  }
}

///|
pub fn[A : QuantoArguments] QuantoEngine::calculate(
  self : QuantoEngine[A],
) -> Unit raise {
  let arguments = self.core.get_arguments()
  let payoff = A::payoff(arguments).bind(@instruments.as_striked_type_payoff)
  @base.ql_require(payoff is Some(_), "non-striked payoff given")
  let striked = payoff.unwrap()
  let strike = striked.strike()
  let spot = self.process.state_variable()
  @base.ql_require(
    @quotes.Quote::value(spot.get()) > 0.0,
    "negative or null underlying",
  )
  let risk_free_rate = self.process.risk_free_rate()
  let dividend_yield = @quanto_ts.QuantoTermStructure::new(
    self.process.dividend_yield(),
    risk_free_rate,
    self.foreign_risk_free_rate,
    self.process.black_volatility(),
    strike,
    self.exchange_rate_volatility,
    1.0,
    @quotes.Quote::value(self.correlation.get()),
  )
  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividend_yield))
  let quanto_process = @equity.GeneralizedBlackScholesProcess::new(
    spot,
    dividend_handle,
    risk_free_rate,
    self.process.black_volatility(),
  )
  let (engine, core) = (self.prepare_engine)(quanto_process)
  let inner = core.get_arguments()
  A::assign_from(inner, arguments, striked)
  @valuation.PricingEngineArguments::validate(inner)
  engine.calculate()
  let original = core.get_results()
  let results = self.core.get_results()
  let base_results = results.base_results
  let instrument = base_results.instrument_results
  instrument.set_values(
    value?=original.instrument_results.value,
    error_estimate?=instrument.error_estimate,
    valuation_date?=instrument.valuation_date,
  )
  let greeks = base_results.greeks
  greeks.set_delta(original.greeks.delta)
  greeks.set_gamma(original.greeks.gamma)
  greeks.set_theta(original.greeks.theta)
  let dividend_rho = original.greeks.dividend_rho
  match (original.greeks.rho, dividend_rho) {
    (Some(rho), Some(div_rho)) => {
      greeks.set_rho(Some(rho + div_rho))
      greeks.set_dividend_rho(dividend_rho)
    }
    _ => {
      greeks.set_rho(None)
      greeks.set_dividend_rho(None)
    }
  }
  let exercise = match A::exercise(arguments) {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  let expiry = @valuation.Exercise::last_date(exercise)
  let fx_vol = @equityfx.BlackVolTermStructure::black_vol(
    self.exchange_rate_volatility.get(),
    expiry,
    1.0,
  )
  greeks.set_vega(
    match (original.greeks.vega, dividend_rho) {
      (Some(vega), Some(div_rho)) =>
        Some(
          vega + @quotes.Quote::value(self.correlation.get()) * fx_vol * div_rho,
        )
      _ => None
    },
  )
  match dividend_rho {
    Some(div_rho) => {
      let equity_vol = () => {
        @equityfx.BlackVolTermStructure::black_vol(
          self.process.black_volatility().get(),
          expiry,
          @quotes.Quote::value(spot.get()),
        )
      }
      let volatility = equity_vol()
      results.qvega = Some(
        @quotes.Quote::value(self.correlation.get()) * equity_vol() * div_rho,
      )
      results.qrho = Some(-div_rho)
      results.qlambda = Some(fx_vol * volatility * div_rho)
    }
    None => {
      results.qvega = None
      results.qrho = None
      results.qlambda = None
    }
  }
}

///|
pub impl[A] @observe.Observable for QuantoEngine[A] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[A : QuantoArguments] @valuation.AbstractPricingEngine for QuantoEngine[
  A,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[A : QuantoArguments] @valuation.AbstractPricingEngine for QuantoEngine[
  A,
] with fn calculate(self) raise {
  self.calculate()
}

///|
pub impl @options.QuantoVanillaOptionEngine for QuantoEngine[
  @valuation.OptionArguments,
] with fn core(self) {
  self.core
}

///|
pub impl @options.QuantoBarrierOptionEngine for QuantoEngine[
  @options.BarrierOptionArguments,
] with fn core(self) {
  self.core
}

///|
pub impl @options.QuantoForwardVanillaOptionEngine for QuantoEngine[
  @options.ForwardOptionArguments[@valuation.OptionArguments],
] with fn core(self) {
  self.core
}
