// Ported from QuantLib v1.44 ql/math/statistics/generalstatistics.hpp.
// Ported from QuantLib v1.44 ql/math/statistics/generalstatistics.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2003 RiskMap srl

///|
pub struct GeneralStatistics {
  mut samples_ : Array[(Double, Double)]
  mut sorted_ : Bool
}

///|
pub fn GeneralStatistics::new() -> Self {
  { samples_: [], sorted_: true, }
}

///|
pub fn GeneralStatistics::samples(self : GeneralStatistics) -> Int32 {
  self.samples_.length()
}

// K0033: returns a copy so callers cannot mutate internal samples.

///|
pub fn GeneralStatistics::data(
  self : GeneralStatistics,
) -> Array[(Double, Double)] {
  self.samples_.copy()
}

///|
pub fn GeneralStatistics::weight_sum(self : GeneralStatistics) -> Double {
  let mut sum = 0.0
  for (_, weight) in self.samples_ {
    sum = sum + weight
  }
  sum
}

///|
pub fn GeneralStatistics::add(
  self : GeneralStatistics,
  value : Double,
  weight~ : Double = 1.0,
) -> Unit raise @base.QlError {
  @base.ql_require(weight >= 0.0, "negative weight not allowed")
  self.samples_.push((value, weight))
  self.sorted_ = false
}

///|
pub fn GeneralStatistics::add_sequence(
  self : GeneralStatistics,
  values : ArrayView[Double],
  weights? : ArrayView[Double],
) -> Unit raise @base.QlError {
  match weights {
    Some(weights) =>
      @base.ql_require(
        weights.length() == values.length(),
        "values and weights must have the same length",
      )
    None => ()
  }
  for index in 0..<values.length() {
    match weights {
      Some(weights) => self.add(values[index], weight=weights[index])
      None => self.add(values[index])
    }
  }
}

///|
pub fn GeneralStatistics::reset(self : GeneralStatistics) -> Unit {
  self.samples_ = []
  self.sorted_ = true
}

///|
pub fn GeneralStatistics::reserve(
  _self : GeneralStatistics,
  _n : Int32,
) -> Unit {
  ()
}

///|
pub fn GeneralStatistics::sort(self : GeneralStatistics) -> Unit {
  if !self.sorted_ {
    self.samples_.sort_by(fn(a, b) {
      let by_value = a.0.compare(b.0)
      if by_value == 0 {
        a.1.compare(b.1)
      } else {
        by_value
      }
    })
    self.sorted_ = true
  }
}

///|
pub fn GeneralStatistics::expectation_value(
  self : GeneralStatistics,
  f : (Double) -> Double raise,
  in_range~ : (Double) -> Bool raise = fn(_) { true },
) -> (Double, Int32) raise {
  let mut numerator = 0.0
  let mut denominator = 0.0
  let mut count = 0
  for (value, weight) in self.samples_ {
    if in_range(value) {
      numerator = numerator + f(value) * weight
      denominator = denominator + weight
      count = count + 1
    }
  }
  if count == 0 {
    (@base.null(), 0)
  } else {
    (numerator / denominator, count)
  }
}

///|
pub fn GeneralStatistics::mean(self : GeneralStatistics) -> Double raise {
  @base.ql_require(self.samples() != 0, "empty sample set")
  self.expectation_value(fn(x) { x }).0
}

///|
pub fn GeneralStatistics::variance(self : GeneralStatistics) -> Double raise {
  let n = self.samples()
  @base.ql_require(n > 1, "sample number <=1, unsufficient")
  let average = self.mean()
  let second = self.expectation_value(fn(x) {
      let d = x - average
      d * d
    }).0
  second * n.to_double() / (n.to_double() - 1.0)
}

///|
pub fn GeneralStatistics::standard_deviation(
  self : GeneralStatistics,
) -> Double raise {
  self.variance().sqrt()
}

///|
pub fn GeneralStatistics::error_estimate(
  self : GeneralStatistics,
) -> Double raise {
  (self.variance() / self.samples().to_double()).sqrt()
}

///|
pub fn GeneralStatistics::skewness(self : GeneralStatistics) -> Double raise {
  let n = self.samples().to_double()
  @base.ql_require(n > 2.0, "sample number <=2, unsufficient")
  let average = self.mean()
  let moment = self.expectation_value(fn(x) {
      let d = x - average
      d * d * d
    }).0
  let sigma = self.standard_deviation()
  moment / (sigma * sigma * sigma) * (n / (n - 1.0)) * (n / (n - 2.0))
}

///|
pub fn GeneralStatistics::kurtosis(self : GeneralStatistics) -> Double raise {
  let n = self.samples().to_double()
  @base.ql_require(n > 3.0, "sample number <=3, unsufficient")
  let average = self.mean()
  let moment = self.expectation_value(fn(x) {
      let d = x - average
      let d2 = d * d
      d2 * d2
    }).0
  let variance = self.variance()
  let c1 = n / (n - 1.0) * (n / (n - 2.0)) * ((n + 1.0) / (n - 3.0))
  let c2 = 3.0 * ((n - 1.0) / (n - 2.0)) * ((n - 1.0) / (n - 3.0))
  c1 * (moment / (variance * variance)) - c2
}

///|
pub fn GeneralStatistics::min(
  self : GeneralStatistics,
) -> Double raise @base.QlError {
  @base.ql_require(self.samples() > 0, "empty sample set")
  let mut value = self.samples_[0].0
  for (x, _) in self.samples_ {
    if x < value {
      value = x
    }
  }
  value
}

///|
pub fn GeneralStatistics::max(
  self : GeneralStatistics,
) -> Double raise @base.QlError {
  @base.ql_require(self.samples() > 0, "empty sample set")
  let mut value = self.samples_[0].0
  for (x, _) in self.samples_ {
    if x > value {
      value = x
    }
  }
  value
}

///|
pub fn GeneralStatistics::percentile(
  self : GeneralStatistics,
  fraction : Double,
) -> Double raise @base.QlError {
  self.percentile_impl(fraction, false)
}

///|
pub fn GeneralStatistics::top_percentile(
  self : GeneralStatistics,
  fraction : Double,
) -> Double raise @base.QlError {
  self.percentile_impl(fraction, true)
}

///|
fn GeneralStatistics::percentile_impl(
  self : GeneralStatistics,
  fraction : Double,
  reverse : Bool,
) -> Double raise @base.QlError {
  @base.ql_require(
    fraction > 0.0 && fraction <= 1.0,
    "percentile must be in (0.0, 1.0]",
  )
  let total = self.weight_sum()
  @base.ql_require(total > 0.0, "empty sample set")
  self.sort()
  let last = self.samples_.length() - 1
  let target = fraction * total
  if reverse {
    let mut i = last
    let mut accumulated = self.samples_[i].1
    while accumulated < target && i > 0 {
      i = i - 1
      accumulated = accumulated + self.samples_[i].1
    }
    self.samples_[i].0
  } else {
    let mut i = 0
    let mut accumulated = self.samples_[i].1
    while accumulated < target && i < last {
      i = i + 1
      accumulated = accumulated + self.samples_[i].1
    }
    self.samples_[i].0
  }
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn add_sample(
  self,
  value,
  weight,
) {
  self.add(value, weight~)
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn samples(self) {
  self.samples()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn weight_sum(
  self,
) {
  self.weight_sum()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn mean(self) {
  self.mean()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn variance(self) {
  self.variance()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn standard_deviation(
  self,
) {
  self.standard_deviation()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn error_estimate(
  self,
) {
  self.error_estimate()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn skewness(self) {
  self.skewness()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn kurtosis(self) {
  self.kurtosis()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn min(self) raise @base.QlError {
  self.min()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn max(self) raise @base.QlError {
  self.max()
}

///|
pub impl ConvergenceStatisticsBase for GeneralStatistics with fn reset(self) {
  self.reset()
}
