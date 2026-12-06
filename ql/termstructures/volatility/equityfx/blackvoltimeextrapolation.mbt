// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvoltimeextrapolation.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvoltimeextrapolation.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 AcadiaSoft Inc.
// Copyright (C) 2026 Paolo D'Elia

///|
/// Time-extrapolation strategies for Black volatility term structures.
#derive(Eq, Debug)
pub(all) enum Type {
  FlatVolatility
  UseInterpolator
  LinearVariance
}

///|
fn linear_extrapolation(
  time : Double,
  t1 : Double,
  t2 : Double,
  variance1 : Double,
  variance2 : Double,
) -> Double raise {
  @base.ql_require(time > 0.0, "t must be greater than 0.0")
  @base.ql_require(time > t2, "t must be greater than times[1]")
  @base.ql_require(t2 > t1, "times must be sorted")
  @base.ql_require(variance2 >= variance1, "variances must be non-decreasing")
  variance1 + (time - t1) * (variance2 - variance1) / (t2 - t1)
}

///|
fn time_extrapolation_black_variance_flat(
  time : Double,
  times : Array[Double],
  variance_curve : (Double) -> Double raise,
) -> Double raise {
  let last_time = times[times.length() - 1]
  let variance = variance_curve(last_time)
  (if variance < 0.0 { 0.0 } else { variance }) / last_time * time
}

///|
fn time_extrapolation_black_variance_flat_surface(
  time : Double,
  strike : Double,
  times : Array[Double],
  variance_surface : (Double, Double) -> Double raise,
) -> Double raise {
  let last_time = times[times.length() - 1]
  let variance = variance_surface(last_time, strike)
  (if variance < 0.0 { 0.0 } else { variance }) / last_time * time
}

///|
fn time_extrapolation_black_variance_linear(
  time : Double,
  times : Array[Double],
  variance_curve : (Double) -> Double raise,
) -> Double raise {
  let count = times.length()
  let t1 = times[count - 2]
  let t2 = times[count - 1]
  linear_extrapolation(time, t1, t2, variance_curve(t1), variance_curve(t2))
}

///|
fn time_extrapolation_black_variance_linear_surface(
  time : Double,
  strike : Double,
  times : Array[Double],
  variance_surface : (Double, Double) -> Double raise,
) -> Double raise {
  let count = times.length()
  let t1 = times[count - 2]
  let t2 = times[count - 1]
  linear_extrapolation(
    time,
    t1,
    t2,
    variance_surface(t1, strike),
    variance_surface(t2, strike),
  )
}

///|
/// Extrapolates a strike-dependent Black variance surface.
pub fn extrapolated_variance_surface(
  type_ : Type,
  time : Double,
  strike : Double,
  times : Array[Double],
  variance_surface : (Double, Double) -> Double raise,
) -> Double raise {
  match type_ {
    FlatVolatility =>
      time_extrapolation_black_variance_flat_surface(
        time, strike, times, variance_surface,
      )
    UseInterpolator => {
      let variance = variance_surface(time, strike)
      if variance < 0.0 {
        0.0
      } else {
        variance
      }
    }
    LinearVariance =>
      time_extrapolation_black_variance_linear_surface(
        time, strike, times, variance_surface,
      )
  }
}

///|
/// Extrapolates an at-the-money Black variance curve.
pub fn extrapolated_variance_curve(
  type_ : Type,
  time : Double,
  times : Array[Double],
  variance_curve : (Double) -> Double raise,
) -> Double raise {
  match type_ {
    FlatVolatility =>
      time_extrapolation_black_variance_flat(time, times, variance_curve)
    UseInterpolator => {
      let variance = variance_curve(time)
      if variance < 0.0 {
        0.0
      } else {
        variance
      }
    }
    LinearVariance => {
      @base.ql_require(
        times.length() >= 2,
        "at least two times required for volatility extrapolation",
      )
      time_extrapolation_black_variance_linear(time, times, variance_curve)
    }
  }
}
