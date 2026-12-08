// Ported from QuantLib v1.44 ql/math/statistics/discrepancystatistics.hpp.
// Ported from QuantLib v1.44 ql/math/statistics/discrepancystatistics.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
pub struct DiscrepancyStatistics {
  priv statistics_ : SequenceStatistics
  priv mut samples_ : Array[Array[Double]]
  priv mut adiscr_ : Double
  priv mut bdiscr_ : Double
  priv mut cdiscr_ : Double
  priv mut ddiscr_ : Double
}

///|
pub fn DiscrepancyStatistics::new(
  dimension : Int32,
) -> DiscrepancyStatistics raise @base.QlError {
  let result = {
    statistics_: GenericSequenceStatistics::new(dimension~),
    samples_: [],
    adiscr_: 0.0,
    bdiscr_: 0.0,
    cdiscr_: 0.0,
    ddiscr_: 0.0,
  }
  result.reset(dimension~)
  result
}

///|
pub fn DiscrepancyStatistics::add(
  self : DiscrepancyStatistics,
  sample : ArrayView[Double],
  weight~ : Double = 1.0,
) -> Unit raise @base.QlError {
  self.statistics_.add(sample, weight~)
  let dimension = self.statistics_.size()
  let values = sample.to_owned()
  let mut c_term = 1.0
  for k in 0..<dimension {
    let value = values[k]
    c_term = c_term * (1.0 - value * value)
  }
  self.cdiscr_ = self.cdiscr_ + c_term

  let previous_samples = self.samples_.length()
  for m in 0..<previous_samples {
    let mut forward_term = 1.0
    let mut reverse_term = 1.0
    for k in 0..<dimension {
      let old_value = self.samples_[m][k]
      let new_value = values[k]
      let larger_value = if old_value < new_value {
        new_value
      } else {
        old_value
      }
      forward_term = forward_term * (1.0 - larger_value)
      reverse_term = reverse_term * (1.0 - larger_value)
    }
    self.adiscr_ = self.adiscr_ + forward_term
    self.adiscr_ = self.adiscr_ + reverse_term
  }

  let mut diagonal_term = 1.0
  for k in 0..<dimension {
    diagonal_term = diagonal_term * (1.0 - values[k])
  }
  self.adiscr_ = self.adiscr_ + diagonal_term
  self.samples_.push(values)
}

///|
pub fn DiscrepancyStatistics::add_from_iter(
  self : DiscrepancyStatistics,
  sample : Iter[Double],
  weight~ : Double = 1.0,
) -> Unit raise @base.QlError {
  self.add(sample.collect(), weight~)
}

///|
pub fn DiscrepancyStatistics::discrepancy(
  self : DiscrepancyStatistics,
) -> Double {
  let sample_count = self.samples_.length().to_double()
  (self.adiscr_ / (sample_count * sample_count) -
  self.bdiscr_ / sample_count * self.cdiscr_ +
  self.ddiscr_).sqrt()
}

///|
pub fn DiscrepancyStatistics::reset(
  self : DiscrepancyStatistics,
  dimension~ : Int32 = 0,
) -> Unit raise @base.QlError {
  let actual_dimension = if dimension == 0 {
    self.statistics_.size()
  } else {
    dimension
  }
  @base.ql_require(actual_dimension != 1, "dimension==1 not allowed")
  self.statistics_.reset(dimension=actual_dimension)
  self.samples_ = []
  self.adiscr_ = 0.0
  let mut two_power = 1.0
  for _ in 1..<actual_dimension {
    two_power = two_power * 2.0
  }
  self.bdiscr_ = if actual_dimension == 0 { 2.0 } else { 1.0 / two_power }
  self.cdiscr_ = 0.0
  let mut three_power = 1.0
  for _ in 0..<actual_dimension {
    three_power = three_power * 3.0
  }
  self.ddiscr_ = 1.0 / three_power
}

///|
pub fn DiscrepancyStatistics::size(self : DiscrepancyStatistics) -> Int32 {
  self.statistics_.size()
}

///|
pub fn DiscrepancyStatistics::samples(self : DiscrepancyStatistics) -> Int32 {
  self.statistics_.samples()
}

///|
pub fn DiscrepancyStatistics::mean(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.mean()
}

///|
pub fn DiscrepancyStatistics::add_sequence(
  self : DiscrepancyStatistics,
  samples : ArrayView[Array[Double]],
  weights? : ArrayView[Double],
) -> Unit raise @base.QlError {
  match weights {
    Some(weights) =>
      @base.ql_require(
        weights.length() == samples.length(),
        "samples and weights must have the same length",
      )
    None => ()
  }
  for index in 0..<samples.length() {
    match weights {
      Some(weights) => self.add(samples[index], weight=weights[index])
      None => self.add(samples[index])
    }
  }
}

///|
pub fn DiscrepancyStatistics::weightSum(self : DiscrepancyStatistics) -> Double {
  self.statistics_.weightSum()
}

///|
pub fn DiscrepancyStatistics::weight_sum(
  self : DiscrepancyStatistics,
) -> Double {
  self.statistics_.weightSum()
}

///|
pub fn DiscrepancyStatistics::variance(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.variance()
}

///|
pub fn DiscrepancyStatistics::standardDeviation(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.standardDeviation()
}

///|
pub fn DiscrepancyStatistics::downsideVariance(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.downsideVariance()
}

///|
pub fn DiscrepancyStatistics::downsideDeviation(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.downsideDeviation()
}

///|
pub fn DiscrepancyStatistics::semiVariance(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.semiVariance()
}

///|
pub fn DiscrepancyStatistics::semiDeviation(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.semiDeviation()
}

///|
pub fn DiscrepancyStatistics::errorEstimate(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.errorEstimate()
}

///|
pub fn DiscrepancyStatistics::error_estimate(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.errorEstimate()
}

///|
pub fn DiscrepancyStatistics::skewness(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.skewness()
}

///|
pub fn DiscrepancyStatistics::kurtosis(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.kurtosis()
}

///|
pub fn DiscrepancyStatistics::min(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.min()
}

///|
pub fn DiscrepancyStatistics::max(
  self : DiscrepancyStatistics,
) -> Array[Double] raise {
  self.statistics_.max()
}

///|
pub fn DiscrepancyStatistics::gaussianPercentile(
  self : DiscrepancyStatistics,
  p : Double,
) -> Array[Double] raise {
  self.statistics_.gaussianPercentile(p)
}

///|
pub fn DiscrepancyStatistics::percentile(
  self : DiscrepancyStatistics,
  p : Double,
) -> Array[Double] raise {
  self.statistics_.percentile(p)
}

///|
pub fn DiscrepancyStatistics::gaussianPotentialUpside(
  self : DiscrepancyStatistics,
  p : Double,
) -> Array[Double] raise {
  self.statistics_.gaussianPotentialUpside(p)
}

///|
pub fn DiscrepancyStatistics::potentialUpside(
  self : DiscrepancyStatistics,
  p : Double,
) -> Array[Double] raise {
  self.statistics_.potentialUpside(p)
}

///|
pub fn DiscrepancyStatistics::gaussianValueAtRisk(
  self : DiscrepancyStatistics,
  p : Double,
) -> Array[Double] raise {
  self.statistics_.gaussianValueAtRisk(p)
}

///|
pub fn DiscrepancyStatistics::valueAtRisk(
  self : DiscrepancyStatistics,
  p : Double,
) -> Array[Double] raise {
  self.statistics_.valueAtRisk(p)
}

///|
pub fn DiscrepancyStatistics::gaussianExpectedShortfall(
  self : DiscrepancyStatistics,
  p : Double,
) -> Array[Double] raise {
  self.statistics_.gaussianExpectedShortfall(p)
}

///|
pub fn DiscrepancyStatistics::expectedShortfall(
  self : DiscrepancyStatistics,
  p : Double,
) -> Array[Double] raise {
  self.statistics_.expectedShortfall(p)
}

///|
pub fn DiscrepancyStatistics::regret(
  self : DiscrepancyStatistics,
  target : Double,
) -> Array[Double] raise {
  self.statistics_.regret(target)
}

///|
pub fn DiscrepancyStatistics::gaussianShortfall(
  self : DiscrepancyStatistics,
  target : Double,
) -> Array[Double] raise {
  self.statistics_.gaussianShortfall(target)
}

///|
pub fn DiscrepancyStatistics::shortfall(
  self : DiscrepancyStatistics,
  target : Double,
) -> Array[Double] raise {
  self.statistics_.shortfall(target)
}

///|
pub fn DiscrepancyStatistics::gaussianAverageShortfall(
  self : DiscrepancyStatistics,
  target : Double,
) -> Array[Double] raise {
  self.statistics_.gaussianAverageShortfall(target)
}

///|
pub fn DiscrepancyStatistics::averageShortfall(
  self : DiscrepancyStatistics,
  target : Double,
) -> Array[Double] raise {
  self.statistics_.averageShortfall(target)
}

///|
pub fn DiscrepancyStatistics::covariance(
  self : DiscrepancyStatistics,
) -> @linear_algebra.Matrix raise {
  self.statistics_.covariance()
}

///|
pub fn DiscrepancyStatistics::correlation(
  self : DiscrepancyStatistics,
) -> @linear_algebra.Matrix raise {
  self.statistics_.correlation()
}
