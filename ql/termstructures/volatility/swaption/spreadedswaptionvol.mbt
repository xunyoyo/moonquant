// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/spreadedswaptionvol.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/spreadedswaptionvol.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Peter Caspers

///|
/// Adds a quote spread to the volatility of a source swaption structure.
pub struct SpreadedSwaptionVolatility {
  priv base_vol_ : @observe.Handle[&SwaptionVolatilityStructure]
  priv spread_ : @observe.Handle[&@quotes.Quote]
  priv base_ : SwaptionVolatilityStructureBase
  priv day_counter_fallback_ : @time.DayCounter
  priv max_date_fallback_ : @time.Date
  priv calendar_fallback_ : @time.Calendar
  priv min_strike_fallback_ : Double
  priv max_strike_fallback_ : Double
  priv max_swap_tenor_fallback_ : @time.Period
  priv volatility_type_fallback_ : @volatility.VolatilityType
  priv business_day_convention_fallback_ : @time.BusinessDayConvention
}

///|
pub fn SpreadedSwaptionVolatility::new(
  base_volatility : @observe.Handle[&SwaptionVolatilityStructure],
  spread : @observe.Handle[&@quotes.Quote],
) -> SpreadedSwaptionVolatility raise @base.QlError {
  let day_counter = @curvebase.TermStructure::day_counter(base_volatility.get()) catch {
    _ => @time.DayCounter::new()
  }
  let business_day_convention = @volatility.VolatilityTermStructure::business_day_convention(
    base_volatility.get(),
  ) catch {
    _ => @time.Following
  }
  let base = SwaptionVolatilityStructureBase::new(
    business_day_convention,
    day_counter~,
  )
  base
  .volatility_base()
  .term_structure()
  .enable_extrapolation(
    enabled=@curvebase.TermStructure::allows_extrapolation(
      base_volatility.get(),
    ) catch {
      _ => false
    },
  )
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(base_volatility),
  )
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(spread),
  )
  {
    base_vol_: base_volatility,
    spread_: spread,
    base_: base,
    day_counter_fallback_: day_counter,
    max_date_fallback_: @time.Date::max_date(),
    calendar_fallback_: @time.Calendar::new(),
    min_strike_fallback_: @base.QL_MIN_REAL,
    max_strike_fallback_: @base.QL_MAX_REAL,
    max_swap_tenor_fallback_: @time.Period::new(0, @time.Days),
    volatility_type_fallback_: @volatility.ShiftedLognormal,
    business_day_convention_fallback_: business_day_convention,
  }
}

///|
pub fn SpreadedSwaptionVolatility::day_counter(
  self : SpreadedSwaptionVolatility,
) -> @time.DayCounter {
  self.day_counter_checked() catch {
    _ => self.day_counter_fallback_
  }
}

///|
/// Infallible trait accessor; use `day_counter_checked` to propagate empty-handle errors. See K0054.
pub fn SpreadedSwaptionVolatility::day_counter_checked(
  self : SpreadedSwaptionVolatility,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::max_date(
  self : SpreadedSwaptionVolatility,
) -> @time.Date {
  self.max_date_checked() catch {
    _ => self.max_date_fallback_
  }
}

///|
/// Infallible trait accessor; use `max_date_checked` to propagate empty-handle errors. See K0054.
pub fn SpreadedSwaptionVolatility::max_date_checked(
  self : SpreadedSwaptionVolatility,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::max_time(
  self : SpreadedSwaptionVolatility,
) -> Double raise @base.QlError {
  @curvebase.TermStructure::max_time(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::reference_date(
  self : SpreadedSwaptionVolatility,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::calendar(
  self : SpreadedSwaptionVolatility,
) -> @time.Calendar {
  self.calendar_checked() catch {
    _ => self.calendar_fallback_
  }
}

///|
/// Infallible trait accessor; use `calendar_checked` to propagate empty-handle errors. See K0054.
pub fn SpreadedSwaptionVolatility::calendar_checked(
  self : SpreadedSwaptionVolatility,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::settlement_days(
  self : SpreadedSwaptionVolatility,
) -> Int32 raise @base.QlError {
  @curvebase.TermStructure::settlement_days(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::min_strike(
  self : SpreadedSwaptionVolatility,
) -> Double {
  self.min_strike_checked() catch {
    _ => self.min_strike_fallback_
  }
}

///|
/// Infallible trait accessor; use `min_strike_checked` to propagate empty-handle errors. See K0054.
pub fn SpreadedSwaptionVolatility::min_strike_checked(
  self : SpreadedSwaptionVolatility,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::min_strike(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::max_strike(
  self : SpreadedSwaptionVolatility,
) -> Double {
  self.max_strike_checked() catch {
    _ => self.max_strike_fallback_
  }
}

///|
/// Infallible trait accessor; use `max_strike_checked` to propagate empty-handle errors. See K0054.
pub fn SpreadedSwaptionVolatility::max_strike_checked(
  self : SpreadedSwaptionVolatility,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::max_strike(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::max_swap_tenor(
  self : SpreadedSwaptionVolatility,
) -> @time.Period {
  self.max_swap_tenor_checked() catch {
    _ => self.max_swap_tenor_fallback_.copy()
  }
}

///|
/// Infallible trait accessor; use `max_swap_tenor_checked` to propagate empty-handle errors. See K0054.
pub fn SpreadedSwaptionVolatility::max_swap_tenor_checked(
  self : SpreadedSwaptionVolatility,
) -> @time.Period raise @base.QlError {
  SwaptionVolatilityStructure::max_swap_tenor(self.base_vol_.get())
}

///|
pub fn SpreadedSwaptionVolatility::volatility_type(
  self : SpreadedSwaptionVolatility,
) -> @volatility.VolatilityType {
  self.volatility_type_checked() catch {
    _ => self.volatility_type_fallback_
  }
}

///|
/// Infallible trait accessor; use `volatility_type_checked` to propagate empty-handle errors. See K0054.
pub fn SpreadedSwaptionVolatility::volatility_type_checked(
  self : SpreadedSwaptionVolatility,
) -> @volatility.VolatilityType raise @base.QlError {
  SwaptionVolatilityStructure::volatility_type(self.base_vol_.get())
}

///|
/// Infallible trait accessor; use `business_day_convention_checked` to propagate
/// empty-handle errors. See K0054.
pub fn SpreadedSwaptionVolatility::business_day_convention_checked(
  self : SpreadedSwaptionVolatility,
) -> @time.BusinessDayConvention raise @base.QlError {
  @volatility.VolatilityTermStructure::business_day_convention(
    self.base_vol_.get(),
  )
}

///|
pub impl @observe.Observable for SpreadedSwaptionVolatility with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for SpreadedSwaptionVolatility with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for SpreadedSwaptionVolatility with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for SpreadedSwaptionVolatility with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::max_time(self.base_vol_.get())
}

///|
pub impl @curvebase.TermStructure for SpreadedSwaptionVolatility with fn day_counter(
  self,
) {
  self.day_counter()
}

///|
pub impl @curvebase.TermStructure for SpreadedSwaptionVolatility with fn calendar(
  self,
) {
  self.calendar()
}

///|
pub impl @curvebase.TermStructure for SpreadedSwaptionVolatility with fn settlement_days(
  self,
) raise @base.QlError {
  self.settlement_days()
}

///|
pub impl @curvebase.TermStructure for SpreadedSwaptionVolatility with fn reference_date(
  self,
) raise @base.QlError {
  self.reference_date()
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedSwaptionVolatility with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedSwaptionVolatility with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedSwaptionVolatility with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedSwaptionVolatility with fn business_day_convention(
  self,
) {
  self.business_day_convention_checked() catch {
    _ => self.business_day_convention_fallback_
  }
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn swaption_base(
  self,
) {
  self.base_
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn max_swap_tenor_parts(
  self,
) {
  let tenor = self.max_swap_tenor()
  (tenor.length(), tenor.units())
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn max_swap_tenor(
  self,
) {
  self.max_swap_tenor()
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn volatility_type(
  self,
) {
  self.volatility_type()
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn volatility_impl(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  SwaptionVolatilityStructure::volatility_time_length(
    self.base_vol_.get(),
    option_time,
    swap_length,
    strike,
    extrapolate=true,
  ) +
  @quotes.Quote::value(self.spread_.get())
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn volatility_impl_date_tenor(
  self,
  date,
  tenor,
  strike,
) raise @base.QlError {
  SwaptionVolatilityStructure::volatility_date_tenor(
    self.base_vol_.get(),
    date,
    tenor,
    strike,
    extrapolate=true,
  ) +
  @quotes.Quote::value(self.spread_.get())
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn shift_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  SwaptionVolatilityStructure::shift_time_length(
    self.base_vol_.get(),
    option_time,
    swap_length,
    extrapolate=true,
  )
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn smile_section_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  let section = SwaptionVolatilityStructure::smile_section_time_length(
    self.base_vol_.get(),
    option_time,
    swap_length,
    extrapolate=true,
  )
  @volatility.SpreadedSmileSection::new(section, self.spread_)
}

///|
pub impl SwaptionVolatilityStructure for SpreadedSwaptionVolatility with fn smile_section_impl_date_tenor(
  self,
  date,
  tenor,
) raise @base.QlError {
  let section = SwaptionVolatilityStructure::smile_section_date_tenor(
    self.base_vol_.get(),
    date,
    tenor,
    extrapolate=true,
  )
  @volatility.SpreadedSmileSection::new(section, self.spread_)
}
