// Ported from QuantLib v1.44 ql/math/statistics/gaussianstatistics.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct StatsHolder {
  priv mean_ : Double
  priv standard_deviation_ : Double
}

///|
pub fn StatsHolder::new(mean_ : Double, standard_deviation_ : Double) -> Self {
  { mean_, standard_deviation_, }
}

///|
pub fn StatsHolder::mean(self : StatsHolder) -> Double {
  self.mean_
}

///|
pub fn StatsHolder::standard_deviation(self : StatsHolder) -> Double {
  self.standard_deviation_
}

///|
pub fn StatsHolder::standardDeviation(self : StatsHolder) -> Double {
  self.standard_deviation_
}

///|
pub(open) trait GaussianStatisticsBase {
  fn mean(Self) -> Double raise
  fn standard_deviation(Self) -> Double raise
}

///|
pub(open) trait GaussianSampleAccumulator {
  fn add(Self, Double, Double) -> Unit raise @base.QlError
  fn add_sequence(Self, ArrayView[Double], ArrayView[Double]?) -> Unit raise @base.QlError
}

///|
pub impl GaussianStatisticsBase for StatsHolder with fn mean(self) {
  self.mean()
}

///|
pub impl GaussianStatisticsBase for StatsHolder with fn standard_deviation(self) {
  self.standard_deviation()
}

///|
pub impl GaussianStatisticsBase for GeneralStatistics with fn mean(self) {
  self.mean()
}

///|
pub impl GaussianStatisticsBase for GeneralStatistics with fn standard_deviation(
  self,
) {
  self.standard_deviation()
}

///|
pub impl GaussianStatisticsBase for IncrementalStatistics with fn mean(self) {
  self.mean()
}

///|
pub impl GaussianStatisticsBase for IncrementalStatistics with fn standard_deviation(
  self,
) {
  self.standard_deviation()
}

///|
pub impl GaussianSampleAccumulator for GeneralStatistics with fn add(
  self,
  value,
  weight,
) {
  self.add(value, weight~)
}

///|
pub impl GaussianSampleAccumulator for GeneralStatistics with fn add_sequence(
  self,
  values,
  weights,
) {
  self.add_sequence(values, weights?)
}

///|
pub impl GaussianSampleAccumulator for IncrementalStatistics with fn add(
  self,
  value,
  weight,
) {
  self.add(value, weight~)
}

///|
pub impl GaussianSampleAccumulator for IncrementalStatistics with fn add_sequence(
  self,
  values,
  weights,
) {
  self.add_sequence(values, weights?)
}

///|
pub struct GenericGaussianStatistics[S] {
  statistics_ : S
}

///|
pub type GaussianStatistics = GenericGaussianStatistics[GeneralStatistics]

///|
pub fn GenericGaussianStatistics::new() -> Self[GeneralStatistics] {
  { statistics_: GeneralStatistics::new(), }
}

///|
pub fn[S] GenericGaussianStatistics::with_statistics(
  statistics_ : S,
) -> Self[S] {
  { statistics_, }
}

///|
pub fn[S] GenericGaussianStatistics::base_statistics(
  self : GenericGaussianStatistics[S],
) -> S {
  self.statistics_
}

///|
pub fn[S : GaussianSampleAccumulator] GenericGaussianStatistics::add(
  self : GenericGaussianStatistics[S],
  value : Double,
  weight~ : Double = 1.0,
) -> Unit raise @base.QlError {
  GaussianSampleAccumulator::add(self.statistics_, value, weight)
}

///|
pub fn[S : GaussianSampleAccumulator] GenericGaussianStatistics::add_sequence(
  self : GenericGaussianStatistics[S],
  values : ArrayView[Double],
  weights? : ArrayView[Double],
) -> Unit raise @base.QlError {
  GaussianSampleAccumulator::add_sequence(self.statistics_, values, weights)
}

///|
pub fn GenericGaussianStatistics::data(
  self : GenericGaussianStatistics[GeneralStatistics],
) -> Array[(Double, Double)] {
  self.statistics_.data()
}

///|
pub fn GenericGaussianStatistics::expectation_value(
  self : GenericGaussianStatistics[GeneralStatistics],
  f : (Double) -> Double raise,
  in_range~ : (Double) -> Bool raise = fn(_) { true },
) -> (Double, Int32) raise {
  self.statistics_.expectation_value(f, in_range~)
}

///|
pub fn GenericGaussianStatistics::reserve(
  self : GenericGaussianStatistics[GeneralStatistics],
  n : Int32,
) -> Unit {
  self.statistics_.reserve(n)
}

///|
pub fn GenericGaussianStatistics::sort(
  self : GenericGaussianStatistics[GeneralStatistics],
) -> Unit {
  self.statistics_.sort()
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::samples(
  self : GenericGaussianStatistics[S],
) -> Int32 {
  ConvergenceStatisticsBase::samples(self.statistics_)
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::weight_sum(
  self : GenericGaussianStatistics[S],
) -> Double {
  ConvergenceStatisticsBase::weight_sum(self.statistics_)
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::variance(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  ConvergenceStatisticsBase::variance(self.statistics_)
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::error_estimate(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  ConvergenceStatisticsBase::error_estimate(self.statistics_)
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::skewness(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  ConvergenceStatisticsBase::skewness(self.statistics_)
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::kurtosis(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  ConvergenceStatisticsBase::kurtosis(self.statistics_)
}

///|
pub fn GenericGaussianStatistics::percentile(
  self : GenericGaussianStatistics[GeneralStatistics],
  fraction : Double,
) -> Double raise @base.QlError {
  self.statistics_.percentile(fraction)
}

///|
pub fn GenericGaussianStatistics::top_percentile(
  self : GenericGaussianStatistics[GeneralStatistics],
  fraction : Double,
) -> Double raise @base.QlError {
  self.statistics_.top_percentile(fraction)
}

///|
pub fn GenericGaussianStatistics::downside_samples(
  self : GenericGaussianStatistics[IncrementalStatistics],
) -> Int32 {
  self.statistics_.downside_samples()
}

///|
pub fn GenericGaussianStatistics::downside_weight_sum(
  self : GenericGaussianStatistics[IncrementalStatistics],
) -> Double {
  self.statistics_.downside_weight_sum()
}

///|
pub fn GenericGaussianStatistics::downside_variance(
  self : GenericGaussianStatistics[IncrementalStatistics],
) -> Double raise @base.QlError {
  self.statistics_.downside_variance()
}

///|
pub fn GenericGaussianStatistics::downside_deviation(
  self : GenericGaussianStatistics[IncrementalStatistics],
) -> Double raise @base.QlError {
  self.statistics_.downside_deviation()
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::min(
  self : GenericGaussianStatistics[S],
) -> Double raise @base.QlError {
  ConvergenceStatisticsBase::min(self.statistics_)
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::max(
  self : GenericGaussianStatistics[S],
) -> Double raise @base.QlError {
  ConvergenceStatisticsBase::max(self.statistics_)
}

///|
pub fn[S : ConvergenceStatisticsBase] GenericGaussianStatistics::reset(
  self : GenericGaussianStatistics[S],
) -> Unit {
  ConvergenceStatisticsBase::reset(self.statistics_)
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::mean(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  GaussianStatisticsBase::mean(self.statistics_)
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::standard_deviation(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  GaussianStatisticsBase::standard_deviation(self.statistics_)
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::standardDeviation(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  self.standard_deviation()
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianRegret(
  self : GenericGaussianStatistics[S],
  target : Double,
) -> Double raise {
  let mean = self.mean()
  let std = self.standard_deviation()
  let variance = std * std
  let cumulative = @distributions.CumulativeNormalDistribution::new(
    average=mean,
    sigma=std,
  )
  let density = @distributions.NormalDistribution::new(average=mean, sigma=std)
  let first = variance + mean * mean - 2.0 * target * mean + target * target
  let alpha = cumulative.evaluate(target)
  let beta = variance * density.evaluate(target)
  (alpha * first - beta * (mean - target)) / alpha
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianDownsideVariance(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  self.gaussianRegret(0.0)
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianDownsideDeviation(
  self : GenericGaussianStatistics[S],
) -> Double raise {
  self.gaussianDownsideVariance().sqrt()
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianPercentile(
  self : GenericGaussianStatistics[S],
  percentile : Double,
) -> Double raise {
  @base.ql_require(percentile > 0.0, "percentile (\{percentile}) must be > 0.0")
  @base.ql_require(percentile < 1.0, "percentile (\{percentile}) must be < 1.0")
  @distributions.InverseCumulativeNormal::new(
    average=self.mean(),
    sigma=self.standard_deviation(),
  ).evaluate(percentile)
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianTopPercentile(
  self : GenericGaussianStatistics[S],
  percentile : Double,
) -> Double raise {
  self.gaussianPercentile(1.0 - percentile)
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianPotentialUpside(
  self : GenericGaussianStatistics[S],
  percentile : Double,
) -> Double raise {
  @base.ql_require(
    percentile >= 0.9 && percentile < 1.0,
    "percentile (\{percentile}) out of range [0.9, 1)",
  )
  let result = self.gaussianPercentile(percentile)
  if result < 0.0 {
    0.0
  } else {
    result
  }
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianValueAtRisk(
  self : GenericGaussianStatistics[S],
  percentile : Double,
) -> Double raise {
  @base.ql_require(
    percentile >= 0.9 && percentile < 1.0,
    "percentile (\{percentile}) out of range [0.9, 1)",
  )
  let result = self.gaussianPercentile(1.0 - percentile)
  if result > 0.0 {
    -0.0
  } else {
    -result
  }
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianExpectedShortfall(
  self : GenericGaussianStatistics[S],
  percentile : Double,
) -> Double raise {
  @base.ql_require(
    percentile >= 0.9 && percentile < 1.0,
    "percentile (\{percentile}) out of range [0.9, 1)",
  )
  let mean = self.mean()
  let std = self.standard_deviation()
  let quantile = @distributions.InverseCumulativeNormal::new(
    average=mean,
    sigma=std,
  ).evaluate(1.0 - percentile)
  let density = @distributions.NormalDistribution::new(average=mean, sigma=std)
  let result = mean -
    std * std * density.evaluate(quantile) / (1.0 - percentile)
  if result > 0.0 {
    -0.0
  } else {
    -result
  }
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianShortfall(
  self : GenericGaussianStatistics[S],
  target : Double,
) -> Double raise {
  @distributions.CumulativeNormalDistribution::new(
    average=self.mean(),
    sigma=self.standard_deviation(),
  ).evaluate(target)
}

///|
pub fn[S : GaussianStatisticsBase] GenericGaussianStatistics::gaussianAverageShortfall(
  self : GenericGaussianStatistics[S],
  target : Double,
) -> Double raise {
  let mean = self.mean()
  let std = self.standard_deviation()
  let cumulative = @distributions.CumulativeNormalDistribution::new(
    average=mean,
    sigma=std,
  )
  let density = @distributions.NormalDistribution::new(average=mean, sigma=std)
  target -
  mean +
  std * std * density.evaluate(target) / cumulative.evaluate(target)
}
