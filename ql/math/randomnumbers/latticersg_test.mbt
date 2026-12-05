///|
test "LatticeRsg advances and skips by the lattice index" {
  let rsg = @randomnumbers.LatticeRsg::new(2, [0.25, 0.5], 4)
  assert_eq(rsg.nextSequence().value, [0.0, 0.0])
  assert_eq(rsg.nextSequence().value, [0.0625, 0.125])
  rsg.skipTo(2UL)
  assert_eq(rsg.nextSequence().value, [0.25, 0.5])
}
