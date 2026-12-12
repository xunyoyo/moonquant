// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmhullwhiteparam.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmhullwhiteparam.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Hull-White caplet-volatility parameterization of the LIBOR market model.
pub struct LfmHullWhiteParameterization {
  priv base : LfmCovarianceParameterizationBase
  // Protected in QuantLib. Derived parameterizations share this storage.
  diffusion_ : @linear_algebra.Matrix
  covariance_ : @linear_algebra.Matrix
  fixing_times_ : Array[Double]
}

///|
pub fn LfmHullWhiteParameterization::new(
  process : LiborForwardModelProcess,
  caplet_volatility : &@optionlet.OptionletVolatilityStructure,
  correlation~ : @linear_algebra.Matrix = @linear_algebra.Matrix::new(0, 0),
  factors~ : Int32 = 1,
) -> Self raise @base.QlError {
  let size = @processes.StochasticProcess::size(process)
  @base.ql_require(size >= 1, "LFM process must have positive size")
  let base = LfmCovarianceParameterizationBase::new(size, factors)
  let diffusion = @linear_algebra.Matrix::new(size - 1, factors, fill=1.0)
  if correlation.is_empty() {
    @base.ql_require(
      factors == 1,
      "correlation matrix must be given for multi factor models",
    )
  } else {
    @base.ql_require(
      correlation.rows() == size - 1 && correlation.columns() == size - 1,
      "wrong dimesion of the correlation matrix",
    )
    @base.ql_require(
      factors <= size - 1,
      "too many factors for given LFM process",
    )
    let sqrt_correlation = @optimization.pseudoSqrt(
      correlation,
      salvaging_algorithm=@optimization.Spectral,
    )
    for i in 0..<(size - 1) {
      let mut norm_squared = 0.0
      for q in 0..<factors {
        norm_squared += sqrt_correlation[(i, q)] * sqrt_correlation[(i, q)]
      }
      let norm = norm_squared.sqrt()
      for q in 0..<factors {
        diffusion.set((i, q), sqrt_correlation[(i, q)] / norm)
      }
    }
  }
  let fixing_times = LiborForwardModelProcess::fixingTimes(process)
  let fixing_dates = LiborForwardModelProcess::fixingDates(process)
  let lambda = Array::make(size, 0.0)
  for i in 1..<size {
    let mut cumulative_variance = 0.0
    for j in 1..<i {
      let prior = lambda[i - j - 1]
      cumulative_variance += prior *
        prior *
        (fixing_times[j + 1] - fixing_times[j])
    }
    let volatility = @optionlet.OptionletVolatilityStructure::volatility_date(
      caplet_volatility,
      fixing_dates[i],
      0.0,
    )
    let year_fraction = @curvebase.TermStructure::day_counter(caplet_volatility).year_fraction(
      fixing_dates[0],
      fixing_dates[i],
    )
    let variance = volatility * volatility * year_fraction
    lambda[i - 1] = ((variance - cumulative_variance) /
    (fixing_times[1] - fixing_times[0])).sqrt()
    for q in 0..<factors {
      diffusion.set((i - 1, q), diffusion[(i - 1, q)] * lambda[i - 1])
    }
  }
  let covariance = diffusion.mul_checked(@linear_algebra.transpose(diffusion))
  {
    base,
    diffusion_: diffusion,
    covariance_: covariance,
    fixing_times_: fixing_times,
  }
}

///|
/// Protected reset lookup used by Hull-White parameterizations.
pub fn LfmHullWhiteParameterization::nextIndexReset(
  self : Self,
  time : Double,
) -> Int32 {
  lfm_upper_bound(self.fixing_times_, self.fixing_times_.length(), time)
}

///|
pub impl LfmCovarianceParameterization for LfmHullWhiteParameterization with fn base(
  self,
) {
  self.base
}

///|
pub impl LfmCovarianceParameterization for LfmHullWhiteParameterization with fn diffusion(
  self,
  time,
  _state,
) raise @base.QlError {
  let result = @linear_algebra.Matrix::new(
    self.base.size(),
    self.base.factors(),
  )
  let first = self.nextIndexReset(time)
  // Before the first fixing, the source would read past its last row (D0317).
  @base.ql_require(first > 0, "time before first LFM fixing")
  for k in first..<self.base.size() {
    for q in 0..<self.base.factors() {
      result.set((k, q), self.diffusion_[(k - first, q)])
    }
  }
  result
}

///|
pub impl LfmCovarianceParameterization for LfmHullWhiteParameterization with fn covariance(
  self,
  time,
  _state,
) raise @base.QlError {
  let result = @linear_algebra.Matrix::new(self.base.size(), self.base.size())
  let first = self.nextIndexReset(time)
  // Before the first fixing, the source would read past its last row (D0317).
  @base.ql_require(first > 0, "time before first LFM fixing")
  for k in first..<self.base.size() {
    for i in first..<self.base.size() {
      result.set((k, i), self.covariance_[(k - first, i - first)])
    }
  }
  result
}

///|
pub impl LfmCovarianceParameterization for LfmHullWhiteParameterization with fn integratedCovariance(
  self,
  time,
  _state,
) raise @base.QlError {
  let result = @linear_algebra.Matrix::new(self.base.size(), self.base.size())
  let last = lfm_lower_bound(self.fixing_times_, time)
  for i in 0..<last {
    let next_time = if i + 1 < last { self.fixing_times_[i + 1] } else { time }
    let dt = next_time - self.fixing_times_[i]
    for k in i..<(self.base.size() - 1) {
      for l in i..<(self.base.size() - 1) {
        result.set(
          (k + 1, l + 1),
          result[(k + 1, l + 1)] + self.covariance_[(k - i, l - i)] * dt,
        )
      }
    }
  }
  result
}

///|
fn lfm_lower_bound(times : Array[Double], time : Double) -> Int32 {
  let mut first = 0
  let mut last = times.length()
  while first < last {
    let middle = first + (last - first) / 2
    if times[middle] < time {
      first = middle + 1
    } else {
      last = middle
    }
  }
  first
}
