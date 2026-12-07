// Ported from QuantLib v1.44 ql/instruments/twoassetbarrieroption.hpp.
// Ported from QuantLib v1.44 ql/instruments/twoassetbarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct TwoAssetBarrierOption {
  option_base : @valuation.OptionBase
  payoff : &@instruments.StrikedTypePayoff
  exercise : &@valuation.Exercise
  barrier_type : @instruments.Barrier
  barrier : Double
}

///|
pub struct TwoAssetBarrierOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut barrier_type : @instruments.Barrier?
  mut barrier : Double?
}

///|
pub fn TwoAssetBarrierOptionArguments::new() -> Self {
  { payoff: None, exercise: None, barrier_type: None, barrier: None, }
}

///|
pub impl @valuation.PricingEngineArguments for TwoAssetBarrierOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(self.barrier_type is Some(_), "unknown type")
  @base.ql_require(self.barrier is Some(_), "no barrier given")
}

///|
pub fn TwoAssetBarrierOption::new(
  barrier_type : @instruments.Barrier,
  barrier : Double,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option_base: @valuation.OptionBase::new(payoff, exercise),
    payoff,
    exercise,
    barrier_type,
    barrier,
  }
}

///|
pub fn TwoAssetBarrierOption::setup_arguments(
  self : Self,
  args : TwoAssetBarrierOptionArguments,
) -> Unit {
  args.payoff = Some(self.payoff)
  args.exercise = Some(self.exercise)
  args.barrier_type = Some(self.barrier_type)
  args.barrier = Some(self.barrier)
}

///|
pub impl @observe.Observable for TwoAssetBarrierOption with fn node(self) {
  @valuation.InstrumentBase::node(
    @valuation.OptionBase::instrument_base(self.option_base),
  )
}

///|
pub impl @valuation.Instrument for TwoAssetBarrierOption with fn base(self) {
  @valuation.OptionBase::instrument_base(self.option_base)
}

///|
pub impl @valuation.Instrument for TwoAssetBarrierOption with fn is_expired(
  self,
) raise {
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(@valuation.Exercise::last_date(self.exercise)),
  )
}

///|
pub impl @valuation.Instrument for TwoAssetBarrierOption with fn setup_expired(
  self,
) raise {
  @valuation.InstrumentBase::set_results(
    @valuation.OptionBase::instrument_base(self.option_base),
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
}

///|
pub impl @valuation.OptionInstrument for TwoAssetBarrierOption with fn option_base(
  self,
) {
  self.option_base
}

///|
pub(open) trait TwoAssetBarrierOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    TwoAssetBarrierOptionArguments,
    @valuation.InstrumentResults,
  ]
  fn triggered(Self, Double) -> Bool raise = _
}

///|
impl TwoAssetBarrierOptionEngine with fn triggered(self, underlying) raise {
  let arguments = @valuation.GenericEngine::get_arguments(
    TwoAssetBarrierOptionEngine::core(self),
  )
  let barrier_type = match arguments.barrier_type {
    Some(value) => value
    None => @base.ql_fail("unknown type")
  }
  let barrier = match arguments.barrier {
    Some(value) => value
    None => @base.ql_fail("no barrier given")
  }
  match barrier_type {
    @instruments.DownIn | @instruments.DownOut => underlying < barrier
    @instruments.UpIn | @instruments.UpOut => underlying > barrier
  }
}

///|
pub fn TwoAssetBarrierOption::set_pricing_engine(
  self : Self,
  engine : &TwoAssetBarrierOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    TwoAssetBarrierOptionEngine::core(engine),
    fn(args) { self.setup_arguments(args) },
    fn(results) {
      @valuation.InstrumentBase::set_results(
        @valuation.OptionBase::instrument_base(self.option_base),
        results,
      )
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
