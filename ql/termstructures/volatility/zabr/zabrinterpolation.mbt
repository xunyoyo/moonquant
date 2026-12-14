// Ported from QuantLib v1.44 ql/math/interpolations/zabrinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath

///|
/// Supplies the five-parameter ZABR model to XABR calibration.
pub struct ZabrSpecs {
  priv evaluation : ZabrEvaluation
}

///|
pub fn ZabrSpecs::new(evaluation : ZabrEvaluation) -> ZabrSpecs {
  { evaluation, }
}

///|
pub impl @parametric.XABRModel for ZabrSpecs with fn dimension(_) {
  5
}

///|
pub fn ZabrSpecs::eps(_self : ZabrSpecs) -> Double {
  1.0e-6
}

///|
pub fn ZabrSpecs::eps1(_self : ZabrSpecs) -> Double {
  1.0e-7
}

///|
pub fn ZabrSpecs::eps2(_self : ZabrSpecs) -> Double {
  0.9999
}

///|
pub fn ZabrSpecs::dilation_factor(_self : ZabrSpecs) -> Double {
  0.001
}

///|
pub impl @parametric.XABRModel for ZabrSpecs with fn default_values(
  _,
  parameters,
  _,
  forward,
  _,
  _,
) {
  if @base.is_null(parameters[1]) {
    parameters[1] = 0.5
  }
  if @base.is_null(parameters[0]) {
    let beta = parameters[1]
    let scale = if beta < 0.9999 {
      @core_math.pow(forward, 1.0 - beta)
    } else {
      1.0
    }
    parameters[0] = 0.2 * scale
  }
  if @base.is_null(parameters[2]) {
    parameters[2] = 0.4.sqrt()
  }
  if @base.is_null(parameters[3]) {
    parameters[3] = 0.0
  }
  if @base.is_null(parameters[4]) {
    parameters[4] = 1.0
  }
}

///|
pub impl @parametric.XABRModel for ZabrSpecs with fn guess(
  _,
  values,
  fixed,
  forward,
  _,
  sequence,
  _,
) {
  let mut j = 0
  if !fixed[1] {
    values[1] = (1.0 - 2.0e-6) * sequence[j] + 1.0e-6
    j += 1
  }
  if !fixed[0] {
    values[0] = (1.0 - 2.0e-6) * sequence[j] + 1.0e-6
    j += 1
    if values[1] < 0.999 {
      values[0] = values[0] * @core_math.pow(forward, 1.0 - values[1])
    }
  }
  if !fixed[2] {
    values[2] = 1.5 * sequence[j] + 1.0e-6
    j += 1
  }
  if !fixed[3] {
    values[3] = (2.0 * sequence[j] - 1.0) * (1.0 - 1.0e-6)
    j += 1
  }
  if !fixed[4] {
    values[4] = sequence[j] * 2.0
  }
}

///|
pub impl @parametric.XABRModel for ZabrSpecs with fn inverse(self, y, _, _, _) {
  let eps1 = self.eps1()
  let alpha = if y[0] < 25.0 + eps1 {
    (y[0] - eps1).sqrt()
  } else {
    (y[0] - eps1 + 25.0) / 10.0
  }
  @linear_algebra.QlArray::from_buffer([
    alpha,
    (-@core_math.ln(y[1])).sqrt(),
    @core_math.tan(@base.M_PI * (y[2] / 5.0 - 0.5)),
    @core_math.asin(y[3] / self.eps2()),
    @core_math.tan(@base.M_PI * (y[4] / 1.9 - 0.5)),
  ])
}

///|
pub impl @parametric.XABRModel for ZabrSpecs with fn direct(self, x, _, _, _) {
  let eps1 = self.eps1()
  let eps2 = self.eps2()
  let alpha = if x[0].abs() < 5.0 {
    x[0] * x[0] + eps1
  } else {
    10.0 * x[0].abs() - 25.0 + eps1
  }
  let beta = if x[1].abs() < (-@core_math.ln(eps1)).sqrt() {
    @core_math.exp(-(x[1] * x[1]))
  } else {
    eps1
  }
  let nu = (@core_math.atan(x[2]) / @base.M_PI + 0.5) * 5.0
  let rho = if x[3].abs() < 2.5 * @base.M_PI {
    eps2 * @core_math.sin(x[3])
  } else if x[3] > 0.0 {
    eps2
  } else {
    -eps2
  }
  let gamma = (@core_math.atan(x[4]) / @base.M_PI + 0.5) * 1.9
  @linear_algebra.QlArray::from_buffer([alpha, beta, nu, rho, gamma])
}

///|
pub impl @parametric.XABRModel for ZabrSpecs with fn weight(
  _,
  strike,
  forward,
  std_dev,
  _,
) {
  @formulas.black_formula_std_dev_derivative(strike, forward, std_dev)
}

///|
pub impl @parametric.XABRModel for ZabrSpecs with fn instance(
  self,
  expiry,
  forward,
  parameters,
  _,
) {
  let values = parameters.iter().collect()
  ZabrSmileSection::with_exercise_time(expiry, forward, values, self.evaluation)
}

///|
pub impl @parametric.XABRModelInstance for ZabrSmileSection with fn volatility(
  self,
  strike,
  volatility_type,
) {
  @volatility.SmileSection::volatility_as(self, strike, volatility_type)
}

///|
/// ZABR smile interpolation with access to the calibrated parameters.
pub struct ZabrInterpolation {
  priv implementation : @parametric.XABRInterpolationImpl
  priv interpolation : @interpolations.Interpolation
}

///|
/// Creates the interpolation with the initial parameters. Call `update` to
/// calibrate free parameters and calculate the error and weight diagnostics.
pub fn ZabrInterpolation::new(
  strikes : Array[Double],
  volatilities : Array[Double],
  expiry : Double,
  forward : @ref.Ref[Double],
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  gamma : Double,
  alpha_is_fixed : Bool,
  beta_is_fixed : Bool,
  nu_is_fixed : Bool,
  rho_is_fixed : Bool,
  gamma_is_fixed : Bool,
  evaluation : ZabrEvaluation,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 0.002,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
) -> ZabrInterpolation raise @base.QlError {
  let implementation = @parametric.XABRInterpolationImpl::new(
    strikes,
    volatilities,
    ZabrSpecs::new(evaluation),
    expiry,
    forward,
    @linear_algebra.QlArray::from_buffer([alpha, beta, nu, rho, gamma]),
    [alpha_is_fixed, beta_is_fixed, nu_is_fixed, rho_is_fixed, gamma_is_fixed],
    vega_weighted~,
    end_criteria?,
    optimization_method?,
    error_accept~,
    use_max_error~,
    max_guesses~,
  )
  let implementation_ref : &@interpolations.InterpolationImpl = implementation
  let interpolation = @interpolations.Interpolation::new(
    implementation=Some(implementation_ref),
  )
  { implementation, interpolation, }
}

///|
/// Copies the interpolation wrapper while sharing the calibrated model.
pub fn ZabrInterpolation::as_interpolation(
  self : ZabrInterpolation,
) -> @interpolations.Interpolation {
  self.interpolation.copy()
}

///|
pub fn ZabrInterpolation::update(
  self : ZabrInterpolation,
) -> Unit raise @base.QlError {
  self.interpolation.update()
}

///|
pub fn ZabrInterpolation::call(
  self : ZabrInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.call(strike, allow_extrapolation~)
}

///|
pub fn ZabrInterpolation::primitive(
  self : ZabrInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.primitive(strike, allow_extrapolation~)
}

///|
pub fn ZabrInterpolation::derivative(
  self : ZabrInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.derivative(strike, allow_extrapolation~)
}

///|
pub fn ZabrInterpolation::second_derivative(
  self : ZabrInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.second_derivative(strike, allow_extrapolation~)
}

///|
pub fn ZabrInterpolation::x_min(
  self : ZabrInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_min()
}

///|
pub fn ZabrInterpolation::x_max(
  self : ZabrInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_max()
}

///|
pub fn ZabrInterpolation::x_values(
  self : ZabrInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.x_values()
}

///|
pub fn ZabrInterpolation::y_values(
  self : ZabrInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.y_values()
}

///|
pub fn ZabrInterpolation::is_in_range(
  self : ZabrInterpolation,
  strike : Double,
) -> Bool raise @base.QlError {
  self.interpolation.is_in_range(strike)
}

///|
pub fn ZabrInterpolation::empty(self : ZabrInterpolation) -> Bool {
  self.interpolation.empty()
}

///|
pub fn ZabrInterpolation::allows_extrapolation(
  self : ZabrInterpolation,
) -> Bool {
  self.interpolation.allows_extrapolation()
}

///|
pub fn ZabrInterpolation::enable_extrapolation(
  self : ZabrInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.interpolation.enable_extrapolation(enabled~)
}

///|
pub fn ZabrInterpolation::disable_extrapolation(
  self : ZabrInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.interpolation.disable_extrapolation(disabled~)
}

///|
pub fn ZabrInterpolation::expiry(self : ZabrInterpolation) -> Double {
  self.implementation.expiry_time()
}

///|
pub fn ZabrInterpolation::forward(self : ZabrInterpolation) -> Double {
  self.implementation.forward().val
}

///|
pub fn ZabrInterpolation::alpha(self : ZabrInterpolation) -> Double {
  self.implementation.parameters()[0]
}

///|
pub fn ZabrInterpolation::beta(self : ZabrInterpolation) -> Double {
  self.implementation.parameters()[1]
}

///|
pub fn ZabrInterpolation::nu(self : ZabrInterpolation) -> Double {
  self.implementation.parameters()[2]
}

///|
pub fn ZabrInterpolation::rho(self : ZabrInterpolation) -> Double {
  self.implementation.parameters()[3]
}

///|
pub fn ZabrInterpolation::gamma(self : ZabrInterpolation) -> Double {
  self.implementation.parameters()[4]
}

///|
pub fn ZabrInterpolation::rms_error(self : ZabrInterpolation) -> Double {
  self.implementation.error()
}

///|
pub fn ZabrInterpolation::max_error(self : ZabrInterpolation) -> Double {
  self.implementation.max_error()
}

///|
/// Copies the weights to preserve the const-reference contract (K0033).
pub fn ZabrInterpolation::interpolation_weights(
  self : ZabrInterpolation,
) -> @linear_algebra.QlArray {
  self.implementation.weights().copy()
}

///|
pub fn ZabrInterpolation::end_criteria(
  self : ZabrInterpolation,
) -> @optimization.Type {
  self.implementation.end_criteria()
}

///|
/// ZABR interpolation factory.
pub struct Zabr {
  priv expiry : Double
  priv forward : Double
  priv alpha : Double
  priv beta : Double
  priv nu : Double
  priv rho : Double
  priv gamma : Double
  priv alpha_is_fixed : Bool
  priv beta_is_fixed : Bool
  priv nu_is_fixed : Bool
  priv rho_is_fixed : Bool
  priv gamma_is_fixed : Bool
  priv evaluation : ZabrEvaluation
  priv vega_weighted : Bool
  priv end_criteria : @optimization.EndCriteria?
  priv optimization_method : &@optimization.OptimizationMethod?
  priv error_accept : Double
  priv use_max_error : Bool
  priv max_guesses : Int32
}

///|
pub const ZABR_GLOBAL : Bool = true

///|
pub fn Zabr::new(
  expiry : Double,
  forward : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  gamma : Double,
  alpha_is_fixed : Bool,
  beta_is_fixed : Bool,
  nu_is_fixed : Bool,
  rho_is_fixed : Bool,
  gamma_is_fixed : Bool,
  evaluation : ZabrEvaluation,
  vega_weighted~ : Bool = false,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 0.002,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
) -> Zabr {
  {
    expiry,
    forward,
    alpha,
    beta,
    nu,
    rho,
    gamma,
    alpha_is_fixed,
    beta_is_fixed,
    nu_is_fixed,
    rho_is_fixed,
    gamma_is_fixed,
    evaluation,
    vega_weighted,
    end_criteria,
    optimization_method,
    error_accept,
    use_max_error,
    max_guesses,
  }
}

///|
pub fn Zabr::interpolate(
  self : Zabr,
  strikes : Array[Double],
  volatilities : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  ZabrInterpolation::new(
    strikes,
    volatilities,
    self.expiry,
    @ref.Ref(self.forward),
    self.alpha,
    self.beta,
    self.nu,
    self.rho,
    self.gamma,
    self.alpha_is_fixed,
    self.beta_is_fixed,
    self.nu_is_fixed,
    self.rho_is_fixed,
    self.gamma_is_fixed,
    self.evaluation,
    vega_weighted=self.vega_weighted,
    end_criteria?=self.end_criteria,
    optimization_method?=self.optimization_method,
    error_accept=self.error_accept,
    use_max_error=self.use_max_error,
    max_guesses=self.max_guesses,
  ).as_interpolation()
}
