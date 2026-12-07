// Ported from QuantLib v1.44 ql/methods/montecarlo/genericlsregression.hpp.
// Ported from QuantLib v1.44 ql/methods/montecarlo/genericlsregression.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
/// Performs backward Longstaff-Schwartz regression and returns the biased estimate.
pub fn generic_longstaff_schwartz_regression(
  simulation_data : Array[Array[NodeData]],
  basis_coefficients : Array[Array[Double]],
) -> Double raise {
  let steps = simulation_data.length()
  @base.ql_require(steps > 0, "simulation data must contain an initial step")
  basis_coefficients.resize(steps - 1, [])

  for i = steps - 1; i != 0; i = i - 1 {
    let exercise_data = simulation_data[i]
    @base.ql_require(exercise_data.length() > 0, "empty exercise data")
    let dimension = exercise_data[0].values.length()
    let temporary = Array::make(dimension + 1, 0.0)
    let stats : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
      dimension=dimension + 1,
    )
    for node in exercise_data {
      if node.is_valid {
        for k in 0..<dimension {
          temporary[k] = node.values[k]
        }
        temporary[dimension] = node.cumulated_cash_flows - node.control_value
        stats.add(temporary)
      }
    }

    let means = stats.mean()
    let covariance = stats.covariance()
    let matrix = @linear_algebra.Matrix::new(dimension, dimension)
    let target = @linear_algebra.QlArray::new(dimension)
    for k in 0..<dimension {
      target[k] = covariance[(k, dimension)] + means[k] * means[dimension]
      for l in 0..<(k + 1) {
        let value = covariance[(k, l)] + means[k] * means[l]
        matrix[(k, l)] = value
        matrix[(l, k)] = value
      }
    }

    let alphas = @linear_algebra.SVD::new(matrix).solveFor(target)
    basis_coefficients[i - 1] = Array::from_iter(alphas.iter())

    for j in 0..<exercise_data.length() {
      let node = exercise_data[j]
      if node.is_valid {
        let mut estimated_continuation_value = node.control_value
        for k in 0..<dimension {
          estimated_continuation_value += node.values[k] * alphas[k]
        }
        let value = if estimated_continuation_value <= node.exercise_value {
          node.exercise_value
        } else {
          node.cumulated_cash_flows
        }
        simulation_data[i - 1][j].cumulated_cash_flows += value
      }
    }
  }

  let estimate = @statistics.GeneralStatistics::new()
  for node in simulation_data[0] {
    estimate.add(node.cumulated_cash_flows)
  }
  estimate.mean()
}
