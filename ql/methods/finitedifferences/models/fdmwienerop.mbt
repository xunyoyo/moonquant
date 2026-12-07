// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmwienerop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmwienerop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
/// Wiener operator with a diagonal diffusion coefficient in each dimension.
pub struct FdmWienerOp {
  r_ts_ : &@yield.YieldTermStructure?
  ops_ : Array[@grid.TripleBandLinearOp]
  mut r_ : Double
}

///|
pub fn FdmWienerOp::new(
  mesher : &@grid.FdmMesher,
  r_ts : &@yield.YieldTermStructure?,
  lambdas : @linear_algebra.QlArray,
) -> FdmWienerOp raise @base.QlError {
  @base.ql_require(
    mesher.layout().dim().length() == lambdas.length(),
    "mesher and lambdas need to be of the same dimension",
  )
  let ops = Array::make(
    lambdas.length(),
    @grid.TripleBandLinearOp::new(0, mesher),
  )
  for i in 0..<lambdas.length() {
    let second = @grid.SecondDerivativeOp::new(i, mesher)
    ops[i] = second.mult(
      @linear_algebra.QlArray::new(
        mesher.layout().size(),
        fill=0.5 * lambdas[i],
      ),
    )
  }
  { r_ts_: r_ts, ops_: ops, r_: 0.0, }
}

///|
pub fn FdmWienerOp::size(self : FdmWienerOp) -> Int32 {
  self.ops_.length()
}

///|
pub fn FdmWienerOp::set_time(
  self : FdmWienerOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  match self.r_ts_ {
    Some(r_ts) =>
      self.r_ = @yield.YieldTermStructure::forward_rate_times(
        r_ts,
        t1,
        t2,
        @curvebase.Continuous,
      ).rate()
    None => ()
  }
}

///|
pub fn FdmWienerOp::apply(
  self : FdmWienerOp,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let y = x.mul_scalar(-self.r_)
  for op in self.ops_ {
    y.add_assign(op.apply(x))
  }
  y
}

///|
pub fn FdmWienerOp::apply_mixed(
  _self : FdmWienerOp,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.QlArray::new(x.length())
}

///|
pub fn FdmWienerOp::apply_direction(
  self : FdmWienerOp,
  direction : Int32,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.ops_[direction].apply(x)
}

///|
pub fn FdmWienerOp::solve_splitting(
  self : FdmWienerOp,
  direction : Int32,
  x : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.ops_[direction].solve_splitting(x, s)
}

///|
pub fn FdmWienerOp::preconditioner(
  self : FdmWienerOp,
  r : @linear_algebra.QlArray,
  s : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.solve_splitting(0, r, s)
}

///|
pub fn FdmWienerOp::to_matrix_decomp(
  self : FdmWienerOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  self.ops_.map(op => op.to_matrix())
}

///|
pub impl @grid.FdmLinearOpComposite for FdmWienerOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmWienerOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmWienerOp with fn apply_mixed(self, x) raise {
  self.apply_mixed(x)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmWienerOp with fn apply_direction(
  self,
  direction,
  x,
) raise {
  self.apply_direction(direction, x)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmWienerOp with fn solve_splitting(
  self,
  direction,
  x,
  s,
) raise {
  self.solve_splitting(direction, x, s)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmWienerOp with fn preconditioner(
  self,
  r,
  s,
) raise {
  self.preconditioner(r, s)
}

///|
pub impl @grid.FdmLinearOp for FdmWienerOp with fn apply(self, x) raise {
  self.apply(x)
}

///|
pub impl @grid.FdmLinearOp for FdmWienerOp with fn to_matrix_decomp(self) raise {
  self.to_matrix_decomp()
}
