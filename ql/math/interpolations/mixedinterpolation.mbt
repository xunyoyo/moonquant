// Ported from QuantLib v1.44 ql/math/interpolations/mixedinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Ferdinando Ametrano

///|
/// Selects whether the linear and cubic interpolations share or split the
/// supplied sample range.
#derive(Eq)
pub(all) enum Behavior {
  ShareRanges
  SplitRanges
}

///|
/// Namespace marker for the behavior enum nested in QuantLib's
/// `MixedInterpolation` type.
pub struct MixedInterpolation(Unit)

///|
/// Mixed linear and cubic interpolation over one sample range.
priv struct MixedInterpolationImpl {
  priv template : TemplateImpl
  priv switch_index : Int32
  priv behavior : Behavior
  first : Interpolation
  second : Interpolation
  priv first_x : Array[Double]
  priv first_y : Array[Double]
  priv second_x : Array[Double]
  priv second_y : Array[Double]
  priv match_derivatives : Bool
}

///|
/// Copies a half-open range from an array.
fn mixed_slice(
  values : Array[Double],
  start : Int32,
  end : Int32,
) -> Array[Double] {
  Array::makei(end - start, i => values[start + i])
}

///|
/// Builds the two component interpolations without updating their
/// coefficients. The mixed implementation controls update order.
fn MixedInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior : Behavior,
  approximation : DerivativeApprox,
  monotonic : Bool,
  left_condition : BoundaryCondition,
  left_condition_value : Double,
  right_condition : BoundaryCondition,
  right_condition_value : Double,
) -> MixedInterpolationImpl raise @base.QlError {
  let template = TemplateImpl::new(x, y, required_points=1)
  let max_n = x.length() - 1
  @base.ql_require(n >= 0 && n <= max_n, "n is too large ({n} > {max_n})")
  let split = behavior == SplitRanges
  let first_x = if split { mixed_slice(x, 0, n + 1) } else { x }
  let first_y = if split { mixed_slice(y, 0, n + 1) } else { y }
  let second_x = if split { mixed_slice(x, n, x.length()) } else { x }
  let second_y = if split { mixed_slice(y, n, x.length()) } else { y }
  let match_derivatives = left_condition == FirstDerivative &&
    @base.is_null(left_condition_value)
  @base.ql_require(
    !match_derivatives || behavior == SplitRanges,
    "matching derivatives is only supported with SplitRanges",
  )
  let first = LinearInterpolation::new(first_x, first_y, update=false)
  let second = CubicInterpolation::new(
    second_x,
    second_y,
    approximation~,
    monotonic~,
    left_condition~,
    left_condition_value~,
    right_condition~,
    right_condition_value~,
    update=false,
  )
  {
    template,
    switch_index: n,
    behavior,
    first,
    second,
    first_x,
    first_y,
    second_x,
    second_y,
    match_derivatives,
  }
}

///|
/// Copies the current caller-owned samples into the component arrays used by
/// split-range interpolations.
fn MixedInterpolationImpl::sync_split_samples(
  self : MixedInterpolationImpl,
) -> Unit {
  if self.behavior == SplitRanges {
    let x = self.template.x_values()
    let y = self.template.y_values()
    for i in 0..<(self.switch_index + 1) {
      self.first_x[i] = x[i]
      self.first_y[i] = y[i]
    }
    for i in self.switch_index..<x.length() {
      let local_index = i - self.switch_index
      self.second_x[local_index] = x[i]
      self.second_y[local_index] = y[i]
    }
  }
}

///|
/// Re-synchronizes split sample copies and updates the linear side, applies
/// the optional matching slope, then updates the cubic side.
impl InterpolationImpl for MixedInterpolationImpl with fn update(
  self : MixedInterpolationImpl,
) -> Unit raise @base.QlError {
  self.sync_split_samples()
  self.first.update()
  if self.match_derivatives {
    let switch_x = self.template.x_values()[self.switch_index]
    self.second.update_left_condition_value(
      self.first.derivative(switch_x, allow_extrapolation=true),
    )
  }
  self.second.update()
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn x_min(
  self : MixedInterpolationImpl,
) -> Double {
  self.template.x_min()
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn x_max(
  self : MixedInterpolationImpl,
) -> Double {
  self.template.x_max()
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn x_values(
  self : MixedInterpolationImpl,
) -> Array[Double] {
  self.template.x_values()
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn y_values(
  self : MixedInterpolationImpl,
) -> Array[Double] {
  self.template.y_values()
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn is_in_range(
  self : MixedInterpolationImpl,
  x : Double,
) -> Bool {
  self.template.is_in_range(x)
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn value(
  self : MixedInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  self.sync_split_samples()
  let switch_x = self.template.x_values()[self.switch_index]
  if x < switch_x {
    self.first.call(x, allow_extrapolation=true)
  } else {
    self.second.call(x, allow_extrapolation=true)
  }
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn primitive(
  self : MixedInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  self.sync_split_samples()
  let switch_x = self.template.x_values()[self.switch_index]
  if x < switch_x {
    self.first.primitive(x, allow_extrapolation=true)
  } else {
    self.second.primitive(x, allow_extrapolation=true) -
    self.second.primitive(switch_x, allow_extrapolation=true) +
    self.first.primitive(switch_x, allow_extrapolation=true)
  }
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn derivative(
  self : MixedInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  self.sync_split_samples()
  let switch_x = self.template.x_values()[self.switch_index]
  if x < switch_x {
    self.first.derivative(x, allow_extrapolation=true)
  } else {
    self.second.derivative(x, allow_extrapolation=true)
  }
}

///|
impl InterpolationImpl for MixedInterpolationImpl with fn second_derivative(
  self : MixedInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  self.sync_split_samples()
  let switch_x = self.template.x_values()[self.switch_index]
  if x < switch_x {
    self.first.second_derivative(x, allow_extrapolation=true)
  } else {
    self.second.second_derivative(x, allow_extrapolation=true)
  }
}

///|
/// Mixed linear and cubic interpolation with explicit cubic settings.
pub struct MixedLinearCubicInterpolation(Unit)

///|
pub fn MixedLinearCubicInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior : Behavior,
  approximation : DerivativeApprox,
  monotonic : Bool,
  left_condition : BoundaryCondition,
  left_condition_value : Double,
  right_condition : BoundaryCondition,
  right_condition_value : Double,
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  let concrete = MixedInterpolationImpl::new(
    x, y, n, behavior, approximation, monotonic, left_condition, left_condition_value,
    right_condition, right_condition_value,
  )
  if update {
    InterpolationImpl::update(concrete)
  }
  let implementation : &InterpolationImpl = concrete
  Interpolation::new(implementation=Some(implementation))
}

///|
/// Configuration for mixed linear/cubic interpolation.
pub struct MixedLinearCubic {
  priv n : Int32
  priv behavior : Behavior
  priv approximation : DerivativeApprox
  priv monotonic : Bool
  priv left_condition : BoundaryCondition
  priv left_condition_value : Double
  priv right_condition : BoundaryCondition
  priv right_condition_value : Double
}

///|
pub const MIXED_LINEAR_CUBIC_GLOBAL : Bool = true

///|
pub const MIXED_LINEAR_CUBIC_REQUIRED_POINTS : Int32 = 3

///|
pub fn MixedLinearCubic::new(
  n : Int32,
  behavior : Behavior,
  approximation : DerivativeApprox,
  monotonic~ : Bool = true,
  left_condition~ : BoundaryCondition = SecondDerivative,
  left_condition_value~ : Double = 0.0,
  right_condition~ : BoundaryCondition = SecondDerivative,
  right_condition_value~ : Double = 0.0,
) -> MixedLinearCubic {
  {
    n,
    behavior,
    approximation,
    monotonic,
    left_condition,
    left_condition_value,
    right_condition,
    right_condition_value,
  }
}

///|
pub fn MixedLinearCubic::interpolate(
  self : MixedLinearCubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  MixedLinearCubicInterpolation::new(
    x,
    y,
    self.n,
    self.behavior,
    self.approximation,
    self.monotonic,
    self.left_condition,
    self.left_condition_value,
    self.right_condition,
    self.right_condition_value,
    update~,
  )
}

///|
/// Constructs a mixed natural cubic spline without monotonicity adjustment.
pub struct MixedLinearCubicNaturalSpline(Unit)

///|
pub fn MixedLinearCubicNaturalSpline::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> Interpolation raise @base.QlError {
  MixedLinearCubicInterpolation::new(
    x,
    y,
    n,
    behavior,
    Spline,
    false,
    SecondDerivative,
    0.0,
    SecondDerivative,
    0.0,
  )
}

///|
/// Constructs a mixed monotonic natural cubic spline.
pub struct MixedLinearMonotonicCubicNaturalSpline(Unit)

///|
pub fn MixedLinearMonotonicCubicNaturalSpline::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> Interpolation raise @base.QlError {
  MixedLinearCubicInterpolation::new(
    x,
    y,
    n,
    behavior,
    Spline,
    true,
    SecondDerivative,
    0.0,
    SecondDerivative,
    0.0,
  )
}

///|
pub struct MixedLinearKrugerCubic(Unit)

///|
pub fn MixedLinearKrugerCubic::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> Interpolation raise @base.QlError {
  MixedLinearCubicInterpolation::new(
    x,
    y,
    n,
    behavior,
    Kruger,
    false,
    SecondDerivative,
    0.0,
    SecondDerivative,
    0.0,
  )
}

///|
pub struct MixedLinearFritschButlandCubic(Unit)

///|
pub fn MixedLinearFritschButlandCubic::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> Interpolation raise @base.QlError {
  MixedLinearCubicInterpolation::new(
    x,
    y,
    n,
    behavior,
    FritschButland,
    false,
    SecondDerivative,
    0.0,
    SecondDerivative,
    0.0,
  )
}

///|
pub struct MixedLinearParabolic(Unit)

///|
pub fn MixedLinearParabolic::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> Interpolation raise @base.QlError {
  MixedLinearCubicInterpolation::new(
    x,
    y,
    n,
    behavior,
    Parabolic,
    false,
    SecondDerivative,
    0.0,
    SecondDerivative,
    0.0,
  )
}

///|
pub struct MixedLinearMonotonicParabolic(Unit)

///|
pub fn MixedLinearMonotonicParabolic::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> Interpolation raise @base.QlError {
  MixedLinearCubicInterpolation::new(
    x,
    y,
    n,
    behavior,
    Parabolic,
    true,
    SecondDerivative,
    0.0,
    SecondDerivative,
    0.0,
  )
}
