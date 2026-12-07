// Ported from QuantLib v1.44 ql/math/statistics/riskstatistics.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
/// Empirical risk measures over the distribution provided by the base statistics.
pub struct GenericRiskStatistics[S] {
  statistics_ : S
}

///|
pub type RiskStatistics = GenericRiskStatistics[GaussianStatistics]

///|
/// Operations used by the empirical risk measures.
pub(open) trait RiskStatisticsBase {
  fn mean(Self) -> Double raise
  fn percentile(Self, Double) -> Double raise @base.QlError
  fn samples(Self) -> Int32
  fn expectation_value(Self, (Double) -> Double raise, (Double) -> Bool raise) -> (
    Double,
    Int32,
  ) raise
}

///|
pub impl RiskStatisticsBase for GeneralStatistics with fn mean(self) {
  self.mean()
}

///|
pub impl RiskStatisticsBase for GeneralStatistics with fn percentile(
  self,
  fraction,
) raise @base.QlError {
  self.percentile(fraction)
}

///|
pub impl RiskStatisticsBase for GeneralStatistics with fn samples(self) {
  self.samples()
}

///|
pub impl RiskStatisticsBase for GeneralStatistics with fn expectation_value(
  self,
  f,
  in_range,
) {
  self.expectation_value(f, in_range~)
}

///|
pub impl RiskStatisticsBase for GaussianStatistics with fn mean(self) {
  self.mean()
}

///|
pub impl RiskStatisticsBase for GaussianStatistics with fn percentile(
  self,
  fraction,
) raise @base.QlError {
  self.percentile(fraction)
}

///|
pub impl RiskStatisticsBase for GaussianStatistics with fn samples(self) {
  self.samples()
}

///|
pub impl RiskStatisticsBase for GaussianStatistics with fn expectation_value(
  self,
  f,
  in_range,
) {
  self.expectation_value(f, in_range~)
}

///|
/// Wrap an existing statistics instance. Base operations are available through
/// `base_statistics`.
pub fn[S] GenericRiskStatistics::with_statistics(statistics_ : S) -> Self[S] {
  { statistics_, }
}

///|
pub fn GenericRiskStatistics::new() -> Self[GaussianStatistics] {
  { statistics_: GenericGaussianStatistics::new(), }
}

///|
pub fn[S] GenericRiskStatistics::base_statistics(
  self : GenericRiskStatistics[S],
) -> S {
  self.statistics_
}

///|
pub impl[S : GaussianSampleAccumulator] GaussianSampleAccumulator for GenericGaussianStatistics[
  S,
] with fn add(self, value, weight) {
  self.add(value, weight~)
}

///|
pub impl[S : GaussianSampleAccumulator] GaussianSampleAccumulator for GenericGaussianStatistics[
  S,
] with fn add_sequence(self, values, weights) {
  self.add_sequence(values, weights?)
}

///|
pub fn[S : GaussianSampleAccumulator] GenericRiskStatistics::add(
  self : GenericRiskStatistics[S],
  value : Double,
  weight~ : Double = 1.0,
) -> Unit raise @base.QlError {
  GaussianSampleAccumulator::add(self.statistics_, value, weight)
}

///|
pub fn[S : GaussianSampleAccumulator] GenericRiskStatistics::add_sequence(
  self : GenericRiskStatistics[S],
  values : ArrayView[Double],
  weights? : ArrayView[Double],
) -> Unit raise @base.QlError {
  GaussianSampleAccumulator::add_sequence(self.statistics_, values, weights)
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::regret(
  self : GenericRiskStatistics[S],
  target : Double,
) -> Double raise {
  let (average, count) = RiskStatisticsBase::expectation_value(
    self.statistics_,
    fn(value) {
      let difference = value - target
      difference * difference
    },
    fn(value) { value < target },
  )
  @base.ql_require(count > 1, "samples under target <= 1, unsufficient")
  count.to_double() / (count.to_double() - 1.0) * average
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::semiVariance(
  self : GenericRiskStatistics[S],
) -> Double raise {
  self.regret(RiskStatisticsBase::mean(self.statistics_))
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::semiDeviation(
  self : GenericRiskStatistics[S],
) -> Double raise {
  self.semiVariance().sqrt()
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::downsideVariance(
  self : GenericRiskStatistics[S],
) -> Double raise {
  self.regret(0.0)
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::downsideDeviation(
  self : GenericRiskStatistics[S],
) -> Double raise {
  self.downsideVariance().sqrt()
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::potentialUpside(
  self : GenericRiskStatistics[S],
  centile : Double,
) -> Double raise {
  @base.ql_require(
    centile >= 0.9 && centile < 1.0,
    "percentile (\{centile}) out of range [0.9, 1.0)",
  )
  let result = RiskStatisticsBase::percentile(self.statistics_, centile)
  if result < 0.0 {
    0.0
  } else {
    result
  }
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::valueAtRisk(
  self : GenericRiskStatistics[S],
  centile : Double,
) -> Double raise {
  @base.ql_require(
    centile >= 0.9 && centile < 1.0,
    "percentile (\{centile}) out of range [0.9, 1.0)",
  )
  let result = RiskStatisticsBase::percentile(self.statistics_, 1.0 - centile)
  if result > 0.0 {
    -0.0
  } else {
    -result
  }
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::expectedShortfall(
  self : GenericRiskStatistics[S],
  centile : Double,
) -> Double raise {
  @base.ql_require(
    centile >= 0.9 && centile < 1.0,
    "percentile (\{centile}) out of range [0.9, 1.0)",
  )
  @base.ql_ensure(
    RiskStatisticsBase::samples(self.statistics_) != 0,
    "empty sample set",
  )
  let target = -self.valueAtRisk(centile)
  let (average, count) = RiskStatisticsBase::expectation_value(
    self.statistics_,
    fn(value) { value },
    fn(value) { value < target },
  )
  @base.ql_ensure(count != 0, "no data below the target")
  if average > 0.0 {
    -0.0
  } else {
    -average
  }
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::shortfall(
  self : GenericRiskStatistics[S],
  target : Double,
) -> Double raise {
  @base.ql_ensure(
    RiskStatisticsBase::samples(self.statistics_) != 0,
    "empty sample set",
  )
  RiskStatisticsBase::expectation_value(
    self.statistics_,
    fn(value) { if value < target { 1.0 } else { 0.0 } },
    fn(_) { true },
  ).0
}

///|
pub fn[S : RiskStatisticsBase] GenericRiskStatistics::averageShortfall(
  self : GenericRiskStatistics[S],
  target : Double,
) -> Double raise {
  let (average, count) = RiskStatisticsBase::expectation_value(
    self.statistics_,
    fn(value) { target - value },
    fn(value) { value < target },
  )
  @base.ql_ensure(count != 0, "no data below the target")
  average
}
