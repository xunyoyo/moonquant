// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/localvolsurface.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/localvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
/// Local volatility surface derived from a Black volatility surface.
pub struct LocalVolSurface {
  priv base_ : @volatility.VolatilityTermStructureBase
  priv black_ts_ : @observe.Handle[&BlackVolTermStructure]
  priv risk_free_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  priv dividend_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  priv underlying_ : @observe.Handle[&@quotes.Quote]
  priv day_counter_ : @time.DayCounter
  priv max_date_ : @time.Date
  priv min_strike_ : Double
  priv max_strike_ : Double
  priv illegal_local_vol_overwrite_ : Double?
}

///|
/// Constructs a local-volatility surface from an underlying quote handle.
pub fn LocalVolSurface::with_underlying_quote(
  black_ts : @observe.Handle[&BlackVolTermStructure],
  risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  dividend_ts : @observe.Handle[&@yield.YieldTermStructure],
  underlying : @observe.Handle[&@quotes.Quote],
) -> LocalVolSurface raise @base.QlError {
  let surface = LocalVolSurface::with_underlying(
    black_ts, risk_free_ts, dividend_ts, underlying,
  )
  surface.base_.term_structure().node.register_with(
    @observe.Observable::node(underlying),
  )
  surface
}

///|
fn LocalVolSurface::with_underlying(
  black_ts : @observe.Handle[&BlackVolTermStructure],
  risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  dividend_ts : @observe.Handle[&@yield.YieldTermStructure],
  underlying : @observe.Handle[&@quotes.Quote],
) -> LocalVolSurface raise @base.QlError {
  let black = black_ts.get()
  let convention = @volatility.VolatilityTermStructure::business_day_convention(
    black,
  )
  let day_counter = @curvebase.TermStructure::day_counter(black)
  let base = @volatility.VolatilityTermStructureBase::new(
    convention,
    day_counter~,
  )
  base.term_structure().node.register_with(@observe.Observable::node(black_ts))
  base.term_structure().node.register_with(
    @observe.Observable::node(risk_free_ts),
  )
  base.term_structure().node.register_with(
    @observe.Observable::node(dividend_ts),
  )
  {
    base_: base,
    black_ts_: black_ts,
    risk_free_ts_: risk_free_ts,
    dividend_ts_: dividend_ts,
    underlying_: underlying,
    day_counter_: day_counter,
    max_date_: @curvebase.TermStructure::max_date(black),
    min_strike_: @volatility.VolatilityTermStructure::min_strike(black),
    max_strike_: @volatility.VolatilityTermStructure::max_strike(black),
    illegal_local_vol_overwrite_: None,
  }
}

///|
/// Creates the concrete parent surface passed to a NoExcept visitor.
fn LocalVolSurface::with_illegal_local_vol_overwrite(
  self : LocalVolSurface,
  overwrite : Double,
) -> LocalVolSurface {
  {
    base_: self.base_,
    black_ts_: self.black_ts_,
    risk_free_ts_: self.risk_free_ts_,
    dividend_ts_: self.dividend_ts_,
    underlying_: self.underlying_,
    day_counter_: self.day_counter_,
    max_date_: self.max_date_,
    min_strike_: self.min_strike_,
    max_strike_: self.max_strike_,
    illegal_local_vol_overwrite_: Some(overwrite),
  }
}

///|
/// Constructs a local-volatility surface from a fixed underlying level.
pub fn LocalVolSurface::new(
  black_ts : @observe.Handle[&BlackVolTermStructure],
  risk_free_ts : @observe.Handle[&@yield.YieldTermStructure],
  dividend_ts : @observe.Handle[&@yield.YieldTermStructure],
  underlying : Double,
) -> LocalVolSurface raise @base.QlError {
  LocalVolSurface::with_underlying(
    black_ts,
    risk_free_ts,
    dividend_ts,
    @quotes.make_quote_handle(underlying),
  )
}

///|
pub impl @observe.Observable for LocalVolSurface with fn node(self) {
  self.base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for LocalVolSurface with fn base(self) {
  self.base_.term_structure()
}

///|
/// Returns the linked reference date by value (K0033).
pub impl @curvebase.TermStructure for LocalVolSurface with fn reference_date(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.black_ts_.get())
}

///|
/// The parent trait's metadata methods are infallible. These convenience
/// implementations preserve their contract, while the checked accessors
/// below report an empty linked Black-volatility handle.
pub impl @curvebase.TermStructure for LocalVolSurface with fn day_counter(self) {
  self.day_counter_checked() catch {
    _ => self.day_counter_
  }
}

///|
pub impl @curvebase.TermStructure for LocalVolSurface with fn max_date(self) {
  self.max_date_checked() catch {
    _ => self.max_date_
  }
}

///|
pub impl @volatility.VolatilityTermStructure for LocalVolSurface with fn volatility_base(
  self,
) {
  self.base_
}

///|
pub impl @volatility.VolatilityTermStructure for LocalVolSurface with fn min_strike(
  self,
) {
  self.min_strike_checked() catch {
    _ => self.min_strike_
  }
}

///|
pub impl @volatility.VolatilityTermStructure for LocalVolSurface with fn max_strike(
  self,
) {
  self.max_strike_checked() catch {
    _ => self.max_strike_
  }
}

///|
fn LocalVolSurface::black_structure(
  self : LocalVolSurface,
) -> &BlackVolTermStructure raise @base.QlError {
  self.black_ts_.get() catch {
    _ => @base.ql_fail("black volatility term structure handle is empty")
  }
}

///|
/// Returns the linked Black curve's day counter or raises if its handle is empty.
pub fn LocalVolSurface::day_counter_checked(
  self : LocalVolSurface,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.black_structure())
}

///|
/// Returns the linked Black curve's maximum date or raises if its handle is empty.
pub fn LocalVolSurface::max_date_checked(
  self : LocalVolSurface,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.black_structure())
}

///|
/// Returns the linked Black curve's minimum strike or raises if its handle is empty.
pub fn LocalVolSurface::min_strike_checked(
  self : LocalVolSurface,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::min_strike(self.black_structure())
}

///|
/// Returns the linked Black curve's maximum strike or raises if its handle is empty.
pub fn LocalVolSurface::max_strike_checked(
  self : LocalVolSurface,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::max_strike(self.black_structure())
}

///|
fn LocalVolSurface::black_variance_at(
  self : LocalVolSurface,
  time : Double,
  strike : Double,
) -> Double raise @base.QlError {
  BlackVolTermStructure::black_variance_time(
    self.black_structure(),
    time,
    strike,
    extrapolate=true,
  )
}

///|
pub impl LocalVolTermStructure for LocalVolSurface with fn local_vol_impl(
  self,
  time,
  underlying_level,
) raise @base.QlError {
  match self.illegal_local_vol_overwrite_ {
    Some(overwrite) =>
      self.calculate_local_vol_impl(time, underlying_level) catch {
        _ => overwrite
      }
    None => self.calculate_local_vol_impl(time, underlying_level)
  }
}

///|
fn LocalVolSurface::calculate_local_vol_impl(
  self : LocalVolSurface,
  time : Double,
  underlying_level : Double,
) -> Double raise @base.QlError {
  let risk_free_discount = @yield.YieldTermStructure::discount_time(
    self.risk_free_ts_.get(),
    time,
    extrapolate=true,
  )
  let dividend_discount = @yield.YieldTermStructure::discount_time(
    self.dividend_ts_.get(),
    time,
    extrapolate=true,
  )
  let forward_value = self.underlying_.get().value() *
    dividend_discount /
    risk_free_discount

  let strike = underlying_level
  let y = @core_math.ln(strike / forward_value)
  let abs_y = if y < 0.0 { -y } else { y }
  let dy = if abs_y > 0.001 { y * 0.0001 } else { 0.000001 }
  let exp_dy = @core_math.exp(dy)
  let strike_up = strike * exp_dy
  let strike_down = strike / exp_dy
  let variance = self.black_variance_at(time, strike)
  let variance_up = self.black_variance_at(time, strike_up)
  let variance_down = self.black_variance_at(time, strike_down)
  let variance_y = (variance_up - variance_down) / (2.0 * dy)
  let variance_yy = (variance_up - 2.0 * variance + variance_down) / (dy * dy)

  let dt = if time == 0.0 {
    0.0001
  } else if time / 2.0 < 0.0001 {
    time / 2.0
  } else {
    0.0001
  }
  let time_up = time + dt
  let time_down = time - dt
  let risk_free_discount_up = @yield.YieldTermStructure::discount_time(
    self.risk_free_ts_.get(),
    time_up,
    extrapolate=true,
  )

  let variance_time_derivative = if time == 0.0 {
    let dividend_discount_up = @yield.YieldTermStructure::discount_time(
      self.dividend_ts_.get(),
      time_up,
      extrapolate=true,
    )
    let strike_up_time = strike *
      risk_free_discount *
      dividend_discount_up /
      (risk_free_discount_up * dividend_discount)
    let variance_up_time = self.black_variance_at(time_up, strike_up_time)
    @base.ql_ensure(
      variance_up_time >= variance,
      "decreasing variance at strike " +
      strike.to_string() +
      " between time " +
      time.to_string() +
      " and time " +
      time_up.to_string(),
    )
    (variance_up_time - variance) / dt
  } else {
    let risk_free_discount_down = @yield.YieldTermStructure::discount_time(
      self.risk_free_ts_.get(),
      time_down,
      extrapolate=true,
    )
    let dividend_discount_up = @yield.YieldTermStructure::discount_time(
      self.dividend_ts_.get(),
      time_up,
      extrapolate=true,
    )
    let dividend_discount_down = @yield.YieldTermStructure::discount_time(
      self.dividend_ts_.get(),
      time_down,
      extrapolate=true,
    )
    let strike_up_time = strike *
      risk_free_discount *
      dividend_discount_up /
      (risk_free_discount_up * dividend_discount)
    let strike_down_time = strike *
      risk_free_discount *
      dividend_discount_down /
      (risk_free_discount_down * dividend_discount)
    let variance_up_time = self.black_variance_at(time_up, strike_up_time)
    let variance_down_time = self.black_variance_at(time_down, strike_down_time)
    @base.ql_ensure(
      variance_up_time >= variance,
      "decreasing variance at strike " +
      strike.to_string() +
      " between time " +
      time.to_string() +
      " and time " +
      time_up.to_string(),
    )
    @base.ql_ensure(
      variance >= variance_down_time,
      "decreasing variance at strike " +
      strike.to_string() +
      " between time " +
      time_down.to_string() +
      " and time " +
      time.to_string(),
    )
    (variance_up_time - variance_down_time) / (2.0 * dt)
  }

  if variance_y == 0.0 && variance_yy == 0.0 {
    variance_time_derivative.sqrt()
  } else {
    let denominator_1 = 1.0 - y / variance * variance_y
    let denominator_2 = 0.25 *
      (-0.25 - 1.0 / variance + y * y / variance / variance) *
      variance_y *
      variance_y
    let denominator_3 = 0.5 * variance_yy
    let result = variance_time_derivative /
      (denominator_1 + denominator_2 + denominator_3)
    @base.ql_ensure(
      result >= 0.0,
      "negative local vol^2 at strike " +
      strike.to_string() +
      " and time " +
      time.to_string() +
      "; the black vol surface is not smooth enough",
    )
    result.sqrt()
  }
}

///|
/// K0001 uses a typed visitor callback for the C++ acyclic visitor dispatch.
pub fn LocalVolSurface::accept(
  self : LocalVolSurface,
  visitor : @observe.Visitor[LocalVolSurface],
) -> Unit raise {
  (visitor.visit)(self)
}
