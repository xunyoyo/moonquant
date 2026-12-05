// Ported from QuantLib v1.44 ql/math/optimization/spherecylinder.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
/// Finds points on the intersection of a sphere and cylinder closest to a target.
pub struct SphereCylinderOptimizer {
  priv r : Double
  priv s : Double
  priv alpha : Double
  priv z1 : Double
  priv z2 : Double
  priv z3 : Double
  priv top_value : Double
  priv bottom_value : Double
  priv non_empty : Bool
  priv zweight : Double
}

///|
pub fn SphereCylinderOptimizer::new(
  r : Double,
  s : Double,
  alpha : Double,
  z1 : Double,
  z2 : Double,
  z3 : Double,
  zweight~ : Double = 1.0,
) -> SphereCylinderOptimizer raise @base.QlError {
  @base.ql_require(r > 0.0, "sphere must have positive radius")
  let s = if s < 0.0 { 0.0 } else { s }
  @base.ql_require(alpha > 0.0, "cylinder centre must have positive coordinate")
  let non_empty = (alpha - s).abs() <= r
  let cylinder_inside = r * r - (s + alpha) * (s + alpha)
  let (top_value, bottom_value) = if cylinder_inside > 0.0 {
    (alpha + s, alpha - s)
  } else {
    let bottom_value = alpha - s
    let tmp = r * r - (s * s + alpha * alpha)
    let top_value = if tmp <= 0.0 {
      let top_value2 = (s * s - tmp * tmp / (4.0 * alpha * alpha)).sqrt()
      alpha - (s * s - top_value2 * top_value2).sqrt()
    } else {
      alpha + tmp / (2.0 * alpha)
    }
    (top_value, bottom_value)
  }
  { r, s, alpha, z1, z2, z3, top_value, bottom_value, non_empty, zweight, }
}

///|
pub fn SphereCylinderOptimizer::is_intersection_non_empty(
  self : SphereCylinderOptimizer,
) -> Bool {
  self.non_empty
}

///|
fn SphereCylinderOptimizer::objective_function(
  self : SphereCylinderOptimizer,
  x1 : Double,
) -> Double {
  let x2sq = self.s * self.s - (x1 - self.alpha) * (x1 - self.alpha)
  let x2 = if x2sq >= 0.0 { x2sq.sqrt() } else { 0.0 }
  let x3 = (self.r * self.r - x1 * x1 - x2 * x2).sqrt()
  let mut err = 0.0
  err += (x1 - self.z1) * (x1 - self.z1)
  err += (x2 - self.z2) * (x2 - self.z2)
  err += (x3 - self.z3) * (x3 - self.z3) * self.zweight
  err
}

///|
fn brent_minimize(
  low : Double,
  mid : Double,
  high : Double,
  tolerance : Double,
  max_iterations : Int32,
  objective_function : (Double) -> Double,
) -> Double {
  let w = 0.5 * (3.0 - 5.0.sqrt())
  let mut x = w * low + (1.0 - w) * high
  if mid > low && mid < high {
    x = mid
  }
  let mut mid_value = objective_function(x)
  let mut low = low
  let mut high = high
  let mut iterations = 0
  while high - low > tolerance && iterations < max_iterations {
    if x - low > high - x {
      let tentative_new_mid = w * low + (1.0 - w) * x
      let tentative_new_mid_value = objective_function(tentative_new_mid)
      if tentative_new_mid_value < mid_value {
        high = x
        x = tentative_new_mid
        mid_value = tentative_new_mid_value
      } else {
        low = tentative_new_mid
      }
    } else {
      let tentative_new_mid = w * x + (1.0 - w) * high
      let tentative_new_mid_value = objective_function(tentative_new_mid)
      if tentative_new_mid_value < mid_value {
        low = x
        x = tentative_new_mid
        mid_value = tentative_new_mid_value
      } else {
        high = tentative_new_mid
      }
    }
    iterations += 1
  }
  x
}

///|
pub fn SphereCylinderOptimizer::find_closest(
  self : SphereCylinderOptimizer,
  max_iterations : Int32,
  tolerance : Double,
  y1 : @ref.Ref[Double],
  y2 : @ref.Ref[Double],
  y3 : @ref.Ref[Double],
) -> Unit {
  let x1 = @ref.Ref(0.0)
  let x2 = @ref.Ref(0.0)
  let x3 = @ref.Ref(0.0)
  ignore(self.find_by_projection(x1, x2, x3))
  y1.val = brent_minimize(
    self.bottom_value,
    x1.val,
    self.top_value,
    tolerance,
    max_iterations,
    fn(x) { self.objective_function(x) },
  )
  y2.val = (self.s * self.s - (y1.val - self.alpha) * (y1.val - self.alpha)).sqrt()
  y3.val = (self.r * self.r - y1.val * y1.val - y2.val * y2.val).sqrt()
}

///|
pub fn SphereCylinderOptimizer::find_by_projection(
  self : SphereCylinderOptimizer,
  y1 : @ref.Ref[Double],
  y2 : @ref.Ref[Double],
  y3 : @ref.Ref[Double],
) -> Bool {
  let z1_moved = self.z1 - self.alpha
  let distance = (z1_moved * z1_moved + self.z2 * self.z2).sqrt()
  let scale = self.s / distance
  let y1_moved = z1_moved * scale
  y1.val = self.alpha + y1_moved
  y2.val = scale * self.z2
  let residual = self.r * self.r - y1.val * y1.val - y2.val * y2.val
  if residual >= 0.0 {
    y3.val = residual.sqrt()
    true
  } else if !self.is_intersection_non_empty() {
    y3.val = 0.0
    false
  } else {
    y3.val = 0.0
    y1.val = self.top_value
    y2.val = (self.r * self.r - y1.val * y1.val).sqrt()
    true
  }
}

///|
pub fn sphere_cylinder_optimizer_closest(
  r : Double,
  s : Double,
  alpha : Double,
  z1 : Double,
  z2 : Double,
  z3 : Double,
  max_iterations : UInt32,
  tolerance : Double,
  final_weight~ : Double = 1.0,
) -> Array[Double] raise @base.QlError {
  let optimizer = SphereCylinderOptimizer::new(
    r,
    s,
    alpha,
    z1,
    z2,
    z3,
    zweight=final_weight,
  )
  @base.ql_require(
    optimizer.is_intersection_non_empty(),
    "intersection empty so no solution",
  )
  let y1 = @ref.Ref(0.0)
  let y2 = @ref.Ref(0.0)
  let y3 = @ref.Ref(0.0)
  if max_iterations == 0U {
    ignore(optimizer.find_by_projection(y1, y2, y3))
  } else {
    optimizer.find_closest(
      max_iterations.reinterpret_as_int(),
      tolerance,
      y1,
      y2,
      y3,
    )
  }
  [y1.val, y2.val, y3.val]
}
