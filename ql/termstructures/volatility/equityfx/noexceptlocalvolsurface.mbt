// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/noexceptlocalvolsurface.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Klaus Spanderen

///|
/// Local-volatility surface that substitutes a value when local-volatility
/// calculation raises a QuantLib error.
pub struct NoExceptLocalVolSurface {
  priv surface_ : LocalVolSurface
  priv illegal_local_vol_overwrite_ : Double
}

///|
/// Constructs the surface from a fixed underlying level.
pub fn NoExceptLocalVolSurface::new(
  black_ts : @observe.Handle[&BlackVolTermStructure],
  risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  dividend_ts : @observe.Handle[&@yield.YieldTermStructure],
  underlying : Double,
  illegal_local_vol_overwrite : Double,
) -> NoExceptLocalVolSurface raise @base.QlError {
  {
    surface_: LocalVolSurface::new(
      black_ts, risk_free_ts, dividend_ts, underlying,
    ),
    illegal_local_vol_overwrite_: illegal_local_vol_overwrite,
  }
}

///|
/// Constructs the surface from an underlying quote handle.
pub fn NoExceptLocalVolSurface::with_underlying_quote(
  black_ts : @observe.Handle[&BlackVolTermStructure],
  risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  dividend_ts : @observe.Handle[&@yield.YieldTermStructure],
  underlying : @observe.Handle[&@quotes.Quote],
  illegal_local_vol_overwrite : Double,
) -> NoExceptLocalVolSurface raise @base.QlError {
  {
    surface_: LocalVolSurface::with_underlying_quote(
      black_ts, risk_free_ts, dividend_ts, underlying,
    ),
    illegal_local_vol_overwrite_: illegal_local_vol_overwrite,
  }
}

///|
/// Dispatches the concrete LocalVolSurface visitor inherited by this wrapper.
pub fn NoExceptLocalVolSurface::accept(
  self : NoExceptLocalVolSurface,
  visitor : @observe.Visitor[LocalVolSurface],
) -> Unit raise {
  LocalVolSurface::accept(
    self.surface_.with_illegal_local_vol_overwrite(
      self.illegal_local_vol_overwrite_,
    ),
    visitor,
  )
}

///|
pub impl @observe.Observable for NoExceptLocalVolSurface with fn node(self) {
  @observe.Observable::node(self.surface_)
}

///|
pub impl @curvebase.TermStructure for NoExceptLocalVolSurface with fn base(self) {
  @curvebase.TermStructure::base(self.surface_)
}

///|
pub impl @curvebase.TermStructure for NoExceptLocalVolSurface with fn reference_date(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.surface_)
}

///|
pub impl @curvebase.TermStructure for NoExceptLocalVolSurface with fn day_counter(
  self,
) {
  @curvebase.TermStructure::day_counter(self.surface_)
}

///|
pub impl @curvebase.TermStructure for NoExceptLocalVolSurface with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self.surface_)
}

///|
pub impl @volatility.VolatilityTermStructure for NoExceptLocalVolSurface with fn volatility_base(
  self,
) {
  @volatility.VolatilityTermStructure::volatility_base(self.surface_)
}

///|
pub impl @volatility.VolatilityTermStructure for NoExceptLocalVolSurface with fn min_strike(
  self,
) {
  @volatility.VolatilityTermStructure::min_strike(self.surface_)
}

///|
pub impl @volatility.VolatilityTermStructure for NoExceptLocalVolSurface with fn max_strike(
  self,
) {
  @volatility.VolatilityTermStructure::max_strike(self.surface_)
}

///|
pub impl LocalVolTermStructure for NoExceptLocalVolSurface with fn local_vol_impl(
  self,
  time,
  underlying_level,
) raise @base.QlError {
  LocalVolTermStructure::local_vol_impl(self.surface_, time, underlying_level) catch {
    _ => self.illegal_local_vol_overwrite_
  }
}
