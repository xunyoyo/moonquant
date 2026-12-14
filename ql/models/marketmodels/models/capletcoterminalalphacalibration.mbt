// Ported from QuantLib v1.44 ql/models/marketmodels/models/capletcoterminalalphacalibration.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/capletcoterminalalphacalibration.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
pub struct CTSMMCapletAlphaFormCalibration {
  priv base_ : CTSMMCapletCalibrationBase
  priv alpha_initial_ : Array[Double]
  priv alpha_max_ : Array[Double]
  priv alpha_min_ : Array[Double]
  priv maximize_homogeneity_ : Bool
  priv parametric_form_ : &AlphaForm
  priv alpha_ : Array[Double]
  priv a_ : Array[Double]
  priv b_ : Array[Double]
}

///|
pub fn CTSMMCapletAlphaFormCalibration::new(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : Array[&PiecewiseConstantVariance],
  caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
  alpha_initial : Array[Double],
  alpha_max : Array[Double],
  alpha_min : Array[Double],
  maximize_homogeneity : Bool,
  parametric_form? : &AlphaForm,
) -> Self raise @base.QlError {
  let base = CTSMMCapletCalibrationBase::new(
    evolution, correlation, displaced_swap_variances, caplet_volatilities, curve_state,
    displacement,
  )
  let number_of_rates = base.number_of_rates()
  @base.ql_require(
    number_of_rates == alpha_initial.length(),
    "mismatch between number of rates (\{number_of_rates}) and alphaInitial (\{alpha_initial.length()})",
  )
  @base.ql_require(
    number_of_rates == alpha_max.length(),
    "mismatch between number of rates (\{number_of_rates}) and alphaMax (\{alpha_max.length()})",
  )
  @base.ql_require(
    number_of_rates == alpha_min.length(),
    "mismatch between number of rates (\{number_of_rates}) and alphaMin (\{alpha_min.length()})",
  )
  let form = match parametric_form {
    Some(form) => form
    None => AlphaFormLinearHyperbolic::new(evolution.rate_times())
  }
  {
    base_: base,
    alpha_initial_: alpha_initial.copy(),
    alpha_max_: alpha_max.copy(),
    alpha_min_: alpha_min.copy(),
    maximize_homogeneity_: maximize_homogeneity,
    parametric_form_: form,
    alpha_: Array::make(number_of_rates, 0.0),
    a_: Array::make(number_of_rates, 0.0),
    b_: Array::make(number_of_rates, 0.0),
  }
}

///|
/// Returns the calibrated alpha values, matching the C++ calibrated_ precondition.
pub fn CTSMMCapletAlphaFormCalibration::alpha(
  self : Self,
) -> Array[Double] raise @base.QlError {
  @base.ql_require(self.base_.calibrated_, "not successfully calibrated yet")
  self.alpha_.copy()
}

///|
fn[T : Default] resize_calibration_output(
  output : Array[T],
  size : Int32,
) -> Unit {
  if output.length() > size {
    output.truncate(size)
  }
  for _ in output.length()..<size {
    output.push(Default::default())
  }
}

///|
/// Computes coterminal swap pseudo-roots while fitting each caplet variance.
pub fn CTSMMCapletAlphaFormCalibration::capletAlphaFormCalibration(
  evolution : @marketmodels.EvolutionDescription,
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
  displaced_swap_variances : Array[&PiecewiseConstantVariance],
  caplet_volatilities : Array[Double],
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
  alpha_initial : Array[Double],
  alpha_max : Array[Double],
  alpha_min : Array[Double],
  maximize_homogeneity : Bool,
  parametric_form : &AlphaForm,
  number_of_factors : Int32,
  steps : Int32,
  tolerance_for_alpha_solving : Double,
  alpha : Array[Double],
  a : Array[Double],
  b : Array[Double],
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
  resize_calibration_output(alpha, number_of_rates)
  resize_calibration_output(a, number_of_rates)
  resize_calibration_output(b, number_of_rates)

  let correlation_pseudo_roots = []
  for i in 0..<correlation.times().length() {
    correlation_pseudo_roots.push(
      @optimization.rankReducedSqrt(
        correlation.correlation(i),
        number_of_factors,
        1.0,
        salvaging_algorithm=@optimization.SalvagingAlgorithmType::NoSalvaging,
      ),
    )
  }
  let zed_matrix = @curvestates.coterminal_swap_zed_matrix(
    curve_state, displacement,
  )
  let inverted_zed_matrix = @linear_algebra.inverse(zed_matrix)

  let new_volatilities : Array[Array[Double]] = []
  let these_new_volatilities = Array::make(number_of_rates, 0.0)
  let mut first_rate_volatilities = Array::make(number_of_rates, 0.0)
  first_rate_volatilities[0] = displaced_swap_variances[0].variances()[0].sqrt()
  let second_rate_volatilities = Array::make(number_of_rates, 0.0)
  let correlations = Array::make(number_of_rates, 0.0)
  new_volatilities.push(first_rate_volatilities.copy())
  alpha[0] = alpha_initial[0]
  a[0] = 1.0
  b[0] = 1.0
  let solver = AlphaFinder::new(parametric_form)

  for i in 0..<(number_of_rates - 1) {
    let variances = displaced_swap_variances[i + 1].variances()
    for j in 0..<(i + 2) {
      second_rate_volatilities[j] = variances[j].sqrt()
    }
    for k in 0..<(i + 1) {
      let mut correlation_value = 0.0
      for l in 0..<number_of_factors {
        let term1 = correlation_pseudo_roots[k][(i, l)]
        let term2 = correlation_pseudo_roots[k][(i + 1, l)]
        correlation_value += term1 * term2
      }
      correlations[k] = correlation_value
    }
    let mut w0 = inverted_zed_matrix[(i, i)]
    let w1 = inverted_zed_matrix[(i, i + 1)]
    for k in (i + 2)..<inverted_zed_matrix.columns() {
      w0 += inverted_zed_matrix[(i, k)]
    }
    let target_variance = caplet_volatilities[i] *
      caplet_volatilities[i] *
      rate_times[i]
    // AlphaFinder::finalPart can return before writing b even when solve succeeds.
    let alpha_result = @ref.Ref::new(alpha[i + 1])
    let a_result = @ref.Ref::new(a[i + 1])
    let b_result = @ref.Ref::new(b[i + 1])
    let success = if maximize_homogeneity {
      solver.solveWithMaxHomogeneity(
        alpha_initial[i + 1],
        i,
        first_rate_volatilities,
        second_rate_volatilities,
        correlations,
        w0,
        w1,
        target_variance,
        tolerance_for_alpha_solving,
        alpha_max[i + 1],
        alpha_min[i + 1],
        steps,
        alpha_result,
        a_result,
        b_result,
        these_new_volatilities,
      )
    } else {
      solver.solve(
        alpha_initial[i + 1],
        i,
        first_rate_volatilities,
        second_rate_volatilities,
        correlations,
        w0,
        w1,
        target_variance,
        tolerance_for_alpha_solving,
        alpha_max[i + 1],
        alpha_min[i + 1],
        steps,
        alpha_result,
        a_result,
        b_result,
        these_new_volatilities,
      )
    }
    alpha[i + 1] = alpha_result.val
    a[i + 1] = a_result.val
    b[i + 1] = b_result.val
    if !success {
      @base.ql_fail("alpha form failure")
    }
    new_volatilities.push(these_new_volatilities.copy())
    first_rate_volatilities = these_new_volatilities.copy()
  }

  resize_calibration_output(swap_covariance_pseudo_roots, number_of_steps)
  for k in 0..<number_of_steps {
    let root = correlation_pseudo_roots[k].copy()
    swap_covariance_pseudo_roots[k] = root
    for j in 0..<number_of_rates {
      let coefficient = new_volatilities[j][k]
      for i in 0..<number_of_factors {
        root[(j, i)] = root[(j, i)] * coefficient
      }
    }
    @base.ql_ensure(
      root.rows() == number_of_rates,
      "step \{k} abcd vol wrong number of rows: \{root.rows()} instead of \{number_of_rates}",
    )
    @base.ql_ensure(
      root.columns() == number_of_factors,
      "step \{k} abcd vol wrong number of columns: \{root.columns()} instead of \{number_of_factors}",
    )
  }
  0U
}

///|
pub impl CTSMMCapletCalibration for CTSMMCapletAlphaFormCalibration with fn base(
  self,
) {
  self.base_
}

///|
pub impl CTSMMCapletCalibration for CTSMMCapletAlphaFormCalibration with fn calibration_impl(
  self : CTSMMCapletAlphaFormCalibration,
  number_of_factors,
  max_iterations,
  tolerance,
) raise @base.QlError {
  CTSMMCapletAlphaFormCalibration::capletAlphaFormCalibration(
    CTSMMCapletCalibrationBase::evolution(self.base_),
    CTSMMCapletCalibrationBase::correlation(self.base_),
    CTSMMCapletCalibrationBase::displaced_swap_variances(self.base_),
    self.base_.used_caplet_volatilities_,
    CTSMMCapletCalibrationBase::curve_state(self.base_),
    CTSMMCapletCalibrationBase::displacement(self.base_),
    self.alpha_initial_,
    self.alpha_max_,
    self.alpha_min_,
    self.maximize_homogeneity_,
    self.parametric_form_,
    number_of_factors.to_int(),
    max_iterations.to_int(),
    tolerance,
    self.alpha_,
    self.a_,
    self.b_,
    self.base_.swap_covariance_pseudo_roots_,
  )
}
