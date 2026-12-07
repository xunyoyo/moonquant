// Ported from QuantLib v1.44 ql/instruments/doublebarrieroption.hpp.
// Ported from QuantLib v1.44 ql/instruments/doublebarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Thema Consulting SA

///|
pub struct DoubleBarrierOption {
  option : @instruments.OneAssetOption
  payoff : &@instruments.StrikedTypePayoff
  barrier_type : @instruments.DoubleBarrier
  barrier_lo : Double
  barrier_hi : Double
  rebate : Double
}

///|
pub fn DoubleBarrierOption::new(
  barrier_type : @instruments.DoubleBarrier,
  barrier_lo : Double,
  barrier_hi : Double,
  rebate : Double,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> DoubleBarrierOption raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    barrier_type,
    barrier_lo,
    barrier_hi,
    rebate,
  }
}

///|
pub(all) struct DoubleBarrierOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut barrier_type : @instruments.DoubleBarrier?
  mut barrier_lo : Double?
  mut barrier_hi : Double?
  mut rebate : Double?
}

///|
pub fn DoubleBarrierOptionArguments::new() -> Self {
  {
    payoff: None,
    exercise: None,
    barrier_type: None,
    barrier_lo: None,
    barrier_hi: None,
    rebate: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for DoubleBarrierOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(self.barrier_type is Some(_), "Invalid barrier type")
  @base.ql_require(
    !@base.is_null(self.barrier_lo.unwrap_or(@base.null())),
    "no low barrier given",
  )
  @base.ql_require(
    !@base.is_null(self.barrier_hi.unwrap_or(@base.null())),
    "no high barrier given",
  )
  @base.ql_require(
    !@base.is_null(self.rebate.unwrap_or(@base.null())),
    "no rebate given",
  )
}

///|
pub fn DoubleBarrierOption::setup_arguments(
  self : Self,
  arguments : DoubleBarrierOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.barrier_type = Some(self.barrier_type)
  arguments.barrier_lo = Some(self.barrier_lo)
  arguments.barrier_hi = Some(self.barrier_hi)
  arguments.rebate = Some(self.rebate)
}

///|
pub impl @observe.Observable for DoubleBarrierOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for DoubleBarrierOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for DoubleBarrierOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for DoubleBarrierOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for DoubleBarrierOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait DoubleBarrierOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    DoubleBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn DoubleBarrierOption::set_pricing_engine(
  self : Self,
  engine : &DoubleBarrierOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    DoubleBarrierOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
/// QuantLib's protected engine helper for derived engines (K0016).
pub fn double_barrier_triggered(
  engine : &DoubleBarrierOptionEngine,
  underlying : Double,
) -> Bool {
  let arguments = DoubleBarrierOptionEngine::core(engine).get_arguments()
  underlying <= arguments.barrier_lo.unwrap_or(@base.null()) ||
  underlying >= arguments.barrier_hi.unwrap_or(@base.null())
}
