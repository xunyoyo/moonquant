///|
test "FdmDupire1dOp::apply_mixed returns an independent array" {
  let mesher_1d = @grid.Uniform1dMesher::new(0.0, 1.0, 3)
  let mesher_1d_view : &@grid.Fdm1dMesher = mesher_1d
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::one(mesher_1d_view)
  let local_volatility = @linear_algebra.QlArray::new(3, fill=0.2)
  let op = FdmDupire1dOp::new(mesher, local_volatility)
  let input = @linear_algebra.QlArray::new(3, fill=2.0)

  let result = op.apply_mixed(input)
  assert_eq(result[0], input[0])
  assert_eq(result[1], input[1])
  assert_eq(result[2], input[2])

  result[0] = -1.0
  assert_eq(input[0], 2.0)
}

///|
test "Dupire retains its coefficients when the caller changes the inputs or matrices" {
  let axis = @grid.Uniform1dMesher::new(0.0, 2.0, 3)
  let mesher = @grid.FdmMesherComposite::one(axis)
  let vols = @linear_algebra.QlArray::new(3, fill=2.0)
  let op = FdmDupire1dOp::new(mesher, vols)
  let values = mesher.locations(0).pow(2.0)
  vols[1] = 0.0
  let composite : &@grid.FdmLinearOpComposite = op
  @grid.FdmLinearOp::to_matrix_decomp(composite)[0].set(1, 1, 0.0)
  @grid.FdmLinearOp::to_matrix(composite).set(1, 1, 0.0)
  assert_eq(op.apply(values)[1], 4.0)
  assert_eq(composite.apply_direction(0, values)[1], 4.0)
}

///|
struct ShiftedSplittingOp {
  parent : &@grid.FdmLinearOpComposite
  precondition : (&@grid.FdmLinearOpComposite, @linear_algebra.QlArray, Double) -> @linear_algebra.QlArray raise @base.QlError
}

///|
impl @grid.FdmLinearOp for ShiftedSplittingOp with fn apply(self, values) {
  @grid.FdmLinearOp::apply(self.parent, values)
}

///|
impl @grid.FdmLinearOpComposite for ShiftedSplittingOp with fn size(self) {
  self.parent.size()
}

///|
impl @grid.FdmLinearOpComposite for ShiftedSplittingOp with fn set_time(
  self,
  t1,
  t2,
) {
  self.parent.set_time(t1, t2)
}

///|
impl @grid.FdmLinearOpComposite for ShiftedSplittingOp with fn apply_direction(
  self,
  d,
  values,
) {
  self.parent.apply_direction(d, values)
}

///|
impl @grid.FdmLinearOpComposite for ShiftedSplittingOp with fn apply_mixed(
  self,
  values,
) {
  self.parent.apply_mixed(values)
}

///|
impl @grid.FdmLinearOpComposite for ShiftedSplittingOp with fn solve_splitting(
  self,
  d,
  values,
  dt,
) {
  @base.ql_require(d == 0, "expected the first direction")
  self.parent.solve_splitting(d, values, dt).add_scalar(dt)
}

///|
impl @grid.FdmLinearOpComposite for ShiftedSplittingOp with fn preconditioner(
  self,
  values,
  dt,
) {
  (self.precondition)(self, values, dt)
}

///|
test "Dupire and ZABR preconditioners call the receiver's direction-zero splitting solver" {
  let axis = @grid.Uniform1dMesher::new(1.0, 3.0, 3)
  let mesher1 = @grid.FdmMesherComposite::one(axis)
  let mesher2 = @grid.FdmMesherComposite::two(axis, axis)
  let dupire = FdmDupire1dOp::new(
    mesher1,
    @linear_algebra.QlArray::new(3, fill=0.5),
  )
  let zabr = FdmZabrOp::new(mesher2, 1.0, 0.5, 0.25)
  fn check_splitting(
    parent : &@grid.FdmLinearOpComposite,
    precondition : (
      &@grid.FdmLinearOpComposite,
      @linear_algebra.QlArray,
      Double,
    ) -> @linear_algebra.QlArray raise @base.QlError,
    values : @linear_algebra.QlArray,
  ) -> Unit raise {
    let dt = -0.125
    let expected = parent.solve_splitting(0, values, dt)
    assert_true(parent.preconditioner(values, dt) == expected)
    let child : &@grid.FdmLinearOpComposite = ShiftedSplittingOp::{
      parent,
      precondition,
    }
    let grandchild : &@grid.FdmLinearOpComposite = ShiftedSplittingOp::{
      parent: child,
      precondition,
    }
    assert_true(child.preconditioner(values, dt) == expected.add_scalar(dt))
    assert_true(
      grandchild.preconditioner(values, dt) ==
      expected.add_scalar(dt).add_scalar(dt),
    )
  }
  check_splitting(
    dupire,
    (receiver, v, dt) => dupire.preconditioner(v, dt, receiver~),
    mesher1.locations(0).pow(2.0),
  )
  check_splitting(
    zabr,
    (receiver, v, dt) => zabr.preconditioner(v, dt, receiver~),
    mesher2.locations(0).pow(2.0),
  )
}
