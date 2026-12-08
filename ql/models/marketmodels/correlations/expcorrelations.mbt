// Ported from QuantLib v1.44 ql/models/marketmodels/correlations/expcorrelations.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/correlations/expcorrelations.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2007 François du Vignaud

///|
pub fn exponentialCorrelations(
  rate_times : ArrayView[Double],
  long_term_corr~ : Double = 0.5,
  beta~ : Double = 0.2,
  gamma~ : Double = 1.0,
  time~ : Double = 0.0,
) -> @linear_algebra.Matrix raise @base.QlError {
  @marketmodels.checkIncreasingTimes(rate_times)
  @base.ql_require(
    long_term_corr <= 1.0 && long_term_corr >= 0.0,
    "Long term correlation ({long_term_corr}) outside [0;1] interval",
  )
  @base.ql_require(beta >= 0.0, "beta ({beta}) must be greater than zero")
  @base.ql_require(
    gamma <= 1.0 && gamma >= 0.0,
    "gamma ({gamma}) outside [0;1] interval",
  )

  let number_of_rates = rate_times.length() - 1
  let correlations = @linear_algebra.Matrix::new(
    number_of_rates,
    number_of_rates,
    fill=0.0,
  )
  for i in 0..<number_of_rates {
    if time <= rate_times[i] {
      correlations.set((i, i), 1.0)
      for j in 0..<i {
        if time <= rate_times[j] {
          let distance = (@core_math.pow(rate_times[i] - time, gamma) -
          @core_math.pow(rate_times[j] - time, gamma)).abs()
          let value = long_term_corr +
            (1.0 - long_term_corr) * @core_math.exp(-beta * distance)
          correlations.set((i, j), value)
          correlations.set((j, i), value)
        }
      }
    }
  }
  correlations
}

///|
pub struct ExponentialForwardCorrelation {
  priv number_of_rates_ : Int32
  priv long_term_corr_ : Double
  priv beta_ : Double
  priv gamma_ : Double
  priv rate_times_ : Array[Double]
  priv times_ : Array[Double]
  priv correlations_ : Array[@linear_algebra.Matrix]
}

///|
pub fn ExponentialForwardCorrelation::new(
  rate_times : ArrayView[Double],
  long_term_corr~ : Double = 0.5,
  beta~ : Double = 0.2,
  gamma~ : Double = 1.0,
  times~ : ArrayView[Double] = [],
) -> Self raise @base.QlError {
  let number_of_rates = if rate_times.length() == 0 {
    0
  } else {
    rate_times.length() - 1
  }
  @base.ql_require(
    number_of_rates > 1,
    "Rate times must contain at least two values",
  )
  @marketmodels.checkIncreasingTimes(rate_times)

  let copied_rate_times = Array::make(rate_times.length(), 0.0)
  for i in 0..<rate_times.length() {
    copied_rate_times[i] = rate_times[i]
  }
  let correlation_times = if times.length() == 0 {
    copied_rate_times[:number_of_rates].to_owned()
  } else {
    @marketmodels.checkIncreasingTimes(times)
    times.to_owned()
  }
  let copied_times = if @math.close(gamma, 1.0) {
    let expected_times = copied_rate_times[:number_of_rates]
    @base.ql_require(
      correlation_times[:] == expected_times,
      "corr times {correlation_times} must be equal to (all) rate times (but the last) {expected_times}",
    )
    correlation_times
  } else {
    @base.ql_require(
      correlation_times[correlation_times.length() - 1] <=
      copied_rate_times[number_of_rates],
      "last corr time {correlation_times[correlation_times.length() - 1]} is after next-to-last rate time {copied_rate_times[number_of_rates]}",
    )
    correlation_times
  }

  let correlations = if @math.close(gamma, 1.0) {
    let forward_correlation = exponentialCorrelations(
      copied_rate_times,
      long_term_corr~,
      beta~,
      gamma=1.0,
      time=0.0,
    )
    TimeHomogeneousForwardCorrelation::evolved_matrices(forward_correlation)
  } else {
    let result = Array::make(
      copied_times.length(),
      @linear_algebra.Matrix::new(number_of_rates, number_of_rates),
    )
    let first_time = copied_times[0] / 2.0
    result[0] = exponentialCorrelations(
      copied_rate_times,
      long_term_corr~,
      beta~,
      gamma~,
      time=first_time,
    )
    for k in 1..<copied_times.length() {
      let time = (copied_times[k] + copied_times[k - 1]) / 2.0
      result[k] = exponentialCorrelations(
        copied_rate_times,
        long_term_corr~,
        beta~,
        gamma~,
        time~,
      )
    }
    result
  }
  {
    number_of_rates_: number_of_rates,
    long_term_corr_: long_term_corr,
    beta_: beta,
    gamma_: gamma,
    rate_times_: copied_rate_times,
    times_: copied_times,
    correlations_: correlations,
  }
}

///|
pub fn ExponentialForwardCorrelation::times(self : Self) -> Array[Double] {
  self.times_.copy()
}

///|
pub fn ExponentialForwardCorrelation::rate_times(self : Self) -> Array[Double] {
  self.rate_times_.copy()
}

///|
pub fn ExponentialForwardCorrelation::correlations(
  self : Self,
) -> Array[@linear_algebra.Matrix] {
  self.correlations_.map(fn(matrix) { matrix.copy() })
}

///|
pub fn ExponentialForwardCorrelation::number_of_rates(self : Self) -> Int32 {
  self.number_of_rates_
}

///|
pub impl @marketmodels.PiecewiseConstantCorrelation for ExponentialForwardCorrelation with fn times(
  self,
) {
  self.times()
}

///|
pub impl @marketmodels.PiecewiseConstantCorrelation for ExponentialForwardCorrelation with fn rate_times(
  self,
) {
  self.rate_times()
}

///|
pub impl @marketmodels.PiecewiseConstantCorrelation for ExponentialForwardCorrelation with fn correlations(
  self,
) {
  self.correlations()
}

///|
pub impl @marketmodels.PiecewiseConstantCorrelation for ExponentialForwardCorrelation with fn number_of_rates(
  self,
) {
  self.number_of_rates()
}
