// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/localconstantvol.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano

///|
/// Local volatility structure with a constant quote value.
pub struct LocalConstantVol {
  priv base_ : @volatility.VolatilityTermStructureBase
  priv volatility_ : @observe.Handle[&@quotes.Quote]
  priv day_counter_ : @time.DayCounter
}

///|
pub fn LocalConstantVol::new(
  reference_date : @time.Date,
  volatility : Double,
  day_counter : @time.DayCounter,
) -> LocalConstantVol {
  {
    base_: @volatility.VolatilityTermStructureBase::with_reference_date(
      reference_date,
      @time.Calendar::new(),
      @time.Following,
      day_counter~,
    ),
    volatility_: @quotes.make_quote_handle(volatility),
    day_counter_: day_counter,
  }
}

///|
pub fn LocalConstantVol::with_reference_date_quote(
  reference_date : @time.Date,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
) -> LocalConstantVol raise @base.QlError {
  let base = @volatility.VolatilityTermStructureBase::with_reference_date(
    reference_date,
    @time.Calendar::new(),
    @time.Following,
    day_counter~,
  )
  base.term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  { base_: base, volatility_: volatility, day_counter_: day_counter, }
}

///|
pub fn LocalConstantVol::with_settlement_days_quote(
  settlement_days : Int32,
  calendar : @time.Calendar,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
) -> LocalConstantVol raise @base.QlError {
  let base = @volatility.VolatilityTermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    @time.Following,
    day_counter~,
  )
  base.term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  { base_: base, volatility_: volatility, day_counter_: day_counter, }
}

///|
pub fn LocalConstantVol::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  volatility : Double,
  day_counter : @time.DayCounter,
) -> LocalConstantVol raise @base.QlError {
  let base = @volatility.VolatilityTermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    @time.Following,
    day_counter~,
  )
  {
    base_: base,
    volatility_: @quotes.make_quote_handle(volatility),
    day_counter_: day_counter,
  }
}

///|
pub impl LocalVolTermStructure for LocalConstantVol with fn local_vol_impl(
  self,
  _,
  _,
) raise @base.QlError {
  self.volatility_.get().value()
}

///|
pub impl @observe.Observable for LocalConstantVol with fn node(self) {
  self.base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for LocalConstantVol with fn base(self) {
  self.base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for LocalConstantVol with fn max_date(_) {
  @time.Date::max_date()
}

///|
pub impl @volatility.VolatilityTermStructure for LocalConstantVol with fn volatility_base(
  self,
) {
  self.base_
}

///|
pub impl @volatility.VolatilityTermStructure for LocalConstantVol with fn min_strike(
  _,
) {
  @base.QL_MIN_REAL
}

///|
pub impl @volatility.VolatilityTermStructure for LocalConstantVol with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
pub fn LocalConstantVol::day_counter(
  self : LocalConstantVol,
) -> @time.DayCounter {
  self.day_counter_
}

///|
/// K0001 uses a typed visitor callback for C++ acyclic visitor dispatch.
pub fn LocalConstantVol::accept(
  self : LocalConstantVol,
  visitor : @observe.Visitor[LocalConstantVol],
) -> Unit raise {
  (visitor.visit)(self)
}
