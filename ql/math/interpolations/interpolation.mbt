// Ported from QuantLib v1.44 `ql/math/interpolation.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl

///|
/// The operations supplied by a concrete one-dimensional interpolation.
/// This trait represents QuantLib's nested abstract `Interpolation::Impl`.
pub(open) trait InterpolationImpl {
  fn update(Self) -> Unit raise @base.QlError
  fn x_min(Self) -> Double
  fn x_max(Self) -> Double
  fn x_values(Self) -> Array[Double]
  fn y_values(Self) -> Array[Double]
  fn is_in_range(Self, Double) -> Bool
  fn value(Self, Double) -> Double raise @base.QlError
  fn primitive(Self, Double) -> Double raise @base.QlError
  fn derivative(Self, Double) -> Double raise @base.QlError
  fn second_derivative(Self, Double) -> Double raise @base.QlError
}

///|
/// Common data and interval operations for interpolation implementations.
/// The arrays are retained by reference, as QuantLib retains its iterators.
pub struct TemplateImpl {
  priv x : Array[Double]
  priv y : Array[Double]
  priv sample_count : Int32
}

///|
/// Stores shared x and y samples and checks the minimum sample count.
pub fn TemplateImpl::new(
  x : Array[Double],
  y : Array[Double],
  required_points~ : Int32 = 2,
) -> TemplateImpl raise @base.QlError {
  let sample_count = x.length()
  @base.ql_require(y.length() >= sample_count, "not enough y values")
  @base.ql_require(
    required_points >= 0 && sample_count >= required_points,
    "not enough points to interpolate: at least {required_points} required, {sample_count} provided",
  )
  { x, y, sample_count, }
}

///|
pub fn TemplateImpl::x_min(self : TemplateImpl) -> Double {
  self.x[0]
}

///|
pub fn TemplateImpl::x_max(self : TemplateImpl) -> Double {
  self.x[self.x.length() - 1]
}

///|
pub fn TemplateImpl::x_values(self : TemplateImpl) -> Array[Double] {
  self.x.copy()
}

///|
pub fn TemplateImpl::y_values(self : TemplateImpl) -> Array[Double] {
  Array::makei(self.sample_count, i => self.y[i])
}

///|
pub fn TemplateImpl::is_in_range(self : TemplateImpl, x : Double) -> Bool {
  let x_min = self.x_min()
  let x_max = self.x_max()
  (x >= x_min && x <= x_max) || @math.close(x, x_min) || @math.close(x, x_max)
}

///|
/// Returns the lower sample index for the interval containing `x`.
pub fn TemplateImpl::locate(self : TemplateImpl, x : Double) -> Int32 {
  let last = self.x.length() - 1
  if x < self.x[0] {
    0
  } else if x > self.x[last] {
    last - 1
  } else {
    for low = 0, high = last; high - low > 1; {
      let middle = low + (high - low) / 2
      if self.x[middle] <= x {
        continue middle, high
      }
      continue low, middle
    } nobreak {
      low
    }
  }
}

///|
/// A one-dimensional interpolation with optional range checking.
pub struct Interpolation {
  priv implementation : &InterpolationImpl?
  priv cubic_base : CubicInterpolationBaseImpl?
  priv convex_monotone : ConvexMonotoneImpl?
  priv mut extrapolate : Bool
}

///|
/// Creates an empty interpolation, or one backed by an implementation.
pub fn Interpolation::new(
  implementation~ : &InterpolationImpl? = None,
) -> Interpolation {
  {
    implementation,
    cubic_base: None,
    convex_monotone: None,
    extrapolate: false,
  }
}

///|
fn Interpolation::new_cubic(
  implementation : &InterpolationImpl,
  cubic_base : CubicInterpolationBaseImpl,
) -> Interpolation {
  {
    implementation: Some(implementation),
    cubic_base: Some(cubic_base),
    convex_monotone: None,
    extrapolate: false,
  }
}

///|
/// Creates an interpolation that retains the convex-monotone implementation
/// for local curve extension.
fn Interpolation::new_convex_monotone(
  implementation : ConvexMonotoneImpl,
) -> Interpolation {
  let implementation_ref : &InterpolationImpl = implementation
  {
    implementation: Some(implementation_ref),
    cubic_base: None,
    convex_monotone: Some(implementation),
    extrapolate: false,
  }
}

///|
/// Recovers the retained implementation used by QuantLib's local interpolation.
fn Interpolation::convex_monotone_implementation(
  self : Interpolation,
) -> ConvexMonotoneImpl raise @base.QlError {
  match self.convex_monotone {
    Some(implementation) => implementation
    None => @base.ql_fail("interpolation is not convex-monotone")
  }
}

///|
pub fn Interpolation::empty(self : Interpolation) -> Bool {
  self.implementation is None
}

///|
pub fn Interpolation::enable_extrapolation(
  self : Interpolation,
  enabled~ : Bool = true,
) -> Unit {
  self.extrapolate = enabled
}

///|
pub fn Interpolation::disable_extrapolation(
  self : Interpolation,
  disabled~ : Bool = true,
) -> Unit {
  self.extrapolate = !disabled
}

///|
pub fn Interpolation::allows_extrapolation(self : Interpolation) -> Bool {
  self.extrapolate
}

///|
/// Copies the wrapper while sharing its implementation and copying its range flag.
pub fn Interpolation::copy(self : Interpolation) -> Interpolation {
  {
    implementation: self.implementation,
    cubic_base: self.cubic_base,
    convex_monotone: self.convex_monotone,
    extrapolate: self.extrapolate,
  }
}

///|
/// Returns the cubic polynomial constants associated with this interpolation.
pub fn Interpolation::primitive_constants(
  self : Interpolation,
) -> ArrayView[Double] raise @base.QlError {
  self.required_cubic_base().primitive_constants()
}

///|
pub fn Interpolation::a_coefficients(
  self : Interpolation,
) -> ArrayView[Double] raise @base.QlError {
  self.required_cubic_base().a_coefficients()
}

///|
pub fn Interpolation::b_coefficients(
  self : Interpolation,
) -> ArrayView[Double] raise @base.QlError {
  self.required_cubic_base().b_coefficients()
}

///|
pub fn Interpolation::c_coefficients(
  self : Interpolation,
) -> ArrayView[Double] raise @base.QlError {
  self.required_cubic_base().c_coefficients()
}

///|
pub fn Interpolation::monotonicity_adjustments(
  self : Interpolation,
) -> ArrayView[Bool] raise @base.QlError {
  self.required_cubic_base().monotonicity_adjustments()
}

///|
pub fn Interpolation::update_left_condition_value(
  self : Interpolation,
  value : Double,
) -> Unit raise @base.QlError {
  self.required_cubic_base().update_left_condition_value(value)
}

///|
pub fn Interpolation::update_right_condition_value(
  self : Interpolation,
  value : Double,
) -> Unit raise @base.QlError {
  self.required_cubic_base().update_right_condition_value(value)
}

///|
pub fn Interpolation::call(
  self : Interpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  let implementation = self.required_implementation()
  self.check_range(implementation, x, allow_extrapolation)
  implementation.value(x)
}

///|
pub fn Interpolation::primitive(
  self : Interpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  let implementation = self.required_implementation()
  self.check_range(implementation, x, allow_extrapolation)
  implementation.primitive(x)
}

///|
pub fn Interpolation::derivative(
  self : Interpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  let implementation = self.required_implementation()
  self.check_range(implementation, x, allow_extrapolation)
  implementation.derivative(x)
}

///|
pub fn Interpolation::second_derivative(
  self : Interpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  let implementation = self.required_implementation()
  self.check_range(implementation, x, allow_extrapolation)
  implementation.second_derivative(x)
}

///|
pub fn Interpolation::x_min(self : Interpolation) -> Double raise @base.QlError {
  self.required_implementation().x_min()
}

///|
pub fn Interpolation::x_max(self : Interpolation) -> Double raise @base.QlError {
  self.required_implementation().x_max()
}

///|
pub fn Interpolation::x_values(
  self : Interpolation,
) -> Array[Double] raise @base.QlError {
  self.required_implementation().x_values()
}

///|
pub fn Interpolation::y_values(
  self : Interpolation,
) -> Array[Double] raise @base.QlError {
  self.required_implementation().y_values()
}

///|
pub fn Interpolation::is_in_range(
  self : Interpolation,
  x : Double,
) -> Bool raise @base.QlError {
  self.required_implementation().is_in_range(x)
}

///|
pub fn Interpolation::update(self : Interpolation) -> Unit raise @base.QlError {
  self.required_implementation().update()
}

///|
fn Interpolation::required_implementation(
  self : Interpolation,
) -> &InterpolationImpl raise @base.QlError {
  match self.implementation {
    Some(implementation) => implementation
    None => @base.ql_fail("empty interpolation")
  }
}

///|
fn Interpolation::required_cubic_base(
  self : Interpolation,
) -> CubicInterpolationBaseImpl raise @base.QlError {
  match self.cubic_base {
    Some(base) => base
    None => @base.ql_fail("interpolation is not cubic")
  }
}

///|
fn Interpolation::check_range(
  self : Interpolation,
  implementation : &InterpolationImpl,
  x : Double,
  allow_extrapolation : Bool,
) -> Unit raise @base.QlError {
  @base.ql_require(
    allow_extrapolation || self.extrapolate || implementation.is_in_range(x),
    "interpolation range is [{implementation.x_min()}, {implementation.x_max()}]: extrapolation at {x} not allowed",
  )
}

///|
/// A factory supporting default construction and construction with updates disabled.
pub struct InterpolationFactory {
  priv interpolate : (Array[Double], Array[Double]) -> Interpolation raise @base.QlError
  priv interpolate_default : (Array[Double], Array[Double]) -> Interpolation raise @base.QlError
  priv kind_ : InterpolationKind
}

///|
/// The interpolation family carried by a factory for curve identification.
#derive(Eq, Debug)
pub(all) enum InterpolationKind {
  Other
  LinearKind
  LogLinearKind
  BackwardFlatKind
  ForwardFlatKind
  ConvexMonotoneKind
}

///|
/// Wraps a factory that supports an explicit update flag.
pub fn InterpolationFactory::with_update_flag(
  factory : (Array[Double], Array[Double], Bool) -> Interpolation raise @base.QlError,
  kind~ : InterpolationKind = Other,
) -> InterpolationFactory {
  {
    interpolate: (x, y) => factory(x, y, false),
    interpolate_default: (x, y) => factory(x, y, true),
    kind_: kind,
  }
}

///|
/// Wraps a factory without an update flag.
pub fn InterpolationFactory::without_update_flag(
  factory : (Array[Double], Array[Double]) -> Interpolation raise @base.QlError,
  kind~ : InterpolationKind = Other,
) -> InterpolationFactory {
  { interpolate: factory, interpolate_default: factory, kind_: kind, }
}

///|
pub fn InterpolationFactory::kind(
  self : InterpolationFactory,
) -> InterpolationKind {
  self.kind_
}

///|
/// Creates an interpolation without updating shared interpolation state.
pub fn interpolate_without_update(
  factory : InterpolationFactory,
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  (factory.interpolate)(x, y)
}

///|
/// Constructs an interpolation using the factory's default update behavior.
pub fn interpolate_with_default_update(
  factory : InterpolationFactory,
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  (factory.interpolate_default)(x, y)
}

///|
test "default construction passes true to a factory with an update flag" {
  let flags = []
  let factory = InterpolationFactory::with_update_flag((x, y, update) => {
    flags.push(update)
    Linear::interpolate(x, y, update~)
  })
  let interpolation = interpolate_with_default_update(factory, [0.0, 1.0], [
    1.0, 3.0,
  ])
  assert_eq(flags, [true])
  assert_eq(interpolation.call(0.5), 2.0)
}

///|
test "default construction calls the two-argument factory once" {
  let mut calls = 0
  let factory = InterpolationFactory::without_update_flag((x, y) => {
    calls += 1
    BackwardFlat::interpolate(x, y)
  })
  let interpolation = interpolate_with_default_update(factory, [0.0, 1.0], [
    1.0, 3.0,
  ])
  assert_eq(calls, 1)
  assert_eq(interpolation.call(0.5), 3.0)
}
