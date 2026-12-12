// Ported from QuantLib v1.44 ql/math/statistics/incrementalstatistics.hpp.
// Ported from QuantLib v1.44 ql/math/statistics/incrementalstatistics.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2015 Peter Caspers

///|
pub struct IncrementalStatistics {
  mut samples_ : Int32
  mut weight_sum_ : Double
  mut mean_ : Double
  mut central_moment_2_ : Double
  mut central_moment_3_ : Double
  mut central_moment_4_ : Double
  priv mut weighted_sum_ : Double
  priv mut weighted_sum_2_ : Double
  priv mut weighted_sum_3_ : Double
  priv mut weighted_sum_4_ : Double
  priv mut weighted_variance_ : Double
  mut min_ : Double
  mut max_ : Double
  mut downside_samples_ : Int32
  mut downside_weight_sum_ : Double
  mut downside_weighted_sum_2_ : Double
}

///|
pub fn IncrementalStatistics::new() -> Self {
  {
    samples_: 0,
    weight_sum_: 0.0,
    mean_: 0.0,
    central_moment_2_: 0.0,
    central_moment_3_: 0.0,
    central_moment_4_: 0.0,
    weighted_sum_: 0.0,
    weighted_sum_2_: 0.0,
    weighted_sum_3_: 0.0,
    weighted_sum_4_: 0.0,
    weighted_variance_: 0.0,
    min_: 0.0,
    max_: 0.0,
    downside_samples_: 0,
    downside_weight_sum_: 0.0,
    downside_weighted_sum_2_: 0.0,
  }
}

///|
pub fn IncrementalStatistics::samples(self : IncrementalStatistics) -> Int32 {
  self.samples_
}

///|
pub fn IncrementalStatistics::weight_sum(
  self : IncrementalStatistics,
) -> Double {
  self.weight_sum_
}

///|
pub fn IncrementalStatistics::downside_samples(
  self : IncrementalStatistics,
) -> Int32 {
  self.downside_samples_
}

///|
pub fn IncrementalStatistics::downside_weight_sum(
  self : IncrementalStatistics,
) -> Double {
  self.downside_weight_sum_
}

///|
pub fn IncrementalStatistics::add(
  self : IncrementalStatistics,
  value : Double,
  weight~ : Double = 1.0,
) -> Unit raise @base.QlError {
  @base.ql_require(weight >= 0.0, "negative weight not allowed")
  let x2 = value * value
  if self.samples_ == 0 {
    self.min_ = value
    self.max_ = value
  }
  if value < self.min_ {
    self.min_ = value
  }
  if value > self.max_ {
    self.max_ = value
  }
  let total = self.weight_sum_ + weight
  if weight > 0.0 {
    self.weighted_sum_ += weight * value
    self.weighted_sum_2_ += weight * x2
    self.weighted_sum_3_ += weight * (x2 * value)
    self.weighted_sum_4_ += weight * (x2 * x2)
    let mean = self.weighted_sum_ / total
    let mean2 = mean * mean
    let moment2 = self.weighted_sum_2_ / total
    let moment3 = self.weighted_sum_3_ / total
    let moment4 = self.weighted_sum_4_ / total
    self.mean_ = mean
    self.central_moment_3_ = (
        moment3 - 3.0 * moment2 * mean + 2.0 * mean2 * mean
      ) *
      total
    self.central_moment_4_ = (
        moment4 -
        4.0 * moment3 * mean +
        6.0 * moment2 * mean2 -
        3.0 * mean2 * mean2
      ) *
      total
  }
  if self.samples_ > 0 {
    // Boost's immediate weighted variance starts at the second sample,
    // including zero-weight samples. A zero preceding weight yields NaN.
    let previous_weight = total - weight
    let delta = value - self.weighted_sum_ / total
    self.weighted_variance_ = self.weighted_variance_ * previous_weight / total +
      delta * delta * weight / previous_weight
    self.central_moment_2_ = self.weighted_variance_ * total
  }
  self.samples_ = self.samples_ + 1
  self.weight_sum_ = total
  if value < 0.0 {
    self.downside_samples_ = self.downside_samples_ + 1
    self.downside_weight_sum_ = self.downside_weight_sum_ + weight
    self.downside_weighted_sum_2_ = self.downside_weighted_sum_2_ + x2 * weight
  }
}

///|
pub fn IncrementalStatistics::add_sequence(
  self : IncrementalStatistics,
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
pub fn IncrementalStatistics::reset(self : IncrementalStatistics) -> Unit {
  self.samples_ = 0
  self.weight_sum_ = 0.0
  self.mean_ = 0.0
  self.central_moment_2_ = 0.0
  self.central_moment_3_ = 0.0
  self.central_moment_4_ = 0.0
  self.weighted_sum_ = 0.0
  self.weighted_sum_2_ = 0.0
  self.weighted_sum_3_ = 0.0
  self.weighted_sum_4_ = 0.0
  self.weighted_variance_ = 0.0
  self.min_ = 0.0
  self.max_ = 0.0
  self.downside_samples_ = 0
  self.downside_weight_sum_ = 0.0
  self.downside_weighted_sum_2_ = 0.0
}

///|
pub fn IncrementalStatistics::mean(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  @base.ql_require(self.weight_sum() > 0.0, "sampleWeight_= 0, unsufficient")
  self.mean_
}

///|
fn IncrementalStatistics::weighted_moment(
  self : IncrementalStatistics,
  order : Int32,
  negative_only : Bool,
) -> Double raise @base.QlError {
  let total = if negative_only {
    self.downside_weight_sum_
  } else {
    self.weight_sum_
  }
  @base.ql_require(total > 0.0, "sampleWeight_= 0, unsufficient")
  if negative_only {
    self.downside_weighted_sum_2_ / total
  } else {
    match order {
      // Boost computes skewness and kurtosis from weighted raw moments.
      2 => self.weighted_sum_2_ / total - self.mean_ * self.mean_
      3 => self.central_moment_3_ / total
      4 => self.central_moment_4_ / total
      _ => 0.0
    }
  }
}

///|
pub fn IncrementalStatistics::variance(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  let n = self.samples()
  @base.ql_require(self.weight_sum() > 0.0, "sampleWeight_= 0, unsufficient")
  @base.ql_require(n > 1, "sample number <= 1, unsufficient")
  n.to_double() / (n.to_double() - 1.0) * self.weighted_variance_
}

///|
pub fn IncrementalStatistics::standard_deviation(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  self.variance().sqrt()
}

///|
pub fn IncrementalStatistics::error_estimate(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  (self.variance() / self.samples().to_double()).sqrt()
}

///|
pub fn IncrementalStatistics::skewness(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  let n = self.samples().to_double()
  @base.ql_require(n > 2.0, "sample number <= 2, unsufficient")
  let m2 = self.weighted_moment(2, false)
  let m3 = self.weighted_moment(3, false)
  let r1 = n / (n - 2.0)
  let r2 = (n - 1.0) / (n - 2.0)
  m3 / (m2 * m2.sqrt()) * (r1 * r2).sqrt()
}

///|
pub fn IncrementalStatistics::kurtosis(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  let n = self.samples().to_double()
  @base.ql_require(n > 3.0, "sample number <= 3, unsufficient")
  let excess = self.weighted_moment(4, false) /
    @core_math.pow(self.weighted_moment(2, false), 2) -
    3.0
  let r1 = (n - 1.0) / (n - 2.0)
  let r2 = (n + 1.0) / (n - 3.0)
  let r3 = (n - 1.0) / (n - 3.0)
  ((3.0 + excess) * r2 - 3.0 * r3) * r1
}

///|
pub fn IncrementalStatistics::min(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  @base.ql_require(self.samples() > 0, "empty sample set")
  self.min_
}

///|
pub fn IncrementalStatistics::max(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  @base.ql_require(self.samples() > 0, "empty sample set")
  self.max_
}

///|
pub fn IncrementalStatistics::downside_variance(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  let n = self.downside_samples()
  @base.ql_require(
    self.downside_weight_sum() > 0.0,
    "sampleWeight_= 0, unsufficient",
  )
  @base.ql_require(n > 1, "sample number <= 1, unsufficient")
  self.weighted_moment(2, true) * n.to_double() / (n.to_double() - 1.0)
}

///|
pub fn IncrementalStatistics::downside_deviation(
  self : IncrementalStatistics,
) -> Double raise @base.QlError {
  self.downside_variance().sqrt()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn add_sample(
  self,
  value,
  weight,
) {
  self.add(value, weight~)
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn samples(
  self,
) {
  self.samples()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn weight_sum(
  self,
) {
  self.weight_sum()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn mean(self) {
  self.mean()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn variance(
  self,
) {
  self.variance()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn standard_deviation(
  self,
) {
  self.standard_deviation()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn error_estimate(
  self,
) {
  self.error_estimate()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn skewness(
  self,
) {
  self.skewness()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn kurtosis(
  self,
) {
  self.kurtosis()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn min(self) raise @base.QlError {
  self.min()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn max(self) raise @base.QlError {
  self.max()
}

///|
pub impl ConvergenceStatisticsBase for IncrementalStatistics with fn reset(self) {
  self.reset()
}
