// Ported from QuantLib v1.44 ql/math/interpolations/interpolation2d.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2006 Ferdinando Ametrano
// Copyright (C) 2004, 2005, 2006, 2007 StatPro Italia srl

///|
/// Shared grid state for implementations of two-dimensional interpolation.
/// Matrix rows correspond to y samples and columns to x samples.
pub struct Template2DImpl {
  priv x : Array[Double]
  priv y : Array[Double]
  priv nx : Int32
  priv ny : Int32
  priv z : @linear_algebra.Matrix
}

///|
pub fn Template2DImpl::new(
  x : Array[Double],
  y : Array[Double],
  z : @linear_algebra.Matrix,
) -> Template2DImpl raise @base.QlError {
  let nx = x.length()
  let ny = y.length()
  if nx < 2 {
    @base.ql_require(
      false,
      "not enough x points to interpolate: at least 2 required, \{nx} provided",
    )
  }
  if ny < 2 {
    @base.ql_require(
      false,
      "not enough y points to interpolate: at least 2 required, \{ny} provided",
    )
  }
  { x, y, nx, ny, z, }
}

///|
pub fn Template2DImpl::x_min(self : Template2DImpl) -> Double {
  self.x[0]
}

///|
pub fn Template2DImpl::x_max(self : Template2DImpl) -> Double {
  self.x[self.nx - 1]
}

///|
pub fn Template2DImpl::y_min(self : Template2DImpl) -> Double {
  self.y[0]
}

///|
pub fn Template2DImpl::y_max(self : Template2DImpl) -> Double {
  self.y[self.ny - 1]
}

///|
pub fn Template2DImpl::x_values(self : Template2DImpl) -> Array[Double] {
  Array::makei(self.nx, i => self.x[i])
}

///|
pub fn Template2DImpl::y_values(self : Template2DImpl) -> Array[Double] {
  Array::makei(self.ny, i => self.y[i])
}

///|
/// Returns a copy of QuantLib's const matrix reference (K0033).
pub fn Template2DImpl::z_data(self : Template2DImpl) -> @linear_algebra.Matrix {
  self.z.copy()
}

///|
/// Protected interval lookup in QuantLib's template implementation.
pub fn Template2DImpl::locate_x(self : Template2DImpl, x : Double) -> Int32 {
  locate_2d_interval(self.x, self.nx, x)
}

///|
/// Protected interval lookup in QuantLib's template implementation.
pub fn Template2DImpl::locate_y(self : Template2DImpl, y : Double) -> Int32 {
  locate_2d_interval(self.y, self.ny, y)
}

///|
fn locate_2d_interval(
  axis : Array[Double],
  count : Int32,
  point : Double,
) -> Int32 {
  if point < axis[0] {
    return 0
  }
  for low = 0, high = count - 1; high - low > 1; {
    let middle = low + (high - low) / 2
    if point < axis[middle] {
      continue low, middle
    }
    continue middle, high
  } nobreak {
    low
  }
}

///|
fn interpolation_2d_axis_contains(
  point : Double,
  low : Double,
  high : Double,
) -> Bool {
  (point >= low && point <= high) ||
  @math.close(point, low) ||
  @math.close(point, high)
}

///|
/// The protected virtual implementation interface, with defaults supplied by the grid.
pub(open) trait Interpolation2DImpl {
  fn base(Self) -> Template2DImpl
  fn calculate(Self) -> Unit raise
  fn value(Self, Double, Double) -> Double raise
  fn x_min(Self) -> Double raise @base.QlError = _
  fn x_max(Self) -> Double raise @base.QlError = _
  fn y_min(Self) -> Double raise @base.QlError = _
  fn y_max(Self) -> Double raise @base.QlError = _
  fn x_values(Self) -> Array[Double] raise @base.QlError = _
  fn y_values(Self) -> Array[Double] raise @base.QlError = _
  fn z_data(Self) -> @linear_algebra.Matrix raise @base.QlError = _
  fn locate_x(Self, Double) -> Int32 raise @base.QlError = _
  fn locate_y(Self, Double) -> Int32 raise @base.QlError = _
  fn is_in_range(Self, Double, Double) -> Bool raise @base.QlError = _
}

///|
impl Interpolation2DImpl with fn x_min(self) {
  self.base().x_min()
}

///|
impl Interpolation2DImpl with fn x_max(self) {
  self.base().x_max()
}

///|
impl Interpolation2DImpl with fn y_min(self) {
  self.base().y_min()
}

///|
impl Interpolation2DImpl with fn y_max(self) {
  self.base().y_max()
}

///|
impl Interpolation2DImpl with fn x_values(self) {
  self.base().x_values()
}

///|
impl Interpolation2DImpl with fn y_values(self) {
  self.base().y_values()
}

///|
impl Interpolation2DImpl with fn z_data(self) {
  self.base().z_data()
}

///|
impl Interpolation2DImpl with fn locate_x(self, x) {
  self.base().locate_x(x)
}

///|
impl Interpolation2DImpl with fn locate_y(self, y) {
  self.base().locate_y(y)
}

///|
impl Interpolation2DImpl with fn is_in_range(self, x, y) {
  interpolation_2d_axis_contains(x, self.x_min(), self.x_max()) &&
  interpolation_2d_axis_contains(y, self.y_min(), self.y_max())
}

///|
pub struct Interpolation2D {
  priv implementation : &Interpolation2DImpl?
  priv extrapolator : Extrapolator
}

///|
pub fn Interpolation2D::new(
  implementation~ : &Interpolation2DImpl? = None,
) -> Interpolation2D {
  { implementation, extrapolator: Extrapolator::new(), }
}

///|
/// Shares the interpolation implementation and copies the extrapolation setting.
pub fn Interpolation2D::copy(self : Interpolation2D) -> Interpolation2D {
  let result = Interpolation2D::new(implementation=self.implementation)
  result.enable_extrapolation(enabled=self.allows_extrapolation())
  result
}

///|
fn Interpolation2D::required_implementation(
  self : Interpolation2D,
) -> &Interpolation2DImpl raise @base.QlError {
  match self.implementation {
    Some(implementation) => implementation
    None => @base.ql_fail("empty two-dimensional interpolation")
  }
}

///|
pub fn Interpolation2D::enable_extrapolation(
  self : Interpolation2D,
  enabled~ : Bool = true,
) -> Unit {
  self.extrapolator.enable_extrapolation(enabled~)
}

///|
pub fn Interpolation2D::disable_extrapolation(
  self : Interpolation2D,
  disabled~ : Bool = true,
) -> Unit {
  self.extrapolator.disable_extrapolation(disabled~)
}

///|
pub fn Interpolation2D::allows_extrapolation(self : Interpolation2D) -> Bool {
  self.extrapolator.allows_extrapolation()
}

///|
pub fn Interpolation2D::call(
  self : Interpolation2D,
  x : Double,
  y : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.check_range(x, y, allow_extrapolation)
  self.required_implementation().value(x, y)
}

///|
/// Protected range guard used by QuantLib implementations.
pub fn Interpolation2D::check_range(
  self : Interpolation2D,
  x : Double,
  y : Double,
  allow_extrapolation : Bool,
) -> Unit raise @base.QlError {
  let implementation = self.required_implementation()
  if !(allow_extrapolation ||
    self.allows_extrapolation() ||
    implementation.is_in_range(x, y)) {
    @base.ql_require(
      false,
      "interpolation range is [\{implementation.x_min()}, \{implementation.x_max()}] x [\{implementation.y_min()}, \{implementation.y_max()}]: extrapolation at (\{x}, \{y}) not allowed",
    )
  }
}

///|
pub fn Interpolation2D::x_min(
  self : Interpolation2D,
) -> Double raise @base.QlError {
  self.required_implementation().x_min()
}

///|
pub fn Interpolation2D::x_max(
  self : Interpolation2D,
) -> Double raise @base.QlError {
  self.required_implementation().x_max()
}

///|
pub fn Interpolation2D::y_min(
  self : Interpolation2D,
) -> Double raise @base.QlError {
  self.required_implementation().y_min()
}

///|
pub fn Interpolation2D::y_max(
  self : Interpolation2D,
) -> Double raise @base.QlError {
  self.required_implementation().y_max()
}

///|
pub fn Interpolation2D::x_values(
  self : Interpolation2D,
) -> Array[Double] raise @base.QlError {
  self.required_implementation().x_values()
}

///|
pub fn Interpolation2D::y_values(
  self : Interpolation2D,
) -> Array[Double] raise @base.QlError {
  self.required_implementation().y_values()
}

///|
pub fn Interpolation2D::z_data(
  self : Interpolation2D,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.required_implementation().z_data()
}

///|
pub fn Interpolation2D::locate_x(
  self : Interpolation2D,
  x : Double,
) -> Int32 raise @base.QlError {
  self.required_implementation().locate_x(x)
}

///|
pub fn Interpolation2D::locate_y(
  self : Interpolation2D,
  y : Double,
) -> Int32 raise @base.QlError {
  self.required_implementation().locate_y(y)
}

///|
pub fn Interpolation2D::is_in_range(
  self : Interpolation2D,
  x : Double,
  y : Double,
) -> Bool raise @base.QlError {
  self.required_implementation().is_in_range(x, y)
}

///|
pub fn Interpolation2D::update(self : Interpolation2D) -> Unit raise {
  self.required_implementation().calculate()
}

///|
test "2D interpolation copies share the implementation and have independent extrapolation" {
  let prices = @linear_algebra.Matrix::new(2, 2)
  let original = Bilinear::interpolate([0.0, 1.0], [0.0, 1.0], prices)
  let copy = original.copy()
  assert_false(copy.allows_extrapolation())
  copy.enable_extrapolation()
  assert_false(original.allows_extrapolation())
  let second_copy = copy.copy()
  copy.disable_extrapolation()
  assert_true(second_copy.allows_extrapolation())
  assert_true(
    physical_equal(
      original.required_implementation(),
      second_copy.required_implementation(),
    ),
  )
  prices[(0, 0)] = 7.0
  assert_eq(second_copy.call(0.0, 0.0), 7.0)
}
