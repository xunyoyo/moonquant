// Ported from QuantLib v1.44 ql/models/marketmodels/correlations/timehomogeneousforwardcorrelation.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/correlations/timehomogeneousforwardcorrelation.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2007 Katiuscia Manzoni

///|
pub struct TimeHomogeneousForwardCorrelation {
  priv number_of_rates : Int32
  priv rate_times_ : Array[Double]
  priv times_ : Array[Double]
  priv correlations_ : Array[@linear_algebra.Matrix]
}

///|
pub fn TimeHomogeneousForwardCorrelation::new(
  forward_correlation : @linear_algebra.Matrix,
  rate_times : ArrayView[Double],
) -> Self raise @base.QlError {
  let number_of_rates = rate_times.length() - 1
  @marketmodels.checkIncreasingTimes(rate_times)
  @base.ql_require(
    number_of_rates >= 1,
    "Rate times must contain at least two values",
  )
  @base.ql_require(
    number_of_rates == forward_correlation.rows(),
    "mismatch between number of rates ({number_of_rates}) and fwdCorrelation rows ({forward_correlation.rows()})",
  )
  @base.ql_require(
    number_of_rates == forward_correlation.columns(),
    "mismatch between number of rates ({number_of_rates}) and fwdCorrelation columns ({forward_correlation.columns()})",
  )
  let copied_rate_times = Array::make(rate_times.length(), 0.0)
  let times = Array::make(number_of_rates, 0.0)
  for i in 0..<rate_times.length() {
    copied_rate_times[i] = rate_times[i]
    if i < number_of_rates {
      times[i] = rate_times[i]
    }
  }
  {
    number_of_rates,
    rate_times_: copied_rate_times,
    times_: times,
    correlations_: TimeHomogeneousForwardCorrelation::evolved_matrices(
      forward_correlation,
    ),
  }
}

///|
pub fn TimeHomogeneousForwardCorrelation::times(self : Self) -> Array[Double] {
  self.times_.copy()
}

///|
pub fn TimeHomogeneousForwardCorrelation::rate_times(
  self : Self,
) -> Array[Double] {
  self.rate_times_.copy()
}

///|
pub fn TimeHomogeneousForwardCorrelation::correlations(
  self : Self,
) -> Array[@linear_algebra.Matrix] {
  self.correlations_.map(fn(matrix) { matrix.copy() })
}

///|
pub fn TimeHomogeneousForwardCorrelation::number_of_rates(self : Self) -> Int32 {
  self.number_of_rates
}

///|
pub fn TimeHomogeneousForwardCorrelation::evolved_matrices(
  forward_correlation : @linear_algebra.Matrix,
) -> Array[@linear_algebra.Matrix] raise @base.QlError {
  let number_of_rates = forward_correlation.rows()
  let correlations = Array::makei(number_of_rates, _ => {
    @linear_algebra.Matrix::new(number_of_rates, number_of_rates, fill=0.0)
  })
  for k in 0..<number_of_rates {
    let correlation = correlations[k]
    for i in k..<number_of_rates {
      correlation.set((i, i), 1.0)
    }
    for i in k..<number_of_rates {
      for j in k..<i {
        let value = forward_correlation.at((i - k, j - k))
        correlation.set((i, j), value)
        correlation.set((j, i), value)
      }
    }
  }
  correlations
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for TimeHomogeneousForwardCorrelation with fn times(
  self,
) {
  self.times()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for TimeHomogeneousForwardCorrelation with fn rate_times(
  self,
) {
  self.rate_times()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for TimeHomogeneousForwardCorrelation with fn correlations(
  self,
) {
  self.correlations()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for TimeHomogeneousForwardCorrelation with fn number_of_rates(
  self,
) {
  self.number_of_rates()
}
