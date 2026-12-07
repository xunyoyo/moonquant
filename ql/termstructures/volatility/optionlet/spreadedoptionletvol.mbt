// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/spreadedoptionletvol.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/spreadedoptionletvol.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Peter Caspers

///|
/// Optionlet volatility structure that adds a quote to an underlying volatility.
pub struct SpreadedOptionletVolatility {
  priv base_ : OptionletVolatilityStructureBase
  priv base_volatility_ : @observe.Handle[&OptionletVolatilityStructure]
  priv spread_ : @observe.Handle[&@quotes.Quote]
  priv day_counter_fallback_ : @time.DayCounter
  priv calendar_fallback_ : @time.Calendar
  priv max_date_fallback_ : @time.Date
  priv business_day_convention_fallback_ : @time.BusinessDayConvention
  priv min_strike_fallback_ : Double
  priv max_strike_fallback_ : Double
  priv volatility_type_fallback_ : @volatility.VolatilityType
  priv displacement_fallback_ : Double
}

///|
fn SpreadedOptionletVolatility::current_underlying(
  self : SpreadedOptionletVolatility,
) -> &OptionletVolatilityStructure raise @base.QlError {
  self.base_volatility_.get()
}

///|
pub fn SpreadedOptionletVolatility::new(
  base_volatility : @observe.Handle[&OptionletVolatilityStructure],
  spread : @observe.Handle[&@quotes.Quote],
) -> SpreadedOptionletVolatility raise @base.QlError {
  let underlying : &OptionletVolatilityStructure? = Some(base_volatility.get()) catch {
    _ => None
  }
  let base = OptionletVolatilityStructureBase::new()
  let node = base.volatility_base().term_structure().node
  node.register_with(@observe.Observable::node(base_volatility))
  node.register_with(@observe.Observable::node(spread))
  if underlying is Some(value) &&
    @curvebase.TermStructure::allows_extrapolation(value) {
    base.volatility_base().term_structure().enable_extrapolation()
  }
  let day_counter_fallback = match underlying {
    Some(value) => @curvebase.TermStructure::day_counter(value)
    None => @time.DayCounter::new()
  }
  let calendar_fallback = match underlying {
    Some(value) => @curvebase.TermStructure::calendar(value)
    None => @time.Calendar::new()
  }
  let max_date_fallback = match underlying {
    Some(value) => @curvebase.TermStructure::max_date(value)
    None => @time.Date::max_date()
  }
  let business_day_convention_fallback = match underlying {
    Some(value) =>
      @volatility.VolatilityTermStructure::business_day_convention(value)
    None => @time.Following
  }
  let min_strike_fallback = match underlying {
    Some(value) => @volatility.VolatilityTermStructure::min_strike(value)
    None => @base.QL_MIN_REAL
  }
  let max_strike_fallback = match underlying {
    Some(value) => @volatility.VolatilityTermStructure::max_strike(value)
    None => @base.QL_MAX_REAL
  }
  let volatility_type_fallback = match underlying {
    Some(value) => OptionletVolatilityStructure::volatility_type(value)
    None => @volatility.ShiftedLognormal
  }
  let displacement_fallback = match underlying {
    Some(value) => OptionletVolatilityStructure::displacement(value)
    None => 0.0
  }
  {
    base_: base,
    base_volatility_: base_volatility,
    spread_: spread,
    day_counter_fallback_: day_counter_fallback,
    calendar_fallback_: calendar_fallback,
    max_date_fallback_: max_date_fallback,
    business_day_convention_fallback_: business_day_convention_fallback,
    min_strike_fallback_: min_strike_fallback,
    max_strike_fallback_: max_strike_fallback,
    volatility_type_fallback_: volatility_type_fallback,
    displacement_fallback_: displacement_fallback,
  }
}

///|
pub impl OptionletVolatilityStructure for SpreadedOptionletVolatility with fn optionlet_base(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for SpreadedOptionletVolatility with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletVolatility with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedOptionletVolatility with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletVolatility with fn day_counter(
  self,
) {
  self.day_counter_checked() catch {
    _ => self.day_counter_fallback_
  }
}

///|
/// K0054 and D0187. Infallible trait accessor; use day_counter_checked to propagate empty-handle errors.
pub fn SpreadedOptionletVolatility::day_counter_checked(
  self : SpreadedOptionletVolatility,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.current_underlying())
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletVolatility with fn calendar(
  self,
) {
  self.calendar_checked() catch {
    _ => self.calendar_fallback_
  }
}

///|
/// K0054 and D0187. Infallible trait accessor; use calendar_checked to propagate empty-handle errors.
pub fn SpreadedOptionletVolatility::calendar_checked(
  self : SpreadedOptionletVolatility,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(self.current_underlying())
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletVolatility with fn settlement_days(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::settlement_days(self.base_volatility_.get())
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletVolatility with fn reference_date(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.base_volatility_.get())
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletVolatility with fn max_date(
  self,
) {
  self.max_date_checked() catch {
    _ => self.max_date_fallback_
  }
}

///|
/// K0054 and D0187. Infallible trait accessor; use max_date_checked to propagate empty-handle errors.
pub fn SpreadedOptionletVolatility::max_date_checked(
  self : SpreadedOptionletVolatility,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.current_underlying())
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletVolatility with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::max_time(self.base_volatility_.get())
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedOptionletVolatility with fn business_day_convention(
  self,
) {
  self.business_day_convention_checked() catch {
    _ => self.business_day_convention_fallback_
  }
}

///|
/// K0054 and D0187. Infallible trait accessor; use business_day_convention_checked to propagate empty-handle errors.
pub fn SpreadedOptionletVolatility::business_day_convention_checked(
  self : SpreadedOptionletVolatility,
) -> @time.BusinessDayConvention raise @base.QlError {
  @volatility.VolatilityTermStructure::business_day_convention(
    self.current_underlying(),
  )
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedOptionletVolatility with fn min_strike(
  self,
) {
  self.min_strike_checked() catch {
    _ => self.min_strike_fallback_
  }
}

///|
/// K0054 and D0187. Infallible trait accessor; use min_strike_checked to propagate empty-handle errors.
pub fn SpreadedOptionletVolatility::min_strike_checked(
  self : SpreadedOptionletVolatility,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::min_strike(self.current_underlying())
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedOptionletVolatility with fn max_strike(
  self,
) {
  self.max_strike_checked() catch {
    _ => self.max_strike_fallback_
  }
}

///|
/// K0054 and D0187. Infallible trait accessor; use max_strike_checked to propagate empty-handle errors.
pub fn SpreadedOptionletVolatility::max_strike_checked(
  self : SpreadedOptionletVolatility,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::max_strike(self.current_underlying())
}

///|
pub impl OptionletVolatilityStructure for SpreadedOptionletVolatility with fn volatility_type(
  self,
) {
  self.volatility_type_checked() catch {
    _ => self.volatility_type_fallback_
  }
}

///|
/// K0054 and D0187. Infallible trait accessor; use volatility_type_checked to propagate empty-handle errors.
pub fn SpreadedOptionletVolatility::volatility_type_checked(
  self : SpreadedOptionletVolatility,
) -> @volatility.VolatilityType raise @base.QlError {
  OptionletVolatilityStructure::volatility_type(self.current_underlying())
}

///|
pub impl OptionletVolatilityStructure for SpreadedOptionletVolatility with fn displacement(
  self,
) {
  self.displacement_checked() catch {
    _ => self.displacement_fallback_
  }
}

///|
/// K0054 and D0187. Infallible trait accessor; use displacement_checked to propagate empty-handle errors.
pub fn SpreadedOptionletVolatility::displacement_checked(
  self : SpreadedOptionletVolatility,
) -> Double raise @base.QlError {
  OptionletVolatilityStructure::displacement(self.current_underlying())
}

///|
pub impl OptionletVolatilityStructure for SpreadedOptionletVolatility with fn volatility_impl_time(
  self,
  option_time,
  strike,
) raise @base.QlError {
  OptionletVolatilityStructure::volatility_time(
    self.base_volatility_.get(),
    option_time,
    strike,
    extrapolate=true,
  ) +
  @quotes.Quote::value(self.spread_.get())
}

///|
pub impl OptionletVolatilityStructure for SpreadedOptionletVolatility with fn smile_section_impl_time(
  self,
  option_time,
) raise @base.QlError {
  let underlying_smile = OptionletVolatilityStructure::smile_section_time(
    self.base_volatility_.get(),
    option_time,
    extrapolate=true,
  )
  @volatility.SpreadedSmileSection::new(underlying_smile, self.spread_)
}

///|
pub impl OptionletVolatilityStructure for SpreadedOptionletVolatility with fn smile_section_impl_date(
  self,
  option_date,
) raise @base.QlError {
  let underlying_smile = OptionletVolatilityStructure::smile_section_date(
    self.base_volatility_.get(),
    option_date,
    extrapolate=true,
  )
  @volatility.SpreadedSmileSection::new(underlying_smile, self.spread_)
}
