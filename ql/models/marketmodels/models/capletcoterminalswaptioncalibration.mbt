// Ported from QuantLib v1.44 ql/models/marketmodels/models/capletcoterminalswaptioncalibration.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/capletcoterminalswaptioncalibration.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
/// Calibrates a coterminal swap market model to caplet and swaption volatilities.
pub struct CTSMMCapletOriginalCalibration {
  priv base_ : CTSMMCapletCalibrationBase
  priv alpha_ : Array[Double]
  priv lowest_root_ : Bool
  priv use_full_approx_ : Bool
}

///|
pub fn CTSMMCapletOriginalCalibration::new(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : Array[&PiecewiseConstantVariance],
  caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
  alpha : Array[Double],
  lowest_root : Bool,
  use_full_approx : Bool,
) -> Self raise @base.QlError {
  let base = CTSMMCapletCalibrationBase::new(
    evolution, correlation, displaced_swap_variances, caplet_volatilities, curve_state,
    displacement,
  )
  let number_of_rates = base.number_of_rates()
  @base.ql_require(
    number_of_rates == alpha.length(),
    "mismatch between number of rates (\{number_of_rates}) and alpha (\{alpha.length()})",
  )
  {
    base_: base,
    alpha_: alpha.copy(),
    lowest_root_: lowest_root,
    use_full_approx_: use_full_approx,
  }
}

///|
fn scale_original_calibration_root(
  root : @linear_algebra.Matrix,
  variances : @linear_algebra.Matrix,
  step : Int32,
  number_of_rates : Int32,
  number_of_factors : Int32,
) -> Unit {
  for rate in 0..<number_of_rates {
    let coefficient = variances[(step, rate)].sqrt()
    for factor in 0..<number_of_factors {
      root[(rate, factor)] *= coefficient
    }
  }
}

///|
fn original_calibration_adjacent_covariance(
  root : @linear_algebra.Matrix,
  variances : @linear_algebra.Matrix,
  step : Int32,
  rate : Int32,
  number_of_factors : Int32,
) -> Double raise @base.QlError {
  // K0078: reject a root too narrow for the unchecked C++ factor loop.
  @base.ql_ensure(
    root.columns() >= number_of_factors,
    "step \{step} abcd vol wrong number of columns: \{root.columns()} instead of \{number_of_factors}",
  )
  let mut correlation = 0.0
  for factor in 0..<number_of_factors {
    correlation += root[(rate - 1, factor)] * root[(rate, factor)]
  }
  correlation * (variances[(step, rate)] * variances[(step, rate - 1)]).sqrt()
}

///|
fn apply_original_calibration_multipliers(
  variances : @linear_algebra.Matrix,
  rate : Int32,
  before_reset : Double,
  at_reset : Double,
) -> Unit {
  for step in 0..<rate {
    variances[(step, rate)] *= before_reset * before_reset
  }
  variances[(rate, rate)] *= at_reset * at_reset
}

///|
/// Writes the calibrated covariance pseudo-roots and returns the failure count.
pub fn CTSMMCapletOriginalCalibration::calibrationFunction(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : Array[&PiecewiseConstantVariance],
  caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
  alpha : Array[Double],
  lowest_root : Bool,
  use_full_approx : Bool,
  number_of_factors : Int32,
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
  let extra_multiplier = if use_full_approx { 1.0 } else { 0.0 }

  let correlation_roots = []
  for step in 0..<correlation.times().length() {
    correlation_roots.push(
      @optimization.rankReducedSqrt(
        correlation.correlation(step),
        number_of_factors,
        1.0,
      ),
    )
  }
  let inverted_zed = @linear_algebra.inverse(
    @curvestates.coterminal_swap_zed_matrix(curve_state, displacement),
  )

  // Reshape the volatility profiles with alpha and preserve total variance.
  let variances = @linear_algebra.Matrix::new(number_of_steps, number_of_rates)
  let total_variances = Array::make(number_of_rates, 0.0)
  let modified_variances = Array::make(number_of_rates, 0.0)
  let evolution_times = evolution.evolution_times()
  let input_variances = displaced_swap_variances.map(profile => {
    profile.variances()
  })
  // K0078: the static C++ entry point indexes alpha and each variance profile directly.
  @base.ql_require(
    alpha.length() >= number_of_rates,
    "missing alpha values: got \{alpha.length()} for \{number_of_rates} rates",
  )
  for rate in 0..<number_of_rates {
    @base.ql_require(
      input_variances[rate].length() > rate,
      "missing variances for swap rate \{rate} through step \{rate}",
    )
  }
  for step in 0..<number_of_steps {
    let start = if step == 0 { 0.0 } else { evolution_times[step - 1] }
    for rate in step..<number_of_rates {
      let variance = input_variances[rate][step]
      let scale = 1.0 + alpha[rate] * start
      total_variances[rate] += variance
      variances[(step, rate)] = variance / (scale * scale)
      modified_variances[rate] += variances[(step, rate)]
    }
  }
  for step in 0..<number_of_steps {
    for rate in step..<number_of_rates {
      variances[(step, rate)] *= total_variances[rate] /
        modified_variances[rate]
    }
  }

  // Save marginal and cumulative covariances before applying the multipliers.
  let marginal_covariances = []
  let cumulative_covariances = []
  for step in 0..<number_of_steps {
    let root = correlation_roots[step].copy()
    // K0078: guard the unchecked C++ row reads during covariance assembly.
    @base.ql_ensure(
      root.rows() >= number_of_rates,
      "step \{step} abcd vol wrong number of rows: \{root.rows()} instead of \{number_of_rates}",
    )
    scale_original_calibration_root(
      root,
      variances,
      step,
      number_of_rates,
      root.columns(),
    )
    let marginal = root.mul_checked(@linear_algebra.transpose(root))
    marginal_covariances.push(marginal)
    let cumulative = marginal.copy()
    if step > 0 {
      cumulative.add_assign(cumulative_covariances[step - 1])
    }
    cumulative_covariances.push(cumulative)
  }

  // These terms multiply the coefficients before and at the preceding reset.
  let prior_variances = Array::make(number_of_rates, 0.0)
  let prior_covariances = Array::make(number_of_rates, 0.0)
  let last_covariances = Array::make(number_of_rates, 0.0)
  for rate in 1..<number_of_rates {
    for step in 0..<rate {
      prior_variances[rate] += variances[(step, rate)]
    }
    for step in 0..<(rate - 1) {
      prior_covariances[rate] += original_calibration_adjacent_covariance(
        correlation_roots[step],
        variances,
        step,
        rate,
        number_of_factors,
      )
    }
    let step = rate - 1
    last_covariances[rate] = original_calibration_adjacent_covariance(
      correlation_roots[step],
      variances,
      step,
      rate,
      number_of_factors,
    )
  }

  let a = Array::make(number_of_steps, 1.0)
  let b = Array::make(number_of_steps, 0.0)
  b[0] = input_variances[0][0] / variances[(0, 0)]
  for i in 1..<number_of_steps {
    let previous = i - 1
    apply_original_calibration_multipliers(
      variances,
      previous,
      a[previous],
      b[previous],
    )

    let covariance = cumulative_covariances[previous]
    let w0 = inverted_zed[(previous, previous)]
    let w1 = -inverted_zed[(previous, i)]
    let caplet_variance = caplet_volatilities[previous] *
      caplet_volatilities[previous] *
      rate_times[previous]

    let mut extra_constant = 0.0
    for k in (i + 1)..<number_of_steps {
      for l in (i + 1)..<number_of_steps {
        extra_constant += inverted_zed[(previous, k)] *
          covariance[(k, l)] *
          inverted_zed[(previous, l)]
      }
    }
    for k in (i + 1)..<number_of_steps {
      let wk = inverted_zed[(previous, k)]
      if i > 1 {
        let prior_covariance = cumulative_covariances[i - 2]
        extra_constant += w0 *
          prior_covariance[(previous, k)] *
          wk *
          a[previous]
        extra_constant += wk *
          prior_covariance[(k, previous)] *
          w0 *
          a[previous]
      }
      extra_constant += w0 *
        marginal_covariances[previous][(previous, k)] *
        wk *
        b[previous]
      // K0078: v1.44 uses the cumulative covariance for the transposed term.
      extra_constant += wk * covariance[(k, previous)] * w0 * b[previous]
    }

    let mut extra_linear = 0.0
    for k in (i + 1)..<number_of_steps {
      let wk = inverted_zed[(previous, k)]
      let wi = inverted_zed[(previous, i)]
      extra_linear += wk * covariance[(k, i)] * wi
      extra_linear += wi * covariance[(i, k)] * wk
    }

    let constant = w0 * w0 * total_variances[previous] +
      extra_constant * extra_multiplier -
      caplet_variance
    let linear = -2.0 *
      w0 *
      w1 *
      (a[previous] * prior_covariances[i] + b[previous] * last_covariances[i]) +
      extra_linear * extra_multiplier
    let quadratic = w1 * w1 * prior_variances[i]
    let discriminant = linear * linear - 4.0 * constant * quadratic
    let minimum = -linear / (2.0 * quadratic)
    let mut right_used = false
    let mut root = if discriminant < 0.0 {
      failures += 1U
      minimum
    } else if lowest_root || minimum > 1.0 {
      (-linear - discriminant.sqrt()) / (2.0 * quadratic)
    } else {
      right_used = true
      (-linear + discriminant.sqrt()) / (2.0 * quadratic)
    }
    let mut multiplier = (total_variances[i] - root * root * prior_variances[i]) /
      variances[(i, i)]
    if multiplier <= 0.0 && right_used {
      root = (-linear - discriminant.sqrt()) / (2.0 * quadratic)
      multiplier = (total_variances[i] - root * root * prior_variances[i]) /
        variances[(i, i)]
    }
    a[i] = root
    b[i] = if multiplier < 0.0 {
      failures += 1U
      0.0
    } else {
      multiplier.sqrt()
    }
    @base.ql_ensure(root >= 0.0, "negative root -- it should have not happened")
  }
  let last = number_of_steps - 1
  apply_original_calibration_multipliers(variances, last, a[last], b[last])

  resize_calibration_output(swap_covariance_pseudo_roots, number_of_steps)
  for step in 0..<number_of_steps {
    let root = correlation_roots[step]
    swap_covariance_pseudo_roots[step] = root
    // K0078: guard undersized roots before the C++ scaling loop would index them.
    @base.ql_ensure(
      root.columns() >= number_of_factors,
      "step \{step} abcd vol wrong number of columns: \{root.columns()} instead of \{number_of_factors}",
    )
    scale_original_calibration_root(
      root, variances, step, number_of_rates, number_of_factors,
    )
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
pub impl CTSMMCapletCalibration for CTSMMCapletOriginalCalibration with fn base(
  self,
) {
  self.base_
}

///|
pub impl CTSMMCapletCalibration for CTSMMCapletOriginalCalibration with fn calibration_impl(
  self : CTSMMCapletOriginalCalibration,
  number_of_factors,
  _max_iterations,
  _tolerance,
) raise @base.QlError {
  let base = self.base_
  CTSMMCapletOriginalCalibration::calibrationFunction(
    base.evolution(),
    base.correlation(),
    base.displaced_swap_variances(),
    base.used_caplet_volatilities(),
    base.curve_state(),
    base.displacement(),
    self.alpha_,
    self.lowest_root_,
    self.use_full_approx_,
    number_of_factors.to_int(),
    base.swap_covariance_pseudo_roots_,
  )
}
