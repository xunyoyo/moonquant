// Ported from QuantLib v1.44 ql/math/statistics/sequencestatistics.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2005, 2006, 2007 Ferdinando Ametrano

///|
/// One-dimensional operations lifted over each component of a sequence sample.
pub(open) trait SequenceStatisticsBase: ConvergenceStatisticsBase {
  fn create() -> Self
  fn add(Self, Double, Double) -> Unit raise @base.QlError
  fn downside_deviation(Self) -> Double raise
  fn downside_variance(Self) -> Double raise
  fn gaussian_average_shortfall(Self, Double) -> Double raise
  fn gaussian_expected_shortfall(Self, Double) -> Double raise
  fn gaussian_percentile(Self, Double) -> Double raise
  fn gaussian_potential_upside(Self, Double) -> Double raise
  fn gaussian_shortfall(Self, Double) -> Double raise
  fn gaussian_value_at_risk(Self, Double) -> Double raise
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn create() {
  GeneralStatistics::new()
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn add(
  self,
  value,
  weight,
) {
  self.add(value, weight~)
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn downside_deviation(
  self,
) {
  GenericRiskStatistics::with_statistics(self).downsideDeviation()
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn downside_variance(
  self,
) {
  GenericRiskStatistics::with_statistics(self).downsideVariance()
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn gaussian_average_shortfall(
  self,
  x,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianAverageShortfall(x)
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn gaussian_expected_shortfall(
  self,
  p,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianExpectedShortfall(p)
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn gaussian_percentile(
  self,
  p,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianPercentile(p)
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn gaussian_potential_upside(
  self,
  p,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianPotentialUpside(p)
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn gaussian_shortfall(
  self,
  x,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianShortfall(x)
}

///|
pub impl SequenceStatisticsBase for GeneralStatistics with fn gaussian_value_at_risk(
  self,
  p,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianValueAtRisk(p)
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn create() {
  IncrementalStatistics::new()
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn add(
  self,
  value,
  weight,
) {
  self.add(value, weight~)
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn downside_deviation(
  self,
) {
  self.downside_deviation()
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn downside_variance(
  self,
) {
  self.downside_variance()
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn gaussian_average_shortfall(
  self,
  x,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianAverageShortfall(x)
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn gaussian_expected_shortfall(
  self,
  p,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianExpectedShortfall(p)
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn gaussian_percentile(
  self,
  p,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianPercentile(p)
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn gaussian_potential_upside(
  self,
  p,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianPotentialUpside(p)
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn gaussian_shortfall(
  self,
  x,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianShortfall(x)
}

///|
pub impl SequenceStatisticsBase for IncrementalStatistics with fn gaussian_value_at_risk(
  self,
  p,
) {
  GenericGaussianStatistics::with_statistics(self).gaussianValueAtRisk(p)
}

///|
pub impl SequenceStatisticsBase for Statistics with fn create() {
  GenericRiskStatistics::new()
}

///|
pub impl SequenceStatisticsBase for Statistics with fn add(self, value, weight) {
  self.add(value, weight~)
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn add_sample(
  self,
  value,
  weight,
) {
  self.add(value, weight~)
}

///|
pub impl SequenceStatisticsBase for Statistics with fn downside_deviation(self) {
  self.downsideDeviation()
}

///|
pub impl SequenceStatisticsBase for Statistics with fn downside_variance(self) {
  self.downsideVariance()
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn error_estimate(self) {
  ConvergenceStatisticsBase::error_estimate(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl SequenceStatisticsBase for Statistics with fn gaussian_average_shortfall(
  self,
  target,
) {
  GenericGaussianStatistics::gaussianAverageShortfall(
    self.base_statistics(),
    target,
  )
}

///|
pub impl SequenceStatisticsBase for Statistics with fn gaussian_expected_shortfall(
  self,
  p,
) {
  GenericGaussianStatistics::gaussianExpectedShortfall(
    self.base_statistics(),
    p,
  )
}

///|
pub impl SequenceStatisticsBase for Statistics with fn gaussian_percentile(
  self,
  p,
) {
  GenericGaussianStatistics::gaussianPercentile(self.base_statistics(), p)
}

///|
pub impl SequenceStatisticsBase for Statistics with fn gaussian_potential_upside(
  self,
  p,
) {
  GenericGaussianStatistics::gaussianPotentialUpside(self.base_statistics(), p)
}

///|
pub impl SequenceStatisticsBase for Statistics with fn gaussian_shortfall(
  self,
  target,
) {
  GenericGaussianStatistics::gaussianShortfall(self.base_statistics(), target)
}

///|
pub impl SequenceStatisticsBase for Statistics with fn gaussian_value_at_risk(
  self,
  p,
) {
  GenericGaussianStatistics::gaussianValueAtRisk(self.base_statistics(), p)
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn kurtosis(self) {
  ConvergenceStatisticsBase::kurtosis(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn max(self) {
  ConvergenceStatisticsBase::max(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn mean(self) {
  GaussianStatisticsBase::mean(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn min(self) {
  ConvergenceStatisticsBase::min(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn reset(self) {
  ConvergenceStatisticsBase::reset(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn samples(self) {
  ConvergenceStatisticsBase::samples(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn skewness(self) {
  ConvergenceStatisticsBase::skewness(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn standard_deviation(
  self,
) {
  GaussianStatisticsBase::standard_deviation(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn variance(self) {
  ConvergenceStatisticsBase::variance(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub impl ConvergenceStatisticsBase for Statistics with fn weight_sum(self) {
  ConvergenceStatisticsBase::weight_sum(
    GenericGaussianStatistics::base_statistics(self.base_statistics()),
  )
}

///|
pub(open) trait SequenceRiskStatisticsBase: SequenceStatisticsBase {
  fn average_shortfall(Self, Double) -> Double raise
  fn expected_shortfall(Self, Double) -> Double raise
  fn percentile(Self, Double) -> Double raise @base.QlError
  fn potential_upside(Self, Double) -> Double raise
  fn regret(Self, Double) -> Double raise
  fn semi_deviation(Self) -> Double raise
  fn semi_variance(Self) -> Double raise
  fn shortfall(Self, Double) -> Double raise
  fn value_at_risk(Self, Double) -> Double raise
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn average_shortfall(
  self,
  target,
) {
  GenericRiskStatistics::with_statistics(self).averageShortfall(target)
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn expected_shortfall(
  self,
  p,
) {
  GenericRiskStatistics::with_statistics(self).expectedShortfall(p)
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn percentile(
  self,
  p,
) {
  self.percentile(p)
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn potential_upside(
  self,
  p,
) {
  GenericRiskStatistics::with_statistics(self).potentialUpside(p)
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn regret(
  self,
  target,
) {
  GenericRiskStatistics::with_statistics(self).regret(target)
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn semi_deviation(
  self,
) {
  GenericRiskStatistics::with_statistics(self).semiDeviation()
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn semi_variance(
  self,
) {
  GenericRiskStatistics::with_statistics(self).semiVariance()
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn shortfall(
  self,
  target,
) {
  GenericRiskStatistics::with_statistics(self).shortfall(target)
}

///|
pub impl SequenceRiskStatisticsBase for GeneralStatistics with fn value_at_risk(
  self,
  p,
) {
  GenericRiskStatistics::with_statistics(self).valueAtRisk(p)
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn average_shortfall(
  self,
  target,
) {
  self.averageShortfall(target)
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn expected_shortfall(
  self,
  p,
) {
  self.expectedShortfall(p)
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn percentile(self, p) {
  self.base_statistics().base_statistics().percentile(p)
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn potential_upside(
  self,
  p,
) {
  self.potentialUpside(p)
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn regret(self, target) {
  self.regret(target)
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn semi_deviation(self) {
  self.semiDeviation()
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn semi_variance(self) {
  self.semiVariance()
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn shortfall(
  self,
  target,
) {
  self.shortfall(target)
}

///|
pub impl SequenceRiskStatisticsBase for Statistics with fn value_at_risk(
  self,
  p,
) {
  self.valueAtRisk(p)
}

///|
pub struct GenericSequenceStatistics[S] {
  mut dimension_ : Int32
  mut stats_ : Array[S]
  mut results_ : Array[Double]
  mut quadratic_sum_ : @linear_algebra.Matrix
}

///|
pub type SequenceStatistics = GenericSequenceStatistics[Statistics]

///|
pub type SequenceStatisticsInc = GenericSequenceStatistics[
  IncrementalStatistics,
]

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::new(
  dimension~ : Int32 = 0,
) -> Self[S] raise @base.QlError {
  let result = {
    dimension_: 0,
    stats_: [],
    results_: [],
    quadratic_sum_: @linear_algebra.Matrix::new(0, 0),
  }
  result.reset(dimension~)
  result
}

///|
pub fn[S] GenericSequenceStatistics::size(
  self : GenericSequenceStatistics[S],
) -> Int32 {
  self.dimension_
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::samples(
  self : GenericSequenceStatistics[S],
) -> Int32 {
  if self.stats_.is_empty() {
    0
  } else {
    ConvergenceStatisticsBase::samples(self.stats_[0])
  }
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::weightSum(
  self : GenericSequenceStatistics[S],
) -> Double {
  if self.stats_.is_empty() {
    0.0
  } else {
    ConvergenceStatisticsBase::weight_sum(self.stats_[0])
  }
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::add(
  self : GenericSequenceStatistics[S],
  sample : ArrayView[Double],
  weight~ : Double = 1.0,
) -> Unit raise @base.QlError {
  if self.dimension_ == 0 {
    @base.ql_require(sample.length() > 0, "sample error: end<=begin")
    self.reset(dimension=sample.length())
  }
  @base.ql_require(
    sample.length() == self.dimension_,
    "sample size mismatch: \{self.dimension_} required, \{sample.length()} provided",
  )
  for i in 0..<self.dimension_ {
    for j in 0..<self.dimension_ {
      self.quadratic_sum_[(i, j)] += weight * (sample[j] * sample[i])
    }
  }
  for i in 0..<self.dimension_ {
    SequenceStatisticsBase::add(self.stats_[i], sample[i], weight)
  }
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::add_from_iter(
  self : GenericSequenceStatistics[S],
  sample : Iter[Double],
  weight~ : Double = 1.0,
) -> Unit raise @base.QlError {
  self.add(sample.collect(), weight~)
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::reset(
  self : GenericSequenceStatistics[S],
  dimension~ : Int32 = 0,
) -> Unit raise @base.QlError {
  if dimension > 0 {
    if dimension == self.dimension_ {
      for i in 0..<dimension {
        ConvergenceStatisticsBase::reset(self.stats_[i])
      }
    } else {
      self.dimension_ = dimension
      self.stats_ = Array::makei(dimension, _ => {
        SequenceStatisticsBase::create()
      })
      self.results_ = Array::make(dimension, 0.0)
    }
    self.quadratic_sum_ = @linear_algebra.Matrix::new(dimension, dimension)
  } else {
    self.dimension_ = dimension
  }
}

///|
fn[S] GenericSequenceStatistics::lift(
  self : GenericSequenceStatistics[S],
  operation : (S) -> Double raise,
) -> Array[Double] raise {
  for i in 0..<self.dimension_ {
    self.results_[i] = operation(self.stats_[i])
  }
  self.results_.copy()
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::mean(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(ConvergenceStatisticsBase::mean)
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::variance(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(ConvergenceStatisticsBase::variance)
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::standardDeviation(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(ConvergenceStatisticsBase::standard_deviation)
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::downsideVariance(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceStatisticsBase::downside_variance(s) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::downsideDeviation(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceStatisticsBase::downside_deviation(s) })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::semiVariance(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceRiskStatisticsBase::semi_variance(s) })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::semiDeviation(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceRiskStatisticsBase::semi_deviation(s) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::errorEstimate(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(ConvergenceStatisticsBase::error_estimate)
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::skewness(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(ConvergenceStatisticsBase::skewness)
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::kurtosis(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(ConvergenceStatisticsBase::kurtosis)
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::min(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(fn(s) raise { ConvergenceStatisticsBase::min(s) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::max(
  self : GenericSequenceStatistics[S],
) -> Array[Double] raise {
  self.lift(fn(s) raise { ConvergenceStatisticsBase::max(s) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::gaussianPercentile(
  self : GenericSequenceStatistics[S],
  p : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceStatisticsBase::gaussian_percentile(s, p) })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::percentile(
  self : GenericSequenceStatistics[S],
  p : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceRiskStatisticsBase::percentile(s, p) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::gaussianPotentialUpside(
  self : GenericSequenceStatistics[S],
  p : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise {
    SequenceStatisticsBase::gaussian_potential_upside(s, p)
  })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::potentialUpside(
  self : GenericSequenceStatistics[S],
  p : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceRiskStatisticsBase::potential_upside(s, p) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::gaussianValueAtRisk(
  self : GenericSequenceStatistics[S],
  p : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceStatisticsBase::gaussian_value_at_risk(s, p) })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::valueAtRisk(
  self : GenericSequenceStatistics[S],
  p : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceRiskStatisticsBase::value_at_risk(s, p) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::gaussianExpectedShortfall(
  self : GenericSequenceStatistics[S],
  p : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise {
    SequenceStatisticsBase::gaussian_expected_shortfall(s, p)
  })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::expectedShortfall(
  self : GenericSequenceStatistics[S],
  p : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceRiskStatisticsBase::expected_shortfall(s, p) })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::regret(
  self : GenericSequenceStatistics[S],
  target : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceRiskStatisticsBase::regret(s, target) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::gaussianShortfall(
  self : GenericSequenceStatistics[S],
  target : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise {
    SequenceStatisticsBase::gaussian_shortfall(s, target)
  })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::shortfall(
  self : GenericSequenceStatistics[S],
  target : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise { SequenceRiskStatisticsBase::shortfall(s, target) })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::gaussianAverageShortfall(
  self : GenericSequenceStatistics[S],
  target : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise {
    SequenceStatisticsBase::gaussian_average_shortfall(s, target)
  })
}

///|
pub fn[S : SequenceRiskStatisticsBase] GenericSequenceStatistics::averageShortfall(
  self : GenericSequenceStatistics[S],
  target : Double,
) -> Array[Double] raise {
  self.lift(fn(s) raise {
    SequenceRiskStatisticsBase::average_shortfall(s, target)
  })
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::covariance(
  self : GenericSequenceStatistics[S],
) -> @linear_algebra.Matrix raise {
  let sample_weight = self.weightSum()
  @base.ql_require(sample_weight > 0.0, "sampleWeight=0, unsufficient")
  let sample_number = self.samples().to_double()
  @base.ql_require(sample_number > 1.0, "sample number <=1, unsufficient")
  let means = self.mean()
  let result = self.quadratic_sum_.scalar_mul(1.0 / sample_weight)
  for i in 0..<result.size1() {
    for j in 0..<result.size2() {
      result[(i, j)] = result[(i, j)] - means[i] * means[j]
    }
  }
  result.mul_scalar_assign(sample_number / (sample_number - 1.0))
  result
}

///|
pub fn[S : SequenceStatisticsBase] GenericSequenceStatistics::correlation(
  self : GenericSequenceStatistics[S],
) -> @linear_algebra.Matrix raise {
  let result = self.covariance()
  let variances = result.diagonal()
  for i in 0..<self.dimension_ {
    for j in 0..<self.dimension_ {
      if variances[i] == 0.0 && variances[j] == 0.0 {
        result[(i, j)] = 1.0
      } else if variances[i] == 0.0 || variances[j] == 0.0 {
        result[(i, j)] = 0.0
      } else {
        result[(i, j)] *= 1.0 / (variances[i] * variances[j]).sqrt()
      }
    }
  }
  result
}
