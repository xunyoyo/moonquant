// Ported from QuantLib v1.44 ql/termstructures/yield/quantotermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2008 StatPro Italia srl

///|
/// Quanto-adjusted zero-yield structure linked to its source curves.
pub struct QuantoTermStructure {
  priv base_ : @yield.ZeroYieldStructureBase
  priv underlying_dividend_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  priv risk_free_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  priv foreign_risk_free_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  priv underlying_black_vol_ts_ : @observe.Handle[
    &@equityfx.BlackVolTermStructure,
  ]
  priv exch_rate_black_vol_ts_ : @observe.Handle[
    &@equityfx.BlackVolTermStructure,
  ]
  priv strike_ : Double
  priv exch_rate_atm_level_ : Double
  priv underlying_exch_rate_correlation_ : Double
  priv calendar_fallback_ : @time.Calendar
  priv day_counter_fallback_ : @time.DayCounter
  priv max_date_fallback_ : @time.Date
}

///|
/// Creates a quanto term structure and observes each supplied structure.
pub fn QuantoTermStructure::new(
  underlying_dividend_ts : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  foreign_risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  underlying_black_vol_ts : @observe.Handle[&@equityfx.BlackVolTermStructure],
  strike : Double,
  exch_rate_black_vol_ts : @observe.Handle[&@equityfx.BlackVolTermStructure],
  exch_rate_atm_level : Double,
  underlying_exch_rate_correlation : Double,
) -> QuantoTermStructure raise @base.QlError {
  let dividend_curve = underlying_dividend_ts.get()
  let calendar = @curvebase.TermStructure::calendar(dividend_curve)
  let day_counter = @curvebase.TermStructure::day_counter(dividend_curve)
  let max_date = @curvebase.TermStructure::max_date(dividend_curve)
  let base = @yield.ZeroYieldStructureBase::new(day_counter~)
  let structure_node = base.yield_base().term_structure().node
  structure_node.register_with(
    @observe.Observable::node(underlying_dividend_ts),
  )
  structure_node.register_with(@observe.Observable::node(risk_free_ts))
  structure_node.register_with(@observe.Observable::node(foreign_risk_free_ts))
  structure_node.register_with(
    @observe.Observable::node(underlying_black_vol_ts),
  )
  structure_node.register_with(
    @observe.Observable::node(exch_rate_black_vol_ts),
  )
  {
    base_: base,
    underlying_dividend_ts_: underlying_dividend_ts,
    risk_free_ts_: risk_free_ts,
    foreign_risk_free_ts_: foreign_risk_free_ts,
    underlying_black_vol_ts_: underlying_black_vol_ts,
    exch_rate_black_vol_ts_: exch_rate_black_vol_ts,
    strike_: strike,
    exch_rate_atm_level_: exch_rate_atm_level,
    underlying_exch_rate_correlation_: underlying_exch_rate_correlation,
    calendar_fallback_: calendar,
    day_counter_fallback_: day_counter,
    max_date_fallback_: max_date,
  }
}

///|
pub impl @observe.Observable for QuantoTermStructure with fn node(self) {
  self.base_.yield_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for QuantoTermStructure with fn base(self) {
  self.base_.yield_base().term_structure()
}

///|
/// Infallible trait accessor; use `day_counter_checked` to propagate empty-handle errors.
pub impl @curvebase.TermStructure for QuantoTermStructure with fn day_counter(
  self,
) {
  self.day_counter_checked() catch {
    _ => self.day_counter_fallback_
  }
}

///|
/// Returns the linked dividend curve's day counter, propagating handle errors.
pub fn QuantoTermStructure::day_counter_checked(
  self : QuantoTermStructure,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.underlying_dividend_ts_.get())
}

///|
/// Infallible trait accessor; use `calendar_checked` to propagate empty-handle errors.
pub impl @curvebase.TermStructure for QuantoTermStructure with fn calendar(self) {
  self.calendar_checked() catch {
    _ => self.calendar_fallback_
  }
}

///|
/// Returns the linked dividend curve's calendar, propagating handle errors.
pub fn QuantoTermStructure::calendar_checked(
  self : QuantoTermStructure,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(self.underlying_dividend_ts_.get())
}

///|
pub impl @curvebase.TermStructure for QuantoTermStructure with fn settlement_days(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::settlement_days(self.underlying_dividend_ts_.get())
}

///|
pub impl @curvebase.TermStructure for QuantoTermStructure with fn reference_date(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.underlying_dividend_ts_.get())
}

///|
/// Infallible trait accessor; use `max_date_checked` to propagate empty-handle errors.
pub impl @curvebase.TermStructure for QuantoTermStructure with fn max_date(self) {
  self.max_date_checked() catch {
    _ => self.max_date_fallback_
  }
}

///|
/// Returns the earliest linked curve max date, propagating handle errors.
pub fn QuantoTermStructure::max_date_checked(
  self : QuantoTermStructure,
) -> @time.Date raise @base.QlError {
  quanto_max_date(
    self.underlying_dividend_ts_,
    self.risk_free_ts_,
    self.foreign_risk_free_ts_,
    self.underlying_black_vol_ts_,
    self.exch_rate_black_vol_ts_,
  )
}

///|
pub impl @yield.YieldTermStructure for QuantoTermStructure with fn yield_base(
  self,
) {
  self.base_.yield_base()
}

///|
pub impl @yield.YieldTermStructure for QuantoTermStructure with fn zero_yield_impl(
  self,
  time,
) raise @base.QlError {
  let underlying_dividend = self.underlying_dividend_ts_.get()
  let risk_free = self.risk_free_ts_.get()
  let foreign_risk_free = self.foreign_risk_free_ts_.get()
  let dividend_rate = @yield.YieldTermStructure::zero_rate(
    underlying_dividend,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  ).rate()
  let risk_free_rate = @yield.YieldTermStructure::zero_rate(
    risk_free,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  ).rate()
  let foreign_risk_free_rate = @yield.YieldTermStructure::zero_rate(
    foreign_risk_free,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  ).rate()
  let underlying_vol = @equityfx.BlackVolTermStructure::black_vol_time(
    self.underlying_black_vol_ts_.get(),
    time,
    self.strike_,
    extrapolate=true,
  )
  let exchange_rate_vol = @equityfx.BlackVolTermStructure::black_vol_time(
    self.exch_rate_black_vol_ts_.get(),
    time,
    self.exch_rate_atm_level_,
    extrapolate=true,
  )
  dividend_rate +
  risk_free_rate -
  foreign_risk_free_rate +
  self.underlying_exch_rate_correlation_ * underlying_vol * exchange_rate_vol
}

///|
pub impl @yield.ZeroYieldStructure for QuantoTermStructure with fn zero_base(
  self,
) {
  self.base_
}

///|
fn quanto_max_date(
  underlying_dividend_ts : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  foreign_risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  underlying_black_vol_ts : @observe.Handle[&@equityfx.BlackVolTermStructure],
  exch_rate_black_vol_ts : @observe.Handle[&@equityfx.BlackVolTermStructure],
) -> @time.Date raise @base.QlError {
  let mut max_date = @curvebase.TermStructure::max_date(
    underlying_dividend_ts.get(),
  )
  max_date = min_date(
    max_date,
    @curvebase.TermStructure::max_date(risk_free_ts.get()),
  )
  max_date = min_date(
    max_date,
    @curvebase.TermStructure::max_date(foreign_risk_free_ts.get()),
  )
  max_date = min_date(
    max_date,
    @curvebase.TermStructure::max_date(underlying_black_vol_ts.get()),
  )
  min_date(
    max_date,
    @curvebase.TermStructure::max_date(exch_rate_black_vol_ts.get()),
  )
}

///|
fn min_date(first : @time.Date, second : @time.Date) -> @time.Date {
  if first < second {
    first
  } else {
    second
  }
}
