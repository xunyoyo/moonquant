// Ported from QuantLib v1.44 ql/experimental/volatility/sviinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
pub fn check_svi_parameters(
  a : Double,
  b : Double,
  sigma : Double,
  rho : Double,
  _m : Double,
  _expiry : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(b >= 0.0, "b must be non negative")
  @base.ql_require(rho.abs() < 1.0, "rho must be in (-1,1)")
  @base.ql_require(sigma > 0.0, "sigma must be positive")
  @base.ql_require(
    a + b * sigma * (1.0 - rho * rho).sqrt() >= 0.0,
    "a + b sigma sqrt(1-rho^2) must be non negative",
  )
  @base.ql_require(
    b * (1.0 + rho.abs()) <= 4.0,
    "b(1+|rho|) must be less than or equal to 4",
  )
}

///|
pub fn svi_total_variance(
  a : Double,
  b : Double,
  sigma : Double,
  rho : Double,
  m : Double,
  log_moneyness : Double,
) -> Double {
  let shifted = log_moneyness - m
  a + b * (rho * shifted + (shifted * shifted + sigma * sigma).sqrt())
}

///|
pub struct SviSpecs(Unit)

///|
pub fn SviSpecs::new() -> SviSpecs {
  SviSpecs(())
}

///|
pub fn SviSpecs::eps1(_self : SviSpecs) -> Double {
  0.000001
}

///|
pub fn SviSpecs::eps2(_self : SviSpecs) -> Double {
  0.999999
}

///|
pub impl @parametric.XABRModel for SviSpecs with fn dimension(_) {
  5
}

///|
pub impl @parametric.XABRModel for SviSpecs with fn default_values(
  self,
  params,
  _,
  _,
  expiry,
  _,
) {
  if @base.is_null(params[2]) {
    params[2] = 0.1
  }
  if @base.is_null(params[3]) {
    params[3] = -0.4
  }
  if @base.is_null(params[4]) {
    params[4] = 0.0
  }
  if @base.is_null(params[1]) {
    params[1] = 2.0 / (1.0 + params[3].abs())
  }
  if @base.is_null(params[0]) {
    let b = params[1]
    let sigma = params[2]
    let rho = params[3]
    let m = params[4]
    params[0] = max_real(
      0.20 * 0.20 * expiry - b * (rho * -m + (-m * -m + sigma * sigma).sqrt()),
      -b * sigma * (1.0 - rho * rho).sqrt() + self.eps1(),
    )
  }
}

///|
pub impl @parametric.XABRModel for SviSpecs with fn guess(
  self,
  values,
  fixed,
  _,
  expiry,
  random,
  _,
) {
  let mut j = 0
  if !fixed[2] {
    values[2] = random[j] + self.eps1()
    j += 1
  }
  if !fixed[3] {
    values[3] = (2.0 * random[j] - 1.0) * self.eps2()
    j += 1
  }
  if !fixed[4] {
    values[4] = 2.0 * random[j] - 1.0
    j += 1
  }
  if !fixed[1] {
    values[1] = random[j] * 4.0 / (1.0 + values[3].abs()) * self.eps2()
    j += 1
  }
  if !fixed[0] {
    values[0] = random[j] * expiry -
      self.eps2() *
      (values[1] * values[2] * (1.0 - values[3] * values[3]).sqrt())
  }
}

///|
pub impl @parametric.XABRModel for SviSpecs with fn inverse(self, y, _, _, _) {
  let x = @linear_algebra.QlArray::new(5)
  x[2] = (y[2] - self.eps1()).sqrt()
  x[3] = @core_math.asin(y[3] / self.eps2())
  x[4] = y[4]
  x[1] = @core_math.tan(
    y[1] / 4.0 * (1.0 + y[3].abs()) / self.eps2() * @base.M_PI -
    @base.M_PI / 2.0,
  )
  x[0] = (y[0] - self.eps1() + y[1] * y[2] * (1.0 - y[3] * y[3]).sqrt()).sqrt()
  x
}

///|
pub impl @parametric.XABRModel for SviSpecs with fn direct(
  self,
  x,
  fixed,
  params,
  _,
) {
  let y = @linear_algebra.QlArray::new(5)
  y[2] = x[2] * x[2] + self.eps1()
  y[3] = @core_math.sin(x[3]) * self.eps2()
  y[4] = x[4]
  y[1] = if fixed[1] {
    params[1]
  } else {
    (@core_math.atan(x[1]) + @base.M_PI / 2.0) /
    @base.M_PI *
    self.eps2() *
    4.0 /
    (1.0 + y[3].abs())
  }
  y[0] = if fixed[0] {
    params[0]
  } else {
    self.eps1() + x[0] * x[0] - y[1] * y[2] * (1.0 - y[3] * y[3]).sqrt()
  }
  y
}

///|
pub impl @parametric.XABRModel for SviSpecs with fn weight(
  _,
  strike,
  forward,
  std_dev,
  _,
) {
  @formulas.black_formula_std_dev_derivative(
    strike,
    forward,
    std_dev,
    discount=1.0,
  )
}

///|
/// Constructs the SVI smile section used by the interpolation model.
pub fn SviSpecs::instance(
  _self : SviSpecs,
  time : Double,
  forward : Double,
  params : @linear_algebra.QlArray,
  _add_params : @linear_algebra.QlArray,
) -> SviSmileSection raise @base.QlError {
  SviSmileSection::with_exercise_time(time, forward, params.iter().collect())
}

///|
pub impl @parametric.XABRModel for SviSpecs with fn instance(
  self,
  time,
  forward,
  params,
  add_params,
) {
  SviSpecs::instance(self, time, forward, params, add_params)
}

///|
pub impl @parametric.XABRModelInstance for SviSmileSection with fn volatility(
  self,
  strike,
  volatility_type,
) raise @base.QlError {
  @vol_base.SmileSection::volatility_as(self, strike, volatility_type)
}

///|
pub const SVI_GLOBAL : Bool = true

///|
pub struct SviInterpolation {
  priv implementation : @parametric.XABRInterpolationImpl
  priv interpolation : @interpolations.Interpolation
}

///|
pub fn SviInterpolation::new(
  strikes : Array[Double],
  volatilities : Array[Double],
  expiry : Double,
  forward : @ref.Ref[Double],
  a : Double,
  b : Double,
  sigma : Double,
  rho : Double,
  m : Double,
  a_is_fixed : Bool,
  b_is_fixed : Bool,
  sigma_is_fixed : Bool,
  rho_is_fixed : Bool,
  m_is_fixed : Bool,
  vega_weighted~ : Bool = true,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 0.0020,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
) -> SviInterpolation raise @base.QlError {
  let implementation = @parametric.XABRInterpolationImpl::new(
    strikes,
    volatilities,
    SviSpecs::new(),
    expiry,
    forward,
    @linear_algebra.QlArray::from_iter([a, b, sigma, rho, m].iter()),
    [a_is_fixed, b_is_fixed, sigma_is_fixed, rho_is_fixed, m_is_fixed],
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
pub fn SviInterpolation::as_interpolation(
  self : SviInterpolation,
) -> @interpolations.Interpolation {
  self.interpolation.copy()
}

///|
pub fn SviInterpolation::a(self : SviInterpolation) -> Double {
  self.implementation.parameters()[0]
}

///|
pub fn SviInterpolation::b(self : SviInterpolation) -> Double {
  self.implementation.parameters()[1]
}

///|
pub fn SviInterpolation::sigma(self : SviInterpolation) -> Double {
  self.implementation.parameters()[2]
}

///|
pub fn SviInterpolation::rho(self : SviInterpolation) -> Double {
  self.implementation.parameters()[3]
}

///|
pub fn SviInterpolation::m(self : SviInterpolation) -> Double {
  self.implementation.parameters()[4]
}

///|
pub fn SviInterpolation::expiry(self : SviInterpolation) -> Double {
  self.implementation.expiry_time()
}

///|
pub fn SviInterpolation::forward(self : SviInterpolation) -> Double {
  self.implementation.forward().val
}

///|
pub fn SviInterpolation::rms_error(self : SviInterpolation) -> Double {
  self.implementation.error()
}

///|
pub fn SviInterpolation::max_error(self : SviInterpolation) -> Double {
  self.implementation.max_error()
}

///|
pub fn SviInterpolation::end_criteria(
  self : SviInterpolation,
) -> @optimization.Type {
  self.implementation.end_criteria()
}

///|
pub fn SviInterpolation::interpolation_weights(
  self : SviInterpolation,
) -> @linear_algebra.QlArray {
  self.implementation.weights().copy()
}

///|
pub fn SviInterpolation::update(
  self : SviInterpolation,
) -> Unit raise @base.QlError {
  self.interpolation.update()
}

///|
pub fn SviInterpolation::call(
  self : SviInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.call(strike, allow_extrapolation~)
}

///|
pub fn SviInterpolation::derivative(
  self : SviInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.derivative(strike, allow_extrapolation~)
}

///|
pub fn SviInterpolation::second_derivative(
  self : SviInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.second_derivative(strike, allow_extrapolation~)
}

///|
pub fn SviInterpolation::primitive(
  self : SviInterpolation,
  strike : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation.primitive(strike, allow_extrapolation~)
}

///|
pub fn SviInterpolation::x_min(
  self : SviInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_min()
}

///|
pub fn SviInterpolation::x_max(
  self : SviInterpolation,
) -> Double raise @base.QlError {
  self.interpolation.x_max()
}

///|
pub fn SviInterpolation::x_values(
  self : SviInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.x_values()
}

///|
pub fn SviInterpolation::y_values(
  self : SviInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation.y_values()
}

///|
pub fn SviInterpolation::is_in_range(
  self : SviInterpolation,
  strike : Double,
) -> Bool raise @base.QlError {
  self.interpolation.is_in_range(strike)
}

///|
pub fn SviInterpolation::enable_extrapolation(
  self : SviInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.interpolation.enable_extrapolation(enabled~)
}

///|
pub fn SviInterpolation::disable_extrapolation(
  self : SviInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.interpolation.disable_extrapolation(disabled~)
}

///|
pub fn SviInterpolation::allows_extrapolation(self : SviInterpolation) -> Bool {
  self.interpolation.allows_extrapolation()
}

///|
pub fn SviInterpolation::empty(self : SviInterpolation) -> Bool {
  self.interpolation.empty()
}

///|
pub struct Svi {
  priv expiry : Double
  priv forward : Double
  priv a : Double
  priv b : Double
  priv sigma : Double
  priv rho : Double
  priv m : Double
  priv a_is_fixed : Bool
  priv b_is_fixed : Bool
  priv sigma_is_fixed : Bool
  priv rho_is_fixed : Bool
  priv m_is_fixed : Bool
  priv vega_weighted : Bool
  priv end_criteria : @optimization.EndCriteria?
  priv optimization_method : &@optimization.OptimizationMethod?
  priv error_accept : Double
  priv use_max_error : Bool
  priv max_guesses : Int32
}

///|
pub fn Svi::new(
  expiry : Double,
  forward : Double,
  a : Double,
  b : Double,
  sigma : Double,
  rho : Double,
  m : Double,
  a_is_fixed : Bool,
  b_is_fixed : Bool,
  sigma_is_fixed : Bool,
  rho_is_fixed : Bool,
  m_is_fixed : Bool,
  vega_weighted~ : Bool = false,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 0.0020,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
) -> Svi {
  {
    expiry,
    forward,
    a,
    b,
    sigma,
    rho,
    m,
    a_is_fixed,
    b_is_fixed,
    sigma_is_fixed,
    rho_is_fixed,
    m_is_fixed,
    vega_weighted,
    end_criteria,
    optimization_method,
    error_accept,
    use_max_error,
    max_guesses,
  }
}

///|
pub fn Svi::interpolate(
  self : Svi,
  strikes : Array[Double],
  volatilities : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  SviInterpolation::new(
    strikes,
    volatilities,
    self.expiry,
    @ref.Ref(self.forward),
    self.a,
    self.b,
    self.sigma,
    self.rho,
    self.m,
    self.a_is_fixed,
    self.b_is_fixed,
    self.sigma_is_fixed,
    self.rho_is_fixed,
    self.m_is_fixed,
    vega_weighted=self.vega_weighted,
    end_criteria?=self.end_criteria,
    optimization_method?=self.optimization_method,
    error_accept=self.error_accept,
    use_max_error=self.use_max_error,
    max_guesses=self.max_guesses,
  ).as_interpolation()
}
