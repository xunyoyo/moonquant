// Ported from QuantLib v1.44 ql/math/optimization/projection.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/projection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2013 Peter Caspers

///|
priv struct ScaledProjection {
  projection : @optimization.ProjectionBase
}

///|
impl @optimization.Projection for ScaledProjection with fn base(self) {
  self.projection
}

///|
impl @optimization.Projection for ScaledProjection with fn project(self, x) {
  @optimization.Projection::project(self.projection, x).mul_scalar(2.0)
}

///|
impl @optimization.Projection for ScaledProjection with fn include(self, x) {
  @optimization.Projection::include(self.projection, x.div_scalar(2.0))
}

///|
test "projection dispatches both overrides through the trait object" {
  let input = @linear_algebra.QlArray::new(1, fill=2.0)
  let projection = @optimization.ProjectionBase::new(input)
  let builtin : &@optimization.Projection = projection
  let custom : &@optimization.Projection = ScaledProjection::{ projection, }
  assert_eq(builtin.project(input)[0], 2.0)
  assert_eq(custom.project(input)[0], 4.0)
  assert_eq(custom.include(custom.project(input))[0], 2.0)
}

///|
test "built-in projection selects free entries and restores original fixed values" {
  let input = @linear_algebra.QlArray::new(2, fill=1.0, increment=1.0)
  let projection = @optimization.ProjectionBase::new(input, fix_parameters=[
    true, false,
  ])
  input[0] = 8.0
  assert_eq(@optimization.Projection::project(projection, input)[0], 2.0)
  let free = @linear_algebra.QlArray::new(1, fill=4.0)
  let result = @optimization.Projection::include(projection, free)
  assert_eq(result[0], 1.0)
  assert_eq(result[1], 4.0)
  projection.map_free_parameters(free)
  assert_eq(projection.actual_parameters()[1], 4.0)
}
