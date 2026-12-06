// Ported from QuantLib v1.44 ql/math/interpolations/flatextrapolation2d.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Junjie Guo

///|
pub struct FlatExtrapolator2DImpl {
  priv decorated : Interpolation2D
  priv grid : Template2DImpl
}

///|
pub fn FlatExtrapolator2DImpl::new(
  decorated : Interpolation2D,
) -> FlatExtrapolator2DImpl raise {
  decorated.update()
  let grid = Interpolation2DImpl::base(decorated.required_implementation())
  { decorated, grid, }
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn base(self) {
  self.grid
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn calculate(self) raise {
  Interpolation2D::update(self.decorated)
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn x_min(self) raise @base.QlError {
  self.decorated.x_min()
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn x_max(self) raise @base.QlError {
  self.decorated.x_max()
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn y_min(self) raise @base.QlError {
  self.decorated.y_min()
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn y_max(self) raise @base.QlError {
  self.decorated.y_max()
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn x_values(self) raise @base.QlError {
  self.decorated.x_values()
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn y_values(self) raise @base.QlError {
  self.decorated.y_values()
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn z_data(self) raise @base.QlError {
  self.decorated.z_data()
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn locate_x(self, x) raise @base.QlError {
  self.decorated.locate_x(x)
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn locate_y(self, y) raise @base.QlError {
  self.decorated.locate_y(y)
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn is_in_range(
  self,
  x,
  y,
) raise @base.QlError {
  self.decorated.is_in_range(x, y)
}

///|
impl Interpolation2DImpl for FlatExtrapolator2DImpl with fn value(self, x, y) raise {
  let x0 = self.decorated.x_min()
  let x1 = self.decorated.x_max()
  let y0 = self.decorated.y_min()
  let y1 = self.decorated.y_max()
  let bound_x = if x < x0 { x0 } else if x > x1 { x1 } else { x }
  let bound_y = if y < y0 { y0 } else if y > y1 { y1 } else { y }
  self.decorated.call(bound_x, bound_y, allow_extrapolation=true)
}

///|
pub struct FlatExtrapolator2D {
  priv interpolation : Interpolation2D
}

///|
pub fn FlatExtrapolator2D::new(
  decorated : Interpolation2D,
) -> FlatExtrapolator2D raise {
  let concrete = FlatExtrapolator2DImpl::new(decorated)
  let implementation : &Interpolation2DImpl = concrete
  { interpolation: Interpolation2D::new(implementation=Some(implementation)), }
}

///|
pub fn FlatExtrapolator2D::as_interpolation(
  self : FlatExtrapolator2D,
) -> Interpolation2D {
  self.interpolation
}
