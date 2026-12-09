// Ported from QuantLib v1.44 ql/models/marketmodels/models/volatilityinterpolationspecifierabcd.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/volatilityinterpolationspecifierabcd.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
/// Specifies ABCD variances for short rates interleaved with long rates.
pub struct VolatilityInterpolationSpecifierabcd {
  priv period : Int32
  priv offset : Int32
  priv original_abcd_variances : Array[PiecewiseConstantAbcdVariance]
  priv original_variances_ : Array[&PiecewiseConstantVariance]
  priv times_for_small_rates : Array[Double]
  priv mut interpolated_variances_ : Array[&PiecewiseConstantVariance]
  priv mut scaling_factors : Array[Double]
  priv mut last_caplet_vol : Double
}

///|
/// A zero constructor argument for the last caplet volatility uses the total
/// volatility of the last original rate.
pub fn VolatilityInterpolationSpecifierabcd::new(
  period : Int32,
  offset : Int32,
  original_variances : Array[PiecewiseConstantAbcdVariance],
  times_for_small_rates : Array[Double],
  last_caplet_vol~ : Double = 0.0,
) -> Self raise @base.QlError {
  let no_big_rates = original_variances.length()
  let no_small_rates = times_for_small_rates.length() - 1
  @base.ql_require(
    period > 0 &&
    offset >= 0 &&
    offset <= no_small_rates &&
    no_big_rates > 0 &&
    (no_small_rates - offset) / period == no_big_rates,
    "size mismatch in VolatilityInterpolationSpecifierabcd",
  )
  for original in original_variances {
    let rate_times = original.rate_times()
    for j, rate_time in rate_times {
      @base.ql_require(
        j <= no_big_rates &&
        rate_time == times_for_small_rates[offset + j * period],
        "rate times in variances passed in don't match small times in VolatilityInterpolationSpecifierabcd",
      )
    }
  }
  let last_caplet_vol = if last_caplet_vol == 0.0 {
    PiecewiseConstantVariance::total_volatility(
      original_variances[no_big_rates - 1],
      no_big_rates - 1,
    )
  } else {
    last_caplet_vol
  }
  let original_views : Array[&PiecewiseConstantVariance] = []
  for variance in original_variances {
    original_views.push(variance)
  }
  let self : VolatilityInterpolationSpecifierabcd = {
    period,
    offset,
    original_abcd_variances: original_variances.copy(),
    original_variances_: original_views,
    times_for_small_rates: times_for_small_rates.copy(),
    interpolated_variances_: [],
    scaling_factors: Array::make(no_big_rates, 1.0),
    last_caplet_vol,
  }
  self.interpolated_variances_ = self.recompute(
    self.scaling_factors,
    last_caplet_vol,
  )
  self
}

///|
/// Applies one scale per original rate and recomputes the short-rate variances.
/// QuantLib volatilityinterpolationspecifierabcd.cpp:75 requires matching
/// vector lengths. This checked entry point preserves that error (K0059).
pub fn VolatilityInterpolationSpecifierabcd::set_scaling_factors_checked(
  self : Self,
  scales : Array[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.scaling_factors.length() == scales.length(),
    "inappropriate number of scales passed in to VolatilityInterpolationSpecifierabcd::setScalingFactors ",
  )
  let interpolated = self.recompute(scales, self.last_caplet_vol)
  self.scaling_factors = scales.copy()
  self.interpolated_variances_ = interpolated
}

///|
/// Sets the final short-rate volatility and propagates recomputation errors
/// from QuantLib volatilityinterpolationspecifierabcd.cpp:83 (K0059).
pub fn VolatilityInterpolationSpecifierabcd::set_last_caplet_vol_checked(
  self : Self,
  vol : Double,
) -> Unit raise @base.QlError {
  let interpolated = self.recompute(self.scaling_factors, vol)
  self.last_caplet_vol = vol
  self.interpolated_variances_ = interpolated
}

///|
/// Returns a snapshot of the QuantLib const-reference vector (K0033).
pub fn VolatilityInterpolationSpecifierabcd::interpolated_variances(
  self : Self,
) -> Array[&PiecewiseConstantVariance] {
  self.interpolated_variances_.copy()
}

///|
/// Returns a snapshot of the original, unscaled variances (K0033).
pub fn VolatilityInterpolationSpecifierabcd::original_variances(
  self : Self,
) -> Array[&PiecewiseConstantVariance] {
  self.original_variances_.copy()
}

///|
pub fn VolatilityInterpolationSpecifierabcd::get_period(self : Self) -> Int32 {
  self.period
}

///|
pub fn VolatilityInterpolationSpecifierabcd::get_offset(self : Self) -> Int32 {
  self.offset
}

///|
pub fn VolatilityInterpolationSpecifierabcd::get_no_big_rates(
  self : Self,
) -> Int32 {
  self.original_abcd_variances.length()
}

///|
pub fn VolatilityInterpolationSpecifierabcd::get_no_small_rates(
  self : Self,
) -> Int32 {
  self.times_for_small_rates.length() - 1
}

///|
pub impl VolatilityInterpolationSpecifier for VolatilityInterpolationSpecifierabcd with fn set_scaling_factors(
  self,
  scales,
) {
  self.set_scaling_factors_checked(scales) catch {
    error => abort(error.message())
  }
}

///|
pub impl VolatilityInterpolationSpecifier for VolatilityInterpolationSpecifierabcd with fn set_last_caplet_vol(
  self,
  vol,
) {
  self.set_last_caplet_vol_checked(vol) catch {
    error => abort(error.message())
  }
}

///|
pub impl VolatilityInterpolationSpecifier for VolatilityInterpolationSpecifierabcd with fn interpolated_variances(
  self,
) {
  VolatilityInterpolationSpecifierabcd::interpolated_variances(self)
}

///|
pub impl VolatilityInterpolationSpecifier for VolatilityInterpolationSpecifierabcd with fn original_variances(
  self,
) {
  VolatilityInterpolationSpecifierabcd::original_variances(self)
}

///|
pub impl VolatilityInterpolationSpecifier for VolatilityInterpolationSpecifierabcd with fn get_period(
  self,
) {
  VolatilityInterpolationSpecifierabcd::get_period(self)
}

///|
pub impl VolatilityInterpolationSpecifier for VolatilityInterpolationSpecifierabcd with fn get_offset(
  self,
) {
  VolatilityInterpolationSpecifierabcd::get_offset(self)
}

///|
pub impl VolatilityInterpolationSpecifier for VolatilityInterpolationSpecifierabcd with fn get_no_big_rates(
  self,
) {
  VolatilityInterpolationSpecifierabcd::get_no_big_rates(self)
}

///|
pub impl VolatilityInterpolationSpecifier for VolatilityInterpolationSpecifierabcd with fn get_no_small_rates(
  self,
) {
  VolatilityInterpolationSpecifierabcd::get_no_small_rates(self)
}

///|
fn VolatilityInterpolationSpecifierabcd::recompute(
  self : Self,
  scales : Array[Double],
  last_caplet_vol : Double,
) -> Array[&PiecewiseConstantVariance] raise @base.QlError {
  let no_big_rates = self.get_no_big_rates()
  let no_small_rates = self.get_no_small_rates()
  let times = self.times_for_small_rates
  let scaled : Array[PiecewiseConstantAbcdVariance] = []
  for i, original in self.original_abcd_variances {
    let (a, b, c, d) = original.getABCD()
    let scale = scales[i]
    scaled.push(
      PiecewiseConstantAbcdVariance::new(
        a * scale,
        b * scale,
        c,
        d * scale,
        i,
        original.rate_times(),
      ),
    )
  }
  let interpolated : Array[&PiecewiseConstantVariance] = []
  let (a, b, c, d) = scaled[0].getABCD()
  for i in 0..<self.offset {
    interpolated.push(PiecewiseConstantAbcdVariance::new(a, b, c, d, i, times))
  }
  for j in 0..<(no_big_rates - 1) {
    let (a0, b0, c0, d0) = scaled[j].getABCD()
    let (a1, b1, c1, d1) = scaled[j + 1].getABCD()
    let a = 0.5 * (a0 + a1)
    let b = 0.5 * (b0 + b1)
    let c = 0.5 * (c0 + c1)
    let d = 0.5 * (d0 + d1)
    for i in 0..<self.period {
      // QuantLib offsets the result position and uses i + j * period as reset.
      let reset_index = i + j * self.period
      interpolated.push(
        PiecewiseConstantAbcdVariance::new(a, b, c, d, reset_index, times),
      )
    }
  }
  let (a, b, c, d) = scaled[no_big_rates - 1].getABCD()
  let last_group_start = self.offset + (no_big_rates - 1) * self.period
  for i in last_group_start..<no_small_rates {
    interpolated.push(PiecewiseConstantAbcdVariance::new(a, b, c, d, i, times))
  }
  let last = no_small_rates - 1
  let vol = interpolated[last].total_volatility(last)
  let scale = last_caplet_vol / vol
  interpolated[last] = PiecewiseConstantAbcdVariance::new(
    a * scale,
    b * scale,
    c,
    d * scale,
    last,
    times,
  )
  interpolated
}
