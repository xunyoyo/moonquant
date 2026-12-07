// Ported from QuantLib v1.44 ql/math/interpolations/sabrinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2014 Peter Caspers

///|
/// Concrete SABR model operations used by the generic XABR calibration.
pub struct SABRSpecs(Unit)

///|
pub fn SABRSpecs::new() -> SABRSpecs {
  SABRSpecs(())
}

///|
struct SABRWrapper {
  priv expiry_time : Double
  priv forward : @ref.Ref[Double]
  priv parameters : @linear_algebra.QlArray
  priv shift : Double
}

///|
pub impl XABRModel for SABRSpecs with fn dimension(_) {
  4
}

///|
pub impl XABRModel for SABRSpecs with fn default_values(
  _,
  parameters,
  _,
  forward,
  _,
  add_parameters,
) {
  if @base.is_null(parameters[1]) {
    parameters.set(1, 0.5)
  }
  if @base.is_null(parameters[0]) {
    let shift = if add_parameters.length() == 0 {
      0.0
    } else {
      add_parameters[0]
    }
    let beta = parameters[1]
    let scale = if beta < 0.9999 {
      @core_math.pow(forward + shift, 1.0 - beta)
    } else {
      1.0
    }
    parameters.set(0, 0.2 * scale)
  }
  if @base.is_null(parameters[2]) {
    parameters.set(2, 0.4.sqrt())
  }
  if @base.is_null(parameters[3]) {
    parameters.set(3, 0.0)
  }
}

///|
pub impl XABRModel for SABRSpecs with fn instance(
  _,
  expiry_time,
  forward,
  parameters,
  add_parameters,
) {
  SABRWrapper::new(expiry_time, @ref.Ref(forward), parameters, add_parameters)
}

///|
pub impl XABRModel for SABRSpecs with fn instance_with_forward(
  _,
  expiry_time,
  forward,
  parameters,
  add_parameters,
) {
  SABRWrapper::new(expiry_time, forward, parameters, add_parameters)
}

///|
/// Constructs a shifted SABR evaluator over a live forward and parameter vector.
fn SABRWrapper::new(
  expiry_time : Double,
  forward : @ref.Ref[Double],
  parameters : @linear_algebra.QlArray,
  add_parameters : @linear_algebra.QlArray,
) -> SABRWrapper raise @base.QlError {
  let shift = if add_parameters.length() == 0 { 0.0 } else { add_parameters[0] }
  @base.ql_require(
    forward.val + shift > 0.0,
    "forward+shift must be positive: \{forward.val} with shift \{shift} not allowed",
  )
  @base.ql_require(parameters.length() >= 4, "SABR requires four parameters")
  validate_sabr_parameters(
    parameters[0],
    parameters[1],
    parameters[2],
    parameters[3],
  )
  { expiry_time, forward, parameters, shift, }
}

///|
pub impl XABRModel for SABRSpecs with fn weight(
  _,
  strike,
  forward,
  std_dev,
  add_parameters,
) {
  let shift = if add_parameters.length() == 0 { 0.0 } else { add_parameters[0] }
  @formulas.black_formula_std_dev_derivative(
    strike,
    forward,
    std_dev,
    displacement=shift,
  )
}

///|
pub impl XABRModel for SABRSpecs with fn guess(
  _,
  values,
  fixed,
  forward,
  _,
  sequence,
  add_parameters,
) {
  let mut j = 0
  if !fixed[1] {
    values.set(1, (1.0 - 2.0e-6) * sequence[j] + 1.0e-6)
    j += 1
  }
  if !fixed[0] {
    values.set(0, (1.0 - 2.0e-6) * sequence[j] + 1.0e-6)
    j += 1
    if values[1] < 0.999 {
      let shift = if add_parameters.length() == 0 {
        0.0
      } else {
        add_parameters[0]
      }
      values.set(
        0,
        values[0] * @core_math.pow(forward + shift, 1.0 - values[1]),
      )
    }
  }
  if !fixed[2] {
    values.set(2, 1.5 * sequence[j] + 1.0e-6)
    j += 1
  }
  if !fixed[3] {
    values.set(3, (2.0 * sequence[j] - 1.0) * (1.0 - 1.0e-6))
  }
}

///|
pub fn SABRSpecs::eps1(_self : SABRSpecs) -> Double {
  1.0e-7
}

///|
pub fn SABRSpecs::eps2(_self : SABRSpecs) -> Double {
  0.9999
}

///|
pub fn SABRSpecs::dilation_factor(_self : SABRSpecs) -> Double {
  0.001
}

///|
pub impl XABRModel for SABRSpecs with fn inverse(self, y, _, _, _) {
  let result = @linear_algebra.QlArray::new(4)
  let eps1 = self.eps1()
  let eps2 = self.eps2()
  result.set(
    0,
    if y[0] < 25.0 + eps1 {
      (y[0] - eps1).sqrt()
    } else {
      (y[0] - eps1 + 25.0) / 10.0
    },
  )
  result.set(1, (-@core_math.ln(y[1])).sqrt())
  result.set(
    2,
    if y[2] < 25.0 + eps1 {
      (y[2] - eps1).sqrt()
    } else {
      (y[2] - eps1 + 25.0) / 10.0
    },
  )
  result.set(3, @core_math.asin(y[3] / eps2))
  result
}

///|
pub impl XABRModel for SABRSpecs with fn direct(self, x, _, _, _) {
  let result = @linear_algebra.QlArray::new(4)
  let eps1 = self.eps1()
  let eps2 = self.eps2()
  result.set(
    0,
    if x[0].abs() < 5.0 {
      x[0] * x[0] + eps1
    } else {
      10.0 * x[0].abs() - 25.0 + eps1
    },
  )
  let beta_limit = (-@core_math.ln(eps1)).sqrt()
  result.set(
    1,
    if x[1].abs() < beta_limit {
      @core_math.exp(-(x[1] * x[1]))
    } else {
      eps1
    },
  )
  result.set(
    2,
    if x[2].abs() < 5.0 {
      x[2] * x[2] + eps1
    } else {
      10.0 * x[2].abs() - 25.0 + eps1
    },
  )
  result.set(
    3,
    if x[3].abs() < 2.5 * @base.M_PI {
      eps2 * @core_math.sin(x[3])
    } else if x[3] > 0.0 {
      eps2
    } else {
      -eps2
    },
  )
  result
}

///|
fn SABRWrapper::volatility(
  self : SABRWrapper,
  strike : Double,
  volatility_type : @volatility.VolatilityType,
) -> Double raise @base.QlError {
  shifted_sabr_volatility(
    strike,
    self.forward.val,
    self.expiry_time,
    self.parameters[0],
    self.parameters[1],
    self.parameters[2],
    self.parameters[3],
    self.shift,
    volatility_type~,
  )
}

///|
pub impl XABRModelInstance for SABRWrapper with fn volatility(
  self,
  strike,
  volatility_type,
) {
  self.volatility(strike, volatility_type)
}

///|
/// SABR smile interpolation with access to the calibrated SABR coefficients.
pub struct SABRInterpolation {
  priv implementation : XABRInterpolationImpl
  priv interpolation : @interpolations.Interpolation
}

///|
/// Creates a SABR interpolation. Call `update` to calibrate the parameters.
pub fn SABRInterpolation::new(
  strikes : Array[Double],
  volatilities : Array[Double],
  expiry : Double,
  forward : @ref.Ref[Double],
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  alpha_is_fixed : Bool,
  beta_is_fixed : Bool,
  nu_is_fixed : Bool,
  rho_is_fixed : Bool,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 0.002,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
  shift~ : Double = 0.0,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
) -> SABRInterpolation raise @base.QlError {
  let add_parameters = @linear_algebra.QlArray::new(1)
  add_parameters.set(0, shift)
  let implementation = XABRInterpolationImpl::new(
    strikes,
    volatilities,
    SABRSpecs::new(),
    expiry,
    forward,
    @linear_algebra.QlArray::from_iter([alpha, beta, nu, rho].iter()),
    [alpha_is_fixed, beta_is_fixed, nu_is_fixed, rho_is_fixed],
    vega_weighted~,
    end_criteria?,
    optimization_method?,
    error_accept~,
    use_max_error~,
    max_guesses~,
    add_parameters~,
    volatility_type~,
  )
  let implementation_ref : &@interpolations.InterpolationImpl = implementation
  let interpolation = @interpolations.Interpolation::new(
    implementation=Some(implementation_ref),
  )
  { implementation, interpolation, }
}

///|
/// Returns the underlying general-purpose interpolation.
pub fn SABRInterpolation::as_interpolation(
  self : SABRInterpolation,
) -> @interpolations.Interpolation {
  self.interpolation.copy()
}

///|
/// Calibrates free parameters and refreshes the reported errors and weights.
pub fn SABRInterpolation::update(
  self : SABRInterpolation,
) -> Unit raise @base.QlError {
  self.interpolation.update()
}

///|
/// Evaluates the smile through the common range-checked interpolation.
pub fn SABRInterpolation::call(
  self : SABRInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.call(strike, allow_extrapolation~)
}

///|
pub fn SABRInterpolation::primitive(
  self : SABRInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.primitive(strike, allow_extrapolation~)
}

///|
pub fn SABRInterpolation::derivative(
  self : SABRInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.derivative(strike, allow_extrapolation~)
}

///|
pub fn SABRInterpolation::second_derivative(
  self : SABRInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.second_derivative(strike, allow_extrapolation~)
}

///|
pub fn SABRInterpolation::x_min(
  self : SABRInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_min()
}

///|
pub fn SABRInterpolation::x_max(
  self : SABRInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_max()
}

///|
pub fn SABRInterpolation::x_values(
  self : SABRInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.x_values()
}

///|
pub fn SABRInterpolation::y_values(
  self : SABRInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.y_values()
}

///|
pub fn SABRInterpolation::is_in_range(
  self : SABRInterpolation,
  strike : Double,
) -> Bool raise @base.QlError {
  self.interpolation.is_in_range(strike)
}

///|
pub fn SABRInterpolation::empty(self : SABRInterpolation) -> Bool {
  self.interpolation.empty()
}

///|
pub fn SABRInterpolation::allows_extrapolation(
  self : SABRInterpolation,
) -> Bool {
  self.interpolation.allows_extrapolation()
}

///|
pub fn SABRInterpolation::enable_extrapolation(
  self : SABRInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.interpolation.enable_extrapolation(enabled~)
}

///|
pub fn SABRInterpolation::disable_extrapolation(
  self : SABRInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.interpolation.disable_extrapolation(disabled~)
}

///|
pub fn SABRInterpolation::expiry(self : SABRInterpolation) -> Double {
  self.implementation.expiry_time()
}

///|
pub fn SABRInterpolation::forward(self : SABRInterpolation) -> Double {
  self.implementation.forward().val
}

///|
pub fn SABRInterpolation::alpha(self : SABRInterpolation) -> Double {
  self.implementation.parameters()[0]
}

///|
pub fn SABRInterpolation::beta(self : SABRInterpolation) -> Double {
  self.implementation.parameters()[1]
}

///|
pub fn SABRInterpolation::nu(self : SABRInterpolation) -> Double {
  self.implementation.parameters()[2]
}

///|
pub fn SABRInterpolation::rho(self : SABRInterpolation) -> Double {
  self.implementation.parameters()[3]
}

///|
pub fn SABRInterpolation::rms_error(self : SABRInterpolation) -> Double {
  self.implementation.error()
}

///|
pub fn SABRInterpolation::max_error(self : SABRInterpolation) -> Double {
  self.implementation.max_error()
}

///|
/// Returns a copy of the weights to preserve the const-reference contract (K0033).
pub fn SABRInterpolation::interpolation_weights(
  self : SABRInterpolation,
) -> @linear_algebra.QlArray {
  self.implementation.weights().copy()
}

///|
pub fn SABRInterpolation::end_criteria(
  self : SABRInterpolation,
) -> @optimization.Type {
  self.implementation.end_criteria()
}

///|
/// SABR interpolation factory and traits.
pub struct SABR {
  priv expiry : Double
  priv forward : Double
  priv alpha : Double
  priv beta : Double
  priv nu : Double
  priv rho : Double
  priv alpha_is_fixed : Bool
  priv beta_is_fixed : Bool
  priv nu_is_fixed : Bool
  priv rho_is_fixed : Bool
  priv vega_weighted : Bool
  priv end_criteria : @optimization.EndCriteria?
  priv optimization_method : &@optimization.OptimizationMethod?
  priv error_accept : Double
  priv use_max_error : Bool
  priv max_guesses : Int32
  priv shift : Double
}

///|
pub const SABR_GLOBAL : Bool = true

///|
/// Creates a SABR interpolation factory.
pub fn SABR::new(
  expiry : Double,
  forward : Double,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  alpha_is_fixed : Bool,
  beta_is_fixed : Bool,
  nu_is_fixed : Bool,
  rho_is_fixed : Bool,
  vega_weighted~ : Bool = false,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 0.002,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
  shift~ : Double = 0.0,
) -> SABR {
  {
    expiry,
    forward,
    alpha,
    beta,
    nu,
    rho,
    alpha_is_fixed,
    beta_is_fixed,
    nu_is_fixed,
    rho_is_fixed,
    vega_weighted,
    end_criteria,
    optimization_method,
    error_accept,
    use_max_error,
    max_guesses,
    shift,
  }
}

///|
/// Builds the interpolation configured by this factory.
pub fn SABR::interpolate(
  self : SABR,
  strikes : Array[Double],
  volatilities : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  let interpolation = SABRInterpolation::new(
    strikes,
    volatilities,
    self.expiry,
    @ref.Ref(self.forward),
    self.alpha,
    self.beta,
    self.nu,
    self.rho,
    self.alpha_is_fixed,
    self.beta_is_fixed,
    self.nu_is_fixed,
    self.rho_is_fixed,
    vega_weighted=self.vega_weighted,
    end_criteria?=self.end_criteria,
    optimization_method?=self.optimization_method,
    error_accept=self.error_accept,
    use_max_error=self.use_max_error,
    max_guesses=self.max_guesses,
    shift=self.shift,
  )
  interpolation.as_interpolation()
}
