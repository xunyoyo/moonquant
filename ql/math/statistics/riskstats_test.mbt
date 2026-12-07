// Ported from QuantLib v1.44 test-suite/riskstats.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2003 RiskMap srl

///|
fn check_risk_values(
  values : ArrayView[Double],
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  for actual in values {
    @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
  }
}

///|
fn risk_tolerance(expected : Double, fraction : Double) -> Double {
  if expected == 0.0 {
    fraction
  } else {
    expected.abs() * fraction
  }
}

///|
// The first Sobol coordinate reverses the Gray-coded index across the binary
// point. QuantLib starts at index 1, so the first value is 0.5.
fn risk_sobol_point(index : Int32) -> Double {
  let mut gray = index ^ (index >> 1)
  let mut direction = 0.5
  let mut point = 0.0
  while gray != 0 {
    if (gray & 1) != 0 {
      point += direction
    }
    gray = gray >> 1
    direction *= 0.5
  }
  point
}

///|
test "riskstats.cpp::testResults" {
  let igs = @statistics.GenericGaussianStatistics::with_statistics(
    @statistics.IncrementalStatistics::new(),
  )
  let risk = @statistics.RiskStatistics::new()
  let gaussian = risk.base_statistics()
  let count = (1 << 16) - 1
  let uniforms = Array::makei(count, i => risk_sobol_point(i + 1))
  let data = Array::make(count, 0.0)
  let weights = Array::make(count, 1.0)
  for average in [-100.0, -1.0, 0.0, 1.0, 100.0] {
    for sigma in [0.1, 1.0, 100.0] {
      let normal = @distributions.NormalDistribution::new(average~, sigma~)
      let cumulative = @distributions.CumulativeNormalDistribution::new(
        average~,
        sigma~,
      )
      let inverse = @distributions.InverseCumulativeNormal::new(
        average~,
        sigma~,
      )
      let mut minimum = @base.QL_MAX_REAL
      let mut maximum = @base.QL_MIN_REAL
      for i in 0..<count {
        let x = inverse.evaluate(uniforms[i])
        data[i] = x
        minimum = minimum.min(x)
        maximum = maximum.max(x)
      }
      igs.add_sequence(data, weights~)
      risk.add_sequence(data, weights~)
      assert_eq(igs.samples(), count)
      assert_eq(gaussian.samples(), count)
      check_risk_values(
        [igs.weight_sum(), gaussian.weight_sum()],
        count.to_double(),
        1.0e-10,
      )
      check_risk_values([igs.min(), gaussian.min()], minimum, 1.0e-12)
      check_risk_values([igs.max(), gaussian.max()], maximum, 1.0e-12)
      check_risk_values(
        [igs.mean(), gaussian.mean()],
        average,
        risk_tolerance(average, 1.0e-13),
      )
      let variance = sigma * sigma
      check_risk_values(
        [igs.variance(), gaussian.variance()],
        variance,
        variance * 1.0e-1,
      )
      check_risk_values(
        [igs.standardDeviation(), gaussian.standardDeviation()],
        sigma,
        sigma * 1.0e-1,
      )
      check_risk_values([igs.skewness(), gaussian.skewness()], 0.0, 1.0e-4)
      check_risk_values([igs.kurtosis(), gaussian.kurtosis()], 0.0, 1.0e-1)
      check_risk_values(
        [
          igs.gaussianPercentile(0.5),
          gaussian.gaussianPercentile(0.5),
          gaussian.percentile(0.5),
        ],
        average,
        risk_tolerance(average, 1.0e-3),
      )

      let upper = average + 2.0 * sigma
      let lower = average - 2.0 * sigma
      let p = cumulative.evaluate(upper)
      let upside = upper.max(0.0)
      check_risk_values(
        [
          igs.gaussianPotentialUpside(p),
          gaussian.gaussianPotentialUpside(p),
          risk.potentialUpside(p),
        ],
        upside,
        risk_tolerance(upside, 1.0e-3),
      )
      let holder = @statistics.StatsHolder::new(
        gaussian.mean(),
        gaussian.standardDeviation(),
      )
      let from_holder = @statistics.GenericGaussianStatistics::with_statistics(
        holder,
      )
      assert_true(
        @math.close(
          from_holder.gaussianPotentialUpside(p),
          gaussian.gaussianPotentialUpside(p),
        ),
      )
      let value_at_risk = -lower.min(0.0)
      check_risk_values(
        [
          igs.gaussianValueAtRisk(p),
          gaussian.gaussianValueAtRisk(p),
          risk.valueAtRisk(p),
        ],
        value_at_risk,
        risk_tolerance(value_at_risk, 1.0e-3),
      )
      if average > 0.0 && sigma < average {
        igs.reset()
        gaussian.reset()
        continue
      }
      let expected_shortfall = -(average -
      variance * normal.evaluate(lower) / (1.0 - p)).min(0.0)
      check_risk_values(
        [
          igs.gaussianExpectedShortfall(p),
          gaussian.gaussianExpectedShortfall(p),
          risk.expectedShortfall(p),
        ],
        expected_shortfall,
        if expected_shortfall == 0.0 {
          1.0e-4
        } else {
          expected_shortfall.abs() * 1.0e-2
        },
      )
      check_risk_values(
        [
          igs.gaussianShortfall(average),
          gaussian.gaussianShortfall(average),
          risk.shortfall(average),
        ],
        0.5,
        0.5 * 1.0e-3,
      )
      let average_shortfall = sigma / (2.0 * @base.M_PI).sqrt() * 2.0
      check_risk_values(
        [
          igs.gaussianAverageShortfall(average),
          gaussian.gaussianAverageShortfall(average),
          risk.averageShortfall(average),
        ],
        average_shortfall,
        average_shortfall * 1.0e-3,
      )
      check_risk_values(
        [
          igs.gaussianRegret(average),
          gaussian.gaussianRegret(average),
          risk.regret(average),
        ],
        variance,
        variance * 1.0e-1,
      )
      let downside = risk.downsideVariance()
      check_risk_values(
        [igs.downside_variance(), igs.gaussianDownsideVariance()],
        downside,
        risk_tolerance(downside, 1.0e-3),
      )
      if average == 0.0 {
        check_risk_values(
          [
            igs.downside_variance(),
            igs.gaussianDownsideVariance(),
            risk.downsideVariance(),
            gaussian.gaussianDownsideVariance(),
          ],
          variance,
          variance * 1.0e-3,
        )
      }
      igs.reset()
      gaussian.reset()
    }
  }
}
