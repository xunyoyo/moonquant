// Ported from QuantLib v1.44 ql/math/integrals/twodimensionalintegral.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Klaus Spanderen

///|
/// Integrates a function over a rectangle using nested one-dimensional rules.
pub struct TwoDimensionalIntegral {
  priv integrator_x : &Integrator
  priv integrator_y : &Integrator
}

///|
pub fn TwoDimensionalIntegral::new(
  integrator_x : &Integrator,
  integrator_y : &Integrator,
) -> TwoDimensionalIntegral {
  { integrator_x, integrator_y, }
}

///|
/// With x fixed at each outer node, integrate over the y bounds.
pub fn TwoDimensionalIntegral::call(
  self : TwoDimensionalIntegral,
  f : (Double, Double) -> Double raise,
  a : (Double, Double),
  b : (Double, Double),
) -> Double raise {
  let (ax, ay) = a
  let (bx, by) = b
  self.integrator_x.call(
    x => self.integrator_y.call(y => f(x, y), ay, by),
    ax,
    bx,
  )
}
