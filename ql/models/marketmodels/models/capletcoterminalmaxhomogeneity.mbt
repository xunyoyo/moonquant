// Ported from QuantLib v1.44 ql/models/marketmodels/models/capletcoterminalmaxhomogeneity.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/capletcoterminalmaxhomogeneity.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
/// Calibrates coterminal swap covariances while keeping the volatility profiles
/// close to their uncalibrated shapes.
pub struct CTSMMCapletMaxHomogeneityCalibration {
  priv base_ : CTSMMCapletCalibrationBase
  priv caplet0_swaption1_priority_ : Double
  priv total_swaption_error_ : @ref.Ref[Double]
}

///|
/// A priority of 1 favors swaptions when the caplet and swaption targets conflict.
pub fn CTSMMCapletMaxHomogeneityCalibration::new(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : Array[&PiecewiseConstantVariance],
  caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
  caplet0_swaption1_priority~ : Double = 1.0,
) -> Self raise @base.QlError {
  let base = CTSMMCapletCalibrationBase::new(
    evolution, correlation, displaced_swap_variances, caplet_volatilities, curve_state,
    displacement,
  )
  @base.ql_require(
    caplet0_swaption1_priority >= 0.0 && caplet0_swaption1_priority <= 1.0,
    "caplet0Swaption1Priority (\{caplet0_swaption1_priority}) must be in [0.0, 1.0]",
  )
  {
    base_: base,
    caplet0_swaption1_priority_: caplet0_swaption1_priority,
    total_swaption_error_: @ref.Ref::new(0.0),
  }
}

///|
fn first_caplet_closest_point(
  homogeneous_solution : Array[Double],
  previous_volatility : Double,
  caplet_variance : Double,
  correlation : Double,
  w0 : Double,
  w1 : Double,
  priority : Double,
  solution : Array[Double],
) -> (Bool, Double, Double) {
  let previous_swap_variance = previous_volatility * previous_volatility
  let this_swap_variance = homogeneous_solution[0] * homogeneous_solution[0] +
    homogeneous_solution[1] * homogeneous_solution[1]
  let cross_term = 2.0 * w0 * w1 * correlation * previous_volatility
  let constant_term = w0 * w0 * previous_swap_variance - caplet_variance
  let quadratic = @math.Quadratic::new(w1 * w1, cross_term, constant_term)
  let vol_minus = @ref.Ref::new(0.0)
  let vol_plus = @ref.Ref::new(0.0)
  let caplet_success = quadratic.roots(vol_minus, vol_plus)
  let residual = this_swap_variance - vol_minus.val * vol_minus.val

  // With no real caplet roots, Quadratic::roots supplies the turning point.
  // If that point fits the swaption, the priority does not affect the result.
  if residual >= 0.0 {
    solution[0] = vol_minus.val
    solution[1] = residual.sqrt()
    let caplet_error = if caplet_success {
      0.0
    } else {
      (quadratic.evaluate(solution[0]) + caplet_variance).sqrt() -
      caplet_variance.sqrt()
    }
    (caplet_success, 0.0, caplet_error)
  } else if priority < 0.5 {
    solution[0] = vol_minus.val
    solution[1] = 0.0
    (false, this_swap_variance.sqrt() - vol_minus.val, 0.0)
  } else {
    solution[0] = this_swap_variance.sqrt()
    solution[1] = 0.0
    let caplet_error = (quadratic.evaluate(solution[0]) + caplet_variance).sqrt() -
      caplet_variance.sqrt()
    (false, 0.0, caplet_error)
  }
}

///|
fn caplet_closest_point(
  caplet_number : Int32,
  homogeneous_solution : Array[Double],
  previous_rate_solution : Array[Double],
  caplet_variance : Double,
  correlations : Array[Double],
  w0 : Double,
  w1 : Double,
  priority : Double,
  max_iterations : Int32,
  tolerance : Double,
  solution : Array[Double],
  final_weight : Double,
) -> (Bool, Double, Double) raise @base.QlError {
  if caplet_number == 0 {
    return first_caplet_closest_point(
      homogeneous_solution,
      previous_rate_solution[0],
      caplet_variance,
      correlations[0],
      w0,
      w1,
      priority,
      solution,
    )
  }

  let dimension = caplet_number + 1
  let mut previous_swap_variance = 0.0
  let mut this_swap_variance = 0.0
  for i in 0..<dimension {
    previous_swap_variance += previous_rate_solution[i] *
      previous_rate_solution[i]
    this_swap_variance += homogeneous_solution[i] * homogeneous_solution[i]
  }
  this_swap_variance += homogeneous_solution[dimension] *
    homogeneous_solution[dimension]

  let theta = w1 * w1
  let cylinder_centre = @linear_algebra.QlArray::new(dimension)
  let target = @linear_algebra.QlArray::new(dimension + 1)
  let restricted_target = @linear_algebra.QlArray::new(dimension)
  let mut b_squared = 0.0
  for i in 0..<dimension {
    let b = 2.0 * w0 * w1 * correlations[i] * previous_rate_solution[i] / theta
    cylinder_centre[i] = -0.5 * b
    target[i] = homogeneous_solution[i]
    restricted_target[i] = target[i]
    b_squared += b * b
  }
  target[dimension] = homogeneous_solution[dimension]

  let a = previous_swap_variance * w0 * w0 / theta
  let constant_term = a - 0.25 * b_squared
  let cylinder_radius_squared = caplet_variance / theta - constant_term
  // A negative squared radius has no exact fit. Use the best attainable radius.
  let cylinder_radius = if cylinder_radius_squared > 0.0 {
    cylinder_radius_squared.sqrt()
  } else {
    0.0
  }
  let sphere_radius = this_swap_variance.sqrt()

  let basis = @linear_algebra.BasisIncompleteOrdered::new(dimension)
  ignore(basis.add_vector(cylinder_centre))
  ignore(basis.add_vector(restricted_target))
  for i in 0..<dimension {
    let unit_vector = @linear_algebra.QlArray::new(dimension)
    unit_vector[i] = 1.0
    ignore(basis.add_vector(unit_vector))
  }
  let restricted_transformation = basis.get_basis_as_rows_in_matrix()
  // K0078: the C++ matrix copy indexes every basis row.
  @base.ql_ensure(
    restricted_transformation.rows() == dimension,
    "incomplete orthogonal basis for caplet \{caplet_number}",
  )
  let transformation = @linear_algebra.Matrix::new(dimension + 1, dimension + 1)
  transformation[(dimension, dimension)] = 1.0
  for row in 0..<dimension {
    for column in 0..<dimension {
      transformation[(row, column)] = restricted_transformation[(row, column)]
    }
  }
  let moved_centre = restricted_transformation.mul_vector(cylinder_centre)
  let alpha = moved_centre[0]
  let moved_target = transformation.mul_vector(target)
  let optimizer = @optimization.SphereCylinderOptimizer::new(
    sphere_radius,
    cylinder_radius,
    alpha,
    moved_target[0],
    moved_target[1],
    moved_target[dimension],
    zweight=final_weight,
  )
  let z1 = @ref.Ref::new(0.0)
  let z2 = @ref.Ref::new(0.0)
  let z3 = @ref.Ref::new(0.0)
  let success = optimizer.is_intersection_non_empty()
  let (swaption_error, caplet_error) = if success {
    if max_iterations > 0 {
      optimizer.find_closest(max_iterations, tolerance, z1, z2, z3)
    } else {
      ignore(optimizer.find_by_projection(z1, z2, z3))
    }
    (0.0, 0.0)
  } else {
    z1.val = sphere_radius * priority +
      (1.0 - priority) * (alpha - cylinder_radius)
    (z1.val - sphere_radius, alpha - cylinder_radius - z1.val)
  }

  let rotated_solution = @linear_algebra.QlArray::new(dimension + 1)
  rotated_solution[0] = z1.val
  rotated_solution[1] = z2.val
  rotated_solution[dimension] = z3.val
  let unrotated_solution = @linear_algebra.transpose(transformation).mul_vector(
    rotated_solution,
  )
  for i in 0..<unrotated_solution.length() {
    solution[i] = unrotated_solution[i]
  }
  for i in unrotated_solution.length()..<solution.length() {
    solution[i] = 0.0
  }
  (success, swaption_error, caplet_error)
}

///|
/// Writes each step's coterminal swap pseudo-root and both error outputs.
/// Returns the number of caplets for which the constraints could not both be met.
pub fn CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : Array[&PiecewiseConstantVariance],
  caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
  caplet0_swaption1_priority : Double,
  number_of_factors : Int32,
  max_iterations : Int32,
  tolerance : Double,
  deformation_size : @ref.Ref[Double],
  total_swaption_error : @ref.Ref[Double],
  swap_covariance_pseudo_roots : Array[@linear_algebra.Matrix],
) -> @base.Natural raise @base.QlError {
  CTSMMCapletCalibrationBase::perform_checks(
    evolution, correlation, displaced_swap_variances, caplet_volatilities, curve_state,
  )
  let number_of_steps = evolution.number_of_steps()
  let number_of_rates = evolution.number_of_rates()
  let rate_times = evolution.rate_times()
  @base.ql_require(
    number_of_factors <= number_of_rates,
    "number of factors (\{number_of_factors}) cannot be greater than numberOfRates (\{number_of_rates})",
  )
  @base.ql_require(
    number_of_factors > 0,
    "number of factors (\{number_of_factors}) must be greater than zero",
  )
  let mut failures = 0U
  total_swaption_error.val = 0.0
  deformation_size.val = 0.0

  let correlation_pseudo_roots = []
  for step in 0..<correlation.times().length() {
    let root = @optimization.rankReducedSqrt(
      correlation.correlation(step),
      number_of_factors,
      1.0,
      salvaging_algorithm=@optimization.SalvagingAlgorithmType::NoSalvaging,
    )
    correlation_pseudo_roots.push(root)
  }
  let zed_matrix = @curvestates.coterminal_swap_zed_matrix(
    curve_state, displacement,
  )
  let inverted_zed_matrix = @linear_algebra.inverse(zed_matrix)

  let new_volatilities : Array[Array[Double]] = []
  let first_rate_volatilities = Array::make(number_of_rates, 0.0)
  let first_variances = displaced_swap_variances[0].variances()
  // K0078: the C++ algorithm indexes the variance profiles without bounds checks.
  @base.ql_require(
    first_variances.length() > 0,
    "missing variance for swap rate 0 at step 0",
  )
  first_rate_volatilities[0] = first_variances[0].sqrt()
  new_volatilities.push(first_rate_volatilities)
  let correlations = Array::make(number_of_rates, 0.0)

  // The final caplet and swaption share a rate and expiry.
  for i in 0..<(number_of_rates - 1) {
    let final_weight = if i > 1 { (i - 1).to_double() / 2.0 } else { 1.0 }
    let variances = displaced_swap_variances[i + 1].variances()
    @base.ql_require(
      variances.length() >= i + 2,
      "missing variances for swap rate \{i + 1} through step \{i + 1}",
    )
    let homogeneous_solution = Array::makei(i + 2, j => variances[j].sqrt())
    for step in 0..<(i + 1) {
      let root = correlation_pseudo_roots[step]
      // K0078: reject undersized roots before unchecked C++ reads.
      @base.ql_ensure(
        root.rows() > i + 1,
        "step \{step} correlation pseudo-root missing row \{i + 1}",
      )
      @base.ql_ensure(
        root.columns() >= number_of_factors,
        "step \{step} abcd vol wrong number of columns: \{root.columns()} instead of \{number_of_factors}",
      )
      let mut correlation_value = 0.0
      for factor in 0..<number_of_factors {
        correlation_value += root[(i, factor)] * root[(i + 1, factor)]
      }
      correlations[step] = correlation_value
    }

    let mut w0 = inverted_zed_matrix[(i, i)]
    let w1 = inverted_zed_matrix[(i, i + 1)]
    for j in (i + 2)..<inverted_zed_matrix.columns() {
      w0 += inverted_zed_matrix[(i, j)]
    }
    let caplet_variance = caplet_volatilities[i] *
      caplet_volatilities[i] *
      rate_times[i]
    let solution = Array::make(number_of_rates, 0.0)
    let (success, swaption_error, _) = caplet_closest_point(
      i,
      homogeneous_solution,
      new_volatilities[i],
      caplet_variance,
      correlations,
      w0,
      w1,
      caplet0_swaption1_priority,
      max_iterations,
      tolerance,
      solution,
      final_weight,
    )
    total_swaption_error.val += swaption_error * swaption_error
    if !success {
      failures += 1U
    }

    // Preserve the v1.44 deformation metric (K0078): the inner loop uses i
    // for both profiles on every iteration, repeating that squared difference.
    let difference = solution[i] - homogeneous_solution[i]
    for _ in 0..<(i + 2) {
      deformation_size.val += difference * difference
    }
    new_volatilities.push(solution)
  }

  resize_calibration_output(swap_covariance_pseudo_roots, number_of_steps)
  for step in 0..<number_of_steps {
    let root = correlation_pseudo_roots[step]
    swap_covariance_pseudo_roots[step] = root
    // K0078: the C++ scaling loop precedes the dimension postconditions.
    @base.ql_ensure(
      root.rows() >= number_of_rates,
      "step \{step} abcd vol wrong number of rows: \{root.rows()} instead of \{number_of_rates}",
    )
    @base.ql_ensure(
      root.columns() >= number_of_factors,
      "step \{step} abcd vol wrong number of columns: \{root.columns()} instead of \{number_of_factors}",
    )
    for rate in 0..<number_of_rates {
      let coefficient = new_volatilities[rate][step]
      for factor in 0..<number_of_factors {
        root[(rate, factor)] = root[(rate, factor)] * coefficient
      }
    }
    @base.ql_ensure(
      root.rows() == number_of_rates,
      "step \{step} abcd vol wrong number of rows: \{root.rows()} instead of \{number_of_rates}",
    )
    @base.ql_ensure(
      root.columns() == number_of_factors,
      "step \{step} abcd vol wrong number of columns: \{root.columns()} instead of \{number_of_factors}",
    )
  }
  failures
}

///|
pub impl CTSMMCapletCalibration for CTSMMCapletMaxHomogeneityCalibration with fn base(
  self,
) {
  self.base_
}

///|
pub impl CTSMMCapletCalibration for CTSMMCapletMaxHomogeneityCalibration with fn calibration_impl(
  self : CTSMMCapletMaxHomogeneityCalibration,
  number_of_factors,
  max_iterations,
  tolerance,
) raise @base.QlError {
  let state = self.base_
  let deformation_size = @ref.Ref::new(state.deformation_size())
  defer state.set_deformation_size(deformation_size.val)
  CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
    state.evolution(),
    state.correlation(),
    state.displaced_swap_variances(),
    state.used_caplet_volatilities(),
    state.curve_state(),
    state.displacement(),
    self.caplet0_swaption1_priority_,
    number_of_factors.to_int(),
    max_iterations.to_int(),
    tolerance,
    deformation_size,
    self.total_swaption_error_,
    state.swap_covariance_pseudo_roots_,
  )
}
