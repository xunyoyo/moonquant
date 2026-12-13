// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/andreasenhugevolatilityadapter.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/andreasenhugevolatilityadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 Klaus Spanderen

///|
/// Exposes Andreasen-Huge interpolation as a Black variance term structure.
pub struct AndreasenHugeVolatilityAdapter {
  priv base_ : @equityfx.BlackVolTermStructureBase
  priv interpolation : AndreasenHugeVolatilityInterpl
  eps : Double
  priv calendar_fallback : @time.Calendar
  priv day_counter_fallback : @time.DayCounter
}

///|
pub fn AndreasenHugeVolatilityAdapter::new(
  interpolation : AndreasenHugeVolatilityInterpl,
  eps~ : Double = 1.0e-6,
) -> Self {
  let (calendar_fallback, day_counter_fallback) = try {
    let curve = interpolation.risk_free_rate().get()
    (
      @curvebase.TermStructure::calendar(curve),
      @curvebase.TermStructure::day_counter(curve),
    )
  } catch {
    _ => (@time.Calendar::new(), @time.DayCounter::new())
  }
  {
    base_: @equityfx.BlackVolTermStructureBase::new(),
    interpolation,
    eps,
    calendar_fallback,
    day_counter_fallback,
  }
}

///|
pub fn AndreasenHugeVolatilityAdapter::max_date(self : Self) -> @time.Date {
  self.interpolation.max_date()
}

///|
pub fn AndreasenHugeVolatilityAdapter::min_strike(self : Self) -> Double {
  self.interpolation.min_strike()
}

///|
pub fn AndreasenHugeVolatilityAdapter::max_strike(self : Self) -> Double {
  self.interpolation.max_strike()
}

///|
/// Returns the calendar of the currently linked risk-free curve.
pub fn AndreasenHugeVolatilityAdapter::calendar_checked(
  self : Self,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(self.interpolation.risk_free_rate().get())
}

///|
/// Returns the day counter of the currently linked risk-free curve.
pub fn AndreasenHugeVolatilityAdapter::day_counter_checked(
  self : Self,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(
    self.interpolation.risk_free_rate().get(),
  )
}

///|
/// The non-raising term-structure accessor uses the construction-time fallback (K0054).
pub fn AndreasenHugeVolatilityAdapter::calendar(self : Self) -> @time.Calendar {
  self.calendar_checked() catch {
    _ => self.calendar_fallback
  }
}

///|
/// The non-raising term-structure accessor uses the construction-time fallback (K0054).
pub fn AndreasenHugeVolatilityAdapter::day_counter(
  self : Self,
) -> @time.DayCounter {
  self.day_counter_checked() catch {
    _ => self.day_counter_fallback
  }
}

///|
pub fn AndreasenHugeVolatilityAdapter::reference_date(
  self : Self,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(
    self.interpolation.risk_free_rate().get(),
  )
}

///|
pub fn AndreasenHugeVolatilityAdapter::settlement_days(
  self : Self,
) -> Int32 raise @base.QlError {
  @curvebase.TermStructure::settlement_days(
    self.interpolation.risk_free_rate().get(),
  )
}

///|
pub impl @volatility.VolatilityTermStructure for AndreasenHugeVolatilityAdapter with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for AndreasenHugeVolatilityAdapter with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for AndreasenHugeVolatilityAdapter with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeVolatilityAdapter with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeVolatilityAdapter with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeVolatilityAdapter with fn calendar(
  self,
) {
  self.calendar()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeVolatilityAdapter with fn day_counter(
  self,
) {
  self.day_counter()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeVolatilityAdapter with fn reference_date(
  self,
) {
  self.reference_date()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeVolatilityAdapter with fn settlement_days(
  self,
) {
  self.settlement_days()
}

///|
pub impl @observe.Observable for AndreasenHugeVolatilityAdapter with fn node(
  self,
) {
  self.base_.volatility_base().term_structure().node
}

///|
/// Returns the forward level at the requested time.
pub fn AndreasenHugeVolatilityAdapter::atm_level(
  self : Self,
  time : Double,
) -> Double raise @base.QlError {
  self.interpolation.fwd(time)
}

///|
pub impl @equityfx.BlackVolTermStructure for AndreasenHugeVolatilityAdapter with fn atm_level(
  self,
  time,
) {
  self.atm_level(time)
}

///|
pub impl @equityfx.BlackVolTermStructure for AndreasenHugeVolatilityAdapter with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl @equityfx.BlackVarianceTermStructure for AndreasenHugeVolatilityAdapter

///|
pub impl @equityfx.BlackVolTermStructure for AndreasenHugeVolatilityAdapter with fn black_variance_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  let forward = self.interpolation.fwd(time)
  let option_type = if forward > strike {
    @valuation.Put
  } else {
    @valuation.Call
  }
  let npv = @base.ql_wrap(() => {
    self.interpolation.option_price(time, strike, option_type)
  })
  let discount = self.interpolation.risk_free_rate().get().discount_time(time)
  let std_dev = @formulas.black_formula_implied_std_dev_li_rs(
    option_type,
    strike,
    forward,
    npv,
    discount~,
    accuracy=self.eps,
    max_iterations=1000,
  )
  std_dev * std_dev
}
