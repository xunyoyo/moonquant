// Ported from QuantLib v1.44 ql/math/bspline.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Allen Kuo

///|
/// B-spline basis functions over a nondecreasing knot vector.
pub struct BSpline {
  priv degree : Int32
  priv max_index : Int32
  priv knots : Array[Double]
}

///|
pub fn BSpline::new(
  degree : Int32,
  max_index : Int32,
  knots : ArrayView[Double],
) -> BSpline raise @base.QlError {
  @base.ql_require(degree >= 1, "lowest degree B-spline has p = 1")
  @base.ql_require(max_index >= 1, "number of control points n+1 >= 2")
  @base.ql_require(degree <= max_index, "must have p <= n")
  @base.ql_require(
    knots.length() == degree + max_index + 2,
    "number of knots must equal p+n+2",
  )
  for index in 0..<(knots.length() - 1) {
    @base.ql_require(
      knots[index] <= knots[index + 1],
      "knots points must be nondecreasing",
    )
  }
  { degree, max_index, knots: knots.to_owned(), }
}

///|
pub fn BSpline::evaluate(
  self : BSpline,
  index : Int32,
  x : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    index >= 0 && index <= self.max_index,
    "i must not be greater than n",
  )
  self.bspline_basis(index, self.degree, x)
}

///|
fn BSpline::bspline_basis(
  self : BSpline,
  index : Int32,
  degree : Int32,
  x : Double,
) -> Double {
  if degree == 0 {
    if self.knots[index] <= x && x < self.knots[index + 1] {
      1.0
    } else {
      0.0
    }
  } else {
    (x - self.knots[index]) /
    (self.knots[index + degree] - self.knots[index]) *
    self.bspline_basis(index, degree - 1, x) +
    (self.knots[index + degree + 1] - x) /
    (self.knots[index + degree + 1] - self.knots[index + 1]) *
    self.bspline_basis(index + 1, degree - 1, x)
  }
}
