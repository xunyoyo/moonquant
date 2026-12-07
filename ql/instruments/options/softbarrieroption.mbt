// Ported from QuantLib v1.44 ql/instruments/softbarrieroption.hpp.
// Ported from QuantLib v1.44 ql/instruments/softbarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 William Day

///|
pub struct SoftBarrierOption {
  option : @instruments.OneAssetOption
  priv payoff : &@instruments.StrikedTypePayoff
  priv barrier_type : @instruments.Barrier
  priv barrier_lo : Double
  priv barrier_hi : Double
}

///|
pub fn SoftBarrierOption::new(
  barrier_type : @instruments.Barrier,
  barrier_lo : Double,
  barrier_hi : Double,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    barrier_type,
    barrier_lo,
    barrier_hi,
  }
}

///|
pub(all) struct SoftBarrierOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut barrier_type : @instruments.Barrier?
  mut barrier_lo : Double?
  mut barrier_hi : Double?
}

///|
pub fn SoftBarrierOptionArguments::new() -> Self {
  {
    payoff: None,
    exercise: None,
    barrier_type: None,
    barrier_lo: None,
    barrier_hi: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for SoftBarrierOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
}

///|
pub fn SoftBarrierOption::setup_arguments(
  self : Self,
  arguments : SoftBarrierOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.barrier_type = Some(self.barrier_type)
  arguments.barrier_lo = Some(self.barrier_lo)
  arguments.barrier_hi = Some(self.barrier_hi)
}

///|
pub impl @observe.Observable for SoftBarrierOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for SoftBarrierOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for SoftBarrierOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for SoftBarrierOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for SoftBarrierOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait SoftBarrierOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    SoftBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn SoftBarrierOption::set_pricing_engine(
  self : Self,
  engine : &SoftBarrierOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    SoftBarrierOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
