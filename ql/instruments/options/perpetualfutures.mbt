// Ported from QuantLib v1.44 ql/instruments/perpetualfutures.hpp.
// Ported from QuantLib v1.44 ql/instruments/perpetualfutures.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Hiroto Ogawa

///|
#derive(Eq)
pub(all) enum PayoffType {
  Linear
  Inverse
  Quanto
}

///|
pub impl Show for PayoffType with fn to_string(self) {
  match self {
    Linear => "Linear"
    Inverse => "Inverse"
    Quanto => "Quanto"
  }
}

///|
#derive(Eq)
pub(all) enum FundingType {
  FundingWithPreviousSpot
  FundingWithCurrentSpot
}

///|
pub impl Show for FundingType with fn to_string(self) {
  match self {
    FundingWithPreviousSpot => "FundingWithPreviousSpot"
    FundingWithCurrentSpot => "FundingWithCurrentSpot"
  }
}

///|
pub struct PerpetualFutures {
  priv instrument_base : @valuation.InstrumentBase
  priv payoff_type : PayoffType
  priv funding_type : FundingType
  priv funding_frequency : @time.Period
  priv calendar : @time.Calendar
  priv day_counter : @time.DayCounter
}

///|
pub fn PerpetualFutures::new(
  payoff_type : PayoffType,
  funding_type? : FundingType,
  funding_frequency? : @time.Period,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
) -> Self raise @base.QlError {
  {
    instrument_base: @valuation.InstrumentBase::new(),
    payoff_type,
    funding_type: funding_type.unwrap_or(FundingWithCurrentSpot),
    funding_frequency: funding_frequency
    .unwrap_or(@time.Period::new(8, @time.Hours))
    .copy(),
    calendar: calendar.unwrap_or(
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    ),
    day_counter: day_counter.unwrap_or(
      @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISDA).to_day_counter(),
    ),
  }
}

///|
pub struct PerpetualFuturesArguments {
  mut payoff_type : PayoffType?
  mut funding_type : FundingType?
  mut funding_frequency : @time.Period?
  mut calendar : @time.Calendar?
  mut day_counter : @time.DayCounter?
}

///|
pub fn PerpetualFuturesArguments::new() -> Self {
  {
    payoff_type: None,
    funding_type: None,
    funding_frequency: Some(@time.Period::new(8, @time.Hours)),
    calendar: Some(
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    ),
    day_counter: Some(
      @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISDA).to_day_counter(),
    ),
  }
}

///|
pub impl @valuation.PricingEngineArguments for PerpetualFuturesArguments with fn validate(
  self,
) raise {
  @base.ql_require(
    self.payoff_type is Some(Linear | Inverse | Quanto),
    "unknown payoff type",
  )
  @base.ql_require(
    self.funding_type is Some(FundingWithPreviousSpot | FundingWithCurrentSpot),
    "unknown funding type",
  )
}

///|
pub fn PerpetualFutures::setup_arguments(
  self : Self,
  arguments : PerpetualFuturesArguments,
) -> Unit {
  arguments.payoff_type = Some(self.payoff_type)
  arguments.funding_type = Some(self.funding_type)
  arguments.funding_frequency = Some(self.funding_frequency.copy())
  arguments.calendar = Some(self.calendar)
  arguments.day_counter = Some(self.day_counter)
}

///|
pub impl @observe.Observable for PerpetualFutures with fn node(self) {
  @valuation.InstrumentBase::node(self.instrument_base)
}

///|
pub impl @valuation.Instrument for PerpetualFutures with fn base(self) {
  self.instrument_base
}

///|
pub impl @valuation.Instrument for PerpetualFutures with fn is_expired(self) raise {
  false
}

///|
pub impl @valuation.Instrument for PerpetualFutures with fn setup_expired(self) raise {
  ()
}

///|
pub(open) trait PerpetualFuturesEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    PerpetualFuturesArguments,
    @valuation.InstrumentResults,
  ]
}

///|
pub fn PerpetualFutures::set_pricing_engine(
  self : Self,
  engine : &PerpetualFuturesEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    PerpetualFuturesEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(_results) { () },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
