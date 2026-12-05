// Ported from QuantLib v1.44 ql/math/linearleastsquaresregression.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dirk Eddelbuettel
// Copyright (C) 2006, 2009, 2010 Klaus Spanderen
// Copyright (C) 2010 Kakhkhor Abdijalilov
// Copyright (C) 2010 Slava Mazur

///|
/// A sample for the automatically generated linear basis. Built-in numeric
/// scalars are promoted to Double when used as regression coordinates.
pub(open) trait LinearRegressionInput {
  /// Returns the number of coordinates in the sample.
  fn dimensions(Self) -> Int32
  /// Returns the coordinate or raises an error if it is missing.
  fn coordinate(Self, Int32) -> Double raise @base.QlError
}

///|
pub impl LinearRegressionInput for Double with fn dimensions(_) {
  1
}

///|
pub impl LinearRegressionInput for Double with fn coordinate(self, index) {
  @base.ql_require(index == 0, "scalar regression samples have one coordinate")
  self
}

///|
pub impl LinearRegressionInput for Float with fn dimensions(_) {
  1
}

///|
pub impl LinearRegressionInput for Float with fn coordinate(self, index) {
  @base.ql_require(index == 0, "scalar regression samples have one coordinate")
  self.to_double()
}

///|
pub impl LinearRegressionInput for Int32 with fn dimensions(_) {
  1
}

///|
pub impl LinearRegressionInput for Int32 with fn coordinate(self, index) {
  @base.ql_require(index == 0, "scalar regression samples have one coordinate")
  self.to_double()
}

///|
pub impl LinearRegressionInput for Int64 with fn dimensions(_) {
  1
}

///|
pub impl LinearRegressionInput for Int64 with fn coordinate(self, index) {
  @base.ql_require(index == 0, "scalar regression samples have one coordinate")
  self.to_double()
}

///|
pub impl LinearRegressionInput for UInt32 with fn dimensions(_) {
  1
}

///|
pub impl LinearRegressionInput for UInt32 with fn coordinate(self, index) {
  @base.ql_require(index == 0, "scalar regression samples have one coordinate")
  self.to_double()
}

///|
pub impl LinearRegressionInput for UInt64 with fn dimensions(_) {
  1
}

///|
pub impl LinearRegressionInput for UInt64 with fn coordinate(self, index) {
  @base.ql_require(index == 0, "scalar regression samples have one coordinate")
  self.to_double()
}

///|
pub impl LinearRegressionInput for QlArray with fn dimensions(self) {
  self.length()
}

///|
pub impl LinearRegressionInput for QlArray with fn coordinate(self, index) {
  self.get_checked(index)
}

///|
pub impl LinearRegressionInput for Array[Double] with fn dimensions(self) {
  self.length()
}

///|
pub impl LinearRegressionInput for Array[Double] with fn coordinate(self, index) {
  @base.ql_require(
    index >= 0 && index < self.length(),
    "regression sample is missing coordinate \{index}",
  )
  self[index]
}

///|
pub struct LinearRegression {
  priv fit : GeneralLinearLeastSquares
}

///|
/// Fits one coefficient per coordinate, using the first sample to determine
/// the dimension. The intercept is the value of the constant basis column,
/// which is omitted when the intercept is zero.
///
/// ```mbt check
/// test {
///   let fit = @linear_algebra.LinearRegression::new([0.0, 1.0, 2.0], [
///     2.0, 5.0, 8.0,
///   ])
///   assert_eq(fit.dim(), 2)
/// }
/// ```
pub fn[X : LinearRegressionInput] LinearRegression::new(
  x : ArrayView[X],
  y : ArrayView[Double],
  intercept~ : Double = 1.0,
) -> LinearRegression raise {
  @base.ql_require(
    x.length() == y.length(),
    "sample set need to be of the same size",
  )
  @base.ql_require(!x.is_empty(), "sample set is too small")
  let dimensions = x[0].dimensions()
  let has_intercept = intercept != 0.0
  let max_dimensions = if has_intercept { x.length() - 1 } else { x.length() }
  @base.ql_require(dimensions <= max_dimensions, "sample set is too small")

  // QuantLib's details::LinearFcts and details::LinearFct build these columns.
  let basis : Array[(X) -> Double raise] = []
  if has_intercept {
    basis.push(fn(_) { intercept })
  }
  for index in 0..<dimensions {
    basis.push(sample => sample.coordinate(index))
  }
  LinearRegression::from_basis(x, y, basis)
}

///|
/// Fits the supplied basis in column order.
pub fn[X] LinearRegression::from_basis(
  x : ArrayView[X],
  y : ArrayView[Double],
  basis : ArrayView[(X) -> Double raise],
) -> LinearRegression raise {
  { fit: GeneralLinearLeastSquares::new(x, y, basis), }
}

///|
/// Provides the underlying fit for callers that accept GeneralLinearLeastSquares.
pub fn LinearRegression::as_general_linear_least_squares(
  self : LinearRegression,
) -> GeneralLinearLeastSquares {
  self.fit
}

///|
pub fn LinearRegression::coefficients(self : LinearRegression) -> QlArray {
  self.fit.coefficients()
}

///|
pub fn LinearRegression::residuals(self : LinearRegression) -> QlArray {
  self.fit.residuals()
}

///|
pub fn LinearRegression::standardErrors(self : LinearRegression) -> QlArray {
  self.fit.standardErrors()
}

///|
pub fn LinearRegression::error(self : LinearRegression) -> QlArray {
  self.fit.error()
}

///|
pub fn LinearRegression::size(self : LinearRegression) -> Int32 {
  self.fit.size()
}

///|
pub fn LinearRegression::dim(self : LinearRegression) -> Int32 {
  self.fit.dim()
}

///|
/// Compatibility interface for general linear least-squares regression.
pub struct LinearLeastSquaresRegression {
  priv fit : GeneralLinearLeastSquares
}

///|
pub fn[X] LinearLeastSquaresRegression::new(
  x : ArrayView[X],
  y : ArrayView[Double],
  basis : ArrayView[(X) -> Double raise],
) -> LinearLeastSquaresRegression raise {
  { fit: GeneralLinearLeastSquares::new(x, y, basis), }
}

///|
/// Provides the underlying fit for callers that accept GeneralLinearLeastSquares.
pub fn LinearLeastSquaresRegression::as_general_linear_least_squares(
  self : LinearLeastSquaresRegression,
) -> GeneralLinearLeastSquares {
  self.fit
}

///|
pub fn LinearLeastSquaresRegression::coefficients(
  self : LinearLeastSquaresRegression,
) -> QlArray {
  self.fit.coefficients()
}

///|
pub fn LinearLeastSquaresRegression::residuals(
  self : LinearLeastSquaresRegression,
) -> QlArray {
  self.fit.residuals()
}

///|
pub fn LinearLeastSquaresRegression::standardErrors(
  self : LinearLeastSquaresRegression,
) -> QlArray {
  self.fit.standardErrors()
}

///|
pub fn LinearLeastSquaresRegression::error(
  self : LinearLeastSquaresRegression,
) -> QlArray {
  self.fit.error()
}

///|
pub fn LinearLeastSquaresRegression::size(
  self : LinearLeastSquaresRegression,
) -> Int32 {
  self.fit.size()
}

///|
pub fn LinearLeastSquaresRegression::dim(
  self : LinearLeastSquaresRegression,
) -> Int32 {
  self.fit.dim()
}
