// Ported from QuantLib v1.44 ql/experimental/inflation/polynomial2Dspline.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2004 StatPro Italia srl
// Copyright (C) 2009 Bernd Engelmann

///|
test "polynomial columns retain sample values and append on update" {
  let z = @linear_algebra.Matrix::from_rows([[0.0, 4.0], [1.0, 5.0], [4.0, 8.0]])
  let surface = Polynomial::new().interpolate([0.0, 2.0], [0.0, 1.0, 2.0], z)
  assert_eq(surface.call(1.0, 0.5), 2.25)
  assert_eq(surface.call(3.0, 3.0, allow_extrapolation=true), 15.0)
  z[(0, 0)] = 2.0
  assert_eq(surface.call(0.0, 0.5), 2.25)
  surface.update()
  let result = Ok(surface.call(1.0, 0.5)) catch { error => Err(error) }
  assert_true(
    result
    is Err(
      @base.QlError::Requirement("size mismatch of the interpolation data"),
    ),
  )
}
