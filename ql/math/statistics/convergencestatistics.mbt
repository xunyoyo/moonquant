// Ported from QuantLib v1.44 ql/math/statistics/convergencestatistics.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Gary Kennedy
// Copyright (C) 2006 StatPro Italia srl

///|
pub(all) struct DoublingConvergenceSteps {}

///|
pub fn DoublingConvergenceSteps::new() -> Self {
  DoublingConvergenceSteps::{ }
}

///|
pub fn DoublingConvergenceSteps::initial_samples(
  _self : DoublingConvergenceSteps,
) -> Int32 {
  1
}

///|
pub fn DoublingConvergenceSteps::next_samples(
  _self : DoublingConvergenceSteps,
  current : Int32,
) -> Int32 {
  2 * current + 1
}

///|
pub(open) trait ConvergenceSamplingRule {
  fn initial_samples(Self) -> Int32
  fn next_samples(Self, Int32) -> Int32
}

///|
pub impl ConvergenceSamplingRule for DoublingConvergenceSteps with fn initial_samples(
  _self,
) {
  1
}

///|
pub impl ConvergenceSamplingRule for DoublingConvergenceSteps with fn next_samples(
  _self,
  current,
) {
  2 * current + 1
}

///|
pub(open) trait ConvergenceStatisticsBase {
  fn add_sample(Self, Double, Double) -> Unit raise
  fn samples(Self) -> Int32
  fn weight_sum(Self) -> Double
  fn mean(Self) -> Double raise
  fn variance(Self) -> Double raise
  fn standard_deviation(Self) -> Double raise
  fn error_estimate(Self) -> Double raise
  fn skewness(Self) -> Double raise
  fn kurtosis(Self) -> Double raise
  fn min(Self) -> Double raise @base.QlError
  fn max(Self) -> Double raise @base.QlError
  fn reset(Self) -> Unit
}

///|
pub struct ConvergenceStatistics[T, U] {
  statistics_ : T
  mut table_ : Array[(Int32, Double)]
  mut next_sample_size_ : Int32
  rule_ : U
}

///|
pub fn[T : ConvergenceStatisticsBase, U : ConvergenceSamplingRule] ConvergenceStatistics::new(
  statistics : T,
  rule : U,
) -> ConvergenceStatistics[T, U] {
  statistics.reset()
  let result : ConvergenceStatistics[T, U] = {
    statistics_: statistics,
    table_: [],
    next_sample_size_: rule.initial_samples(),
    rule_: rule,
  }
  result
}

///|
pub fn[T : ConvergenceStatisticsBase] ConvergenceStatistics::with_doubling_steps(
  statistics : T,
) -> ConvergenceStatistics[T, DoublingConvergenceSteps] {
  ConvergenceStatistics::new(statistics, DoublingConvergenceSteps::new())
}

///|
pub fn[T : ConvergenceStatisticsBase, U : ConvergenceSamplingRule] ConvergenceStatistics::add(
  self : ConvergenceStatistics[T, U],
  value : Double,
  weight~ : Double = 1.0,
) -> Unit raise {
  self.statistics_.add_sample(value, weight)
  if self.statistics_.samples() == self.next_sample_size_ {
    self.table_.push((self.statistics_.samples(), self.statistics_.mean()))
    self.next_sample_size_ = self.rule_.next_samples(self.next_sample_size_)
  }
}

///|
pub fn[T : ConvergenceStatisticsBase, U : ConvergenceSamplingRule] ConvergenceStatistics::add_sequence(
  self : ConvergenceStatistics[T, U],
  values : ArrayView[Double],
  weights? : ArrayView[Double],
) -> Unit raise {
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
pub fn[T, U] ConvergenceStatistics::base_statistics(
  self : ConvergenceStatistics[T, U],
) -> T {
  self.statistics_
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::samples(
  self : ConvergenceStatistics[T, U],
) -> Int32 {
  self.statistics_.samples()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::weight_sum(
  self : ConvergenceStatistics[T, U],
) -> Double {
  self.statistics_.weight_sum()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::mean(
  self : ConvergenceStatistics[T, U],
) -> Double raise {
  self.statistics_.mean()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::variance(
  self : ConvergenceStatistics[T, U],
) -> Double raise {
  self.statistics_.variance()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::standard_deviation(
  self : ConvergenceStatistics[T, U],
) -> Double raise {
  self.statistics_.standard_deviation()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::error_estimate(
  self : ConvergenceStatistics[T, U],
) -> Double raise {
  self.statistics_.error_estimate()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::skewness(
  self : ConvergenceStatistics[T, U],
) -> Double raise {
  self.statistics_.skewness()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::kurtosis(
  self : ConvergenceStatistics[T, U],
) -> Double raise {
  self.statistics_.kurtosis()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::min(
  self : ConvergenceStatistics[T, U],
) -> Double raise @base.QlError {
  self.statistics_.min()
}

///|
pub fn[T : ConvergenceStatisticsBase, U] ConvergenceStatistics::max(
  self : ConvergenceStatistics[T, U],
) -> Double raise @base.QlError {
  self.statistics_.max()
}

///|
pub fn[T : ConvergenceStatisticsBase, U : ConvergenceSamplingRule] ConvergenceStatistics::reset(
  self : ConvergenceStatistics[T, U],
) -> Unit {
  self.statistics_.reset()
  self.table_ = []
  self.next_sample_size_ = self.rule_.initial_samples()
}

///|
pub fn[T, U] ConvergenceStatistics::convergence_table(
  self : ConvergenceStatistics[T, U],
) -> Array[(Int32, Double)] {
  self.table_.copy()
}

///|
pub fn[T, U : ConvergenceSamplingRule] ConvergenceStatistics::initial_samples(
  self : ConvergenceStatistics[T, U],
) -> Int32 {
  self.rule_.initial_samples()
}

///|
pub fn[T, U : ConvergenceSamplingRule] ConvergenceStatistics::next_samples(
  self : ConvergenceStatistics[T, U],
  current : Int32,
) -> Int32 {
  self.rule_.next_samples(current)
}
