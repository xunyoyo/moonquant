// Ported from QuantLib v1.44 ql/math/matrixutilities/bicgstab.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/bicgstab.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ralph Schreyer
// Copyright (C) 2009 Klaus Spanderen

///|
pub(all) struct BiCGStabResult {
  iterations : Int32
  error : Double
  x : QlArray
}

///|
pub fn BiCGStabResult::iterations(self : BiCGStabResult) -> Int32 {
  self.iterations
}

///|
pub fn BiCGStabResult::error(self : BiCGStabResult) -> Double {
  self.error
}

///|
pub fn BiCGStabResult::x(self : BiCGStabResult) -> QlArray {
  self.x
}

///|
pub struct BiCGstab {
  a : (QlArray) -> QlArray raise
  preconditioner : ((QlArray) -> QlArray raise)?
  max_iter : Int32
  rel_tol : Double
}

///|
pub type MatrixMult = (QlArray) -> QlArray raise

///|
pub fn BiCGstab::new(
  a : (QlArray) -> QlArray raise,
  max_iter : Int32,
  rel_tol : Double,
  preconditioner? : (QlArray) -> QlArray raise,
) -> BiCGstab {
  { a, preconditioner, max_iter, rel_tol, }
}

///|
pub fn BiCGstab::solve(
  self : BiCGstab,
  b : QlArray,
  x0? : QlArray,
) -> BiCGStabResult raise {
  let bnorm2 = b.norm2()
  if bnorm2 == 0.0 {
    return { iterations: 0, error: 0.0, x: b.copy(), }
  }
  let x = match x0 {
    Some(initial) if !initial.is_empty() => initial.copy()
    _ => QlArray::new(b.length())
  }
  let mut r = b.sub_checked((self.a)(x.copy()).copy())
  let rtld = r.copy()
  let mut p = QlArray::new(0)
  let mut v = QlArray::new(0)
  let mut omega = 1.0
  let mut rho_tld = 1.0
  let mut alpha = 0.0
  let mut error = r.norm2() / bnorm2
  let mut i = 0
  while i < self.max_iter && error >= self.rel_tol {
    let rho = rtld.dot_product(r)
    if rho == 0.0 || omega == 0.0 {
      break
    }
    if i != 0 {
      let beta = rho / rho_tld * (alpha / omega)
      p = r.add_checked(p.sub_checked(v.mul_scalar(omega)).mul_scalar(beta))
    } else {
      p = r.copy()
    }
    let ptld = match self.preconditioner {
      Some(m) => m(p.copy()).copy()
      None => p
    }
    v = (self.a)(ptld.copy()).copy()
    alpha = rho / rtld.dot_product(v)
    let s = r.sub_checked(v.mul_scalar(alpha))
    if s.norm2() < self.rel_tol * bnorm2 {
      x.add_assign(ptld.mul_scalar(alpha))
      error = s.norm2() / bnorm2
      break
    }
    let stld = match self.preconditioner {
      Some(m) => m(s.copy()).copy()
      None => s
    }
    let t = (self.a)(stld.copy()).copy()
    omega = t.dot_product(s) / t.dot_product(t)
    x.add_assign(ptld.mul_scalar(alpha).add_checked(stld.mul_scalar(omega)))
    r = s.sub_checked(t.mul_scalar(omega))
    error = r.norm2() / bnorm2
    rho_tld = rho
    i += 1
  }
  @base.ql_require(i < self.max_iter, "max number of iterations exceeded")
  @base.ql_require(error < self.rel_tol, "could not converge")
  { iterations: i, error, x, }
}
