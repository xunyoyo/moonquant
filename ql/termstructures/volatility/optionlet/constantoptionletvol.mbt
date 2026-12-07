// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/constantoptionletvol.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/constantoptionletvol.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2004, 2005, 2007 StatPro Italia srl
// Copyright (C) 2015 Peter Caspers

///|
/// Constant caplet volatility with no time or strike dependence.
pub struct ConstantOptionletVolatility {
  priv base_ : OptionletVolatilityStructureBase
  priv volatility_ : @observe.Handle[&@quotes.Quote]
  priv type_ : @volatility.VolatilityType
  priv displacement_ : Double
}

///|
fn ConstantOptionletVolatility::with_observed_quote(
  base : OptionletVolatilityStructureBase,
  volatility : @observe.Handle[&@quotes.Quote],
  volatility_type : @volatility.VolatilityType,
  displacement : Double,
) -> ConstantOptionletVolatility raise @base.QlError {
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  {
    base_: base,
    volatility_: volatility,
    type_: volatility_type,
    displacement_: displacement,
  }
}

///|
/// Creates a constant optionlet volatility with a fixed reference date and value.
pub fn ConstantOptionletVolatility::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : Double,
  day_counter : @time.DayCounter,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> ConstantOptionletVolatility {
  {
    base_: OptionletVolatilityStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    volatility_: @quotes.make_quote_handle(volatility),
    type_: volatility_type.unwrap_or(@volatility.ShiftedLognormal),
    displacement_: displacement.unwrap_or(0.0),
  }
}

///|
/// Creates a constant optionlet volatility with a fixed reference date and quote.
pub fn ConstantOptionletVolatility::with_reference_date_quote(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> ConstantOptionletVolatility raise @base.QlError {
  ConstantOptionletVolatility::with_observed_quote(
    OptionletVolatilityStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    volatility,
    volatility_type.unwrap_or(@volatility.ShiftedLognormal),
    displacement.unwrap_or(0.0),
  )
}

///|
/// Creates a constant optionlet volatility with a moving reference date and value.
pub fn ConstantOptionletVolatility::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : Double,
  day_counter : @time.DayCounter,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> ConstantOptionletVolatility raise @base.QlError {
  {
    base_: OptionletVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    volatility_: @quotes.make_quote_handle(volatility),
    type_: volatility_type.unwrap_or(@volatility.ShiftedLognormal),
    displacement_: displacement.unwrap_or(0.0),
  }
}

///|
/// Creates a constant optionlet volatility with a moving reference date and quote.
pub fn ConstantOptionletVolatility::with_settlement_days_quote(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter : @time.DayCounter,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> ConstantOptionletVolatility raise @base.QlError {
  ConstantOptionletVolatility::with_observed_quote(
    OptionletVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    volatility,
    volatility_type.unwrap_or(@volatility.ShiftedLognormal),
    displacement.unwrap_or(0.0),
  )
}

///|
pub impl OptionletVolatilityStructure for ConstantOptionletVolatility with fn optionlet_base(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for ConstantOptionletVolatility with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for ConstantOptionletVolatility with fn max_date(
  _,
) {
  @time.Date::max_date()
}

///|
pub impl @curvebase.TermStructure for ConstantOptionletVolatility with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantOptionletVolatility with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantOptionletVolatility with fn min_strike(
  _,
) {
  @base.QL_MIN_REAL
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantOptionletVolatility with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
pub impl OptionletVolatilityStructure for ConstantOptionletVolatility with fn volatility_type(
  self,
) {
  self.type_
}

///|
pub impl OptionletVolatilityStructure for ConstantOptionletVolatility with fn displacement(
  self,
) {
  self.displacement_
}

///|
pub impl OptionletVolatilityStructure for ConstantOptionletVolatility with fn volatility_impl_time(
  self,
  _,
  _,
) raise @base.QlError {
  @quotes.Quote::value(self.volatility_.get())
}

///|
pub impl OptionletVolatilityStructure for ConstantOptionletVolatility with fn smile_section_impl_time(
  self,
  option_time,
) raise @base.QlError {
  @volatility.FlatSmileSection::with_exercise_time(
    option_time,
    @quotes.Quote::value(self.volatility_.get()),
    @curvebase.TermStructure::day_counter(self),
  )
}

///|
pub impl OptionletVolatilityStructure for ConstantOptionletVolatility with fn smile_section_impl_date(
  self,
  option_date,
) raise @base.QlError {
  @volatility.FlatSmileSection::with_exercise_date(
    option_date,
    @quotes.Quote::value(self.volatility_.get()),
    @curvebase.TermStructure::day_counter(self),
    reference_date=@curvebase.TermStructure::reference_date(self),
  )
}
