// Ported from QuantLib v1.44 ql/instruments/writerextensibleoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/writerextensibleoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct WriterExtensibleOption {
  priv option_base : @valuation.OptionBase
  priv payoff1 : @instruments.PlainVanillaPayoff
  priv exercise1 : &@valuation.Exercise
  priv second_payoff : @instruments.PlainVanillaPayoff
  priv second_exercise : &@valuation.Exercise
  priv mut delta_value : Double?
  priv mut delta_forward_value : Double?
  priv mut elasticity_value : Double?
  priv mut gamma_value : Double?
  priv mut theta_value : Double?
  priv mut theta_per_day_value : Double?
  priv mut vega_value : Double?
  priv mut rho_value : Double?
  priv mut dividend_rho_value : Double?
  priv mut strike_sensitivity_value : Double?
  priv mut itm_cash_probability_value : Double?
}

///|
pub struct WriterExtensibleOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut second_payoff : &@valuation.Payoff?
  mut second_exercise : &@valuation.Exercise?
}

///|
pub fn WriterExtensibleOptionArguments::new() -> Self {
  { payoff: None, exercise: None, second_payoff: None, second_exercise: None, }
}

///|
pub impl @valuation.PricingEngineArguments for WriterExtensibleOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  let exercise = match self.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(self.second_payoff is Some(_), "no second payoff given")
  let second_exercise = match self.second_exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no second exercise given")
  }
  @base.ql_require(
    @valuation.Exercise::last_date(second_exercise) >
    @valuation.Exercise::last_date(exercise),
    "second exercise date is not later than the first",
  )
}

///|
pub fn WriterExtensibleOption::new(
  payoff : @instruments.PlainVanillaPayoff,
  exercise : &@valuation.Exercise,
  second_payoff : @instruments.PlainVanillaPayoff,
  second_exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option_base: @valuation.OptionBase::new(payoff, exercise),
    payoff1: payoff,
    exercise1: exercise,
    second_payoff,
    second_exercise,
    delta_value: None,
    delta_forward_value: None,
    elasticity_value: None,
    gamma_value: None,
    theta_value: None,
    theta_per_day_value: None,
    vega_value: None,
    rho_value: None,
    dividend_rho_value: None,
    strike_sensitivity_value: None,
    itm_cash_probability_value: None,
  }
}

///|
pub fn WriterExtensibleOption::payoff2(self : Self) -> &@valuation.Payoff {
  self.second_payoff
}

///|
pub fn WriterExtensibleOption::exercise2(self : Self) -> &@valuation.Exercise {
  self.second_exercise
}

///|
pub fn WriterExtensibleOption::setup_arguments(
  self : Self,
  arguments : WriterExtensibleOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff1)
  arguments.exercise = Some(self.exercise1)
  arguments.second_payoff = Some(self.second_payoff)
  arguments.second_exercise = Some(self.second_exercise)
}

///|
pub impl @observe.Observable for WriterExtensibleOption with fn node(self) {
  @valuation.InstrumentBase::node(
    @valuation.OptionBase::instrument_base(self.option_base),
  )
}

///|
pub impl @valuation.Instrument for WriterExtensibleOption with fn base(self) {
  @valuation.OptionBase::instrument_base(self.option_base)
}

///|
pub impl @valuation.Instrument for WriterExtensibleOption with fn is_expired(
  self,
) raise {
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(
      @valuation.Exercise::last_date(self.second_exercise),
    ),
  )
}

///|
pub impl @valuation.Instrument for WriterExtensibleOption with fn setup_expired(
  self,
) raise {
  @valuation.InstrumentBase::set_results(
    @valuation.OptionBase::instrument_base(self.option_base),
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
  self.delta_value = Some(0.0)
  self.delta_forward_value = Some(0.0)
  self.elasticity_value = Some(0.0)
  self.gamma_value = Some(0.0)
  self.theta_value = Some(0.0)
  self.theta_per_day_value = Some(0.0)
  self.vega_value = Some(0.0)
  self.rho_value = Some(0.0)
  self.dividend_rho_value = Some(0.0)
  self.strike_sensitivity_value = Some(0.0)
  self.itm_cash_probability_value = Some(0.0)
}

///|
pub impl @valuation.OptionInstrument for WriterExtensibleOption with fn option_base(
  self,
) {
  self.option_base
}

///|
fn require_writer_greek(
  value : Double?,
  name : String,
) -> Double raise @base.QlError {
  @base.ql_require(value is Some(_), name + " not provided")
  value.unwrap()
}

///|
pub fn WriterExtensibleOption::delta(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.delta_value, "delta")
}

///|
pub fn WriterExtensibleOption::delta_forward(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.delta_forward_value, "forward delta")
}

///|
pub fn WriterExtensibleOption::elasticity(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.elasticity_value, "elasticity")
}

///|
pub fn WriterExtensibleOption::gamma(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.gamma_value, "gamma")
}

///|
pub fn WriterExtensibleOption::theta(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.theta_value, "theta")
}

///|
pub fn WriterExtensibleOption::theta_per_day(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.theta_per_day_value, "theta per-day")
}

///|
pub fn WriterExtensibleOption::vega(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.vega_value, "vega")
}

///|
pub fn WriterExtensibleOption::rho(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.rho_value, "rho")
}

///|
pub fn WriterExtensibleOption::dividend_rho(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.dividend_rho_value, "dividend rho")
}

///|
pub fn WriterExtensibleOption::strike_sensitivity(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.strike_sensitivity_value, "strike sensitivity")
}

///|
pub fn WriterExtensibleOption::itm_cash_probability(
  self : Self,
) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_writer_greek(self.itm_cash_probability_value, "ITM cash probability")
}

///|
fn WriterExtensibleOption::fetch_results(
  self : Self,
  results : @instruments.OneAssetOptionResults,
) -> Unit {
  @valuation.InstrumentBase::set_results(
    @valuation.OptionBase::instrument_base(self.option_base),
    results.instrument_results,
  )
  self.delta_value = results.greeks.delta
  self.gamma_value = results.greeks.gamma
  self.theta_value = results.greeks.theta
  self.vega_value = results.greeks.vega
  self.rho_value = results.greeks.rho
  self.dividend_rho_value = results.greeks.dividend_rho
  self.delta_forward_value = results.more_greeks.delta_forward
  self.elasticity_value = results.more_greeks.elasticity
  self.theta_per_day_value = results.more_greeks.theta_per_day
  self.strike_sensitivity_value = results.more_greeks.strike_sensitivity
  self.itm_cash_probability_value = results.more_greeks.itm_cash_probability
}

///|
pub(open) trait WriterExtensibleOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    WriterExtensibleOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn WriterExtensibleOption::set_pricing_engine(
  self : Self,
  engine : &WriterExtensibleOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    WriterExtensibleOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
