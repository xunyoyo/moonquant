// Ported from QuantLib v1.44 ql/math/interpolations/loginterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2008, 2009 Ferdinando Ametrano
// Copyright (C) 2004, 2007, 2008 StatPro Italia srl

///|
/// Interpolation over log-transformed positive samples.
priv struct LogInterpolationImpl {
  template : TemplateImpl
  log_y : Array[Double]
  interpolation : Interpolation
}

///|
fn LogInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  factory : InterpolationFactory,
) -> LogInterpolationImpl raise @base.QlError {
  let template = TemplateImpl::new(x, y, required_points=2)
  let log_y = Array::make(x.length(), 0.0)
  let interpolation = interpolate_without_update(factory, x, log_y)
  { template, log_y, interpolation, }
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn update(
  self : LogInterpolationImpl,
) -> Unit raise @base.QlError {
  let y = self.template.y_values()
  for i in 0..<y.length() {
    @base.ql_require(y[i] > 0.0, "invalid value ({y[i]}) at index {i}")
    self.log_y[i] = @core_math.ln(y[i])
  }
  self.interpolation.update()
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn x_min(
  self : LogInterpolationImpl,
) -> Double {
  self.template.x_min()
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn x_max(
  self : LogInterpolationImpl,
) -> Double {
  self.template.x_max()
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn x_values(
  self : LogInterpolationImpl,
) -> Array[Double] {
  self.template.x_values()
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn y_values(
  self : LogInterpolationImpl,
) -> Array[Double] {
  self.template.y_values()
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn is_in_range(
  self : LogInterpolationImpl,
  x : Double,
) -> Bool {
  self.template.is_in_range(x)
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn value(
  self : LogInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  @core_math.exp(self.interpolation.call(x, allow_extrapolation=true))
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn primitive(
  _self : LogInterpolationImpl,
  _x : Double,
) -> Double raise @base.QlError {
  @base.ql_fail("LogInterpolation primitive not implemented")
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn derivative(
  self : LogInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  InterpolationImpl::value(self, x) *
  self.interpolation.derivative(x, allow_extrapolation=true)
}

///|
impl InterpolationImpl for LogInterpolationImpl with fn second_derivative(
  self : LogInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  InterpolationImpl::derivative(self, x) *
  self.interpolation.derivative(x, allow_extrapolation=true) +
  InterpolationImpl::value(self, x) *
  self.interpolation.second_derivative(x, allow_extrapolation=true)
}

///|
fn log_interpolation(
  x : Array[Double],
  y : Array[Double],
  factory : InterpolationFactory,
  update : Bool,
) -> Interpolation raise @base.QlError {
  let concrete = LogInterpolationImpl::new(x, y, factory)
  if update {
    InterpolationImpl::update(concrete)
  }
  let implementation : &InterpolationImpl = concrete
  Interpolation::new(implementation=Some(implementation))
}

///|
/// Log-linear interpolation between discrete positive points.
pub struct LogLinearInterpolation(Unit)

///|
pub fn LogLinearInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  log_interpolation(
    x,
    y,
    InterpolationFactory::without_update_flag((x, y) => {
      Linear::interpolate(x, y, update=false)
    }),
    update,
  )
}

///|
pub struct LogLinear(Unit)

///|
pub const LOG_LINEAR_GLOBAL : Bool = false

///|
pub const LOG_LINEAR_REQUIRED_POINTS : Int32 = 2

///|
pub fn LogLinear::interpolate(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  LogLinearInterpolation::new(x, y, update~)
}

///|
/// Log-cubic interpolation between discrete positive points.
pub struct LogCubicInterpolation(Unit)

///|
pub fn LogCubicInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  approximation : DerivativeApprox,
  monotonic : Bool,
  left_condition : BoundaryCondition,
  left_condition_value : Double,
  right_condition : BoundaryCondition,
  right_condition_value : Double,
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  log_interpolation(
    x,
    y,
    InterpolationFactory::without_update_flag((x, y) => {
      Cubic::new(
        approximation~,
        monotonic~,
        left_condition~,
        left_condition_value~,
        right_condition~,
        right_condition_value~,
      ).interpolate(x, y, update=false)
    }),
    update,
  )
}

///|
pub struct LogCubic {
  priv approximation : DerivativeApprox
  priv monotonic : Bool
  priv left_condition : BoundaryCondition
  priv left_condition_value : Double
  priv right_condition : BoundaryCondition
  priv right_condition_value : Double
}

///|
pub fn LogCubic::new(
  approximation : DerivativeApprox,
  monotonic~ : Bool = true,
  left_condition~ : BoundaryCondition = SecondDerivative,
  left_condition_value~ : Double = 0.0,
  right_condition~ : BoundaryCondition = SecondDerivative,
  right_condition_value~ : Double = 0.0,
) -> LogCubic {
  {
    approximation,
    monotonic,
    left_condition,
    left_condition_value,
    right_condition,
    right_condition_value,
  }
}

///|
pub const LOG_CUBIC_GLOBAL : Bool = true

///|
pub const LOG_CUBIC_REQUIRED_POINTS : Int32 = 2

///|
pub fn LogCubic::interpolate(
  self : LogCubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  LogCubicInterpolation::new(
    x,
    y,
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
fn log_cubic_interpolation(
  x : Array[Double],
  y : Array[Double],
  approximation : DerivativeApprox,
  monotonic : Bool,
  update : Bool,
) -> Interpolation raise @base.QlError {
  LogCubicInterpolation::new(
    x,
    y,
    approximation,
    monotonic,
    SecondDerivative,
    0.0,
    SecondDerivative,
    0.0,
    update~,
  )
}

///|
pub struct MonotonicLogCubic {
  priv factory : LogCubic
}

///|
pub fn MonotonicLogCubic::new() -> MonotonicLogCubic {
  { factory: LogCubic::new(Spline, monotonic=true), }
}

///|
pub fn MonotonicLogCubic::interpolate(
  self : MonotonicLogCubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  self.factory.interpolate(x, y, update~)
}

///|
pub struct KrugerLog {
  priv factory : LogCubic
}

///|
pub fn KrugerLog::new() -> KrugerLog {
  { factory: LogCubic::new(Kruger, monotonic=false), }
}

///|
pub fn KrugerLog::interpolate(
  self : KrugerLog,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  self.factory.interpolate(x, y, update~)
}

///|
pub struct DefaultLogCubic {
  priv factory : LogCubic
}

///|
pub fn DefaultLogCubic::new() -> DefaultLogCubic {
  { factory: LogCubic::new(Kruger, monotonic=false), }
}

///|
pub fn DefaultLogCubic::interpolate(
  self : DefaultLogCubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  self.factory.interpolate(x, y, update~)
}

///|
pub struct LogCubicNaturalSpline(Unit)

///|
pub fn LogCubicNaturalSpline::new(
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  log_cubic_interpolation(x, y, Spline, false, true)
}

///|
pub struct MonotonicLogCubicNaturalSpline(Unit)

///|
pub fn MonotonicLogCubicNaturalSpline::new(
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  log_cubic_interpolation(x, y, Spline, true, true)
}

///|
pub struct KrugerLogCubic(Unit)

///|
pub fn KrugerLogCubic::new(
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  log_cubic_interpolation(x, y, Kruger, false, true)
}

///|
pub struct HarmonicLogCubic(Unit)

///|
pub fn HarmonicLogCubic::new(
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  log_cubic_interpolation(x, y, Harmonic, false, true)
}

///|
pub struct FritschButlandLogCubic(Unit)

///|
pub fn FritschButlandLogCubic::new(
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  log_cubic_interpolation(x, y, FritschButland, false, true)
}

///|
pub struct LogParabolic(Unit)

///|
pub fn LogParabolic::new(
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  log_cubic_interpolation(x, y, Parabolic, false, true)
}

///|
pub struct MonotonicLogParabolic(Unit)

///|
pub fn MonotonicLogParabolic::new(
  x : Array[Double],
  y : Array[Double],
) -> Interpolation raise @base.QlError {
  log_cubic_interpolation(x, y, Parabolic, true, true)
}

///|
/// Log-mixed linear and cubic interpolation.
pub struct LogMixedLinearCubicInterpolation(Unit)

///|
pub fn LogMixedLinearCubicInterpolation::new(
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
  log_interpolation(
    x,
    y,
    InterpolationFactory::without_update_flag((x, y) => {
      MixedLinearCubic::new(
        n,
        behavior,
        approximation,
        monotonic~,
        left_condition~,
        left_condition_value~,
        right_condition~,
        right_condition_value~,
      ).interpolate(x, y, update=false)
    }),
    update,
  )
}

///|
pub struct LogMixedLinearCubic {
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
pub fn LogMixedLinearCubic::new(
  n : Int32,
  behavior : Behavior,
  approximation : DerivativeApprox,
  monotonic~ : Bool = true,
  left_condition~ : BoundaryCondition = SecondDerivative,
  left_condition_value~ : Double = 0.0,
  right_condition~ : BoundaryCondition = SecondDerivative,
  right_condition_value~ : Double = 0.0,
) -> LogMixedLinearCubic {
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
pub const LOG_MIXED_LINEAR_CUBIC_GLOBAL : Bool = true

///|
pub const LOG_MIXED_LINEAR_CUBIC_REQUIRED_POINTS : Int32 = 3

///|
pub fn LogMixedLinearCubic::interpolate(
  self : LogMixedLinearCubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  LogMixedLinearCubicInterpolation::new(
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
fn log_mixed_interpolation(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior : Behavior,
  approximation : DerivativeApprox,
  monotonic : Bool,
  update : Bool,
) -> Interpolation raise @base.QlError {
  LogMixedLinearCubicInterpolation::new(
    x,
    y,
    n,
    behavior,
    approximation,
    monotonic,
    SecondDerivative,
    0.0,
    SecondDerivative,
    0.0,
    update~,
  )
}

///|
pub struct MonotonicLogMixedLinearCubic {
  priv factory : LogMixedLinearCubic
}

///|
pub fn MonotonicLogMixedLinearCubic::new(
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> MonotonicLogMixedLinearCubic {
  { factory: LogMixedLinearCubic::new(n, behavior, Spline, monotonic=true), }
}

///|
pub fn MonotonicLogMixedLinearCubic::interpolate(
  self : MonotonicLogMixedLinearCubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  self.factory.interpolate(x, y, update~)
}

///|
pub struct KrugerLogMixedLinearCubic {
  priv factory : LogMixedLinearCubic
}

///|
pub fn KrugerLogMixedLinearCubic::new(
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> KrugerLogMixedLinearCubic {
  { factory: LogMixedLinearCubic::new(n, behavior, Kruger, monotonic=false), }
}

///|
pub fn KrugerLogMixedLinearCubic::interpolate(
  self : KrugerLogMixedLinearCubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  self.factory.interpolate(x, y, update~)
}

///|
pub struct DefaultLogMixedLinearCubic {
  priv factory : LogMixedLinearCubic
}

///|
pub fn DefaultLogMixedLinearCubic::new(
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> DefaultLogMixedLinearCubic {
  { factory: LogMixedLinearCubic::new(n, behavior, Kruger, monotonic=false), }
}

///|
pub fn DefaultLogMixedLinearCubic::interpolate(
  self : DefaultLogMixedLinearCubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  self.factory.interpolate(x, y, update~)
}

///|
pub struct LogMixedLinearCubicNaturalSpline(Unit)

///|
pub fn LogMixedLinearCubicNaturalSpline::new(
  x : Array[Double],
  y : Array[Double],
  n : Int32,
  behavior~ : Behavior = ShareRanges,
) -> Interpolation raise @base.QlError {
  log_mixed_interpolation(x, y, n, behavior, Spline, false, true)
}
