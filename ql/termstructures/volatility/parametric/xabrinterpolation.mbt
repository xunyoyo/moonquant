// Ported from QuantLib v1.44 ql/math/interpolations/xabrinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2014 Peter Caspers

///|
/// The operations supplied by a concrete XABR model.
/// C++ provides them as static members of the template parameter.
pub(open) trait XABRModel {
  fn dimension(Self) -> Int32
  fn default_values(
    Self,
    @linear_algebra.QlArray,
    Array[Bool],
    Double,
    Double,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError
  fn instance(
    Self,
    Double,
    Double,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> &XABRModelInstance raise @base.QlError
  // Models that retain the forward can override this constructor.
  fn instance_with_forward(
    Self,
    Double,
    @ref.Ref[Double],
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> &XABRModelInstance raise @base.QlError = _
  fn weight(Self, Double, Double, Double, @linear_algebra.QlArray) -> Double raise @base.QlError
  fn guess(
    Self,
    @linear_algebra.QlArray,
    Array[Bool],
    Double,
    Double,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError
  fn inverse(
    Self,
    @linear_algebra.QlArray,
    Array[Bool],
    @linear_algebra.QlArray,
    Double,
  ) -> @linear_algebra.QlArray raise @base.QlError
  fn direct(
    Self,
    @linear_algebra.QlArray,
    Array[Bool],
    @linear_algebra.QlArray,
    Double,
  ) -> @linear_algebra.QlArray raise @base.QlError
}

///|
impl XABRModel with fn instance_with_forward(
  self,
  expiry_time,
  forward,
  parameters,
  add_parameters,
) {
  self.instance(expiry_time, forward.val, parameters, add_parameters)
}

///|
/// The volatility function created by an XABR model.
pub(open) trait XABRModelInstance {
  fn volatility(Self, Double, @volatility.VolatilityType) -> Double raise @base.QlError
}

///|
/// Shared expiry, forward, parameter, and calibration result state.
pub(all) struct XABRCoeffHolder {
  model : &XABRModel
  mut expiry_time : Double
  forward : @ref.Ref[Double]
  parameters : @linear_algebra.QlArray
  parameter_is_fixed : Array[Bool]
  mut weights : @linear_algebra.QlArray
  mut error : Double
  mut max_error : Double
  mut end_criteria : @optimization.Type
  mut model_instance : &XABRModelInstance
  mut add_parameters : @linear_algebra.QlArray
}

///|
/// Constructs the holder and applies the model's initial parameter defaults.
pub fn XABRCoeffHolder::new(
  model : &XABRModel,
  expiry_time : Double,
  forward : @ref.Ref[Double],
  parameters : @linear_algebra.QlArray,
  parameter_is_fixed : Array[Bool],
  add_parameters? : @linear_algebra.QlArray,
) -> XABRCoeffHolder raise @base.QlError {
  let add_parameters = match add_parameters {
    Some(values) => values.copy()
    None => @linear_algebra.QlArray::new(0)
  }
  let parameters = parameters.copy()
  @base.ql_require(
    expiry_time > 0.0,
    "expiry time must be positive: {expiry_time} not allowed",
  )
  @base.ql_require(
    parameters.length() == model.dimension(),
    "wrong number of parameters ({parameters.length()}), should be {model.dimension()}",
  )
  @base.ql_require(
    parameter_is_fixed.length() == model.dimension(),
    "wrong number of fixed parameters flags ({parameter_is_fixed.length()}), should be {model.dimension()}",
  )
  let fixed = parameter_is_fixed.copy()
  for i in 0..<parameters.length() {
    if parameters[i] == @base.null() {
      fixed[i] = false
    }
  }
  model.default_values(
    parameters,
    fixed,
    forward.val,
    expiry_time,
    add_parameters,
  )
  let holder = {
    model,
    expiry_time,
    forward,
    parameters,
    parameter_is_fixed: fixed,
    weights: @linear_algebra.QlArray::new(0),
    error: @base.null(),
    max_error: @base.null(),
    end_criteria: @optimization.Type::None,
    model_instance: model.instance_with_forward(
      expiry_time, forward, parameters, add_parameters,
    ),
    add_parameters,
  }
  holder.update_model_instance()
  holder
}

///|
/// Rebuilds the model instance after parameters change.
pub fn XABRCoeffHolder::update_model_instance(
  self : XABRCoeffHolder,
) -> Unit raise @base.QlError {
  self.model_instance = self.model.instance_with_forward(
    self.expiry_time,
    self.forward,
    self.parameters,
    self.add_parameters,
  )
}

///|
/// Calibration interpolation implementation for SABR-style models.
pub struct XABRInterpolationImpl {
  priv samples : @interpolations.TemplateImpl
  priv holder : XABRCoeffHolder
  priv end_criteria : @optimization.EndCriteria
  priv optimization_method : &@optimization.OptimizationMethod
  priv error_accept : Double
  priv use_max_error : Bool
  priv max_guesses : Int32
  priv vega_weighted : Bool
  priv volatility_type : @volatility.VolatilityType
}

///|
/// Creates an XABR interpolation over strike and volatility samples.
pub fn XABRInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  model : &XABRModel,
  expiry_time : Double,
  forward : @ref.Ref[Double],
  parameters : @linear_algebra.QlArray,
  parameter_is_fixed : Array[Bool],
  vega_weighted~ : Bool = false,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  error_accept~ : Double = 1.0e-4,
  use_max_error~ : Bool = false,
  max_guesses~ : Int32 = 50,
  add_parameters? : @linear_algebra.QlArray,
  volatility_type~ : @volatility.VolatilityType = ShiftedLognormal,
) -> XABRInterpolationImpl raise @base.QlError {
  let samples = @interpolations.TemplateImpl::new(x, y, required_points=1)
  let holder = XABRCoeffHolder::new(
    model,
    expiry_time,
    forward,
    parameters,
    parameter_is_fixed,
    add_parameters?,
  )
  holder.weights = @linear_algebra.QlArray::new(samples.y_values().length())
  let end_criteria = match end_criteria {
    Some(criteria) => criteria
    None => @optimization.EndCriteria::new(60000, 100, 1.0e-8, 1.0e-8, 1.0e-8)
  }
  let default_method = @optimization.LevenbergMarquardt::new(
    epsfcn=1.0e-8,
    xtol=1.0e-8,
    gtol=1.0e-8,
  )
  let method : &@optimization.OptimizationMethod = match optimization_method {
    Some(method) => method
    None => default_method
  }
  let result = {
    samples,
    holder,
    end_criteria,
    optimization_method: method,
    error_accept,
    use_max_error,
    max_guesses,
    vega_weighted,
    volatility_type,
  }
  for i in 0..<result.samples.y_values().length() {
    result.holder.weights.set(
      i,
      1.0 / result.holder.weights.length().to_double(),
    )
  }
  result
}

///|
/// Returns the parameter vector inherited from the coefficient holder.
/// The returned QlArray shares storage so callers can adjust parameters before
/// rebuilding the model instance, matching XABRCoeffHolder's public C++ state.
pub fn XABRInterpolationImpl::parameters(
  self : XABRInterpolationImpl,
) -> @linear_algebra.QlArray {
  self.holder.parameters
}

///|
/// Returns the fixed-parameter flags inherited from the coefficient holder.
pub fn XABRInterpolationImpl::parameter_is_fixed(
  self : XABRInterpolationImpl,
) -> Array[Bool] {
  self.holder.parameter_is_fixed
}

///|
/// Returns the calibration weights inherited from the coefficient holder.
pub fn XABRInterpolationImpl::weights(
  self : XABRInterpolationImpl,
) -> @linear_algebra.QlArray {
  self.holder.weights
}

///|
/// Returns the stored weighted interpolation error.
pub fn XABRInterpolationImpl::error(self : XABRInterpolationImpl) -> Double {
  self.holder.error
}

///|
/// Returns the stored maximum interpolation error.
pub fn XABRInterpolationImpl::max_error(self : XABRInterpolationImpl) -> Double {
  self.holder.max_error
}

///|
/// Returns the optimizer stopping status from the best calibration attempt.
pub fn XABRInterpolationImpl::end_criteria(
  self : XABRInterpolationImpl,
) -> @optimization.Type {
  self.holder.end_criteria
}

///|
/// Returns the model instance currently used to evaluate the interpolation.
pub fn XABRInterpolationImpl::model_instance(
  self : XABRInterpolationImpl,
) -> &XABRModelInstance {
  self.holder.model_instance
}

///|
/// Rebuilds the model instance from the public coefficient-holder state.
pub fn XABRInterpolationImpl::update_model_instance(
  self : XABRInterpolationImpl,
) -> Unit raise @base.QlError {
  self.holder.update_model_instance()
}

///|
/// Returns the retained forward-rate reference.
pub fn XABRInterpolationImpl::forward(
  self : XABRInterpolationImpl,
) -> @ref.Ref[Double] {
  self.holder.forward
}

///|
/// Returns the expiry time inherited from the coefficient holder.
pub fn XABRInterpolationImpl::expiry_time(
  self : XABRInterpolationImpl,
) -> Double {
  self.holder.expiry_time
}

///|
/// Sets the expiry time inherited from the coefficient holder.
pub fn XABRInterpolationImpl::set_expiry_time(
  self : XABRInterpolationImpl,
  expiry_time : Double,
) -> Unit {
  self.holder.expiry_time = expiry_time
}

///|
/// Returns the additional model parameters inherited from the coefficient holder.
/// The returned QlArray shares storage with the interpolation.
pub fn XABRInterpolationImpl::add_parameters(
  self : XABRInterpolationImpl,
) -> @linear_algebra.QlArray {
  self.holder.add_parameters
}

///|
/// Replaces the additional model parameters inherited from the coefficient holder.
pub fn XABRInterpolationImpl::set_add_parameters(
  self : XABRInterpolationImpl,
  add_parameters : @linear_algebra.QlArray,
) -> Unit {
  self.holder.add_parameters = add_parameters.copy()
}

///|
/// Returns the fitted model volatility at a strike.
pub fn XABRInterpolationImpl::value(
  self : XABRInterpolationImpl,
  strike : Double,
) -> Double raise @base.QlError {
  self.holder.model_instance.volatility(strike, self.volatility_type)
}

///|
/// XABR primitives are not implemented by QuantLib.
pub fn XABRInterpolationImpl::primitive(
  _self : XABRInterpolationImpl,
  _strike : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("XABR primitive not implemented")
}

///|
/// XABR derivatives are not implemented by QuantLib.
pub fn XABRInterpolationImpl::derivative(
  _self : XABRInterpolationImpl,
  _strike : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("XABR derivative not implemented")
}

///|
/// XABR second derivatives are not implemented by QuantLib.
pub fn XABRInterpolationImpl::second_derivative(
  _self : XABRInterpolationImpl,
  _strike : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("XABR secondDerivative not implemented")
}

///|
/// Returns the sum of squared weighted calibration residuals.
pub fn XABRInterpolationImpl::interpolation_squared_error(
  self : XABRInterpolationImpl,
) -> Double raise @base.QlError {
  let x = self.samples.x_values()
  let y = self.samples.y_values()
  let mut total_error = 0.0
  for i in 0..<x.length() {
    let error = self.value(x[i]) - y[i]
    total_error += error * error * self.holder.weights[i]
  }
  total_error
}

///|
/// Returns the weighted residual at each calibration point.
pub fn XABRInterpolationImpl::interpolation_errors(
  self : XABRInterpolationImpl,
) -> @linear_algebra.QlArray raise @base.QlError {
  let x = self.samples.x_values()
  let y = self.samples.y_values()
  let errors = @linear_algebra.QlArray::new(x.length())
  for i in 0..<x.length() {
    errors.set(i, (self.value(x[i]) - y[i]) * self.holder.weights[i].sqrt())
  }
  errors
}

///|
/// Returns the normalized root mean squared weighted interpolation error.
pub fn XABRInterpolationImpl::interpolation_error(
  self : XABRInterpolationImpl,
) -> Double raise @base.QlError {
  let n = self.samples.x_values().length()
  let divisor = if n == 1 { 1.0 } else { (n - 1).to_double() }
  (n.to_double() * self.interpolation_squared_error() / divisor).sqrt()
}

///|
/// Returns the largest absolute calibration residual.
pub fn XABRInterpolationImpl::interpolation_max_error(
  self : XABRInterpolationImpl,
) -> Double raise @base.QlError {
  let x = self.samples.x_values()
  let y = self.samples.y_values()
  let mut max_error = @base.QL_MIN_REAL
  for i in 0..<x.length() {
    max_error = max_error.max((self.value(x[i]) - y[i]).abs())
  }
  max_error
}

///|
/// Recomputes weights, fits free model parameters, and stores calibration errors.
pub fn XABRInterpolationImpl::update(
  self : XABRInterpolationImpl,
) -> Unit raise @base.QlError {
  self.holder.update_model_instance()
  if self.vega_weighted {
    let x = self.samples.x_values()
    let y = self.samples.y_values()
    let mut weight_sum = 0.0
    for i in 0..<x.length() {
      let std_dev = (y[i] * y[i] * self.holder.expiry_time).sqrt()
      let weight = self.holder.model.weight(
        x[i],
        self.holder.forward.val,
        std_dev,
        self.holder.add_parameters,
      )
      self.holder.weights.set(i, weight)
      weight_sum += weight
    }
    for i in 0..<self.holder.weights.length() {
      self.holder.weights.set(i, self.holder.weights[i] / weight_sum)
    }
  }
  let mut all_fixed = true
  for fixed in self.holder.parameter_is_fixed {
    all_fixed = all_fixed && fixed
  }
  if all_fixed {
    self.holder.error = self.interpolation_error()
    self.holder.max_error = self.interpolation_max_error()
    self.holder.end_criteria = @optimization.Type::None
  } else {
    self.calibrate()
  }
}

///|
fn XABRInterpolationImpl::calibrate(
  self : XABRInterpolationImpl,
) -> Unit raise @base.QlError {
  let xabr_error = XABRError::{ interpolation: self, }
  let xabr_cost : &@optimization.CostFunction = xabr_error
  let guess = self.holder.parameters.copy()
  let mut free_parameters = 0
  for fixed in self.holder.parameter_is_fixed {
    if !fixed {
      free_parameters += 1
    }
  }
  let halton = @randomnumbers.HaltonRsg::new(free_parameters, seed=42UL)
  let mut iterations = 0
  let mut best_error = @base.QL_MAX_REAL
  let mut best_parameters = @linear_algebra.QlArray::new(0)
  let mut continue_search = true
  while continue_search {
    if iterations > 0 {
      let sequence = @randomnumbers.UniformRsg::next_sequence(halton).value
      let model_sequence = @linear_algebra.QlArray::from_iter(sequence.iter())
      self.holder.model.guess(
        guess,
        self.holder.parameter_is_fixed,
        self.holder.forward.val,
        self.holder.expiry_time,
        model_sequence,
        self.holder.add_parameters,
      )
      for i in 0..<self.holder.parameter_is_fixed.length() {
        if self.holder.parameter_is_fixed[i] {
          guess[i] = self.holder.parameters[i]
        }
      }
    }
    let inverse_guess = self.holder.model.inverse(
      guess,
      self.holder.parameter_is_fixed,
      self.holder.parameters,
      self.holder.forward.val,
    )
    let projected_cost = @optimization.ProjectedCostFunction::new(
      xabr_cost,
      inverse_guess,
      self.holder.parameter_is_fixed.exact_view(),
    )
    let projected_cost_ref : &@optimization.CostFunction = projected_cost
    let projected_guess = @optimization.Projection::project(
      projected_cost, inverse_guess,
    )
    let problem = @optimization.Problem::new(
      projected_cost_ref,
      @optimization.NoConstraint::new(),
      initial_value=projected_guess,
    )
    let criteria = @optimization.OptimizationMethod::minimize(
      self.optimization_method,
      problem,
      self.end_criteria,
    ) catch {
      error => @base.ql_fail(error.to_string())
    }
    let transformed = @optimization.Projection::include(
      projected_cost,
      problem.current_value(),
    )
    let result = self.holder.model.direct(
      transformed,
      self.holder.parameter_is_fixed,
      self.holder.parameters,
      self.holder.forward.val,
    )
    let current_error = if self.use_max_error {
      self.interpolation_max_error()
    } else {
      self.interpolation_error()
    }
    if current_error < best_error {
      best_error = current_error
      best_parameters = result
      self.holder.end_criteria = criteria
    }
    iterations += 1
    continue_search = iterations < self.max_guesses &&
      current_error > self.error_accept
  }
  for i in 0..<best_parameters.length() {
    self.holder.parameters[i] = best_parameters[i]
  }
  self.holder.error = self.interpolation_error()
  self.holder.max_error = self.interpolation_max_error()
}

///|
struct XABRError {
  interpolation : XABRInterpolationImpl
}

///|
impl @optimization.CostFunction for XABRError with fn value(self, x) {
  let interpolation = self.interpolation
  let parameters = interpolation.holder.model.direct(
    x,
    interpolation.holder.parameter_is_fixed,
    interpolation.holder.parameters,
    interpolation.holder.forward.val,
  )
  for i in 0..<parameters.length() {
    interpolation.holder.parameters[i] = parameters[i]
  }
  interpolation.holder.update_model_instance()
  interpolation.interpolation_squared_error()
}

///|
impl @optimization.CostFunction for XABRError with fn values(self, x) {
  let interpolation = self.interpolation
  let parameters = interpolation.holder.model.direct(
    x,
    interpolation.holder.parameter_is_fixed,
    interpolation.holder.parameters,
    interpolation.holder.forward.val,
  )
  for i in 0..<parameters.length() {
    interpolation.holder.parameters[i] = parameters[i]
  }
  interpolation.holder.update_model_instance()
  interpolation.interpolation_errors()
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn update(
  self,
) {
  self.update()
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn x_min(
  self,
) {
  self.samples.x_min()
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn x_max(
  self,
) {
  self.samples.x_max()
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn x_values(
  self,
) {
  self.samples.x_values()
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn y_values(
  self,
) {
  self.samples.y_values()
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn is_in_range(
  self,
  x,
) {
  self.samples.is_in_range(x)
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn value(
  self,
  x,
) {
  self.value(x)
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn primitive(
  self,
  x,
) {
  self.primitive(x)
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn derivative(
  self,
  x,
) {
  self.derivative(x)
}

///|
pub impl @interpolations.InterpolationImpl for XABRInterpolationImpl with fn second_derivative(
  self,
  x,
) {
  self.second_derivative(x)
}
