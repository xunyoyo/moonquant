// Ported from QuantLib v1.44 `ql/math/interpolation.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl

///|
test "template implementation reads the y prefix and observes shared changes" {
  let x = [0.0, 1.0]
  let y = [10.0, 20.0, 30.0]
  let template = @interpolations.TemplateImpl::new(x, y)
  assert_eq(template.y_values(), [10.0, 20.0])
  y[1] = 25.0
  assert_eq(template.y_values(), [10.0, 25.0])
}

///|
test "interpolation copy shares its implementation and copies extrapolation state" {
  let implementation : &@interpolations.InterpolationImpl = LinearInterpolationImpl::{
    x: [0.0, 2.0],
  }
  let interpolation = @interpolations.Interpolation::new(
    implementation=Some(implementation),
  )
  let copy = interpolation.copy()
  copy.enable_extrapolation()
  assert_true(copy.allows_extrapolation())
  assert_false(interpolation.allows_extrapolation())
  assert_eq(copy.call(3.0), 3.0)
  let rejected = Some(interpolation.call(3.0)) catch { _ => None }
  assert_true(rejected is None)
}

///|
test "interpolate without update accepts both factory call shapes" {
  let no_flag_factory = @interpolations.InterpolationFactory::without_update_flag(fn(
      _x,
      _y,
    ) {
      @interpolations.Interpolation::new()
    },
  )
  let no_flag_result = @interpolations.interpolate_without_update(
    no_flag_factory,
    [0.0, 1.0],
    [10.0, 20.0],
  )
  assert_true(no_flag_result.empty())

  let flag_factory = @interpolations.InterpolationFactory::with_update_flag(fn(
    _x,
    _y,
    update,
  ) raise @base.QlError {
    @base.ql_require(!update, "interpolate_without_update passed update=true")
    @interpolations.Interpolation::new()
  })
  let flag_result = @interpolations.interpolate_without_update(
    flag_factory,
    [0.0, 1.0],
    [10.0, 20.0],
  )
  assert_true(flag_result.empty())
}

///|
struct LinearInterpolationImpl {
  x : Array[Double]
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn update(
  _self,
) {
  ()
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn x_min(
  self,
) {
  self.x[0]
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn x_max(
  self,
) {
  self.x[self.x.length() - 1]
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn x_values(
  self,
) {
  self.x.copy()
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn y_values(
  self,
) {
  self.x.copy()
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn is_in_range(
  self,
  x,
) {
  x >= self.x[0] && x <= self.x[self.x.length() - 1]
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn value(
  _self,
  x,
) {
  x
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn primitive(
  _self,
  x,
) {
  x
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn derivative(
  _self,
  _x,
) {
  1.0
}

///|
pub impl @interpolations.InterpolationImpl for LinearInterpolationImpl with fn second_derivative(
  _self,
  _x,
) {
  0.0
}
