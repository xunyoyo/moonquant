// Ported from QuantLib v1.44 ql/math/quadratic.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
/// Quadratic polynomial a*x*x + b*x + c.
pub struct Quadratic {
  priv a : Double
  priv b : Double
  priv c : Double
}

///|
pub fn Quadratic::new(a : Double, b : Double, c : Double) -> Quadratic {
  { a, b, c, }
}

///|
pub fn Quadratic::turning_point(self : Quadratic) -> Double {
  -self.b / (2.0 * self.a)
}

///|
pub fn Quadratic::value_at_turning_point(self : Quadratic) -> Double {
  self.evaluate(self.turning_point())
}

///|
pub fn Quadratic::evaluate(self : Quadratic, x : Double) -> Double {
  x * (x * self.a + self.b) + self.c
}

///|
pub fn Quadratic::discriminant(self : Quadratic) -> Double {
  self.b * self.b - 4.0 * self.a * self.c
}

///|
/// Returns whether the roots are real and writes both roots to the output refs.
pub fn Quadratic::roots(
  self : Quadratic,
  x : Ref[Double],
  y : Ref[Double],
) -> Bool {
  let d = self.discriminant()
  if d < 0.0 {
    let turning_point = self.turning_point()
    x.val = turning_point
    y.val = turning_point
    false
  } else {
    let root_d = d.sqrt()
    x.val = (-self.b - root_d) / (2.0 * self.a)
    y.val = (-self.b + root_d) / (2.0 * self.a)
    true
  }
}

///|
