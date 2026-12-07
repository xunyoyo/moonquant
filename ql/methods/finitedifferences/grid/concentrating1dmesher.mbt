// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/concentrating1dmesher.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/concentrating1dmesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ralph Schreyer
// Copyright (C) 2014 Johannes Göttker-Schnetmann
// Copyright (C) 2014 Klaus Spanderen
// Copyright (C) 2015 Peter Caspers

///|
/// One-dimensional grid mesher concentrating nodes around critical points.
pub struct Concentrating1dMesher {
  base_ : Fdm1dMesherBase
}

///|
/// Creates a mesher concentrated around one optional point. `density` is
/// scaled by the interval length, as in QuantLib's pair constructor.
pub fn Concentrating1dMesher::new(
  start : Double,
  end : Double,
  size : Int32,
  c_point~ : Double = @base.null(),
  density~ : Double = @base.null(),
  require_c_point~ : Bool = false,
) -> Concentrating1dMesher raise {
  @base.ql_require(end > start, "end must be larger than start")
  let null = @base.null()
  let density = if @base.is_null(density) {
    null
  } else {
    density * (end - start)
  }
  @base.ql_require(
    @base.is_null(c_point) || (c_point >= start && c_point <= end),
    "cPoint must be between start and end",
  )
  @base.ql_require(
    @base.is_null(density) || density > 0.0,
    "density > 0 required",
  )
  @base.ql_require(
    @base.is_null(c_point) || !@base.is_null(density),
    "density must be given if cPoint is given",
  )
  @base.ql_require(
    !require_c_point || !@base.is_null(c_point),
    "cPoint is required in grid but not given",
  )

  let base = Fdm1dMesherBase::new(size)
  let dx = 1.0 / (size - 1).to_double()
  if !@base.is_null(c_point) {
    let c1 = @core_math.asinh((start - c_point) / density)
    let c2 = @core_math.asinh((end - c_point) / density)
    let transform = if require_c_point {
      let u : Array[Double] = Array(capacity=3)
      let z : Array[Double] = Array(capacity=3)
      u.push(0.0)
      z.push(0.0)
      if !@math.close(c_point, start) && !@math.close(c_point, end) {
        let z0 = -c1 / (c2 - c1)
        let rounded_index = (z0 * (size - 1).to_double()).round().to_int()
        let upper_clamped = if rounded_index < size - 2 {
          rounded_index
        } else {
          size - 2
        }
        let interior_index = if upper_clamped > 1 { upper_clamped } else { 1 }
        let u0 = interior_index.to_double() / (size - 1).to_double()
        u.push(u0)
        z.push(z0)
      }
      u.push(1.0)
      z.push(1.0)
      Some(@interpolations.LinearInterpolation::new(u, z))
    } else {
      None
    }
    for i in 1..<(size - 1) {
      let li = match transform {
        Some(interpolation) => interpolation.call(i.to_double() * dx)
        None => i.to_double() * dx
      }
      base.set_location(
        i,
        c_point + density * @core_math.sinh(c1 * (1.0 - li) + c2 * li),
      )
    }
  } else {
    for i in 1..<(size - 1) {
      base.set_location(i, start + i.to_double() * dx * (end - start))
    }
  }
  base.set_location(0, start)
  base.set_location(size - 1, end)
  for i in 0..<(size - 1) {
    let spacing = base.location(i + 1) - base.location(i)
    base.set_dplus(i, spacing)
    base.set_dminus(i + 1, spacing)
  }
  base.set_dplus(size - 1, null)
  base.set_dminus(0, null)
  { base_: base, }
}

///|
/// Creates a mesher concentrated around one or more critical points.
/// Each point is `(location, relative_density, required)`.
pub fn Concentrating1dMesher::with_points(
  start : Double,
  end : Double,
  size : Int32,
  c_points : Array[(Double, Double, Bool)],
  tol~ : Double = 1.0e-8,
) -> Concentrating1dMesher raise {
  @base.ql_require(end > start, "end must be larger than start")
  let points = Array::makei(c_points.length(), i => c_points[i].0)
  let betas = Array::makei(c_points.length(), i => {
    @math.squared(c_points[i].1 * (end - start))
  })

  let mut a_init = 0.0
  for i in 0..<points.length() {
    let c1 = @core_math.asinh((start - points[i]) / betas[i])
    let c2 = @core_math.asinh((end - points[i]) / betas[i])
    a_init += (c2 - c1) / points.length().to_double()
  }

  let integration = OdeIntegrationFct::new(points, betas, tol)
  let root_function : &@solvers1d.SolverFunction = MesherRootFunction::new(x => {
    integration.solve(x, start, 0.0, 1.0) - end
  })
  let a = @solvers1d.Brent::new().solve_with_step(
    root_function,
    tol,
    a_init,
    0.1 * a_init,
  )

  let x = Array::make(size, 0.0)
  let y = Array::make(size, 0.0)
  let dx = 1.0 / (size - 1).to_double()
  y[0] = start
  for i in 1..<size {
    x[i] = i.to_double() * dx
    y[i] = integration.solve(a, y[i - 1], x[i - 1], x[i])
  }

  let dy = y[size - 1] - end
  for i in 1..<size {
    y[i] -= i.to_double() * dx * dy
  }
  let ode_solution = @interpolations.LinearInterpolation::new(x, y)

  let weights : Array[(Double, Double)] = [(0.0, 0.0)]
  for i in 0..<points.length() {
    let (point, _, required) = c_points[i]
    if required && point > start && point < end {
      let j = lower_bound_index(y, point)
      let point_function : &@solvers1d.SolverFunction = MesherRootFunction::new(location => {
          ode_solution.call(location, allow_extrapolation=true) - point
        },
      )
      let e = @solvers1d.Brent::new().solve_with_step(
        point_function,
        @base.QL_EPSILON,
        x[j],
        0.5 / size.to_double(),
      )
      let transformed_x = if x[size - 2] < x[j] { x[size - 2] } else { x[j] }
      weights.push((transformed_x, e))
    }
  }
  weights.push((1.0, 1.0))
  weights.sort_by(compare_weights)
  let unique_weights : Array[(Double, Double)] = Array(
    capacity=weights.length(),
  )
  for weight in weights {
    if unique_weights.is_empty() ||
      !weight_equal_on_first(
        unique_weights[unique_weights.length() - 1],
        weight,
      ) {
      unique_weights.push(weight)
    }
  }
  let u = Array::makei(unique_weights.length(), i => unique_weights[i].0)
  let z = Array::makei(unique_weights.length(), i => unique_weights[i].1)
  let transform = @interpolations.LinearInterpolation::new(u, z)

  let base = Fdm1dMesherBase::new(size)
  for i in 0..<size {
    base.set_location(i, ode_solution.call(transform.call(i.to_double() * dx)))
  }
  set_mesher_spacings(base, size)
  { base_: base, }
}

///|
/// Adaptively integrates the ODE used to distribute grid nodes.
priv struct OdeIntegrationFct {
  points : Array[Double]
  betas : Array[Double]
  integrator : @ode.AdaptiveRungeKutta
}

///|
fn OdeIntegrationFct::new(
  points : Array[Double],
  betas : Array[Double],
  tol : Double,
) -> OdeIntegrationFct {
  { points, betas, integrator: @ode.AdaptiveRungeKutta::new(eps=tol), }
}

///|
fn OdeIntegrationFct::solve(
  self : OdeIntegrationFct,
  a : Double,
  y0 : Double,
  x0 : Double,
  x1 : Double,
) -> Double raise {
  self.integrator.evaluate_scalar((_, y) => self.jac(a, y), y0, x0, x1)
}

///|
fn OdeIntegrationFct::jac(
  self : OdeIntegrationFct,
  a : Double,
  y : Double,
) -> Double {
  let mut sum = 0.0
  for i in 0..<self.points.length() {
    sum += 1.0 / (self.betas[i] + @math.squared(y - self.points[i]))
  }
  a / sum.sqrt()
}

///|
priv struct MesherRootFunction {
  function : (Double) -> Double raise
}

///|
fn MesherRootFunction::new(
  function : (Double) -> Double raise,
) -> MesherRootFunction {
  { function, }
}

///|
impl @solvers1d.SolverFunction for MesherRootFunction with fn value(self, x) {
  (self.function)(x)
}

///|
impl @solvers1d.SolverFunction for MesherRootFunction with fn derivative(
  _self,
  _x,
) {
  None
}

///|
fn lower_bound_index(values : Array[Double], target : Double) -> Int32 {
  for low = 0, high = values.length(); high > low; {
    let middle = low + (high - low) / 2
    if values[middle] < target {
      continue middle + 1, high
    }
    continue low, middle
  } nobreak {
    low
  }
}

///|
fn weight_equal_on_first(
  left : (Double, Double),
  right : (Double, Double),
) -> Bool {
  @math.close_enough(left.0, right.0, n=1000)
}

///|
fn compare_weights(left : (Double, Double), right : (Double, Double)) -> Int32 {
  if left.0 < right.0 {
    -1
  } else if right.0 < left.0 {
    1
  } else {
    compare(left.1, right.1)
  }
}

///|
fn set_mesher_spacings(base : Fdm1dMesherBase, size : Int32) -> Unit {
  for i in 0..<(size - 1) {
    let spacing = base.location(i + 1) - base.location(i)
    base.set_dplus(i, spacing)
    base.set_dminus(i + 1, spacing)
  }
  base.set_dplus(size - 1, @base.null())
  base.set_dminus(0, @base.null())
}

///|
pub impl Fdm1dMesher for Concentrating1dMesher with fn base(self) {
  self.base_
}
