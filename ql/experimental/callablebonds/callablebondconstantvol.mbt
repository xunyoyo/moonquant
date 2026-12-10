// Ported from QuantLib v1.44 ql/experimental/callablebonds/callablebondconstantvol.hpp.
// Ported from QuantLib v1.44 ql/experimental/callablebonds/callablebondconstantvol.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Allen Kuo

///|
/// Callable-bond volatility with no time, length, or strike dependence.
pub struct CallableBondConstantVolatility {
  priv base_ : CallableBondVolatilityStructureBase
  priv volatility_ : @observe.Handle[&@quotes.Quote]
  priv day_counter_ : @time.DayCounter
  priv max_bond_tenor_ : @time.Period
}

///|
fn CallableBondConstantVolatility::with_base(
  base : CallableBondVolatilityStructureBase,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
) -> CallableBondConstantVolatility raise @base.QlError {
  base.term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  {
    base_: base,
    volatility_: volatility,
    day_counter_: day_counter,
    max_bond_tenor_: @time.Period::new(100, @time.Years),
  }
}

///|
pub fn CallableBondConstantVolatility::with_reference_date(
  reference_date : @time.Date,
  volatility : Double,
  day_counter : @time.DayCounter,
) -> CallableBondConstantVolatility raise @base.QlError {
  CallableBondConstantVolatility::with_reference_date_quote(
    reference_date,
    @quotes.make_quote_handle(volatility),
    day_counter,
  )
}

///|
pub fn CallableBondConstantVolatility::with_reference_date_quote(
  reference_date : @time.Date,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
) -> CallableBondConstantVolatility raise @base.QlError {
  CallableBondConstantVolatility::with_base(
    CallableBondVolatilityStructureBase::with_reference_date(
      reference_date,
      day_counter~,
    ),
    volatility,
    day_counter,
  )
}

///|
pub fn CallableBondConstantVolatility::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  volatility : Double,
  day_counter : @time.DayCounter,
) -> CallableBondConstantVolatility raise @base.QlError {
  CallableBondConstantVolatility::with_settlement_days_quote(
    settlement_days,
    calendar,
    @quotes.make_quote_handle(volatility),
    day_counter,
  )
}

///|
pub fn CallableBondConstantVolatility::with_settlement_days_quote(
  settlement_days : Int32,
  calendar : @time.Calendar,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
) -> CallableBondConstantVolatility raise @base.QlError {
  CallableBondConstantVolatility::with_base(
    CallableBondVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
    ),
    volatility,
    day_counter,
  )
}

///|
pub fn CallableBondConstantVolatility::day_counter(
  self : CallableBondConstantVolatility,
) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn CallableBondConstantVolatility::max_date(
  _self : CallableBondConstantVolatility,
) -> @time.Date {
  @time.Date::max_date()
}

///|
pub fn CallableBondConstantVolatility::max_bond_tenor(
  self : CallableBondConstantVolatility,
) -> @time.Period {
  self.max_bond_tenor_.copy()
}

///|
pub fn CallableBondConstantVolatility::max_bond_length(
  _self : CallableBondConstantVolatility,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn CallableBondConstantVolatility::min_strike(
  _self : CallableBondConstantVolatility,
) -> Double {
  @base.QL_MIN_REAL
}

///|
pub fn CallableBondConstantVolatility::max_strike(
  _self : CallableBondConstantVolatility,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn CallableBondConstantVolatility::volatility_impl(
  self : CallableBondConstantVolatility,
  _option_time : Double,
  _bond_length : Double,
  _strike : Double,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.volatility_.get())
}

///|
pub fn CallableBondConstantVolatility::volatility_impl_date_tenor(
  self : CallableBondConstantVolatility,
  _option_date : @time.Date,
  _bond_tenor : @time.Period,
  _strike : Double,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.volatility_.get())
}

///|
pub fn CallableBondConstantVolatility::smile_section_impl(
  self : CallableBondConstantVolatility,
  option_time : Double,
  _bond_length : Double,
) -> &@volatility.SmileSection raise @base.QlError {
  @volatility.FlatSmileSection::with_exercise_time(
    option_time,
    @quotes.Quote::value(self.volatility_.get()),
    self.day_counter_,
  )
}

///|
pub impl @observe.Observable for CallableBondConstantVolatility with fn node(
  self,
) {
  self.base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for CallableBondConstantVolatility with fn base(
  self,
) {
  self.base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for CallableBondConstantVolatility with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for CallableBondConstantVolatility with fn day_counter(
  self,
) {
  self.day_counter()
}

///|
pub impl CallableBondVolatilityStructure for CallableBondConstantVolatility with fn callable_bond_base(
  self,
) {
  self.base_
}

///|
pub impl CallableBondVolatilityStructure for CallableBondConstantVolatility with fn max_bond_tenor_parts(
  self,
) {
  (100, @time.Years)
}

///|
pub impl CallableBondVolatilityStructure for CallableBondConstantVolatility with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl CallableBondVolatilityStructure for CallableBondConstantVolatility with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl CallableBondVolatilityStructure for CallableBondConstantVolatility with fn max_bond_length(
  self,
) {
  self.max_bond_length()
}

///|
pub impl CallableBondVolatilityStructure for CallableBondConstantVolatility with fn volatility_impl(
  self,
  option_time,
  bond_length,
  strike,
) raise @base.QlError {
  self.volatility_impl(option_time, bond_length, strike)
}

///|
pub impl CallableBondVolatilityStructure for CallableBondConstantVolatility with fn volatility_impl_date_tenor(
  self,
  option_date,
  bond_tenor,
  strike,
) raise @base.QlError {
  self.volatility_impl_date_tenor(option_date, bond_tenor, strike)
}

///|
pub impl CallableBondVolatilityStructure for CallableBondConstantVolatility with fn smile_section_impl(
  self,
  option_time,
  bond_length,
) raise @base.QlError {
  self.smile_section_impl(option_time, bond_length)
}
