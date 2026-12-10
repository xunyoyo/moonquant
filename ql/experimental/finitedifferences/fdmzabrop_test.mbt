///|
test "ZABR directional maps and matrix decomposition are independent snapshots" {
  let axis = @grid.Uniform1dMesher::new(1.0, 3.0, 3)
  let mesher = @grid.FdmMesherComposite::two(axis, axis)
  let forward = mesher.locations(0)
  let vol = mesher.locations(1)
  let values = forward.pow(2.0) + vol.pow(2.0) + forward * vol
  let underlying = FdmZabrUnderlyingPart::new(mesher, 1.0, 0.5, 0.25, 1.0)
  let volatility = FdmZabrVolatilityPart::new(mesher, 1.0, 0.5, 0.25, 1.0)
  let scale = @linear_algebra.QlArray::new(values.length(), fill=2.0)
  for snapshot in [underlying.getMap(), volatility.getMap()] {
    let before = snapshot.apply(values)[4]
    snapshot.assign(snapshot.mult(scale))
    assert_eq(snapshot.apply(values)[4], 2.0 * before)
  }
  assert_eq(underlying.getMap().apply(values)[4], 16.0)
  assert_eq(volatility.getMap().apply(values)[4], 1.0)
  let op = FdmZabrOp::new(mesher, 1.0, 0.5, 0.25)
  let mixed = op.apply_mixed(values)[4]
  assert_eq(mixed, 1.0)
  for matrix in op.to_matrix_decomp() {
    matrix.set(4, 4, 1000.0)
  }
  assert_eq(op.apply_direction(0, values)[4], 16.0)
  assert_eq(op.apply_direction(1, values)[4], 1.0)
  assert_eq(op.apply_mixed(values)[4], mixed)
  assert_eq(op.apply(values)[4], 18.0)

  // Derived parts install coefficients through their protected state.
  let new_forward_map = underlying.getMap().mult(scale)
  underlying.base.set_map(new_forward_map)
  assert_eq(underlying.getMap().apply(values)[4], 32.0)
  assert_eq(volatility.getMap().apply(values)[4], 1.0)
  volatility.base.set_map(volatility.getMap().mult(scale))
  assert_eq(volatility.getMap().apply(values)[4], 2.0)
  new_forward_map.assign(volatility.getMap())
  assert_eq(underlying.getMap().apply(values)[4], 32.0)
}
