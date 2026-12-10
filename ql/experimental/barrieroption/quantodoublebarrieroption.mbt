// Ported from QuantLib v1.44 ql/experimental/barrieroption/quantodoublebarrieroption.hpp.
// Ported from QuantLib v1.44 ql/experimental/barrieroption/quantodoublebarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Thema Consulting SA

///|
/// Quanto version of a double-barrier option.
pub struct QuantoDoubleBarrierOption {
  priv option : @options.DoubleBarrierOption
  priv mut qvega_value : Double?
  priv mut qrho_value : Double?
  priv mut qlambda_value : Double?
}

///|
pub fn QuantoDoubleBarrierOption::delta(self : Self) -> Double raise {
  self.option.option.delta()
}

///|
pub fn QuantoDoubleBarrierOption::delta_forward(self : Self) -> Double raise {
  self.option.option.delta_forward()
}

///|
pub fn QuantoDoubleBarrierOption::elasticity(self : Self) -> Double raise {
  self.option.option.elasticity()
}

///|
pub fn QuantoDoubleBarrierOption::gamma(self : Self) -> Double raise {
  self.option.option.gamma()
}

///|
pub fn QuantoDoubleBarrierOption::theta(self : Self) -> Double raise {
  self.option.option.theta()
}

///|
pub fn QuantoDoubleBarrierOption::theta_per_day(self : Self) -> Double raise {
  self.option.option.theta_per_day()
}

///|
pub fn QuantoDoubleBarrierOption::vega(self : Self) -> Double raise {
  self.option.option.vega()
}

///|
pub fn QuantoDoubleBarrierOption::rho(self : Self) -> Double raise {
  self.option.option.rho()
}

///|
pub fn QuantoDoubleBarrierOption::dividend_rho(self : Self) -> Double raise {
  self.option.option.dividend_rho()
}

///|
pub fn QuantoDoubleBarrierOption::strike_sensitivity(
  self : Self,
) -> Double raise {
  self.option.option.strike_sensitivity()
}

///|
pub fn QuantoDoubleBarrierOption::itm_cash_probability(
  self : Self,
) -> Double raise {
  self.option.option.itm_cash_probability()
}

///|
pub fn QuantoDoubleBarrierOption::new(
  barrier_type : @instruments.DoubleBarrier,
  barrier_lo : Double,
  barrier_hi : Double,
  rebate : Double,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: @options.DoubleBarrierOption::new(
      barrier_type, barrier_lo, barrier_hi, rebate, payoff, exercise,
    ),
    qvega_value: None,
    qrho_value: None,
    qlambda_value: None,
  }
}

///|
pub fn QuantoDoubleBarrierOption::qvega(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  let value = self.qvega_value.unwrap_or(@base.null())
  @base.ql_require(
    !@base.is_null(value),
    "exchange rate vega calculation failed",
  )
  value
}

///|
pub fn QuantoDoubleBarrierOption::qrho(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  let value = self.qrho_value.unwrap_or(@base.null())
  @base.ql_require(
    !@base.is_null(value),
    "foreign interest rate rho calculation failed",
  )
  value
}

///|
pub fn QuantoDoubleBarrierOption::qlambda(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  let value = self.qlambda_value.unwrap_or(@base.null())
  @base.ql_require(
    !@base.is_null(value),
    "quanto correlation sensitivity calculation failed",
  )
  value
}

///|
pub fn QuantoDoubleBarrierOption::fetch_results(
  self : Self,
  results : @options.QuantoOptionResults[@instruments.OneAssetOptionResults],
) -> Unit {
  @instruments.OneAssetOption::fetch_results(
    self.option.option,
    results.base_results,
  )
  self.qvega_value = results.qvega
  self.qrho_value = results.qrho
  self.qlambda_value = results.qlambda
}

///|
pub type QuantoDoubleBarrierOptionArguments = @options.DoubleBarrierOptionArguments

///|
pub type QuantoDoubleBarrierOptionResults = @options.QuantoOptionResults[
  @instruments.OneAssetOptionResults,
]

///|
pub fn QuantoDoubleBarrierOption::setup_arguments(
  self : Self,
  arguments : QuantoDoubleBarrierOptionArguments,
) -> Unit {
  self.option.setup_arguments(arguments)
}

///|
pub impl @observe.Observable for QuantoDoubleBarrierOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for QuantoDoubleBarrierOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for QuantoDoubleBarrierOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for QuantoDoubleBarrierOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
  self.qvega_value = Some(0.0)
  self.qrho_value = Some(0.0)
  self.qlambda_value = Some(0.0)
}

///|
pub impl @valuation.OptionInstrument for QuantoDoubleBarrierOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub(open) trait QuantoDoubleBarrierOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    @options.DoubleBarrierOptionArguments,
    @options.QuantoOptionResults[@instruments.OneAssetOptionResults],
  ]
}

///|
pub fn QuantoDoubleBarrierOption::set_pricing_engine(
  self : Self,
  engine : &QuantoDoubleBarrierOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    QuantoDoubleBarrierOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
