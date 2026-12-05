// Ported from QuantLib v1.44 ql/processes/gsrprocesscore.hpp.
// Ported from QuantLib v1.44 ql/processes/gsrprocesscore.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Peter Caspers

///|
/// Core computations for the GSR process in the risk-neutral and T-forward
/// measures. Call flushCache after parameter changes.
pub struct GsrProcessCore {
  // Protected in C++. GsrProcess uses composition and the package-local setters.
  priv mut times : @linear_algebra.QlArray
  priv mut vols : @linear_algebra.QlArray
  priv mut reversions : @linear_algebra.QlArray
  priv forward_measure_time : Double
  priv mut reversion_is_zero : FixedArray[Bool]
  priv cache_x0dep : @sorted_map.SortedMap[(Double, Double), Double]
  priv cache_rn : @sorted_map.SortedMap[(Double, Double), Double]
  priv cache_tf : @sorted_map.SortedMap[(Double, Double), Double]
  priv cache_variance : @sorted_map.SortedMap[(Double, Double), Double]
  priv cache_y : @sorted_map.SortedMap[Double, Double]
  priv cache_g : @sorted_map.SortedMap[(Double, Double), Double]
}

///|
/// Creates a core with piecewise-constant volatility and mean reversion.
/// A single reversion value applies to every interval.
///
/// For example, pass an empty time array, one volatility, and one
/// reversion to configure a constant-parameter process.
pub fn GsrProcessCore::new(
  times : @linear_algebra.QlArray,
  vols : @linear_algebra.QlArray,
  reversions : @linear_algebra.QlArray,
  forward_measure_time~ : Double = 60.0,
) -> GsrProcessCore raise @base.QlError {
  let core = {
    times: times.copy(),
    vols: vols.copy(),
    reversions: reversions.copy(),
    forward_measure_time,
    reversion_is_zero: [],
    cache_x0dep: @sorted_map.SortedMap([]),
    cache_rn: @sorted_map.SortedMap([]),
    cache_tf: @sorted_map.SortedMap([]),
    cache_variance: @sorted_map.SortedMap([]),
    cache_y: @sorted_map.SortedMap([]),
    cache_g: @sorted_map.SortedMap([]),
  }
  core.flushCache()
  check_times_vols_reversions(core.times, core.vols, core.reversions)
  core
}

///|
// The C++ friend setters map to package-local methods. Cache invalidation
// remains explicit so callers can update several parameters before flushing.
#warnings("-unused_value")
fn GsrProcessCore::set_times(
  self : GsrProcessCore,
  times : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  check_times_vols_reversions(times, self.vols, self.reversions)
  self.times = times.copy()
}

///|
#warnings("-unused_value")
fn GsrProcessCore::set_vols(
  self : GsrProcessCore,
  vols : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  check_times_vols_reversions(self.times, vols, self.reversions)
  self.vols = vols.copy()
}

///|
#warnings("-unused_value")
fn GsrProcessCore::set_reversions(
  self : GsrProcessCore,
  reversions : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  check_times_vols_reversions(self.times, self.vols, reversions)
  self.reversions = reversions.copy()
}

///|
fn check_times_vols_reversions(
  times : @linear_algebra.QlArray,
  vols : @linear_algebra.QlArray,
  reversions : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(
    times.length() == vols.length() - 1,
    "number of volatilities (\{vols.length()}) compared to number of times (\{times.length()} must be bigger by one",
  )
  @base.ql_require(
    times.length() == reversions.length() - 1 || reversions.length() == 1,
    "number of reversions (\{vols.length()}) compared to number of times (\{times.length()} must be bigger by one, or exactly 1 reversion must be given",
  )
  for i in 0..<(times.length() - 1) {
    @base.ql_require(
      times[i] < times[i + 1],
      "times must be increasing (\{times[i]}@\{i} , \{times[i + 1]}@\{i + 1})",
    )
  }
}

///|
/// Clears cached results and refreshes the near-zero reversion flags.
pub fn GsrProcessCore::flushCache(self : GsrProcessCore) -> Unit {
  // Small reversions use the zero-reversion formula in the analytic factors.
  self.reversion_is_zero = FixedArray::makei(self.reversions.length(), i => {
    self.reversions[i].abs() < 1.0e-4
  })
  self.cache_x0dep.clear()
  self.cache_rn.clear()
  self.cache_tf.clear()
  self.cache_variance.clear()
  self.cache_y.clear()
  self.cache_g.clear()
}

///|
/// Returns the state-dependent part of the conditional expectation.
pub fn GsrProcessCore::expectation_x0dep_part(
  self : GsrProcessCore,
  w : Double,
  xw : Double,
  dt : Double,
) -> Double {
  let t = w + dt
  let key = (w, t)
  if self.cache_x0dep.get(key) is Some(factor) {
    return xw * factor
  }
  let mut factor = 1.0
  for i in self.lower_index(w)..<self.upper_index(t) {
    factor *= @math.exp(
      -self.rev(i) * (self.capped_time(i + 1, t) - self.floored_time(i, w)),
    )
  }
  self.cache_x0dep.set(key, factor)
  factor * xw
}

///|
/// Returns the state-independent part of the risk-neutral expectation.
pub fn GsrProcessCore::expectation_rn_part(
  self : GsrProcessCore,
  w : Double,
  dt : Double,
) -> Double {
  let t = w + dt
  let key = (w, t)
  if self.cache_rn.get(key) is Some(value) {
    return value
  }
  let end = self.upper_index(t)
  let mut result = 0.0
  // Integral of A(s,t)y(s).
  for k in self.lower_index(w)..<end {
    let left = self.time2(k)
    let start = self.floored_time(k, w)
    let stop = self.capped_time(k + 1, t)
    let reversion = self.rev(k)
    let zero = self.rev_zero(k)
    for l in 0..<k {
      let vol = self.vol(l)
      let length = self.time2(l + 1) - self.time2(l)
      // alpha_l
      let mut contribution = if self.rev_zero(l) {
        vol * vol * length
      } else {
        vol *
        vol /
        (2.0 * self.rev(l)) *
        (1.0 - @math.exp(-2.0 * self.rev(l) * length))
      }
      // zeta_i (i > k)
      for i in (k + 1)..<end {
        contribution *= @math.exp(
          -self.rev(i) * (self.capped_time(i + 1, t) - self.time2(i)),
        )
      }
      // beta_j (l < j < k)
      for j in (l + 1)..<k {
        contribution *= @math.exp(
          -2.0 * self.rev(j) * (self.time2(j + 1) - self.time2(j)),
        )
      }
      // zeta_k beta_k
      contribution *= if zero {
        2.0 * left - start - stop - 2.0 * (left - stop)
      } else {
        (
          @math.exp(reversion * (2.0 * left - start - stop)) -
          @math.exp(2.0 * reversion * (left - stop))
        ) /
        reversion
      }
      result += contribution
    }
    // l = k, alpha_k zeta_k
    let vol = self.vol(k)
    let mut contribution = if zero {
      vol *
      vol /
      4.0 *
      (
        4.0 * @math.pow(stop - left, 2.0) -
        (
          @math.pow(start - 2.0 * left + stop, 2.0) +
          @math.pow(stop - start, 2.0)
        )
      )
    } else {
      vol *
      vol /
      (2.0 * reversion * reversion) *
      (
        @math.exp(-2.0 * reversion * (stop - left)) +
        1.0 -
        (
          @math.exp(-reversion * (start - 2.0 * left + stop)) +
          @math.exp(-reversion * (stop - start))
        )
      )
    }
    // zeta_i (i > k)
    for i in (k + 1)..<end {
      contribution *= @math.exp(
        -self.rev(i) * (self.capped_time(i + 1, t) - self.time2(i)),
      )
    }
    result += contribution
  }
  self.cache_rn.set(key, result)
  result
}

///|
/// Returns the conditional expectation's T-forward drift adjustment.
pub fn GsrProcessCore::expectation_tf_part(
  self : GsrProcessCore,
  w : Double,
  dt : Double,
) -> Double {
  let t = w + dt
  let key = (w, t)
  if self.cache_tf.get(key) is Some(value) {
    return value
  }
  let horizon = self.forward_measure_time
  let end = self.upper_index(t)
  let forward_end = self.upper_index(horizon)
  let mut result = 0.0
  // Integral of -A(s,t) sigma(s)^2 G(s,T).
  for k in self.lower_index(w)..<end {
    let right = self.time2(k + 1)
    let start = self.floored_time(k, w)
    let stop = self.capped_time(k + 1, t)
    let forward_stop = self.capped_time(k + 1, horizon)
    let reversion = self.rev(k)
    let zero = self.rev_zero(k)
    let mut interval_result = 0.0
    for l in (k + 1)..<forward_end {
      let length = self.capped_time(l + 1, horizon) - self.time2(l)
      // eta_l
      let mut contribution = if self.rev_zero(l) {
        length
      } else {
        (1.0 - @math.exp(-self.rev(l) * length)) / self.rev(l)
      }
      // zeta_i (i > k)
      for i in (k + 1)..<end {
        contribution *= @math.exp(
          -self.rev(i) * (self.capped_time(i + 1, t) - self.time2(i)),
        )
      }
      // gamma_j (k < j < l)
      for j in (k + 1)..<l {
        contribution *= @math.exp(
          -self.rev(j) * (self.time2(j + 1) - self.time2(j)),
        )
      }
      // zeta_k gamma_k
      contribution *= if zero {
        (stop - right - (2.0 * start - stop - right)) / 2.0
      } else {
        (
          @math.exp(reversion * (stop - right)) -
          @math.exp(reversion * (2.0 * start - stop - right))
        ) /
        (2.0 * reversion)
      }
      interval_result += contribution
    }
    // l = k, eta_k zeta_k
    let mut contribution = if zero {
      (
        -@math.pow(stop - forward_stop, 2.0) -
        2.0 * @math.pow(stop - start, 2.0) +
        @math.pow(2.0 * start - forward_stop - stop, 2.0)
      ) /
      4.0
    } else {
      (
        2.0 -
        @math.exp(reversion * (stop - forward_stop)) -
        (
          2.0 * @math.exp(-reversion * (stop - start)) -
          @math.exp(reversion * (2.0 * start - forward_stop - stop))
        )
      ) /
      (2.0 * reversion * reversion)
    }
    // zeta_i (i > k)
    for i in (k + 1)..<end {
      contribution *= @math.exp(
        -self.rev(i) * (self.capped_time(i + 1, t) - self.time2(i)),
      )
    }
    interval_result += contribution
    result += -self.vol(k) * self.vol(k) * interval_result
  }
  self.cache_tf.set(key, result)
  result
}

///|
/// Returns the conditional variance.
pub fn GsrProcessCore::variance(
  self : GsrProcessCore,
  w : Double,
  dt : Double,
) -> Double {
  let t = w + dt
  let key = (w, t)
  if self.cache_variance.get(key) is Some(value) {
    return value
  }
  let end = self.upper_index(t)
  let mut result = 0.0
  for k in self.lower_index(w)..<end {
    let delta = self.floored_time(k, w) - self.capped_time(k + 1, t)
    let vol = self.vol(k)
    let mut contribution = vol * vol
    // zeta_k^2
    contribution *= if self.rev_zero(k) {
      -delta
    } else {
      (1.0 - @math.exp(2.0 * self.rev(k) * delta)) / (2.0 * self.rev(k))
    }
    // zeta_i (i > k)
    for i in (k + 1)..<end {
      contribution *= @math.exp(
        -2.0 * self.rev(i) * (self.capped_time(i + 1, t) - self.time2(i)),
      )
    }
    result += contribution
  }
  self.cache_variance.set(key, result)
  result
}

///|
/// Returns y(t), the accumulated variance from time zero.
pub fn GsrProcessCore::y(self : GsrProcessCore, t : Double) -> Double {
  if self.cache_y.get(t) is Some(value) {
    return value
  }
  let end = self.upper_index(t)
  let mut result = 0.0
  for i in 0..<end {
    let mut contribution = 1.0
    for j in (i + 1)..<end {
      contribution *= @math.exp(
        -2.0 * self.rev(j) * (self.capped_time(j + 1, t) - self.time2(j)),
      )
    }
    let vol = self.vol(i)
    let length = self.capped_time(i + 1, t) - self.time2(i)
    contribution *= if self.rev_zero(i) {
      vol * vol * length
    } else {
      vol *
      vol /
      (2.0 * self.rev(i)) *
      (1.0 - @math.exp(-2.0 * self.rev(i) * length))
    }
    result += contribution
  }
  self.cache_y.set(t, result)
  result
}

///|
/// Returns the bond loading G(t,w).
pub fn GsrProcessCore::g(
  self : GsrProcessCore,
  t : Double,
  w : Double,
) -> Double {
  let key = (w, t)
  if self.cache_g.get(key) is Some(value) {
    return value
  }
  let first = self.lower_index(t)
  let mut result = 0.0
  for i in first..<self.upper_index(w) {
    let mut contribution = 1.0
    for j in first..<i {
      contribution *= @math.exp(
        -self.rev(j) * (self.time2(j + 1) - self.floored_time(j, t)),
      )
    }
    let length = self.capped_time(i + 1, w) - self.floored_time(i, t)
    contribution *= if self.rev_zero(i) {
      length
    } else {
      (1.0 - @math.exp(-self.rev(i) * length)) / self.rev(i)
    }
    result += contribution
  }
  self.cache_g.set(key, result)
  result
}

///|
/// Returns the volatility at time t, using the new interval at a step.
pub fn GsrProcessCore::sigma(self : GsrProcessCore, t : Double) -> Double {
  self.vol(self.lower_index(t))
}

///|
/// Returns the mean reversion at time t, using the new interval at a step.
pub fn GsrProcessCore::reversion(self : GsrProcessCore, t : Double) -> Double {
  self.rev(self.lower_index(t))
}

///|
fn GsrProcessCore::lower_index(self : GsrProcessCore, t : Double) -> Int32 {
  for left = 0, right = self.times.length(); left < right; {
    let mid = left + (right - left) / 2
    if t < self.times[mid] {
      continue left, mid
    }
    continue mid + 1, right
  } nobreak {
    left
  }
}

///|
fn GsrProcessCore::upper_index(self : GsrProcessCore, t : Double) -> Int32 {
  if t < @base.QL_MIN_POSITIVE_REAL {
    0
  } else {
    self.lower_index(t - @base.QL_EPSILON) + 1
  }
}

///|
fn GsrProcessCore::time2(self : GsrProcessCore, index : Int32) -> Double {
  if index == 0 {
    0.0
  } else if index > self.times.length() {
    self.forward_measure_time
  } else {
    self.times[index - 1]
  }
}

///|
fn GsrProcessCore::capped_time(
  self : GsrProcessCore,
  index : Int32,
  cap : Double,
) -> Double {
  let time = self.time2(index)
  if @base.is_null(cap) || time < cap {
    time
  } else {
    cap
  }
}

///|
fn GsrProcessCore::floored_time(
  self : GsrProcessCore,
  index : Int32,
  floor : Double,
) -> Double {
  let time = self.time2(index)
  if @base.is_null(floor) || floor < time {
    time
  } else {
    floor
  }
}

///|
fn GsrProcessCore::vol(self : GsrProcessCore, index : Int32) -> Double {
  self.vols[@cmp.minimum(index, self.vols.length() - 1)]
}

///|
fn GsrProcessCore::rev(self : GsrProcessCore, index : Int32) -> Double {
  self.reversions[@cmp.minimum(index, self.reversions.length() - 1)]
}

///|
fn GsrProcessCore::rev_zero(self : GsrProcessCore, index : Int32) -> Bool {
  self.reversion_is_zero[@cmp.minimum(
    index,
    self.reversion_is_zero.length() - 1,
  )]
}
