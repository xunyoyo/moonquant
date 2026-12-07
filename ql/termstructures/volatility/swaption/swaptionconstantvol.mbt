// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionconstantvol.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/swaptionconstantvol.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2006, 2007 StatPro Italia srl
// Copyright (C) 2015 Peter Caspers

///|
/// A swaption structure whose volatility and shift are constant.
pub struct ConstantSwaptionVolatility {
  priv base_ : SwaptionVolatilityStructureBase
  priv volatility_ : @observe.Handle[&@quotes.Quote]
  priv max_swap_tenor_ : @time.Period
  priv volatility_type_ : @volatility.VolatilityType
  priv shift_ : Double
}

///|
fn ConstantSwaptionVolatility::with_base(
  base : SwaptionVolatilityStructureBase,
  volatility : @observe.Handle[&@quotes.Quote],
  volatility_type : @volatility.VolatilityType,
  shift : Double,
) -> ConstantSwaptionVolatility raise @base.QlError {
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  {
    base_: base,
    volatility_: volatility,
    max_swap_tenor_: @time.Period::new(100, @time.Years),
    volatility_type_: volatility_type,
    shift_: shift,
  }
}

///|
pub fn ConstantSwaptionVolatility::with_settlement_days_quote(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
) -> ConstantSwaptionVolatility raise @base.QlError {
  ConstantSwaptionVolatility::with_base(
    SwaptionVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    volatility,
    volatility_type,
    shift,
  )
}

///|
pub fn ConstantSwaptionVolatility::with_reference_date_quote(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
) -> ConstantSwaptionVolatility raise @base.QlError {
  ConstantSwaptionVolatility::with_base(
    SwaptionVolatilityStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    volatility,
    volatility_type,
    shift,
  )
}

///|
pub fn ConstantSwaptionVolatility::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : Double,
  day_counter : @time.DayCounter,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
) -> ConstantSwaptionVolatility raise @base.QlError {
  ConstantSwaptionVolatility::with_settlement_days_quote(
    settlement_days,
    calendar,
    business_day_convention,
    @quotes.make_quote_handle(volatility),
    day_counter,
    volatility_type~,
    shift~,
  )
}

///|
pub fn ConstantSwaptionVolatility::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : Double,
  day_counter : @time.DayCounter,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  shift~ : Double = 0.0,
) -> ConstantSwaptionVolatility raise @base.QlError {
  ConstantSwaptionVolatility::with_reference_date_quote(
    reference_date,
    calendar,
    business_day_convention,
    @quotes.make_quote_handle(volatility),
    day_counter,
    volatility_type~,
    shift~,
  )
}

///|
pub fn ConstantSwaptionVolatility::max_date(
  _self : ConstantSwaptionVolatility,
) -> @time.Date {
  @time.Date::max_date()
}

///|
pub fn ConstantSwaptionVolatility::min_strike(
  _self : ConstantSwaptionVolatility,
) -> Double {
  @base.QL_MIN_REAL
}

///|
pub fn ConstantSwaptionVolatility::max_strike(
  _self : ConstantSwaptionVolatility,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn ConstantSwaptionVolatility::max_swap_tenor(
  self : ConstantSwaptionVolatility,
) -> @time.Period {
  self.max_swap_tenor_.copy()
}

///|
pub fn ConstantSwaptionVolatility::volatility_type(
  self : ConstantSwaptionVolatility,
) -> @volatility.VolatilityType {
  self.volatility_type_
}

///|
pub fn ConstantSwaptionVolatility::volatility_impl(
  self : ConstantSwaptionVolatility,
  _option_time : Double,
  _swap_length : Double,
  _strike : Double,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.volatility_.get())
}

///|
pub fn ConstantSwaptionVolatility::shift_impl(
  self : ConstantSwaptionVolatility,
  _option_time : Double,
  _swap_length : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    self.volatility_type_ == @volatility.ShiftedLognormal,
    "shift parameter only makes sense for lognormal volatilities",
  )
  self.shift_
}

///|
pub impl @observe.Observable for ConstantSwaptionVolatility with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for ConstantSwaptionVolatility with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for ConstantSwaptionVolatility with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantSwaptionVolatility with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantSwaptionVolatility with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantSwaptionVolatility with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl SwaptionVolatilityStructure for ConstantSwaptionVolatility with fn swaption_base(
  self,
) {
  self.base_
}

///|
pub impl SwaptionVolatilityStructure for ConstantSwaptionVolatility with fn max_swap_tenor_parts(
  self,
) {
  (100, @time.Years)
}

///|
pub impl SwaptionVolatilityStructure for ConstantSwaptionVolatility with fn volatility_type(
  self,
) {
  self.volatility_type()
}

///|
pub impl SwaptionVolatilityStructure for ConstantSwaptionVolatility with fn volatility_impl(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  self.volatility_impl(option_time, swap_length, strike)
}

///|
pub impl SwaptionVolatilityStructure for ConstantSwaptionVolatility with fn shift_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  self.shift_impl(option_time, swap_length)
}

///|
pub impl SwaptionVolatilityStructure for ConstantSwaptionVolatility with fn smile_section_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  let section = @volatility.FlatSmileSection::with_exercise_time(
    option_time,
    @quotes.Quote::value(self.volatility_.get()),
    @curvebase.TermStructure::day_counter(self),
    volatility_type=self.volatility_type_,
    shift=self.shift_,
  )
  section
}

///|
pub impl SwaptionVolatilityStructure for ConstantSwaptionVolatility with fn volatility_impl_date_tenor(
  self,
  _option_date,
  _swap_tenor,
  _strike,
) raise @base.QlError {
  @quotes.Quote::value(self.volatility_.get())
}

///|
pub impl SwaptionVolatilityStructure for ConstantSwaptionVolatility with fn smile_section_impl_date_tenor(
  self,
  option_date,
  _swap_tenor,
) raise @base.QlError {
  @volatility.FlatSmileSection::with_exercise_date(
    option_date,
    @quotes.Quote::value(self.volatility_.get()),
    @curvebase.TermStructure::day_counter(self),
    reference_date=@curvebase.TermStructure::reference_date(self),
    volatility_type=self.volatility_type_,
    shift=self.shift_,
  )
}
