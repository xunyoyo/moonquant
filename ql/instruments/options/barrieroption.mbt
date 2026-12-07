// Ported from QuantLib v1.44 ql/instruments/barrieroption.hpp.
// Ported from QuantLib v1.44 ql/instruments/barrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Neil Firth
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2007 StatPro Italia srl
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct BarrierOption {
  option : @instruments.OneAssetOption
  payoff : &@instruments.StrikedTypePayoff
  barrier_type : @instruments.Barrier
  barrier : Double
  rebate : Double
}

///|
pub fn BarrierOption::new(
  barrier_type : @instruments.Barrier,
  barrier : Double,
  rebate : Double,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> BarrierOption raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    barrier_type,
    barrier,
    rebate,
  }
}

///|
pub struct BarrierOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut barrier_type : @instruments.Barrier?
  mut barrier : Double?
  mut rebate : Double?
}

///|
pub fn BarrierOptionArguments::new() -> BarrierOptionArguments {
  {
    payoff: None,
    exercise: None,
    barrier_type: None,
    barrier: None,
    rebate: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for BarrierOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(self.barrier_type is Some(_), "unknown type")
  @base.ql_require(self.barrier is Some(_), "no barrier given")
  @base.ql_require(self.rebate is Some(_), "no rebate given")
}

///|
pub fn BarrierOption::setup_arguments(
  self : BarrierOption,
  arguments : BarrierOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.barrier_type = Some(self.barrier_type)
  arguments.barrier = Some(self.barrier)
  arguments.rebate = Some(self.rebate)
}

///|
pub impl @observe.Observable for BarrierOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for BarrierOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for BarrierOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for BarrierOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for BarrierOption with fn option_base(self) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The argument type is checked by the engine binding (K0035).
pub(open) trait BarrierOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
/// QuantLib's protected engine helper, exposed for use by derived engines (K0016).
pub fn barrier_triggered(
  engine : &BarrierOptionEngine,
  underlying : Double,
) -> Bool raise @base.QlError {
  let arguments = BarrierOptionEngine::core(engine).get_arguments()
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
pub fn BarrierOption::set_pricing_engine(
  self : BarrierOption,
  engine : &BarrierOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    BarrierOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
