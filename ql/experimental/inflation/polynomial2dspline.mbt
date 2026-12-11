// Ported from QuantLib v1.44 ql/experimental/inflation/polynomial2Dspline.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2004 StatPro Italia srl
// Copyright (C) 2009 Bernd Engelmann

///|
/// Polynomial interpolation in the y direction followed by a cubic spline in x.
pub struct Polynomial2DSplineImpl {
  priv base_ : @interpolations.Template2DImpl
  priv y_values : Array[Double]
  priv z_data : @linear_algebra.Matrix
  priv polynomials_ : Array[PolynomialColumn]
}

///|
priv struct PolynomialColumn {
  column : Int32
  samples : Array[Double]
  interpolation : @interpolations.Interpolation
}

///|
/// Creates and calculates the per-column parabolic interpolants.
pub fn Polynomial2DSplineImpl::new(
  x_values : Array[Double],
  y_values : Array[Double],
  z_data : @linear_algebra.Matrix,
) -> Polynomial2DSplineImpl raise {
  let base_ = @interpolations.Template2DImpl::new(x_values, y_values, z_data)
  let result = { base_, y_values, z_data, polynomials_: [], }
  @interpolations.Interpolation2DImpl::calculate(result)
  result
}

///|
/// Checks dimensions and creates the y direction interpolation for each x column.
pub impl @interpolations.Interpolation2DImpl for Polynomial2DSplineImpl with fn calculate(
  self,
) raise {
  let z = self.z_data
  @base.ql_require(
    z.rows() == self.y_values.length(),
    "size mismatch of the interpolation data",
  )
  // QuantLib appends another set of columns on every explicit update().
  for column in 0..<z.columns() {
    let samples = z.column_iter(column).to_array()
    let interpolation = @interpolations.Parabolic::new(self.y_values, samples)
    self.polynomials_.push({ column, samples, interpolation, })
  }
}

///|
pub impl @interpolations.Interpolation2DImpl for Polynomial2DSplineImpl with fn base(
  self,
) {
  self.base_
}

///|
/// Evaluates each y interpolant, then interpolates those values along x.
pub impl @interpolations.Interpolation2DImpl for Polynomial2DSplineImpl with fn value(
  self,
  x,
  y,
) raise {
  let x_values = self.base_.x_values()
  let section = self.polynomials_.map(column => {
    // C++ retains column iterators. Refresh ordinates while preserving the
    // coefficients calculated when this column was appended.
    for row in 0..<column.samples.length() {
      column.samples[row] = self.z_data[(row, column.column)]
    }
    column.interpolation.call(y, allow_extrapolation=true)
  })
  @base.ql_require(
    section.length() == x_values.length(),
    "size mismatch of the interpolation data",
  )
  let spline = @interpolations.CubicInterpolation::new(
    x_values,
    section,
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.SecondDerivative,
    left_condition_value=0.0,
    right_condition=@interpolations.SecondDerivative,
    right_condition_value=0.0,
  )
  spline.call(x, allow_extrapolation=true)
}

///|
/// Two dimensional polynomial and spline interpolation.
pub struct Polynomial2DSpline {
  priv interpolation_ : @interpolations.Interpolation2D
}

///|
/// Constructs the interpolation over sorted coordinate arrays.
pub fn Polynomial2DSpline::new(
  x_values : Array[Double],
  y_values : Array[Double],
  z_data : @linear_algebra.Matrix,
) -> Polynomial2DSpline raise {
  let implementation = Polynomial2DSplineImpl::new(x_values, y_values, z_data)
  let trait_implementation : &@interpolations.Interpolation2DImpl = implementation
  let interpolation_ = @interpolations.Interpolation2D::new(
    implementation=Some(trait_implementation),
  )
  { interpolation_, }
}

///|
pub fn Polynomial2DSpline::value(
  self : Polynomial2DSpline,
  x : Double,
  y : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise {
  self.interpolation_.call(x, y, allow_extrapolation~)
}

///|
pub fn Polynomial2DSpline::as_interpolation(
  self : Polynomial2DSpline,
) -> @interpolations.Interpolation2D {
  self.interpolation_
}

///|
/// Polynomial two dimensional interpolation factory.
pub struct Polynomial(Unit)

///|
pub fn Polynomial::new() -> Polynomial {
  Polynomial(())
}

///|
pub fn Polynomial::interpolate(
  _self : Polynomial,
  x_values : Array[Double],
  y_values : Array[Double],
  z_data : @linear_algebra.Matrix,
) -> @interpolations.Interpolation2D raise {
  Polynomial2DSpline::new(x_values, y_values, z_data).as_interpolation()
}
