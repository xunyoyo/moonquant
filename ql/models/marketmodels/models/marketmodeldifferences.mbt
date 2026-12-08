// Ported from QuantLib v1.44 ql/models/marketmodels/marketmodeldifferences.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/marketmodeldifferences.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 François du Vignaud

///|
pub fn rateVolDifferences(
  market_model1 : &@marketmodels.MarketModel,
  market_model2 : &@marketmodels.MarketModel,
) -> Array[Double] raise @base.QlError {
  @base.ql_ensure(
    market_model1.initial_rates() == market_model2.initial_rates(),
    "initialRates do not match",
  )
  let evolution1 = market_model1.evolution()
  let evolution2 = market_model2.evolution()
  @base.ql_ensure(
    evolution1.evolution_times() == evolution2.evolution_times(),
    "Evolution times do not match",
  )
  let covariance1 = market_model1.total_covariance(
    market_model1.number_of_steps() - 1,
  )
  let covariance2 = market_model2.total_covariance(
    market_model2.number_of_steps() - 1,
  )
  let maturities = evolution1.evolution_times()
  let result = Array::make(covariance1.columns(), 0.0)
  for i in 0..<result.length() {
    result[i] = ((covariance1[(i, i)] - covariance2[(i, i)]) / maturities[i]).sqrt()
  }
  result
}

///|
pub fn rateInstVolDifferences(
  market_model1 : &@marketmodels.MarketModel,
  market_model2 : &@marketmodels.MarketModel,
  index : Int32,
) -> Array[Double] raise @base.QlError {
  @base.ql_ensure(
    market_model1.initial_rates() == market_model2.initial_rates(),
    "initialRates do not match",
  )
  let evolution1 = market_model1.evolution()
  let evolution2 = market_model2.evolution()
  @base.ql_ensure(
    evolution1.evolution_times() == evolution2.evolution_times(),
    "Evolution times do not match",
  )
  @base.ql_ensure(
    index < evolution1.number_of_steps(),
    "the index given is greater than the number of steps",
  )
  let evolution_times = evolution1.evolution_times()
  let result = Array::make(evolution_times.length(), 0.0)
  let mut previous_time = 0.0
  for i in 0..<evolution_times.length() {
    let current_time = evolution_times[i]
    let covariance1 = market_model1.covariance(i)
    let covariance2 = market_model2.covariance(i)
    result[i] = ((covariance1[(index, index)] - covariance2[(index, index)]) /
    (current_time - previous_time)).sqrt()
    previous_time = current_time
  }
  result
}

///|
// The v1.44 header declares a three-argument overload with no definition or callers.
// Following the implemented two-argument function body is the D0234-approved API.
pub fn coterminalSwapPseudoRoots(
  piecewise_constant_correlation : &@marketmodels.PiecewiseConstantCorrelation,
  piecewise_constant_variances : Array[&PiecewiseConstantVariance],
) -> Array[@linear_algebra.Matrix] raise @base.QlError {
  let rate_times = piecewise_constant_variances[0].rate_times()
  @base.ql_ensure(
    piecewise_constant_correlation.times() == rate_times,
    "correlations and volatilities intertave",
  )
  let roots = Array::make(
    rate_times.length() - 1,
    @linear_algebra.Matrix::new(0, 0),
  )
  for i in 1..<rate_times.length() {
    let sqrt_tau = (rate_times[i] - rate_times[i - 1]).sqrt()
    let correlation = piecewise_constant_correlation.correlation(i)
    let root = @linear_algebra.Matrix::new(
      correlation.rows(),
      correlation.rows(),
    )
    for j in 0..<correlation.rows() {
      let volatility = piecewise_constant_variances[j].volatility(i) * sqrt_tau
      for k in 0..<correlation.columns() {
        root.set((j, k), correlation[(j, k)] * volatility)
      }
    }
    roots[i - 1] = root
  }
  roots
}
