// Ported from QuantLib v1.44 ql/math/matrixutilities/gmres.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/gmres.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 Klaus Spanderen

///|
pub(all) struct GMRESResult {
  errors : Array[Double]
  x : QlArray
}

///|
pub fn GMRESResult::errors(self : GMRESResult) -> Array[Double] {
  self.errors.copy()
}

///|
pub fn GMRESResult::x(self : GMRESResult) -> QlArray {
  self.x.copy()
}

///|
pub struct GMRES {
  a : MatrixMult
  preconditioner : MatrixMult?
  max_iter : Int32
  rel_tol : Double
}

///|
pub fn GMRES::new(
  a : MatrixMult,
  max_iter : Int32,
  rel_tol : Double,
  preconditioner? : MatrixMult,
) -> GMRES raise @base.QlError {
  @base.ql_require(max_iter > 0, "maxIter must be greater than zero")
  { a, preconditioner, max_iter, rel_tol, }
}

///|
pub fn GMRES::solve(
  self : GMRES,
  b : QlArray,
  x0? : QlArray,
) -> GMRESResult raise {
  let result = self.solve_impl(b, x0.unwrap_or(QlArray::new(0)))
  @base.ql_require(
    result.errors[result.errors.length() - 1] < self.rel_tol,
    "could not converge",
  )
  result
}

///|
pub fn GMRES::solve_with_restart(
  self : GMRES,
  restart : Int32,
  b : QlArray,
  x0? : QlArray,
) -> GMRESResult raise {
  let mut result = self.solve_impl(b, x0.unwrap_or(QlArray::new(0)))
  let errors = result.errors.copy()
  for _ in 0..<(restart - 1) {
    if result.errors[result.errors.length() - 1] >= self.rel_tol {
      result = self.solve_impl(b, result.x)
      for e in result.errors {
        errors.push(e)
      }
    }
  }
  @base.ql_require(
    errors[errors.length() - 1] < self.rel_tol,
    "could not converge",
  )
  { errors, x: result.x, }
}

///|
pub fn GMRES::solve_impl(
  self : GMRES,
  b : QlArray,
  x0 : QlArray,
) -> GMRESResult raise {
  let bn = b.norm2()
  if bn == 0.0 {
    return { errors: [0.0], x: b.copy(), }
  }
  let x = if x0.is_empty() { QlArray::new(b.length()) } else { x0.copy() }
  let residual = b - (self.a)(x)
  let g = residual.norm2()
  if g / bn < self.rel_tol {
    return { errors: [g / bn], x, }
  }
  let v = [residual.div_scalar(g)]
  let h = [QlArray::new(self.max_iter)]
  let c = Array::make(self.max_iter, 0.0)
  let s = Array::make(self.max_iter, 0.0)
  let z = Array::make(self.max_iter + 1, 0.0)
  z[0] = g
  let errors = [g / bn]
  let mut j = 0
  let mut running = true
  while j < self.max_iter &&
        running &&
        errors[errors.length() - 1] >= self.rel_tol {
    let input = match self.preconditioner {
      Some(m) => m(v[j])
      None => v[j]
    }
    let w = (self.a)(input).copy()
    for i in 0..<=j {
      let value = w.dot_product(v[i])
      h[i].set(j, value)
      w.sub_assign(v[i].mul_scalar(value))
    }
    let next_norm = w.norm2()
    h.push(QlArray::new(self.max_iter))
    h[j + 1].set(j, next_norm)
    if next_norm < @base.QL_EPSILON * @base.QL_EPSILON {
      running = false
    } else {
      v.push(w.div_scalar(next_norm))
      for i in 0..<j {
        let h0 = c[i] * h[i][j] + s[i] * h[i + 1][j]
        let h1 = -s[i] * h[i][j] + c[i] * h[i + 1][j]
        h[i].set(j, h0)
        h[i + 1].set(j, h1)
      }
      let nu = (h[j][j] * h[j][j] + h[j + 1][j] * h[j + 1][j]).sqrt()
      c[j] = h[j][j] / nu
      s[j] = h[j + 1][j] / nu
      h[j].set(j, nu)
      h[j + 1].set(j, 0.0)
      z[j + 1] = -s[j] * z[j]
      z[j] = c[j] * z[j]
      errors.push((z[j + 1] / bn).abs())
    }
    j += 1
  }
  let k = v.length() - 1
  let y = QlArray::new(k)
  y.set(k - 1, z[k - 1] / h[k - 1][k - 1])
  for i = k - 2; i >= 0; i = i - 1 {
    let mut sum = 0.0
    for q in (i + 1)..<k {
      sum = sum + h[i][q] * y[q]
    }
    y.set(i, (z[i] - sum) / h[i][i])
  }
  let update = QlArray::new(x.length())
  for i in 0..<k {
    update.add_assign(v[i].mul_scalar(y[i]))
  }
  let final_update = match self.preconditioner {
    Some(m) => m(update)
    None => update
  }
  { errors, x: x + final_update, }
}
