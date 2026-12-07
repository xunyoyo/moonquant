// Ported from QuantLib v1.44 ql/instruments/partialtimebarrieroption.hpp.
// Ported from QuantLib v1.44 ql/instruments/partialtimebarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
#derive(Eq)
pub(all) enum PartialBarrier {
  /// Monitor from the start of the option lifetime through the cover event.
  Start
  /// Monitor after the cover event and trigger on a hit or crossing from either side.
  EndB1
  /// Monitor after the cover event and also trigger if spot starts on the wrong side.
  EndB2
}

///|
pub type Range = PartialBarrier

///|
pub struct PartialTimeBarrierOption {
  option : @instruments.OneAssetOption
  payoff : &@instruments.StrikedTypePayoff
  barrier_type : @instruments.Barrier
  barrier_range : PartialBarrier
  barrier : Double
  rebate : Double
  cover_event_date : @time.Date
}

///|
pub fn PartialTimeBarrierOption::new(
  barrier_type : @instruments.Barrier,
  barrier_range : PartialBarrier,
  barrier : Double,
  rebate : Double,
  cover_event_date : @time.Date,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    barrier_type,
    barrier_range,
    barrier,
    rebate,
    cover_event_date,
  }
}

///|
pub(all) struct PartialTimeBarrierOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut barrier_type : @instruments.Barrier?
  mut barrier_range : PartialBarrier?
  mut barrier : Double?
  mut rebate : Double?
  mut cover_event_date : @time.Date?
}

///|
pub fn PartialTimeBarrierOptionArguments::new() -> Self {
  {
    payoff: None,
    exercise: None,
    barrier_type: None,
    barrier_range: None,
    barrier: None,
    rebate: None,
    cover_event_date: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for PartialTimeBarrierOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  let exercise = match self.exercise {
    Some(value) => value
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    !@base.is_null(self.barrier.unwrap_or(@base.null())),
    "no barrier given",
  )
  @base.ql_require(
    !@base.is_null(self.rebate.unwrap_or(@base.null())),
    "no rebate given",
  )
  let cover_date = self.cover_event_date.unwrap_or(@base.null())
  @base.ql_require(!@base.is_null(cover_date), "no cover event date given")
  @base.ql_require(
    cover_date < exercise.last_date(),
    "cover event date equal or later than exercise date",
  )
}

///|
pub fn PartialTimeBarrierOption::setup_arguments(
  self : Self,
  arguments : PartialTimeBarrierOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.barrier_type = Some(self.barrier_type)
  arguments.barrier_range = Some(self.barrier_range)
  arguments.barrier = Some(self.barrier)
  arguments.rebate = Some(self.rebate)
  arguments.cover_event_date = Some(self.cover_event_date)
}

///|
pub impl @observe.Observable for PartialTimeBarrierOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for PartialTimeBarrierOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for PartialTimeBarrierOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for PartialTimeBarrierOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for PartialTimeBarrierOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait PartialTimeBarrierOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    PartialTimeBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn PartialTimeBarrierOption::set_pricing_engine(
  self : Self,
  engine : &PartialTimeBarrierOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    PartialTimeBarrierOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
