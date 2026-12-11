// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabrinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
pub struct NoArbSabrSpecs(Unit)

///|
pub fn NoArbSabrSpecs::new() -> NoArbSabrSpecs {
  NoArbSabrSpecs(())
}

///|
pub fn NoArbSabrSpecs::eps(_self : NoArbSabrSpecs) -> Double {
  0.000001
}

///|
pub impl @parametric.XABRModel for NoArbSabrSpecs with fn dimension(_) {
  4
}

///|
pub impl @parametric.XABRModel for NoArbSabrSpecs with fn default_values(
  self,
  params,
  fixed,
  forward,
  expiry,
  add_params,
) raise @base.QlError {
  @parametric.XABRModel::default_values(
    @parametric.SABRSpecs::new(),
    params,
    fixed,
    forward,
    expiry,
    add_params,
  )
  let sigma_i = params[0] * @core_math.pow(forward, params[1] - 1.0)
  if sigma_i < 0.05 {
    if !fixed[0] {
      params[0] = 0.05 *
        (1.0 + 0.000001) /
        @core_math.pow(forward, params[1] - 1.0)
    } else if !fixed[1] {
      params[1] = 1.0 +
        @core_math.ln(0.05 * (1.0 + 0.000001) / params[0]) /
        @core_math.ln(forward)
    }
  }
  if sigma_i > 1.0 {
    if !fixed[0] {
      params[0] = 1.0 *
        (1.0 - 0.000001) /
        @core_math.pow(forward, params[1] - 1.0)
    } else if !fixed[1] {
      params[1] = 1.0 +
        @core_math.ln(1.0 * (1.0 - 0.000001) / params[0]) /
        @core_math.ln(forward)
    }
  }
}

///|
pub impl @parametric.XABRModel for NoArbSabrSpecs with fn guess(
  _,
  values,
  fixed,
  forward,
  _,
  random,
  _,
) {
  let mut j = 0
  if !fixed[1] {
    values[1] = 0.01 + 0.98 * random[j]
    j += 1
  }
  if !fixed[0] {
    let sigma_i = (0.05 + 0.95 * random[j]) * (1.0 - 0.000001) + 0.000001 / 2.0
    j += 1
    values[0] = sigma_i / @core_math.pow(forward, values[1] - 1.0)
  }
  if !fixed[2] {
    values[2] = 0.01 + 0.79 * random[j]
    j += 1
  }
  if !fixed[3] {
    values[3] = -0.99 + 1.98 * random[j]
  }
}

///|
pub impl @parametric.XABRModel for NoArbSabrSpecs with fn inverse(
  _,
  y,
  _,
  _,
  forward,
) {
  let x = @linear_algebra.QlArray::new(4)
  x[1] = @core_math.tan((y[1] - 0.01) / 0.98 * @base.M_PI + @base.M_PI / 2.0)
  x[0] = @core_math.tan(
    (y[0] * @core_math.pow(forward, y[1] - 1.0) - 0.05) / 0.95 * @base.M_PI -
    @base.M_PI / 2.0,
  )
  x[2] = @core_math.tan((y[2] - 0.01) / 0.79 * @base.M_PI + @base.M_PI / 2.0)
  x[3] = @core_math.tan((y[3] + 0.99) / 1.98 * @base.M_PI + @base.M_PI / 2.0)
  x
}

///|
pub impl @parametric.XABRModel for NoArbSabrSpecs with fn direct(
  _,
  x,
  fixed,
  params,
  forward,
) {
  let y = @linear_algebra.QlArray::new(4)
  y[1] = if fixed[1] {
    params[1]
  } else {
    0.01 + 0.98 * (@core_math.atan(x[1]) + @base.M_PI / 2.0) / @base.M_PI
  }
  if fixed[0] {
    y[0] = params[0]
    let sigma_i = y[0] * @core_math.pow(forward, y[1] - 1.0)
    if sigma_i < 0.05 {
      y[1] = 1.0 +
        @core_math.ln(0.05 * (1.0 + 0.000001) / y[0]) / @core_math.ln(forward)
    }
    if sigma_i > 1.0 {
      y[1] = 1.0 +
        @core_math.ln(1.0 * (1.0 - 0.000001) / y[0]) / @core_math.ln(forward)
    }
  } else {
    let sigma_i = 0.05 +
      0.95 * (@core_math.atan(x[0]) + @base.M_PI / 2.0) / @base.M_PI
    y[0] = sigma_i / @core_math.pow(forward, y[1] - 1.0)
  }
  y[2] = if fixed[2] {
    params[2]
  } else {
    0.01 + 0.79 * (@core_math.atan(x[2]) + @base.M_PI / 2.0) / @base.M_PI
  }
  y[3] = if fixed[3] {
    params[3]
  } else {
    -0.99 + 1.98 * (@core_math.atan(x[3]) + @base.M_PI / 2.0) / @base.M_PI
  }
  y
}

///|
pub impl @parametric.XABRModel for NoArbSabrSpecs with fn weight(
  _,
  strike,
  forward,
  std_dev,
  add_params,
) {
  ignore(add_params)
  @formulas.black_formula_std_dev_derivative(strike, forward, std_dev)
}

///|
pub impl @parametric.XABRModel for NoArbSabrSpecs with fn instance(
  _,
  expiry,
  forward,
  params,
  add_params,
) raise @base.QlError {
  ignore(add_params)
  @base.ql_wrap(() => {
    NoArbSabrSmileSection::with_exercise_time(
      expiry,
      forward,
      params.iter().collect(),
    )
  })
}

///|
pub impl @parametric.XABRModelInstance for NoArbSabrSmileSection with fn volatility(
  self,
  strike,
  volatility_type,
) raise @base.QlError {
  @vol_base.SmileSection::volatility_as(self, strike, volatility_type)
}

///|
pub struct NoArbSabrInterpolation {
  priv implementation : @parametric.XABRInterpolationImpl
  priv interpolation : @interpolations.Interpolation
}

///|
pub fn NoArbSabrInterpolation::new(
  strikes : Array[Double],
  vols : Array[Double],
  expiry : Double,
  forward : @ref.Ref[Double],
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  alpha_fixed : Bool,
  beta_fixed : Bool,
  nu_fixed : Bool,
  rho_fixed : Bool,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 0.0020,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
  shift~ : Double = 0.0,
) -> NoArbSabrInterpolation raise @base.QlError {
  @base.ql_require(
    shift == 0.0,
    "NoArbSabrInterpolation for non zero shift not implemented",
  )
  let implementation = @parametric.XABRInterpolationImpl::new(
    strikes,
    vols,
    NoArbSabrSpecs::new(),
    expiry,
    forward,
    @linear_algebra.QlArray::from_iter([alpha, beta, nu, rho].iter()),
    [alpha_fixed, beta_fixed, nu_fixed, rho_fixed],
    vega_weighted~,
    end_criteria?,
    optimization_method?,
    error_accept~,
    use_max_error~,
    max_guesses~,
  )
  let impl_ref : &@interpolations.InterpolationImpl = implementation
  let interpolation = @interpolations.Interpolation::new(
    implementation=Some(impl_ref),
  )
  { implementation, interpolation, }
}

///|
pub fn NoArbSabrInterpolation::alpha(self : NoArbSabrInterpolation) -> Double {
  self.implementation.parameters()[0]
}

///|
pub fn NoArbSabrInterpolation::beta(self : NoArbSabrInterpolation) -> Double {
  self.implementation.parameters()[1]
}

///|
pub fn NoArbSabrInterpolation::nu(self : NoArbSabrInterpolation) -> Double {
  self.implementation.parameters()[2]
}

///|
pub fn NoArbSabrInterpolation::rho(self : NoArbSabrInterpolation) -> Double {
  self.implementation.parameters()[3]
}

///|
pub fn NoArbSabrInterpolation::expiry(self : NoArbSabrInterpolation) -> Double {
  self.implementation.expiry_time()
}

///|
pub fn NoArbSabrInterpolation::forward(self : NoArbSabrInterpolation) -> Double {
  self.implementation.forward().val
}

///|
pub fn NoArbSabrInterpolation::rms_error(
  self : NoArbSabrInterpolation,
) -> Double {
  self.implementation.error()
}

///|
pub fn NoArbSabrInterpolation::max_error(
  self : NoArbSabrInterpolation,
) -> Double {
  self.implementation.max_error()
}

///|
pub fn NoArbSabrInterpolation::end_criteria(
  self : NoArbSabrInterpolation,
) -> @optimization.Type {
  self.implementation.end_criteria()
}

///|
pub fn NoArbSabrInterpolation::interpolation_weights(
  self : NoArbSabrInterpolation,
) -> @linear_algebra.QlArray {
  self.implementation.weights().copy()
}

///|
pub fn NoArbSabrInterpolation::call(
  self : NoArbSabrInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.call(strike, allow_extrapolation~)
}

///| Forward the complete public Interpolation interface.  QuantLib exposes

///| NoArbSabrInterpolation as an Interpolation subclass, so callers must be

///|
/// able to inspect and control the same fitted implementation.
pub fn NoArbSabrInterpolation::as_interpolation(
  self : NoArbSabrInterpolation,
) -> @interpolations.Interpolation {
  self.interpolation.copy()
}

///|
pub fn NoArbSabrInterpolation::allows_extrapolation(
  self : NoArbSabrInterpolation,
) -> Bool {
  self.interpolation.allows_extrapolation()
}

///|
pub fn NoArbSabrInterpolation::enable_extrapolation(
  self : NoArbSabrInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.interpolation.enable_extrapolation(enabled~)
}

///|
pub fn NoArbSabrInterpolation::disable_extrapolation(
  self : NoArbSabrInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.interpolation.disable_extrapolation(disabled~)
}

///|
pub fn NoArbSabrInterpolation::empty(self : NoArbSabrInterpolation) -> Bool {
  self.interpolation.empty()
}

///|
pub fn NoArbSabrInterpolation::primitive_constants(
  self : NoArbSabrInterpolation,
) -> ArrayView[Double] raise @base.QlError {
  self.interpolation.primitive_constants()
}

///|
pub fn NoArbSabrInterpolation::a_coefficients(
  self : NoArbSabrInterpolation,
) -> ArrayView[Double] raise @base.QlError {
  self.interpolation.a_coefficients()
}

///|
pub fn NoArbSabrInterpolation::b_coefficients(
  self : NoArbSabrInterpolation,
) -> ArrayView[Double] raise @base.QlError {
  self.interpolation.b_coefficients()
}

///|
pub fn NoArbSabrInterpolation::c_coefficients(
  self : NoArbSabrInterpolation,
) -> ArrayView[Double] raise @base.QlError {
  self.interpolation.c_coefficients()
}

///|
pub fn NoArbSabrInterpolation::monotonicity_adjustments(
  self : NoArbSabrInterpolation,
) -> ArrayView[Bool] raise @base.QlError {
  self.interpolation.monotonicity_adjustments()
}

///|
pub fn NoArbSabrInterpolation::update_left_condition_value(
  self : NoArbSabrInterpolation,
  value : Double,
) -> Unit raise @base.QlError {
  self.interpolation.update_left_condition_value(value)
}

///|
pub fn NoArbSabrInterpolation::update_right_condition_value(
  self : NoArbSabrInterpolation,
  value : Double,
) -> Unit raise @base.QlError {
  self.interpolation.update_right_condition_value(value)
}

///|
pub fn NoArbSabrInterpolation::is_in_range(
  self : NoArbSabrInterpolation,
  strike : Double,
) -> Bool raise @base.QlError {
  self.interpolation.is_in_range(strike)
}

///|
pub fn NoArbSabrInterpolation::primitive(
  self : NoArbSabrInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.primitive(strike, allow_extrapolation~)
}

///|
pub fn NoArbSabrInterpolation::derivative(
  self : NoArbSabrInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.derivative(strike, allow_extrapolation~)
}

///|
pub fn NoArbSabrInterpolation::second_derivative(
  self : NoArbSabrInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.second_derivative(strike, allow_extrapolation~)
}

///|
pub fn NoArbSabrInterpolation::x_min(
  self : NoArbSabrInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_min()
}

///|
pub fn NoArbSabrInterpolation::x_max(
  self : NoArbSabrInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_max()
}

///|
pub fn NoArbSabrInterpolation::x_values(
  self : NoArbSabrInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.x_values()
}

///|
pub fn NoArbSabrInterpolation::y_values(
  self : NoArbSabrInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.y_values()
}

///|
pub fn NoArbSabrInterpolation::update(
  self : NoArbSabrInterpolation,
) -> Unit raise @base.QlError {
  self.interpolation.update()
}

///|
pub struct NoArbSabr {
  expiry_ : Double
  forward_ : Double
  alpha_ : Double
  beta_ : Double
  nu_ : Double
  rho_ : Double
  alpha_fixed_ : Bool
  beta_fixed_ : Bool
  nu_fixed_ : Bool
  rho_fixed_ : Bool
  vega_weighted_ : Bool
  end_criteria_ : @optimization.EndCriteria?
  optimization_method_ : &@optimization.OptimizationMethod?
  error_accept_ : Double
  use_max_error_ : Bool
  max_guesses_ : Int32
}

///|
pub fn NoArbSabr::new(
  expiry : Double,
  forward : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  alpha_fixed : Bool,
  beta_fixed : Bool,
  nu_fixed : Bool,
  rho_fixed : Bool,
  vega_weighted~ : Bool = false,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 0.0020,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
) -> NoArbSabr {
  {
    expiry_: expiry,
    forward_: forward,
    alpha_: alpha,
    beta_: beta,
    nu_: nu,
    rho_: rho,
    alpha_fixed_: alpha_fixed,
    beta_fixed_: beta_fixed,
    nu_fixed_: nu_fixed,
    rho_fixed_: rho_fixed,
    vega_weighted_: vega_weighted,
    end_criteria_: end_criteria,
    optimization_method_: optimization_method,
    error_accept_: error_accept,
    use_max_error_: use_max_error,
    max_guesses_: max_guesses,
  }
}

///|
pub fn NoArbSabr::interpolate(
  self : NoArbSabr,
  strikes : Array[Double],
  vols : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  let interpolation = NoArbSabrInterpolation::new(
    strikes,
    vols,
    self.expiry_,
    @ref.Ref(self.forward_),
    self.alpha_,
    self.beta_,
    self.nu_,
    self.rho_,
    self.alpha_fixed_,
    self.beta_fixed_,
    self.nu_fixed_,
    self.rho_fixed_,
    vega_weighted=self.vega_weighted_,
    end_criteria?=self.end_criteria_,
    optimization_method?=self.optimization_method_,
    error_accept=self.error_accept_,
    use_max_error=self.use_max_error_,
    max_guesses=self.max_guesses_,
  )
  interpolation.interpolation
}

///|
pub const NO_ARB_SABR_GLOBAL : Bool = true
