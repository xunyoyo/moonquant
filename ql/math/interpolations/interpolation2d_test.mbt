// Ported from QuantLib v1.44 ql/math/interpolations/interpolation2d.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2006 Ferdinando Ametrano
// Copyright (C) 2004, 2005, 2006, 2007 StatPro Italia srl

///|
priv struct RestrictedGrid {
  grid : @interpolations.Template2DImpl
}

///|
impl @interpolations.Interpolation2DImpl for RestrictedGrid with fn base(self) {
  self.grid
}

///|
impl @interpolations.Interpolation2DImpl for RestrictedGrid with fn calculate(_) {
  ()
}

///|
impl @interpolations.Interpolation2DImpl for RestrictedGrid with fn value(
  _,
  x,
  y,
) {
  x + y
}

///|
impl @interpolations.Interpolation2DImpl for RestrictedGrid with fn x_min(_) {
  0.5
}

///|
impl @interpolations.Interpolation2DImpl for RestrictedGrid with fn x_max(_) {
  1.5
}

///|
impl @interpolations.Interpolation2DImpl for RestrictedGrid with fn y_min(_) {
  0.25
}

///|
impl @interpolations.Interpolation2DImpl for RestrictedGrid with fn y_max(_) {
  0.75
}

///|
test "2D range checks dispatch to overridden grid bounds" {
  let matrix = @linear_algebra.Matrix::new(2, 3)
  let grid = @interpolations.Template2DImpl::new(
    [0.0, 1.0, 2.0],
    [0.0, 1.0],
    matrix,
  )
  let restricted : RestrictedGrid = { grid, }
  let implementation : &@interpolations.Interpolation2DImpl = restricted
  let interpolation = @interpolations.Interpolation2D::new(
    implementation=Some(implementation),
  )
  assert_eq(interpolation.x_min(), 0.5)
  assert_eq(interpolation.x_max(), 1.5)
  assert_eq(interpolation.y_min(), 0.25)
  assert_eq(interpolation.y_max(), 0.75)
  assert_true(interpolation.is_in_range(0.5, 0.75))
  assert_false(interpolation.is_in_range(0.25, 0.5))
  assert_false(interpolation.is_in_range(1.75, 0.5))
  assert_false(interpolation.is_in_range(1.0, 0.125))
  assert_false(interpolation.is_in_range(1.0, 0.875))
  assert_eq(interpolation.locate_x(1.0), 1)
  assert_eq(interpolation.locate_x(2.0), 1)
  assert_eq(interpolation.locate_y(1.0), 0)
  let denied = Ok(interpolation.call(0.25, 0.5)) catch { error => Err(error) }
  assert_true(denied is Err(@base.QlError::Requirement(_)))
  assert_eq(interpolation.call(0.25, 0.5, allow_extrapolation=true), 0.75)
  interpolation.enable_extrapolation()
  assert_eq(interpolation.call(0.25, 0.5), 0.75)
  let snapshot = interpolation.z_data()
  snapshot[(0, 0)] = 3.0
  assert_eq(interpolation.z_data()[(0, 0)], 0.0)
  matrix[(0, 0)] = 2.0
  interpolation.update()
  assert_eq(interpolation.z_data()[(0, 0)], 2.0)
}
