///|
suberror QuoteUnavailable {
  MissingQuote
}

///|
struct TestTreeLattice {
  tree_base : @lattices.TreeLatticeBase
  mut missing_quote_step : Int32?
  adjust_before_stepback : Bool
  discounts : Array[Double]
}

///|
impl @lattices.TreeLattice for TestTreeLattice with fn tree_lattice_base(self) {
  self.tree_base
}

///|
impl @lattices.TreeLattice for TestTreeLattice with fn size(_self, _step) {
  1
}

///|
impl @lattices.TreeLattice for TestTreeLattice with fn discount(
  self,
  step,
  _node,
) {
  if self.missing_quote_step == Some(step) {
    raise MissingQuote
  }
  self.discounts[step]
}

///|
impl @lattices.TreeLattice for TestTreeLattice with fn descendant(
  _self,
  _step,
  _node,
  _branch,
) {
  0
}

///|
impl @lattices.TreeLattice for TestTreeLattice with fn probability(
  _self,
  _step,
  _node,
  _branch,
) {
  1.0
}

///|
impl @lattices.TreeLattice for TestTreeLattice with fn grid(_self, _time) {
  @linear_algebra.QlArray::new(1)
}

///|
impl @lattice.Lattice for TestTreeLattice with fn base(self) {
  @lattices.TreeLattice::base(self)
}

///|
impl @lattice.Lattice for TestTreeLattice with fn identity(self) {
  @lattices.TreeLattice::identity(self)
}

///|
impl @lattice.Lattice for TestTreeLattice with fn grid(self, time) {
  @lattices.TreeLattice::grid(self, time)
}

///|
impl @lattice.Lattice for TestTreeLattice with fn initialize(self, asset, time) {
  @lattices.TreeLattice::initialize(self, asset, time)
}

///|
impl @lattice.Lattice for TestTreeLattice with fn rollback(self, asset, to) {
  @lattices.TreeLattice::rollback(self, asset, to)
}

///|
impl @lattice.Lattice for TestTreeLattice with fn partial_rollback(
  self,
  asset,
  to,
) {
  if self.adjust_before_stepback {
    asset.values_mut().add_scalar_assign(1.0)
  }
  @lattices.TreeLattice::partial_rollback(self, asset, to)
}

///|
impl @lattice.Lattice for TestTreeLattice with fn present_value(self, asset) {
  @lattices.TreeLattice::present_value(self, asset)
}

///|
test "tree lattice propagates discount errors and resumes state prices" {
  let grid = @lattice.TimeGrid::new(2.0, 2)
  let lattice = TestTreeLattice::{
    tree_base: @lattices.TreeLatticeBase::new(grid, 1),
    missing_quote_step: Some(1),
    adjust_before_stepback: false,
    discounts: [0.5, 0.25],
  }
  let bond : &@lattice.DiscretizedAsset = @lattice.DiscretizedDiscountBond::new()
  bond.initialize(lattice, 2.0)
  let present_value = Ok(bond.present_value()) catch { error => Err(error) }
  assert_true(present_value is Err(QuoteUnavailable::MissingQuote))
  let rollback = Ok(bond.rollback(0.0)) catch { error => Err(error) }
  assert_true(rollback is Err(QuoteUnavailable::MissingQuote))
  assert_eq(bond.time(), 2.0)
  assert_eq(bond.values()[0], 1.0)

  lattice.missing_quote_step = None
  assert_eq(bond.present_value(), 0.25)
  bond.rollback(0.0)
  assert_eq(bond.time(), 0.0)
  assert_eq(bond.values()[0], 0.125)
}

///|
test "tree lattice rollback calls the Lattice partial rollback override" {
  let grid = @lattice.TimeGrid::new(1.0, 1)
  let lattice = TestTreeLattice::{
    tree_base: @lattices.TreeLatticeBase::new(grid, 1),
    missing_quote_step: None,
    adjust_before_stepback: true,
    discounts: [1.0],
  }
  let bond : &@lattice.DiscretizedAsset = @lattice.DiscretizedDiscountBond::new()
  bond.initialize(lattice, 1.0)
  bond.rollback(0.0)
  assert_eq(bond.time(), 0.0)
  assert_eq(bond.values()[0], 2.0)
}
