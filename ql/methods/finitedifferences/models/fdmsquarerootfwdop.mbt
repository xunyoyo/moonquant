// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmsquarerootfwdop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmsquarerootfwdop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012, 2013 Klaus Spanderen
// Copyright (C) 2014 Johannes Göttker-Schnetmann

///|
/// Transformation used by the square-root forward operator.
#derive(Eq)
pub(all) enum TransformationType {
  Plain
  Power
  Log
}

///|
/// Fokker-Planck forward operator for a square-root process.
pub struct FdmSquareRootFwdOp {
  priv direction_ : Int32
  priv kappa_ : Double
  priv theta_ : Double
  priv sigma_ : Double
  priv transform_ : TransformationType
  priv map_x_ : @grid.ModTripleBandLinearOp
  priv v_ : @linear_algebra.QlArray
}

///|
pub fn FdmSquareRootFwdOp::new(
  mesher : &@grid.FdmMesher,
  kappa : Double,
  theta : Double,
  sigma : Double,
  direction : Int32,
  transform~ : TransformationType = Plain,
) -> FdmSquareRootFwdOp raise @base.QlError {
  let dimensions = mesher.layout().dim()
  @base.ql_require(
    direction >= 0 && direction < dimensions.length(),
    "derivative direction out of range",
  )
  let locations = mesher.locations(direction)
  let diagonal = match transform {
    Plain =>
      @grid.FirstDerivativeOp::new(direction, mesher)
      .mult(
        locations.mul_scalar(kappa).add_scalar(-kappa * theta + sigma * sigma),
      )
      .add(
        @grid.SecondDerivativeOp::new(direction, mesher).mult(
          locations.mul_scalar(0.5 * sigma * sigma),
        ),
      )
      .add_diagonal(
        @linear_algebra.QlArray::new(mesher.layout().size(), fill=kappa),
      )
    Power =>
      @grid.SecondDerivativeOp::new(direction, mesher)
      .mult(locations.mul_scalar(0.5 * sigma * sigma))
      .add(
        @grid.FirstDerivativeOp::new(direction, mesher).mult(
          locations.add_scalar(theta).mul_scalar(kappa),
        ),
      )
      .add_diagonal(
        @linear_algebra.QlArray::new(
          mesher.layout().size(),
          fill=2.0 * kappa * kappa * theta / (sigma * sigma),
        ),
      )
    Log => {
      let exp_minus_locations = locations.mul_scalar(-1.0).exp()
      @grid.FirstDerivativeOp::new(direction, mesher)
      .mult(
        exp_minus_locations
        .mul_scalar(-0.5 * sigma * sigma - kappa * theta)
        .add_scalar(kappa),
      )
      .add(
        @grid.SecondDerivativeOp::new(direction, mesher).mult(
          exp_minus_locations.mul_scalar(0.5 * sigma * sigma),
        ),
      )
      .add_diagonal(exp_minus_locations.mul_scalar(kappa * theta))
    }
  }
  let map_x = @grid.ModTripleBandLinearOp::from_operator(diagonal)
  let values = @linear_algebra.QlArray::new(dimensions[direction])
  let iter = mesher.layout().begin()
  let end = mesher.layout().end()
  while iter != end {
    values.set(iter.coordinates()[direction], mesher.location(iter, direction))
    iter.next()
  }
  let op = {
    direction_: direction,
    kappa_: kappa,
    theta_: theta,
    sigma_: sigma,
    transform_: transform,
    map_x_: map_x,
    v_: values,
  }
  op.set_lower_bc(mesher)
  op.set_upper_bc(mesher)
  op
}

///|
pub fn FdmSquareRootFwdOp::size(_self : FdmSquareRootFwdOp) -> Int32 {
  1
}

///|
pub fn FdmSquareRootFwdOp::set_time(
  _self : FdmSquareRootFwdOp,
  _t1 : Double,
  _t2 : Double,
) -> Unit {

}

///|
pub fn FdmSquareRootFwdOp::apply(
  self : FdmSquareRootFwdOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.map_x_.apply(values)
}

///|
pub fn FdmSquareRootFwdOp::apply_mixed(
  _self : FdmSquareRootFwdOp,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.QlArray::new(values.length())
}

///|
pub fn FdmSquareRootFwdOp::apply_direction(
  self : FdmSquareRootFwdOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction_ {
    self.map_x_.apply(values)
  } else {
    @linear_algebra.QlArray::new(values.length())
  }
}

///|
pub fn FdmSquareRootFwdOp::solve_splitting(
  self : FdmSquareRootFwdOp,
  direction : Int32,
  values : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == self.direction_ {
    self.map_x_.solve_splitting(values, dt, b=1.0)
  } else {
    values.copy()
  }
}

///|
pub fn FdmSquareRootFwdOp::preconditioner(
  self : FdmSquareRootFwdOp,
  values : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(self.direction_, values, dt)
}

///|
pub fn FdmSquareRootFwdOp::to_matrix_decomp(
  self : FdmSquareRootFwdOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  [self.map_x_.to_matrix()]
}

///|
pub fn FdmSquareRootFwdOp::lower_boundary_factor(
  self : FdmSquareRootFwdOp,
  transform~ : TransformationType = Plain,
) -> Double raise @base.QlError {
  match transform {
    Plain => self.f0_plain()
    Power => self.f0_power()
    Log => self.f0_log()
  }
}

///|
pub fn FdmSquareRootFwdOp::upper_boundary_factor(
  self : FdmSquareRootFwdOp,
  transform~ : TransformationType = Plain,
) -> Double raise @base.QlError {
  match transform {
    Plain => self.f1_plain()
    Power => self.f1_power()
    Log => self.f1_log()
  }
}

///|
pub fn FdmSquareRootFwdOp::v(
  self : FdmSquareRootFwdOp,
  index : Int32,
) -> Double raise @base.QlError {
  let n = self.v_.length()
  if index > 0 && index <= n {
    self.v_[index - 1]
  } else if index == 0 {
    if self.transform_ == Log {
      2.0 * self.v_[0] - self.v_[1]
    } else {
      let half = 0.5 * self.v_[0]
      let extrapolated = self.v_[0] - 0.01 * (self.v_[1] - self.v_[0])
      if half < extrapolated {
        extrapolated
      } else {
        half
      }
    }
  } else if index == n + 1 {
    self.v_[n - 1] + (self.v_[n - 1] - self.v_[n - 2])
  } else {
    @base.ql_fail("unknown index")
  }
}

///|
fn FdmSquareRootFwdOp::set_lower_bc(
  self : FdmSquareRootFwdOp,
  mesher : &@grid.FdmMesher,
) -> Unit raise @base.QlError {
  let n = 1
  let (_, beta, gamma) = self.get_coeff(n)
  let factor = self.lower_boundary_factor(transform=self.transform_)
  let b = -(self.h(n - 1) + self.h(n)) / self.zeta(n)
  let c = self.h(n - 1) / self.zetap(n)
  let iter = mesher.layout().begin()
  let end = mesher.layout().end()
  while iter != end {
    if iter.coordinates()[self.direction_] == 0 {
      let index = iter.index()
      self.map_x_.set_diag(index, beta + factor * b)
      self.map_x_.set_upper(index, gamma + factor * c)
    }
    iter.next()
  }
}

///|
fn FdmSquareRootFwdOp::set_upper_bc(
  self : FdmSquareRootFwdOp,
  mesher : &@grid.FdmMesher,
) -> Unit raise @base.QlError {
  let n = self.v_.length()
  let (alpha, beta, _) = self.get_coeff(n)
  let factor = self.upper_boundary_factor(transform=self.transform_)
  let b = (self.h(n) + self.h(n - 1)) / self.zeta(n)
  let c = -self.h(n) / self.zetam(n)
  let iter = mesher.layout().begin()
  let end = mesher.layout().end()
  while iter != end {
    if iter.coordinates()[self.direction_] == n - 1 {
      let index = iter.index()
      self.map_x_.set_diag(index, beta + factor * b)
      self.map_x_.set_lower(index, alpha + factor * c)
    }
    iter.next()
  }
}

///|
fn FdmSquareRootFwdOp::get_coeff(
  self : FdmSquareRootFwdOp,
  n : Int32,
) -> (Double, Double, Double) raise @base.QlError {
  match self.transform_ {
    Plain => self.get_coeff_plain(n)
    Power => self.get_coeff_power(n)
    Log => self.get_coeff_log(n)
  }
}

///|
fn FdmSquareRootFwdOp::get_coeff_plain(
  self : FdmSquareRootFwdOp,
  n : Int32,
) -> (Double, Double, Double) raise @base.QlError {
  let sigma2 = self.sigma_ * self.sigma_
  let alpha = sigma2 * self.v(n) / self.zetam(n) -
    self.mu(n) * self.h(n) / self.zetam(n)
  let beta = -sigma2 * self.v(n) / self.zeta(n) +
    self.mu(n) * (self.h(n) - self.h(n - 1)) / self.zeta(n) +
    self.kappa_
  let gamma = sigma2 * self.v(n) / self.zetap(n) +
    self.mu(n) * self.h(n - 1) / self.zetap(n)
  (alpha, beta, gamma)
}

///|
fn FdmSquareRootFwdOp::get_coeff_log(
  self : FdmSquareRootFwdOp,
  n : Int32,
) -> (Double, Double, Double) raise @base.QlError {
  let sigma2 = self.sigma_ * self.sigma_
  let mu = (-self.kappa_ * self.theta_ - sigma2 / 2.0) * @math.exp(-self.v(n)) +
    self.kappa_
  let alpha = sigma2 * @math.exp(-self.v(n)) / self.zetam(n) -
    mu * self.h(n) / self.zetam(n)
  let beta = -sigma2 * @math.exp(-self.v(n)) / self.zeta(n) +
    mu * (self.h(n) - self.h(n - 1)) / self.zeta(n) +
    self.kappa_ * self.theta_ * @math.exp(-self.v(n))
  let gamma = sigma2 * @math.exp(-self.v(n)) / self.zetap(n) +
    mu * self.h(n - 1) / self.zetap(n)
  (alpha, beta, gamma)
}

///|
fn FdmSquareRootFwdOp::get_coeff_power(
  self : FdmSquareRootFwdOp,
  n : Int32,
) -> (Double, Double, Double) raise @base.QlError {
  let sigma2 = self.sigma_ * self.sigma_
  let mu = self.kappa_ * (self.theta_ + self.v(n))
  let alpha = (sigma2 * self.v(n) - mu * self.h(n)) / self.zetam(n)
  let beta = (-sigma2 * self.v(n) + mu * (self.h(n) - self.h(n - 1))) /
    self.zeta(n) +
    2.0 * self.kappa_ * self.kappa_ * self.theta_ / sigma2
  let gamma = (sigma2 * self.v(n) + mu * self.h(n - 1)) / self.zetap(n)
  (alpha, beta, gamma)
}

///|
fn FdmSquareRootFwdOp::f0_plain(
  self : FdmSquareRootFwdOp,
) -> Double raise @base.QlError {
  let n = 1
  let sigma2 = self.sigma_ * self.sigma_
  let a = -(2.0 * self.h(n - 1) + self.h(n)) / self.zetam(n)
  let alpha = sigma2 * self.v(n) / self.zetam(n) -
    self.mu(n) * self.h(n) / self.zetam(n)
  let nu = a * self.v(n - 1) +
    (2.0 * self.kappa_ * (self.v(n - 1) - self.theta_) + sigma2) / sigma2
  alpha / nu * self.v(n - 1)
}

///|
fn FdmSquareRootFwdOp::f1_plain(
  self : FdmSquareRootFwdOp,
) -> Double raise @base.QlError {
  let n = self.v_.length()
  let sigma2 = self.sigma_ * self.sigma_
  let a = (2.0 * self.h(n) + self.h(n - 1)) / self.zetap(n)
  let gamma = sigma2 * self.v(n) / self.zetap(n) +
    self.mu(n) * self.h(n - 1) / self.zetap(n)
  let nu = a * self.v(n + 1) +
    (2.0 * self.kappa_ * (self.v(n + 1) - self.theta_) + sigma2) / sigma2
  gamma / nu * self.v(n + 1)
}

///|
fn FdmSquareRootFwdOp::f0_power(
  self : FdmSquareRootFwdOp,
) -> Double raise @base.QlError {
  let n = 1
  let sigma2 = self.sigma_ * self.sigma_
  let mu = self.kappa_ * (self.v(n) + self.theta_)
  let a = -(2.0 * self.h(n - 1) + self.h(n)) / self.zetam(n)
  let alpha = sigma2 * self.v(n) / self.zetam(n) -
    mu * self.h(n) / self.zetam(n)
  let nu = a * self.v(n - 1) + 2.0 * self.kappa_ * self.v(n - 1) / sigma2
  alpha / nu * self.v(n - 1)
}

///|
fn FdmSquareRootFwdOp::f1_power(
  self : FdmSquareRootFwdOp,
) -> Double raise @base.QlError {
  let n = self.v_.length()
  let sigma2 = self.sigma_ * self.sigma_
  let mu = self.kappa_ * (self.v(n) + self.theta_)
  let a = (2.0 * self.h(n) + self.h(n - 1)) / self.zetap(n)
  let gamma = sigma2 * self.v(n) / self.zetap(n) +
    mu * self.h(n - 1) / self.zetap(n)
  let nu = a * self.v(n + 1) + 2.0 * self.kappa_ * self.v(n + 1) / sigma2
  gamma / nu * self.v(n + 1)
}

///|
fn FdmSquareRootFwdOp::f0_log(
  self : FdmSquareRootFwdOp,
) -> Double raise @base.QlError {
  let n = 1
  let sigma2 = self.sigma_ * self.sigma_
  let mu = (-self.kappa_ * self.theta_ - sigma2 / 2.0) * @math.exp(-self.v(1)) +
    self.kappa_
  let a = -(2.0 * self.h(n - 1) + self.h(n)) / self.zetam(n)
  let alpha = sigma2 * @math.exp(-self.v(n)) / self.zetam(n) -
    mu * self.h(n) / self.zetam(n)
  let nu = a * @math.exp(-self.v(n - 1)) +
    2.0 * self.kappa_ * (1.0 - self.theta_ * @math.exp(-self.v(n - 1))) / sigma2
  alpha / nu * @math.exp(-self.v(n - 1))
}

///|
fn FdmSquareRootFwdOp::f1_log(
  self : FdmSquareRootFwdOp,
) -> Double raise @base.QlError {
  let n = self.v_.length()
  let sigma2 = self.sigma_ * self.sigma_
  let mu = (-self.kappa_ * self.theta_ - sigma2 / 2.0) * @math.exp(-self.v(n)) +
    self.kappa_
  let a = (2.0 * self.h(n) + self.h(n - 1)) / self.zetap(n)
  let gamma = sigma2 * @math.exp(-self.v(n)) / self.zetap(n) +
    mu * self.h(n - 1) / self.zetap(n)
  let nu = a * @math.exp(-self.v(n + 1)) +
    2.0 * self.kappa_ * (1.0 - self.theta_ * @math.exp(-self.v(n + 1))) / sigma2
  gamma / nu * @math.exp(-self.v(n + 1))
}

///|
fn FdmSquareRootFwdOp::h(
  self : FdmSquareRootFwdOp,
  index : Int32,
) -> Double raise @base.QlError {
  self.v(index + 1) - self.v(index)
}

///|
fn FdmSquareRootFwdOp::mu(
  self : FdmSquareRootFwdOp,
  index : Int32,
) -> Double raise @base.QlError {
  self.kappa_ * (self.v(index) - self.theta_) + self.sigma_ * self.sigma_
}

///|
fn FdmSquareRootFwdOp::zetam(
  self : FdmSquareRootFwdOp,
  index : Int32,
) -> Double raise @base.QlError {
  self.h(index - 1) * (self.h(index - 1) + self.h(index))
}

///|
fn FdmSquareRootFwdOp::zeta(
  self : FdmSquareRootFwdOp,
  index : Int32,
) -> Double raise @base.QlError {
  self.h(index - 1) * self.h(index)
}

///|
fn FdmSquareRootFwdOp::zetap(
  self : FdmSquareRootFwdOp,
  index : Int32,
) -> Double raise @base.QlError {
  self.h(index) * (self.h(index - 1) + self.h(index))
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSquareRootFwdOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSquareRootFwdOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSquareRootFwdOp with fn apply_mixed(
  self,
  values,
) raise {
  self.apply_mixed(values)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSquareRootFwdOp with fn apply_direction(
  self,
  direction,
  values,
) raise {
  self.apply_direction(direction, values)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSquareRootFwdOp with fn solve_splitting(
  self,
  direction,
  values,
  dt,
) raise {
  self.solve_splitting(direction, values, dt)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmSquareRootFwdOp with fn preconditioner(
  self,
  values,
  dt,
) raise {
  self.preconditioner(values, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmSquareRootFwdOp with fn apply(self, values) raise {
  self.apply(values)
}

///|
pub impl @grid.FdmLinearOp for FdmSquareRootFwdOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
