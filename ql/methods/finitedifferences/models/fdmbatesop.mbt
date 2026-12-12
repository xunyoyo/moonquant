// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmbatesop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmbatesop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Finite-difference operator with Heston diffusion and log-normal jumps.
pub struct FdmBatesOp {
  priv lambda : Double
  priv delta : Double
  priv nu : Double
  priv quadrature : @integrals.GaussHermiteIntegration
  priv mesher : &@grid.FdmMesher
  priv bc_set : @grid.FdmBoundaryConditionSet
  priv heston_op : FdmHestonOp
}

///|
pub fn FdmBatesOp::new(
  mesher : &@grid.FdmMesher,
  bates_process : @heston.BatesProcess,
  bc_set : @grid.FdmBoundaryConditionSet,
  integro_integration_order : Int32,
  quanto_helper~ : FdmQuantoHelper? = None,
) -> FdmBatesOp raise @base.QlError {
  let lambda = bates_process.lambda()
  let delta = bates_process.delta()
  let nu = bates_process.nu()
  let jump_mean = @math.exp(nu + 0.5 * delta * delta) - 1.0
  let quadrature = @integrals.GaussHermiteIntegration::new(
    integro_integration_order,
  )
  let spreaded_dividend = @yield.ZeroSpreadedTermStructure::new(
    bates_process.dividend_yield(),
    @quotes.make_quote_handle(lambda * jump_mean),
    compounding=@curvebase.Continuous,
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend.link_to(Some(spreaded_dividend))
  let heston_process = @heston.HestonProcess::new(
    bates_process.risk_free_rate(),
    dividend,
    bates_process.s0(),
    bates_process.v0(),
    bates_process.kappa(),
    bates_process.theta(),
    bates_process.sigma(),
    bates_process.rho(),
  )
  {
    lambda,
    delta,
    nu,
    quadrature,
    mesher,
    bc_set: bc_set.copy(),
    heston_op: FdmHestonOp::new(mesher, heston_process, quanto_helper~),
  }
}

///|
fn FdmBatesOp::integro(
  self : FdmBatesOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let layout = self.mesher.layout()
  let dimensions = layout.dim()
  @base.ql_require(dimensions.length() == 2, "invalid layout dimension")
  let x = Array::make(dimensions[0], 0.0)
  let rows = Array::makei(dimensions[1], _ => Array::make(dimensions[0], 0.0))
  let end = layout.end()
  let iter = layout.begin()
  while iter != end {
    let coordinates = iter.coordinates()
    let i = coordinates[0]
    let j = coordinates[1]
    x[i] = self.mesher.location(iter, 0)
    rows[j][i] = r[iter.index()]
    iter.next()
  }
  let interpolations = Array(capacity=rows.length())
  for row in rows {
    interpolations.push(@interpolations.LinearInterpolation::new(x, row))
  }
  let integral = @linear_algebra.QlArray::new(r.length())
  let iter = layout.begin()
  while iter != end {
    let coordinates = iter.coordinates()
    let location = x[coordinates[0]]
    let interpolation = interpolations[coordinates[1]]
    let value = @base.ql_wrap(() => {
      @integrals.QuadratureRule::call(self.quadrature, y => {
        let shifted = location + @base.M_SQRT2 * self.delta * y + self.nu
        let mut value = interpolation.call(shifted, allow_extrapolation=true)
        // Preserve the dynamic_pointer_cast and boundary order at each node
        // in fdmbatesop.cpp:75-81 (K0053, D0337).
        for boundary in self.bc_set {
          match boundary.as_fdm_dirichlet_boundary() {
            Some(dirichlet) =>
              value = dirichlet.apply_after_applying_value(shifted, value)
            None =>
              @base.ql_require(
                false, "FdmBatesOp can only deal with Dirichlet boundary conditions.",
              )
          }
        }
        @math.exp(-y * y) * value
      })
    })
    integral[iter.index()] = @base.M_1_SQRTPI * value
    iter.next()
  }
  integral.sub_checked(r).scalar_mul(self.lambda)
}

///|
pub fn FdmBatesOp::size(self : FdmBatesOp) -> Int32 {
  self.heston_op.size()
}

///|
pub fn FdmBatesOp::set_time(
  self : FdmBatesOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  self.heston_op.set_time(t1, t2)
}

///|
pub fn FdmBatesOp::apply(
  self : FdmBatesOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.heston_op.apply(r).add_checked(self.integro(r))
}

///|
pub fn FdmBatesOp::apply_mixed(
  self : FdmBatesOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.heston_op.apply_mixed(r).add_checked(self.integro(r))
}

///|
pub fn FdmBatesOp::apply_direction(
  self : FdmBatesOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.heston_op.apply_direction(direction, r)
}

///|
pub fn FdmBatesOp::solve_splitting(
  self : FdmBatesOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.heston_op.solve_splitting(direction, r, s)
}

///|
pub fn FdmBatesOp::preconditioner(
  self : FdmBatesOp,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.heston_op.preconditioner(r, s)
}

///|
pub fn FdmBatesOp::to_matrix_decomp(
  _self : FdmBatesOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  @base.ql_fail("not implemented")
}

///|
pub impl @grid.FdmLinearOp for FdmBatesOp with fn apply(self, r) raise {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmBatesOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBatesOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBatesOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBatesOp with fn apply_mixed(self, r) raise {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBatesOp with fn apply_direction(
  self,
  direction,
  r,
) raise {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBatesOp with fn solve_splitting(
  self,
  direction,
  r,
  s,
) raise {
  self.solve_splitting(direction, r, s)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmBatesOp with fn preconditioner(
  self,
  r,
  s,
) raise {
  self.preconditioner(r, s)
}
