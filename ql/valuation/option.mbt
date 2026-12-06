// Ported from QuantLib v1.44 ql/option.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// The option direction. `OptionType` avoids colliding with the package's
/// existing `Type` alias for `Position`.
#derive(Eq)
pub(all) enum OptionType {
  Put
  Call
}

///|
pub impl Show for OptionType with fn to_string(self) {
  match self {
    Put => "Put"
    Call => "Call"
  }
}

///|
/// Option arguments shared by pricing engines. Missing values correspond to
/// QuantLib's empty shared pointers.
pub struct OptionArguments {
  mut payoff : &Payoff?
  mut exercise : &Exercise?
}

///|
pub fn OptionArguments::new(
  payoff? : &Payoff,
  exercise? : &Exercise,
) -> OptionArguments {
  { payoff, exercise, }
}

///|
/// Replaces the payoff held by the engine's arguments object.
pub fn OptionArguments::set_payoff(
  self : OptionArguments,
  payoff : &Payoff?,
) -> Unit {
  self.payoff = payoff
}

///|
/// Replaces the exercise held by the engine's arguments object.
pub fn OptionArguments::set_exercise(
  self : OptionArguments,
  exercise : &Exercise?,
) -> Unit {
  self.exercise = exercise
}

///|
pub impl PricingEngineArguments for OptionArguments with fn validate(self) {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
}

///|
/// Additional option results from QuantLib's `Greeks` result mixin.
pub struct Greeks {
  mut delta : Double?
  mut gamma : Double?
  mut theta : Double?
  mut vega : Double?
  mut rho : Double?
  mut dividend_rho : Double?
}

///|
pub fn Greeks::new() -> Greeks {
  {
    delta: None,
    gamma: None,
    theta: None,
    vega: None,
    rho: None,
    dividend_rho: None,
  }
}

///|
pub fn Greeks::reset(self : Greeks) -> Unit {
  self.delta = None
  self.gamma = None
  self.theta = None
  self.vega = None
  self.rho = None
  self.dividend_rho = None
}

///|
/// Sets a calculated delta.
pub fn Greeks::set_delta(self : Greeks, value : Double?) -> Unit {
  self.delta = value
}

///|
pub fn Greeks::set_gamma(self : Greeks, value : Double?) -> Unit {
  self.gamma = value
}

///|
pub fn Greeks::set_theta(self : Greeks, value : Double?) -> Unit {
  self.theta = value
}

///|
pub fn Greeks::set_vega(self : Greeks, value : Double?) -> Unit {
  self.vega = value
}

///|
pub fn Greeks::set_rho(self : Greeks, value : Double?) -> Unit {
  self.rho = value
}

///|
pub fn Greeks::set_dividend_rho(self : Greeks, value : Double?) -> Unit {
  self.dividend_rho = value
}

///|
pub impl PricingEngineResults for Greeks with fn reset(self) {
  self.reset()
}

///|
/// Further option results from QuantLib's `MoreGreeks` result mixin.
pub struct MoreGreeks {
  mut itm_cash_probability : Double?
  mut delta_forward : Double?
  mut elasticity : Double?
  mut theta_per_day : Double?
  mut strike_sensitivity : Double?
}

///|
pub fn MoreGreeks::new() -> MoreGreeks {
  {
    itm_cash_probability: None,
    delta_forward: None,
    elasticity: None,
    theta_per_day: None,
    strike_sensitivity: None,
  }
}

///|
pub fn MoreGreeks::reset(self : MoreGreeks) -> Unit {
  self.itm_cash_probability = None
  self.delta_forward = None
  self.elasticity = None
  self.theta_per_day = None
  self.strike_sensitivity = None
}

///|
pub fn MoreGreeks::set_itm_cash_probability(
  self : MoreGreeks,
  value : Double?,
) -> Unit {
  self.itm_cash_probability = value
}

///|
pub fn MoreGreeks::set_delta_forward(
  self : MoreGreeks,
  value : Double?,
) -> Unit {
  self.delta_forward = value
}

///|
pub fn MoreGreeks::set_elasticity(self : MoreGreeks, value : Double?) -> Unit {
  self.elasticity = value
}

///|
pub fn MoreGreeks::set_theta_per_day(
  self : MoreGreeks,
  value : Double?,
) -> Unit {
  self.theta_per_day = value
}

///|
pub fn MoreGreeks::set_strike_sensitivity(
  self : MoreGreeks,
  value : Double?,
) -> Unit {
  self.strike_sensitivity = value
}

///|
pub impl PricingEngineResults for MoreGreeks with fn reset(self) {
  self.reset()
}

///|
/// State corresponding to the protected payoff and exercise members of the
/// C++ `Option` base. Subclasses in other packages use this base state.
pub struct OptionBase {
  priv instrument : InstrumentBase
  priv payoff_value : &Payoff
  priv exercise_value : &Exercise
}

///|
pub fn OptionBase::new(
  payoff : &Payoff,
  exercise : &Exercise,
) -> OptionBase raise @base.QlError {
  {
    instrument: InstrumentBase::new(),
    payoff_value: payoff,
    exercise_value: exercise,
  }
}

///|
pub fn OptionBase::instrument_base(self : OptionBase) -> InstrumentBase {
  self.instrument
}

///|
pub fn OptionBase::payoff(self : OptionBase) -> &Payoff {
  self.payoff_value
}

///|
pub fn OptionBase::exercise(self : OptionBase) -> &Exercise {
  self.exercise_value
}

///|
/// Copies the option's protected payoff and exercise into engine arguments.
pub fn OptionBase::setup_arguments(
  self : OptionBase,
  arguments : OptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff_value)
  arguments.exercise = Some(self.exercise_value)
}

///|
/// Shared option behavior. MoonBit reserves `Option` as a type name, so the
/// C++ class maps to `OptionInstrument`. Concrete types provide the inherited
/// instrument base and expiry condition.
pub(open) trait OptionInstrument: Instrument {
  fn option_base(Self) -> OptionBase
  fn payoff(Self) -> &Payoff = _
  fn exercise(Self) -> &Exercise = _
  fn setup_arguments(Self, OptionArguments) -> Unit = _
}

///|
impl OptionInstrument with fn payoff(self) {
  self.option_base().payoff()
}

///|
impl OptionInstrument with fn exercise(self) {
  self.option_base().exercise()
}

///|
impl OptionInstrument with fn setup_arguments(self, arguments) {
  self.option_base().setup_arguments(arguments)
}
