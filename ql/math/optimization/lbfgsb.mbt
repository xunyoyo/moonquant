// Ported from QuantLib v1.44 ql/math/optimization/lbfgsb.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/lbfgsb.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Colin Alberts

///|
fn lbfgsb_dot(a : Array[Double], b : Array[Double]) -> Double {
  let mut sum = 0.0
  for i in 0..<a.length() {
    sum += a[i] * b[i]
  }
  sum
}

///|
fn lbfgsb_norm(a : Array[Double]) -> Double {
  lbfgsb_dot(a, a).sqrt()
}

///|
fn lbfgsb_add(a : Array[Double], b : Array[Double]) -> Array[Double] {
  let result = Array::make(a.length(), 0.0)
  for i in 0..<a.length() {
    result[i] = a[i] + b[i]
  }
  result
}

///|
fn lbfgsb_sub(a : Array[Double], b : Array[Double]) -> Array[Double] {
  let result = Array::make(a.length(), 0.0)
  for i in 0..<a.length() {
    result[i] = a[i] - b[i]
  }
  result
}

///|
fn lbfgsb_scale(a : Array[Double], scale : Double) -> Array[Double] {
  Array::from_iter(a.iter().map(x => x * scale))
}

///|
fn lbfgsb_no_upper(value : Double) -> Bool {
  value >= 0.5 * @base.QL_MAX_REAL
}

///|
fn lbfgsb_no_lower(value : Double) -> Bool {
  value <= -0.5 * @base.QL_MAX_REAL
}

///|
priv struct LBFGSBCompactRep {
  priv w : @linear_algebra.Matrix
  priv m : @linear_algebra.Matrix
  priv theta : Double
  priv columns : Int32
}

///|
fn lbfgsb_build_compact(
  s_pairs : Array[Array[Double]],
  y_pairs : Array[Array[Double]],
  theta : Double,
) -> LBFGSBCompactRep raise @base.QlError {
  let columns = s_pairs.length()
  if columns == 0 {
    return {
      w: @linear_algebra.Matrix::new(0, 0),
      m: @linear_algebra.Matrix::new(0, 0),
      theta,
      columns,
    }
  }
  let n = s_pairs[0].length()
  let w = @linear_algebra.Matrix::new(n, 2 * columns)
  let st_y = Array::make(columns * columns, 0.0)
  let st_s = Array::make(columns * columns, 0.0)
  for j in 0..<columns {
    for i in 0..<n {
      w.set((i, j), y_pairs[j][i])
      w.set((i, columns + j), theta * s_pairs[j][i])
    }
  }
  for i in 0..<columns {
    for j in 0..<columns {
      st_s[i * columns + j] = lbfgsb_dot(s_pairs[i], s_pairs[j])
      st_y[i * columns + j] = lbfgsb_dot(s_pairs[i], y_pairs[j])
    }
  }
  let mid = @linear_algebra.Matrix::new(2 * columns, 2 * columns)
  for i in 0..<columns {
    mid.set((i, i), -st_y[i * columns + i])
    for j in 0..<columns {
      if i > j {
        mid.set((columns + i, j), st_y[i * columns + j])
      }
      if j > i {
        mid.set((i, columns + j), st_y[j * columns + i])
      }
      mid.set((columns + i, columns + j), theta * st_s[i * columns + j])
    }
  }
  { w, m: @linear_algebra.inverse(mid), theta, columns, }
}

///|
fn lbfgsb_matrix_vector(
  matrix : @linear_algebra.Matrix,
  vector : Array[Double],
) -> Array[Double] raise @base.QlError {
  let ql_vector = @linear_algebra.QlArray::from_iter(vector.iter())
  Array::from_iter(matrix.mul_vector(ql_vector).iter())
}

///|
fn lbfgsb_row(matrix : @linear_algebra.Matrix, row : Int32) -> Array[Double] {
  let result = Array::make(matrix.columns(), 0.0)
  for i in 0..<matrix.columns() {
    result[i] = matrix[(row, i)]
  }
  result
}

///|
fn lbfgsb_generalized_cauchy(
  x : Array[Double],
  g : Array[Double],
  lo : Array[Double],
  hi : Array[Double],
  rep : LBFGSBCompactRep,
) -> (Array[Double], Array[Double], Array[Bool]) raise @base.QlError {
  let n = x.length()
  let m2 = 2 * rep.columns
  let xcp = x.copy()
  let d = Array::make(n, 0.0)
  let free = Array::make(n, true)
  let breakpoints : Array[(Double, Int32)] = []
  for i in 0..<n {
    let ti = if g[i] < 0.0 {
      if lbfgsb_no_upper(hi[i]) {
        @base.QL_MAX_REAL
      } else {
        (x[i] - hi[i]) / g[i]
      }
    } else if g[i] > 0.0 {
      if lbfgsb_no_lower(lo[i]) {
        @base.QL_MAX_REAL
      } else {
        (x[i] - lo[i]) / g[i]
      }
    } else {
      @base.QL_MAX_REAL
    }
    if ti <= 0.0 {
      free[i] = false
    } else {
      d[i] = -g[i]
      breakpoints.push((ti, i))
    }
  }
  if breakpoints.length() == 0 {
    return (xcp, Array::make(m2, 0.0), free)
  }
  breakpoints.sort_by((a, b) => a.0.compare(b.0))
  let c = Array::make(m2, 0.0)
  let p = Array::make(m2, 0.0)
  if rep.columns > 0 {
    for i in 0..<n {
      for j in 0..<m2 {
        p[j] += d[i] * rep.w[(i, j)]
      }
    }
  }
  let mut fp = -lbfgsb_dot(d, d)
  let mut fpp = -rep.theta * fp
  if rep.columns > 0 {
    fpp -= lbfgsb_dot(p, lbfgsb_matrix_vector(rep.m, p))
  }
  let fpp_floor = @base.QL_EPSILON * (if fpp > 0.0 { fpp } else { 1.0 })
  let mut dt_min = if fpp > 0.0 { -fp / fpp } else { 0.0 }
  let mut t_old = 0.0
  let mut ptr = 0
  let mut exhausted = false
  while dt_min >= breakpoints[ptr].0 - t_old &&
        breakpoints[ptr].0 < @base.QL_MAX_REAL {
    let (tb, b) = breakpoints[ptr]
    let dt = tb - t_old
    let xcpb = if d[b] > 0.0 {
      hi[b]
    } else if d[b] < 0.0 {
      lo[b]
    } else {
      x[b]
    }
    xcp[b] = xcpb
    free[b] = false
    let zb = xcpb - x[b]
    let gb = g[b]
    if rep.columns > 0 {
      for j in 0..<m2 {
        c[j] += dt * p[j]
      }
      let wb = lbfgsb_row(rep.w, b)
      let mc = lbfgsb_matrix_vector(rep.m, c)
      let mp = lbfgsb_matrix_vector(rep.m, p)
      let mwb = lbfgsb_matrix_vector(rep.m, wb)
      fp += dt * fpp + gb * gb + rep.theta * gb * zb - gb * lbfgsb_dot(wb, mc)
      fpp += -rep.theta * gb * gb -
        2.0 * gb * lbfgsb_dot(wb, mp) -
        gb * gb * lbfgsb_dot(wb, mwb)
      for j in 0..<m2 {
        p[j] += gb * wb[j]
      }
    } else {
      fp += dt * fpp + gb * gb + rep.theta * gb * zb
      fpp += -rep.theta * gb * gb
    }
    if fpp < fpp_floor {
      fpp = fpp_floor
    }
    d[b] = 0.0
    dt_min = if fpp > 0.0 { -fp / fpp } else { 0.0 }
    t_old = tb
    ptr += 1
    if ptr >= breakpoints.length() {
      exhausted = true
      break
    }
  }
  if exhausted {
    dt_min = 0.0
  }
  if dt_min < 0.0 {
    dt_min = 0.0
  }
  t_old += dt_min
  for i in 0..<n {
    if free[i] {
      xcp[i] = x[i] + t_old * d[i]
    }
  }
  if rep.columns > 0 {
    for j in 0..<m2 {
      c[j] += dt_min * p[j]
    }
  }
  (xcp, c, free)
}

///|
fn lbfgsb_subspace(
  x : Array[Double],
  g : Array[Double],
  xcp : Array[Double],
  c : Array[Double],
  lo : Array[Double],
  hi : Array[Double],
  rep : LBFGSBCompactRep,
  free : Array[Bool],
) -> Array[Double] raise @base.QlError {
  let n = x.length()
  let m2 = 2 * rep.columns
  let free_indices : Array[Int32] = []
  for i in 0..<n {
    if free[i] {
      free_indices.push(i)
    }
  }
  let xbar = xcp.copy()
  let nf = free_indices.length()
  if nf == 0 {
    return xbar
  }
  let wm_c = Array::make(n, 0.0)
  if rep.columns > 0 {
    let mc = lbfgsb_matrix_vector(rep.m, c)
    for i in 0..<n {
      for j in 0..<m2 {
        wm_c[i] += rep.w[(i, j)] * mc[j]
      }
    }
  }
  let r = Array::make(nf, 0.0)
  for k in 0..<nf {
    let i = free_indices[k]
    r[k] = g[i] + rep.theta * (xcp[i] - x[i]) - wm_c[i]
  }
  let dhat = Array::make(nf, 0.0)
  if rep.columns == 0 {
    for k in 0..<nf {
      dhat[k] = -r[k] / rep.theta
    }
  } else {
    let wtr = Array::make(m2, 0.0)
    for k in 0..<nf {
      let i = free_indices[k]
      for j in 0..<m2 {
        wtr[j] += rep.w[(i, j)] * r[k]
      }
    }
    let v0 = lbfgsb_matrix_vector(rep.m, wtr)
    let wftwf = @linear_algebra.Matrix::new(m2, m2)
    for k in 0..<nf {
      let i = free_indices[k]
      for a in 0..<m2 {
        for b in 0..<m2 {
          wftwf.set((a, b), wftwf[(a, b)] + rep.w[(i, a)] * rep.w[(i, b)])
        }
      }
    }
    let nmat = rep.m.mul_checked(wftwf).mul_scalar(-1.0 / rep.theta)
    for i in 0..<m2 {
      nmat.set((i, i), nmat[(i, i)] + 1.0)
    }
    let v = lbfgsb_matrix_vector(@linear_algebra.inverse(nmat), v0)
    for k in 0..<nf {
      let i = free_indices[k]
      let mut wfv = 0.0
      for j in 0..<m2 {
        wfv += rep.w[(i, j)] * v[j]
      }
      dhat[k] = -r[k] / rep.theta - wfv / (rep.theta * rep.theta)
    }
  }
  let mut alpha = 1.0
  for k in 0..<nf {
    let i = free_indices[k]
    if dhat[k] > 0.0 && !lbfgsb_no_upper(hi[i]) {
      alpha = alpha.min((hi[i] - xcp[i]) / dhat[k])
    } else if dhat[k] < 0.0 && !lbfgsb_no_lower(lo[i]) {
      alpha = alpha.min((lo[i] - xcp[i]) / dhat[k])
    }
  }
  alpha = alpha.max(0.0)
  for k in 0..<nf {
    let i = free_indices[k]
    xbar[i] = xcp[i] + alpha * dhat[k]
  }
  xbar
}

///|
fn lbfgsb_max_step(
  x : Array[Double],
  d : Array[Double],
  lo : Array[Double],
  hi : Array[Double],
) -> Double {
  let mut step = @base.QL_MAX_REAL
  for i in 0..<x.length() {
    if d[i] > 0.0 && !lbfgsb_no_upper(hi[i]) {
      step = step.min((hi[i] - x[i]) / d[i])
    } else if d[i] < 0.0 && !lbfgsb_no_lower(lo[i]) {
      step = step.min((lo[i] - x[i]) / d[i])
    }
  }
  step
}

///|
fn lbfgsb_line_search(
  problem : Problem,
  x : Array[Double],
  d : Array[Double],
  f0 : Double,
  g0 : Array[Double],
  max_step : Double,
) -> (Double, Array[Double], Double, Array[Double])? raise {
  let c1 = 1.0e-4
  let c2 = 0.9
  let dphi0 = lbfgsb_dot(g0, d)
  if dphi0 >= 0.0 {
    return None
  }
  let mut best_alpha = 0.0
  let mut best_f = f0
  let mut best_x : Array[Double]? = None
  let mut best_g : Array[Double]? = None
  let mut a_lo = 0.0
  let mut a_hi = 0.0
  let mut f_lo = f0
  let mut a_prev = 0.0
  let mut f_prev = f0
  let mut a = 1.0.min(max_step)
  let mut bracketed = false
  for i in 0..<30 {
    let xt = lbfgsb_add(x, lbfgsb_scale(d, a))
    let (ft, gt) = problem.value_and_gradient(
      @linear_algebra.QlArray::from_iter(xt.iter()),
    )
    let dphi = lbfgsb_dot(gt, d)
    if ft < best_f {
      best_f = ft
      best_alpha = a
      best_x = Some(xt)
      best_g = Some(gt)
    }
    if ft > f0 + c1 * a * dphi0 || (i > 0 && ft >= f_prev) {
      a_lo = a_prev
      f_lo = f_prev
      a_hi = a
      bracketed = true
      break
    }
    if dphi.abs() <= -c2 * dphi0 {
      return Some((a, xt, ft, gt))
    }
    if dphi >= 0.0 {
      a_lo = a
      f_lo = ft
      a_hi = a_prev
      bracketed = true
      break
    }
    a_prev = a
    f_prev = ft
    if a >= max_step {
      break
    }
    a = (2.0 * a).min(max_step)
  }
  if bracketed {
    for _ in 0..<30 {
      a = 0.5 * (a_lo + a_hi)
      let xt = lbfgsb_add(x, lbfgsb_scale(d, a))
      let (ft, gt) = problem.value_and_gradient(
        @linear_algebra.QlArray::from_iter(xt.iter()),
      )
      let dphi = lbfgsb_dot(gt, d)
      if ft < best_f {
        best_f = ft
        best_alpha = a
        best_x = Some(xt)
        best_g = Some(gt)
      }
      if ft > f0 + c1 * a * dphi0 || ft >= f_lo {
        a_hi = a
      } else {
        if dphi.abs() <= -c2 * dphi0 {
          return Some((a, xt, ft, gt))
        }
        if dphi * (a_hi - a_lo) >= 0.0 {
          a_hi = a_lo
        }
        a_lo = a
        f_lo = ft
      }
      if (a_hi - a_lo).abs() < @base.QL_EPSILON * 1.0.max(a.abs()) {
        break
      }
    }
  }
  match (best_x, best_g) {
    (Some(best_x), Some(best_g)) => Some((best_alpha, best_x, best_f, best_g))
    _ => None
  }
}

///|
/// Limited-memory BFGS for box-constrained optimization.
pub struct LBFGSB {
  priv memory : Int32
  priv pg_tol : Double
  priv factr : Double
  priv lower_bound : @linear_algebra.QlArray
  priv upper_bound : @linear_algebra.QlArray
}

///|
pub fn LBFGSB::new(
  memory~ : Int32 = 10,
  pg_tol~ : Double = 1.0e-8,
  f_tol~ : Double = 1.0e7 * @base.QL_EPSILON,
) -> LBFGSB raise @base.QlError {
  @base.ql_require(memory > 0, "memory must be positive")
  {
    memory,
    pg_tol,
    factr: f_tol / @base.QL_EPSILON,
    lower_bound: @linear_algebra.QlArray::new(0),
    upper_bound: @linear_algebra.QlArray::new(0),
  }
}

///|
/// Constructs an optimizer with explicit box bounds overriding the problem constraint.
pub fn LBFGSB::with_bounds(
  lower_bound : @linear_algebra.QlArray,
  upper_bound : @linear_algebra.QlArray,
  memory~ : Int32 = 10,
  pg_tol~ : Double = 1.0e-8,
  f_tol~ : Double = 1.0e7 * @base.QL_EPSILON,
) -> LBFGSB raise @base.QlError {
  @base.ql_require(memory > 0, "memory must be positive")
  @base.ql_require(
    lower_bound.length() == upper_bound.length(),
    "lower and upper bound sizes are inconsistent",
  )
  {
    memory,
    pg_tol,
    factr: f_tol / @base.QL_EPSILON,
    lower_bound: lower_bound.copy(),
    upper_bound: upper_bound.copy(),
  }
}

///|
pub fn LBFGSB::minimize(
  self : LBFGSB,
  problem : Problem,
  end_criteria : EndCriteria,
) -> Type raise {
  let ec_type = @ref.Ref(None)
  problem.reset()
  let x = Array::from_iter(problem.current_value().iter())
  let n = x.length()
  let lower_bound = if self.lower_bound.is_empty() {
    Array::from_iter(
      problem.constraint().lower_bound(problem.current_value()).iter(),
    )
  } else {
    Array::from_iter(self.lower_bound.iter())
  }
  let upper_bound = if self.upper_bound.is_empty() {
    Array::from_iter(
      problem.constraint().upper_bound(problem.current_value()).iter(),
    )
  } else {
    Array::from_iter(self.upper_bound.iter())
  }
  @base.ql_require(
    lower_bound.length() == n && upper_bound.length() == n,
    "bounds size does not match the number of variables",
  )
  for i in 0..<n {
    x[i] = x[i].max(lower_bound[i]).min(upper_bound[i])
  }
  let (f0, g0) = problem.value_and_gradient(
    @linear_algebra.QlArray::from_iter(x.iter()),
  )
  let mut f = f0
  let mut g = g0
  problem.set_current_value(@linear_algebra.QlArray::from_iter(x.iter()))
  problem.set_function_value(f)
  let s_pairs : Array[Array[Double]] = []
  let y_pairs : Array[Array[Double]] = []
  let mut theta = 1.0
  let mut iteration = 0
  let mut pg_inf = 0.0
  while true {
    pg_inf = 0.0
    for i in 0..<n {
      let proj = (x[i] - g[i]).max(lower_bound[i]).min(upper_bound[i]) - x[i]
      pg_inf = pg_inf.max(proj.abs())
    }
    problem.set_gradient_norm_value(pg_inf * pg_inf)
    if pg_inf < self.pg_tol {
      ec_type.val = ZeroGradientNorm
      break
    }
    if end_criteria.check_zero_gradient_norm(pg_inf, ec_type) ||
      end_criteria.check_max_iterations(iteration, ec_type) {
      break
    }
    let mut rep : LBFGSBCompactRep? = None
    while rep is None {
      try {
        rep = Some(lbfgsb_build_compact(s_pairs, y_pairs, theta))
      } catch {
        _ =>
          if s_pairs.length() == 0 {
            rep = Some({
              w: @linear_algebra.Matrix::new(0, 0),
              m: @linear_algebra.Matrix::new(0, 0),
              theta,
              columns: 0,
            })
          } else {
            ignore(s_pairs.remove(0))
            ignore(y_pairs.remove(0))
          }
      }
    }
    let rep = rep.unwrap()
    let (xcp, c, is_free) = lbfgsb_generalized_cauchy(
      x, g, lower_bound, upper_bound, rep,
    )
    let xbar = lbfgsb_subspace(
      x, g, xcp, c, lower_bound, upper_bound, rep, is_free,
    ) catch {
      _ => xcp.copy()
    }
    let mut d = lbfgsb_sub(xbar, x)
    let mut dphi0 = lbfgsb_dot(g, d)
    if lbfgsb_norm(d) < @base.QL_EPSILON || dphi0 >= 0.0 {
      d = lbfgsb_sub(xcp, x)
      dphi0 = lbfgsb_dot(g, d)
    }
    if lbfgsb_norm(d) < @base.QL_EPSILON {
      ec_type.val = StationaryPoint
      break
    }
    if dphi0 >= 0.0 {
      for i in 0..<n {
        d[i] = (x[i] - g[i]).max(lower_bound[i]).min(upper_bound[i]) - x[i]
      }
      dphi0 = lbfgsb_dot(g, d)
      if dphi0 >= 0.0 || lbfgsb_norm(d) < @base.QL_EPSILON {
        ec_type.val = StationaryPoint
        break
      }
    }
    let step_max = lbfgsb_max_step(x, d, lower_bound, upper_bound)
    if step_max < @base.QL_EPSILON {
      ec_type.val = StationaryPoint
      break
    }
    match lbfgsb_line_search(problem, x, d, f, g, step_max) {
      Some((_, xt, ft, gt)) => {
        let s = lbfgsb_sub(xt, x)
        let y = lbfgsb_sub(gt, g)
        let sy = lbfgsb_dot(s, y)
        let yy = lbfgsb_dot(y, y)
        if yy > 0.0 && sy > @base.QL_EPSILON * yy {
          s_pairs.push(s)
          y_pairs.push(y)
          if s_pairs.length() > self.memory {
            ignore(s_pairs.remove(0))
            ignore(y_pairs.remove(0))
          }
          theta = yy / sy
        }
        let f_old = f
        for i in 0..<n {
          x[i] = xt[i]
        }
        f = ft
        g = gt
        iteration += 1
        problem.set_current_value(@linear_algebra.QlArray::from_iter(x.iter()))
        problem.set_function_value(f)
        let denom = f_old.abs().max(f.abs()).max(1.0)
        if f_old - f <= self.factr * @base.QL_EPSILON * denom {
          ec_type.val = StationaryFunctionValue
          break
        }
      }
      None => {
        ec_type.val = StationaryFunctionValue
        break
      }
    }
  }
  problem.set_current_value(@linear_algebra.QlArray::from_iter(x.iter()))
  problem.set_function_value(f)
  problem.set_gradient_norm_value(pg_inf * pg_inf)
  ec_type.val
}

///|
pub impl OptimizationMethod for LBFGSB with fn minimize(
  self,
  problem,
  end_criteria,
) {
  LBFGSB::minimize(self, problem, end_criteria)
}
