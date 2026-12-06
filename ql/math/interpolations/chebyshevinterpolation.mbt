// Ported from QuantLib v1.44 ql/math/interpolations/chebyshevinterpolation.hpp.
// Ported from QuantLib v1.44 ql/math/interpolations/chebyshevinterpolation.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Klaus Spanderen

///|
#derive(Eq)
pub(all) enum PointsType {
  FirstKind
  SecondKind
}

///|
pub struct ChebyshevInterpolation {
  priv x : Array[Double]
  priv y : Array[Double]
  priv interpolation : LagrangeInterpolation
}

///|
pub fn ChebyshevInterpolation::new(
  y : Array[Double],
  points_type~ : PointsType = SecondKind,
) -> ChebyshevInterpolation raise @base.QlError {
  let x = ChebyshevInterpolation::nodes_for(y.length(), points_type)
  let stored_y = y.copy()
  let interpolation = LagrangeInterpolation::new(x, stored_y)
  { x, y: stored_y, interpolation, }
}

///|
pub fn ChebyshevInterpolation::from_function(
  n : Int32,
  f : (Double) -> Double raise,
  points_type~ : PointsType = SecondKind,
) -> ChebyshevInterpolation raise {
  let x = ChebyshevInterpolation::nodes_for(n, points_type)
  let y = Array::makei(n, i => f(x[i]))
  ChebyshevInterpolation::new(y, points_type~)
}

///|
pub fn ChebyshevInterpolation::nodes_for(
  n : Int32,
  points_type : PointsType,
) -> Array[Double] raise @base.QlError {
  @base.ql_require(n > 0, "Chebyshev interpolation requires at least one point")
  match points_type {
    FirstKind =>
      Array::makei(n, i => {
        -@core_math.cos((i.to_double() + 0.5) * @base.M_PI / n.to_double())
      })
    SecondKind => {
      @base.ql_require(
        n > 1,
        "Second-kind Chebyshev interpolation requires at least two points",
      )
      Array::makei(n, i => {
        -@core_math.cos(i.to_double() * @base.M_PI / (n - 1).to_double())
      })
    }
  }
}

///|
pub fn ChebyshevInterpolation::nodes(
  self : ChebyshevInterpolation,
) -> Array[Double] {
  self.x.copy()
}

///|
pub fn ChebyshevInterpolation::updateY(
  self : ChebyshevInterpolation,
  y : Array[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(
    y.length() == self.y.length(),
    "interpolation override has the wrong length",
  )
  for i in 0..<y.length() {
    self.y[i] = y[i]
  }
}

///|
pub fn ChebyshevInterpolation::value(
  self : ChebyshevInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  if !allow_extrapolation && !self.interpolation.is_in_range(x) {
    @base.ql_require(
      false, "Chebyshev interpolation point is outside the node range",
    )
  }
  self.interpolation.value(self.y[:], x)
}

///|
pub fn ChebyshevInterpolation::as_interpolation(
  self : ChebyshevInterpolation,
) -> Interpolation {
  self.interpolation.as_interpolation()
}

///|
pub fn ChebyshevInterpolation::derivative(
  self : ChebyshevInterpolation,
  x : Double,
  allow_extrapolation~ : Bool = false,
) -> Double raise @base.QlError {
  self.as_interpolation().derivative(x, allow_extrapolation~)
}
