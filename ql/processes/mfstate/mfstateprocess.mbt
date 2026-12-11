// Ported from QuantLib v1.44 ql/processes/mfstateprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/mfstateprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers

///|
/// State process used by the Markov functional model.
pub struct MfStateProcess {
  priv base : @processes.StochasticProcess1DBase
  priv reversion : Double
  priv reversion_zero : Bool
  priv times : @linear_algebra.QlArray
  priv vols : @linear_algebra.QlArray
}

///|
pub fn MfStateProcess::new(
  reversion : Double,
  times : @linear_algebra.QlArray,
  vols : @linear_algebra.QlArray,
) -> MfStateProcess raise @base.QlError {
  let reversion_zero = reversion < @base.QL_EPSILON &&
    -reversion < @base.QL_EPSILON
  check_times_vols(times, vols)
  let times = times.copy()
  let vols = vols.copy()
  {
    base: @processes.StochasticProcess1DBase::new(),
    reversion,
    reversion_zero,
    times,
    vols,
  }
}

///|
fn check_times_vols(
  times : @linear_algebra.QlArray,
  vols : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(
    vols.length() > 0 && times.length() == vols.length() - 1,
    "number of volatilities (" +
    vols.length().to_string() +
    ") compared to number of times (" +
    times.length().to_string() +
    " must be bigger by one",
  )
  for i = 0; i + 1 < times.length(); i = i + 1 {
    @base.ql_require(
      times.at(i) < times.at(i + 1),
      "times must be increasing (" +
      times.at(i).to_string() +
      "@" +
      i.to_string() +
      " , " +
      times.at(i + 1).to_string() +
      "@" +
      (i + 1).to_string() +
      ")",
    )
  }
  for i = 0; i < vols.length(); i = i + 1 {
    @base.ql_require(
      vols.at(i) >= 0.0,
      "volatilities must be non negative (" +
      vols.at(i).to_string() +
      "@" +
      i.to_string() +
      ")",
    )
  }
}

///|
fn upper_bound(times : @linear_algebra.QlArray, value : Double) -> Int32 {
  let mut first = 0
  let mut last = times.length()
  while first < last {
    let middle = first + (last - first) / 2
    if value < times.at(middle) {
      last = middle
    } else {
      first = middle + 1
    }
  }
  first
}

///|
pub impl @observe.Observable for MfStateProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess1D for MfStateProcess with fn base_1d(self) {
  self.base
}

///|
pub impl @processes.StochasticProcess1D for MfStateProcess with fn x0(_self) raise {
  0.0
}

///|
pub impl @processes.StochasticProcess1D for MfStateProcess with fn drift(
  _self,
  _t,
  _x,
) raise {
  0.0
}

///|
pub impl @processes.StochasticProcess1D for MfStateProcess with fn diffusion(
  self,
  t,
  _x,
) raise {
  self.vols.at(upper_bound(self.times, t))
}

///|
pub impl @processes.StochasticProcess1D for MfStateProcess with fn expectation(
  _self,
  _t0,
  x0,
  _dt,
) raise {
  x0
}

///|
pub impl @processes.StochasticProcess1D for MfStateProcess with fn std_deviation(
  self,
  t,
  x0,
  dt,
) raise {
  @processes.StochasticProcess1D::variance(self, t, x0, dt).sqrt()
}

///|
pub impl @processes.StochasticProcess1D for MfStateProcess with fn variance(
  self,
  t,
  _x0,
  dt,
) raise {
  if dt < @base.QL_EPSILON {
    return 0.0
  }
  if self.times.is_empty() {
    return if self.reversion_zero {
      dt
    } else {
      1.0 /
      (2.0 * self.reversion) *
      (
        @math.exp(2.0 * self.reversion * (t + dt)) -
        @math.exp(2.0 * self.reversion * t)
      )
    }
  }

  let i = upper_bound(self.times, t)
  let j = upper_bound(self.times, t + dt)
  let mut variance = 0.0
  for k = i; k < j; k = k + 1 {
    let start = if k > 0 { self.times.at(k - 1) } else { 0.0 }
    let start = if start > t { start } else { t }
    if self.reversion_zero {
      variance += self.vols.at(k) * self.vols.at(k) * (self.times.at(k) - start)
    } else {
      variance += 1.0 /
        (2.0 * self.reversion) *
        self.vols.at(k) *
        self.vols.at(k) *
        (
          @math.exp(2.0 * self.reversion * self.times.at(k)) -
          @math.exp(2.0 * self.reversion * start)
        )
    }
  }
  let start = if j > 0 { self.times.at(j - 1) } else { 0.0 }
  let start = if start > t { start } else { t }
  if self.reversion_zero {
    variance += self.vols.at(j) * self.vols.at(j) * (t + dt - start)
  } else {
    variance += 1.0 /
      (2.0 * self.reversion) *
      self.vols.at(j) *
      self.vols.at(j) *
      (
        @math.exp(2.0 * self.reversion * (t + dt)) -
        @math.exp(2.0 * self.reversion * start)
      )
  }
  variance
}
