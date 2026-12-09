// Ported from QuantLib v1.44 ql/math/interpolations/abcdinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2007 Giorgio Facchinetti

///|
/// Stores the fitted coefficients and calibration diagnostics for an ABCD interpolation.
pub(all) struct AbcdCoeffHolder {
  mut a_ : Double
  mut b_ : Double
  mut c_ : Double
  mut d_ : Double
  mut a_is_fixed_ : Bool
  mut b_is_fixed_ : Bool
  mut c_is_fixed_ : Bool
  mut d_is_fixed_ : Bool
  mut k_ : Array[Double]
  mut rms_error_ : Double
  mut max_error_ : Double
  mut end_criteria_ : @optimization.Type
}

///|
pub fn AbcdCoeffHolder::new(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  a_is_fixed : Bool,
  b_is_fixed : Bool,
  c_is_fixed : Bool,
  d_is_fixed : Bool,
) -> AbcdCoeffHolder raise @base.QlError {
  // QuantLib validates the original arguments, including null sentinels.
  @math.AbcdMathFunction::validate(a, b, c, d)
  {
    a_: if @base.is_null(a) {
      -0.06
    } else {
      a
    },
    b_: if @base.is_null(b) {
      0.17
    } else {
      b
    },
    c_: if @base.is_null(c) {
      0.54
    } else {
      c
    },
    d_: if @base.is_null(d) {
      0.17
    } else {
      d
    },
    a_is_fixed_: !@base.is_null(a) && a_is_fixed,
    b_is_fixed_: !@base.is_null(b) && b_is_fixed,
    c_is_fixed_: !@base.is_null(c) && c_is_fixed,
    d_is_fixed_: !@base.is_null(d) && d_is_fixed,
    k_: [],
    rms_error_: @base.null(),
    max_error_: @base.null(),
    end_criteria_: @optimization.Type::None,
  }
}

///|
priv struct AbcdInterpolationImpl {
  samples : @interpolations.TemplateImpl
  coefficients : AbcdCoeffHolder
  vega_weighted : Bool
  end_criteria : @optimization.EndCriteria?
  optimization_method : &@optimization.OptimizationMethod?
  mut calibration : AbcdCalibration?
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn update(
  self : AbcdInterpolationImpl,
) -> Unit raise @base.QlError {
  let times = self.samples.x_values()
  let black_vols = self.samples.y_values()
  let coefficients = self.coefficients
  let calibration = AbcdCalibration::new(
    times,
    black_vols,
    a_guess=coefficients.a_,
    b_guess=coefficients.b_,
    c_guess=coefficients.c_,
    d_guess=coefficients.d_,
    a_is_fixed=coefficients.a_is_fixed_,
    b_is_fixed=coefficients.b_is_fixed_,
    c_is_fixed=coefficients.c_is_fixed_,
    d_is_fixed=coefficients.d_is_fixed_,
    vega_weighted=self.vega_weighted,
    end_criteria?=self.end_criteria,
    optimization_method?=self.optimization_method,
  )
  self.calibration = Some(calibration)
  @base.ql_wrap(() => calibration.compute())
  let k = calibration.k(times, black_vols)
  let rms_error = calibration.error()
  let max_error = calibration.max_error()
  coefficients.a_ = calibration.a()
  coefficients.b_ = calibration.b()
  coefficients.c_ = calibration.c()
  coefficients.d_ = calibration.d()
  coefficients.k_ = k
  coefficients.rms_error_ = rms_error
  coefficients.max_error_ = max_error
  coefficients.end_criteria_ = calibration.end_criteria()
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn x_min(
  self : AbcdInterpolationImpl,
) -> Double {
  self.samples.x_min()
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn x_max(
  self : AbcdInterpolationImpl,
) -> Double {
  self.samples.x_max()
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn x_values(
  self : AbcdInterpolationImpl,
) -> Array[Double] {
  self.samples.x_values()
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn y_values(
  self : AbcdInterpolationImpl,
) -> Array[Double] {
  self.samples.y_values()
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn is_in_range(
  self : AbcdInterpolationImpl,
  x : Double,
) -> Bool {
  self.samples.is_in_range(x)
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn value(
  self : AbcdInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  if !(x >= 0.0) {
    @base.ql_require(false, "time must be non negative: \{x} not allowed")
  }
  match self.calibration {
    Some(calibration) => calibration.value(x)
    None => @base.ql_fail("Abcd interpolation has not been updated")
  }
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn primitive(
  _self : AbcdInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("Abcd primitive not implemented")
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn derivative(
  _self : AbcdInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("Abcd derivative not implemented")
}

///|
impl @interpolations.InterpolationImpl for AbcdInterpolationImpl with fn second_derivative(
  _self : AbcdInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("Abcd secondDerivative not implemented")
}

///|
/// Concrete ABCD interpolation with calibration diagnostics.
pub struct AbcdInterpolation {
  coefficients_ : AbcdCoeffHolder
  interpolation_ : @interpolations.Interpolation
}

///|
pub fn AbcdInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  a~ : Double = -0.06,
  b~ : Double = 0.17,
  c~ : Double = 0.54,
  d~ : Double = 0.17,
  a_is_fixed~ : Bool = false,
  b_is_fixed~ : Bool = false,
  c_is_fixed~ : Bool = false,
  d_is_fixed~ : Bool = false,
  vega_weighted~ : Bool = false,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
  update~ : Bool = true,
) -> AbcdInterpolation raise @base.QlError {
  let coefficients = AbcdCoeffHolder::new(
    a, b, c, d, a_is_fixed, b_is_fixed, c_is_fixed, d_is_fixed,
  )
  let implementation : AbcdInterpolationImpl = {
    samples: @interpolations.TemplateImpl::new(
      x,
      y,
      required_points=ABCD_REQUIRED_POINTS,
    ),
    coefficients,
    vega_weighted,
    end_criteria,
    optimization_method,
    calibration: None,
  }
  let implementation_ref : &@interpolations.InterpolationImpl = implementation
  let interpolation = @interpolations.Interpolation::new(
    implementation=Some(implementation_ref),
  )
  if update {
    interpolation.update()
  }
  { coefficients_: coefficients, interpolation_: interpolation, }
}

///|
pub fn AbcdInterpolation::as_interpolation(
  self : AbcdInterpolation,
) -> @interpolations.Interpolation {
  self.interpolation_.copy()
}

///|
pub fn AbcdInterpolation::update(
  self : AbcdInterpolation,
) -> Unit raise @base.QlError {
  self.interpolation_.update()
}

///|
#alias(value)
pub fn AbcdInterpolation::call(
  self : AbcdInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation_.call(x, allow_extrapolation~)
}

///|
pub fn AbcdInterpolation::primitive(
  self : AbcdInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation_.primitive(x, allow_extrapolation~)
}

///|
pub fn AbcdInterpolation::derivative(
  self : AbcdInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation_.derivative(x, allow_extrapolation~)
}

///|
pub fn AbcdInterpolation::second_derivative(
  self : AbcdInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.interpolation_.second_derivative(x, allow_extrapolation~)
}

///|
pub fn AbcdInterpolation::empty(self : AbcdInterpolation) -> Bool {
  self.interpolation_.empty()
}

///|
pub fn AbcdInterpolation::allows_extrapolation(
  self : AbcdInterpolation,
) -> Bool {
  self.interpolation_.allows_extrapolation()
}

///|
pub fn AbcdInterpolation::enable_extrapolation(
  self : AbcdInterpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.interpolation_.enable_extrapolation(enabled~)
}

///|
pub fn AbcdInterpolation::disable_extrapolation(
  self : AbcdInterpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.interpolation_.disable_extrapolation(disabled~)
}

///|
pub fn AbcdInterpolation::x_min(
  self : AbcdInterpolation,
) -> Double raise @base.QlError {
  self.interpolation_.x_min()
}

///|
pub fn AbcdInterpolation::x_max(
  self : AbcdInterpolation,
) -> Double raise @base.QlError {
  self.interpolation_.x_max()
}

///|
pub fn AbcdInterpolation::x_values(
  self : AbcdInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation_.x_values()
}

///|
pub fn AbcdInterpolation::y_values(
  self : AbcdInterpolation,
) -> Array[Double] raise @base.QlError {
  self.interpolation_.y_values()
}

///|
pub fn AbcdInterpolation::is_in_range(
  self : AbcdInterpolation,
  x : Double,
) -> Bool raise @base.QlError {
  self.interpolation_.is_in_range(x)
}

///|
pub fn AbcdInterpolation::a(self : AbcdInterpolation) -> Double {
  self.coefficients_.a_
}

///|
pub fn AbcdInterpolation::b(self : AbcdInterpolation) -> Double {
  self.coefficients_.b_
}

///|
pub fn AbcdInterpolation::c(self : AbcdInterpolation) -> Double {
  self.coefficients_.c_
}

///|
pub fn AbcdInterpolation::d(self : AbcdInterpolation) -> Double {
  self.coefficients_.d_
}

///|
pub fn AbcdInterpolation::k_values(self : AbcdInterpolation) -> Array[Double] {
  // C++ returns a const vector reference. Return a copy so callers cannot
  // mutate the holder through the accessor (K0033).
  self.coefficients_.k_.copy()
}

///|
/// Interpolates the calibrated coefficient on this interpolation's time grid.
pub fn AbcdInterpolation::k(
  self : AbcdInterpolation,
  t : Double,
) -> Double raise @base.QlError {
  let linear = @interpolations.LinearInterpolation::new(
    self.x_values(),
    self.coefficients_.k_,
  )
  linear.call(t, allow_extrapolation=true)
}

///|
pub fn AbcdInterpolation::rms_error(self : AbcdInterpolation) -> Double {
  self.coefficients_.rms_error_
}

///|
pub fn AbcdInterpolation::max_error(self : AbcdInterpolation) -> Double {
  self.coefficients_.max_error_
}

///|
pub fn AbcdInterpolation::end_criteria(
  self : AbcdInterpolation,
) -> @optimization.Type {
  self.coefficients_.end_criteria_
}

///|
pub fn AbcdInterpolation::k_at(
  self : AbcdInterpolation,
  t : Double,
  times : Array[Double],
) -> Double raise @base.QlError {
  let linear = @interpolations.LinearInterpolation::new(
    times,
    self.coefficients_.k_,
  )
  linear.call(t)
}

///|
/// ABCD interpolation factory and traits.
pub struct Abcd {
  a_ : Double
  b_ : Double
  c_ : Double
  d_ : Double
  a_is_fixed_ : Bool
  b_is_fixed_ : Bool
  c_is_fixed_ : Bool
  d_is_fixed_ : Bool
  vega_weighted_ : Bool
  end_criteria_ : @optimization.EndCriteria?
  optimization_method_ : &@optimization.OptimizationMethod?
}

///|
pub const ABCD_GLOBAL : Bool = true

///|
pub const ABCD_REQUIRED_POINTS : Int32 = 2

///|
pub fn Abcd::new(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  a_is_fixed : Bool,
  b_is_fixed : Bool,
  c_is_fixed : Bool,
  d_is_fixed : Bool,
  vega_weighted~ : Bool = false,
  end_criteria? : @optimization.EndCriteria,
  optimization_method? : &@optimization.OptimizationMethod,
) -> Abcd {
  {
    a_: a,
    b_: b,
    c_: c,
    d_: d,
    a_is_fixed_: a_is_fixed,
    b_is_fixed_: b_is_fixed,
    c_is_fixed_: c_is_fixed,
    d_is_fixed_: d_is_fixed,
    vega_weighted_: vega_weighted,
    end_criteria_: end_criteria,
    optimization_method_: optimization_method,
  }
}

///|
pub fn Abcd::interpolate(
  self : Abcd,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> @interpolations.Interpolation raise @base.QlError {
  let interpolation = AbcdInterpolation::new(
    x,
    y,
    a=self.a_,
    b=self.b_,
    c=self.c_,
    d=self.d_,
    a_is_fixed=self.a_is_fixed_,
    b_is_fixed=self.b_is_fixed_,
    c_is_fixed=self.c_is_fixed_,
    d_is_fixed=self.d_is_fixed_,
    vega_weighted=self.vega_weighted_,
    end_criteria?=self.end_criteria_,
    optimization_method?=self.optimization_method_,
    update~,
  )
  interpolation.as_interpolation()
}
