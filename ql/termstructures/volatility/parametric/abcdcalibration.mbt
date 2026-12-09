// Ported from QuantLib v1.44 ql/termstructures/volatility/abcdcalibration.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/abcdcalibration.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007, 2015 Ferdinando Ametrano
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2005, 2006 Klaus Spanderen
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// Fits the abcd volatility function to Black volatilities.
pub(all) struct AbcdCalibration {
  mut a_is_fixed_ : Bool
  mut b_is_fixed_ : Bool
  mut c_is_fixed_ : Bool
  mut d_is_fixed_ : Bool
  mut a_ : Double
  mut b_ : Double
  mut c_ : Double
  mut d_ : Double
  mut transformation_ : &@optimization.ParametersTransformation?
  priv mut abcd_end_criteria_ : @optimization.Type
  priv end_criteria_ : @optimization.EndCriteria
  priv optimization_method_ : &@optimization.OptimizationMethod
  priv weights_ : Array[Double]
  priv vega_weighted_ : Bool
  priv times_ : Array[Double]
  priv black_vols_ : Array[Double]
}

///|
priv struct AbcdParametersTransformation(Unit)

///|
impl @optimization.ParametersTransformation for AbcdParametersTransformation with fn direct(
  _,
  x,
) {
  let b = x[1]
  let c = @core_math.exp(x[2])
  let d = @core_math.exp(x[3])
  let a = @core_math.exp(x[0]) - d
  @linear_algebra.QlArray::from_buffer([a, b, c, d])
}

///|
impl @optimization.ParametersTransformation for AbcdParametersTransformation with fn inverse(
  _,
  x,
) {
  let b = x[1]
  let c = @core_math.ln(x[2])
  let d = @core_math.ln(x[3])
  let a = @core_math.ln(x[0] + x[3])
  @linear_algebra.QlArray::from_buffer([a, b, c, d])
}

///|
pub fn AbcdCalibration::new(
  times : Array[Double],
  black_vols : Array[Double],
  a_guess~ : Double = -0.06,
  b_guess~ : Double = 0.17,
  c_guess~ : Double = 0.54,
  d_guess~ : Double = 0.17,
  a_is_fixed~ : Bool = false,
  b_is_fixed~ : Bool = false,
  c_is_fixed~ : Bool = false,
  d_is_fixed~ : Bool = false,
  vega_weighted~ : Bool = false,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
) -> AbcdCalibration raise @base.QlError {
  @math.AbcdMathFunction::validate(a_guess, b_guess, c_guess, d_guess)
  abcd_require_matching_samples(times, black_vols)
  let optimizer : &@optimization.OptimizationMethod = match
    optimization_method {
    Some(optimizer) => optimizer
    None =>
      @optimization.LevenbergMarquardt::new(
        epsfcn=1.0e-8,
        xtol=1.0e-8,
        gtol=1.0e-8,
        use_cost_functions_jacobian=false,
      )
  }
  let criteria = match end_criteria {
    Some(criteria) => criteria
    None => @optimization.EndCriteria::new(10000, 1000, 1.0e-8, 0.3e-4, 0.3e-4)
  }
  {
    a_is_fixed_: a_is_fixed,
    b_is_fixed_: b_is_fixed,
    c_is_fixed_: c_is_fixed,
    d_is_fixed_: d_is_fixed,
    a_: a_guess,
    b_: b_guess,
    c_: c_guess,
    d_: d_guess,
    transformation_: None,
    abcd_end_criteria_: @optimization.Type::None,
    end_criteria_: criteria,
    optimization_method_: optimizer,
    weights_: Array::make(
      black_vols.length(),
      1.0 / black_vols.length().to_double(),
    ),
    vega_weighted_: vega_weighted,
    times_: times.copy(),
    black_vols_: black_vols.copy(),
  }
}

///|
/// Initializes the empty calibration with the data constructor's defaults.
pub fn AbcdCalibration::new_default() -> AbcdCalibration raise @base.QlError {
  let optimizer : &@optimization.OptimizationMethod = @optimization.LevenbergMarquardt::new(
    epsfcn=1.0e-8,
    xtol=1.0e-8,
    gtol=1.0e-8,
    use_cost_functions_jacobian=false,
  )
  let criteria = @optimization.EndCriteria::new(
    10000, 1000, 1.0e-8, 0.3e-4, 0.3e-4,
  )
  {
    a_is_fixed_: false,
    b_is_fixed_: false,
    c_is_fixed_: false,
    d_is_fixed_: false,
    a_: 0.0,
    b_: 0.0,
    c_: 0.0,
    d_: 0.0,
    transformation_: None,
    abcd_end_criteria_: @optimization.Type::None,
    end_criteria_: criteria,
    optimization_method_: optimizer,
    weights_: [],
    vega_weighted_: false,
    times_: [],
    black_vols_: [],
  }
}

///|
fn abcd_require_matching_samples(
  times : Array[Double],
  black_vols : Array[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(
    black_vols.length() == times.length(),
    "mismatch between number of times (\{times.length()}) and blackVols (\{black_vols.length()})",
  )
}

///|
pub fn AbcdCalibration::a(self : AbcdCalibration) -> Double {
  self.a_
}

///|
pub fn AbcdCalibration::b(self : AbcdCalibration) -> Double {
  self.b_
}

///|
pub fn AbcdCalibration::c(self : AbcdCalibration) -> Double {
  self.c_
}

///|
pub fn AbcdCalibration::d(self : AbcdCalibration) -> Double {
  self.d_
}

///|
pub fn AbcdCalibration::value(
  self : AbcdCalibration,
  time : Double,
) -> Double raise @base.QlError {
  abcd_black_volatility(time, self.a_, self.b_, self.c_, self.d_)
}

///|
pub fn AbcdCalibration::k(
  self : AbcdCalibration,
  times : Array[Double],
  black_vols : Array[Double],
) -> Array[Double] raise @base.QlError {
  abcd_require_matching_samples(times, black_vols)
  let result = Array::make(times.length(), 0.0)
  for i in 0..<times.length() {
    result[i] = black_vols[i] / self.value(times[i])
  }
  result
}

///|
pub fn AbcdCalibration::error(
  self : AbcdCalibration,
) -> Double raise @base.QlError {
  let n = self.times_.length()
  let mut squared_error = 0.0
  for i in 0..<n {
    let difference = self.value(self.times_[i]) - self.black_vols_[i]
    squared_error += difference * difference * self.weights_[i]
  }
  (n.to_double() * squared_error / (n - 1).to_double()).sqrt()
}

///|
pub fn AbcdCalibration::max_error(
  self : AbcdCalibration,
) -> Double raise @base.QlError {
  let mut maximum = @base.QL_MIN_REAL
  for i in 0..<self.times_.length() {
    let difference = (self.value(self.times_[i]) - self.black_vols_[i]).abs()
    if maximum < difference {
      maximum = difference
    }
  }
  maximum
}

///|
pub fn AbcdCalibration::errors(
  self : AbcdCalibration,
) -> @linear_algebra.QlArray raise @base.QlError {
  let result = @linear_algebra.QlArray::new(self.times_.length())
  for i in 0..<self.times_.length() {
    result[i] = (self.value(self.times_[i]) - self.black_vols_[i]) *
      self.weights_[i].sqrt()
  }
  result
}

///|
pub fn AbcdCalibration::end_criteria(
  self : AbcdCalibration,
) -> @optimization.Type {
  self.abcd_end_criteria_
}

///|
fn AbcdCalibration::transform(
  self : AbcdCalibration,
  parameters : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  match self.transformation_ {
    Some(transformation) => transformation.direct(parameters)
    None => @base.ql_fail("missing abcd parameters transformation")
  }
}

///|
fn AbcdCalibration::set_coefficients(
  self : AbcdCalibration,
  parameters : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(parameters.length() == 4, "expected four abcd coefficients")
  self.a_ = parameters[0]
  self.b_ = parameters[1]
  self.c_ = parameters[2]
  self.d_ = parameters[3]
}

///|
priv struct AbcdError(AbcdCalibration)

///|
impl @optimization.CostFunction for AbcdError with fn value(self, parameters) {
  let calibration = self.0
  calibration.set_coefficients(calibration.transform(parameters))
  calibration.error()
}

///|
impl @optimization.CostFunction for AbcdError with fn values(self, parameters) {
  let calibration = self.0
  calibration.set_coefficients(calibration.transform(parameters))
  calibration.errors()
}

///|
pub fn AbcdCalibration::compute(self : AbcdCalibration) -> Unit raise {
  if self.vega_weighted_ {
    let normal = @distributions.CumulativeNormalDistribution::new()
    let mut weights_sum = 0.0
    for i in 0..<self.times_.length() {
      let volatility = self.black_vols_[i]
      let std_dev = (volatility * volatility * self.times_[i]).sqrt()
      let weight = normal.derivative(0.5 * std_dev)
      self.weights_[i] = weight
      weights_sum += weight
    }
    for i in 0..<self.times_.length() {
      self.weights_[i] = self.weights_[i] / weights_sum
    }
  }
  if self.a_is_fixed_ &&
    self.b_is_fixed_ &&
    self.c_is_fixed_ &&
    self.d_is_fixed_ {
    self.abcd_end_criteria_ = @optimization.Type::None
    return
  }
  let transformation : &@optimization.ParametersTransformation = AbcdParametersTransformation(
    (),
  )
  self.transformation_ = Some(transformation)
  let guess = @linear_algebra.QlArray::from_buffer([
    self.a_,
    self.b_,
    self.c_,
    self.d_,
  ])
  let fixed = [
    self.a_is_fixed_,
    self.b_is_fixed_,
    self.c_is_fixed_,
    self.d_is_fixed_,
  ]
  let inverse_guess = transformation.inverse(guess)
  let cost : &@optimization.CostFunction = AbcdError(self)
  let projected_cost = @optimization.ProjectedCostFunction::new(
    cost,
    inverse_guess,
    fixed.exact_view(),
  )
  let projected_guess = @optimization.Projection::project(
    projected_cost, inverse_guess,
  )
  let problem = @optimization.Problem::new(
    projected_cost,
    @optimization.NoConstraint::new(),
    initial_value=projected_guess,
  )
  self.abcd_end_criteria_ = @optimization.OptimizationMethod::minimize(
    self.optimization_method_,
    problem,
    self.end_criteria_,
  )
  let full_result = @optimization.Projection::include(
    projected_cost,
    problem.current_value(),
  )
  let result = self.transform(full_result)
  @math.AbcdMathFunction::validate(self.a_, self.b_, self.c_, self.d_)
  self.set_coefficients(result)
}
