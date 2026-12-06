///|
struct TestLattice {
  base : @lattice.LatticeBase
  identity : @lattice.LatticeIdentity
}

///|
impl @lattice.Lattice for TestLattice with fn base(self) {
  self.base
}

///|
impl @lattice.Lattice for TestLattice with fn identity(self) {
  self.identity
}

///|
impl @lattice.Lattice for TestLattice with fn initialize(self, asset, time) {
  assert_true(asset.method_() is Some(_))
  let grid = self.base.time_grid()
  asset.set_time(grid[grid.index(time)])
  asset.reset(1)
}

///|
impl @lattice.Lattice for TestLattice with fn rollback(self, asset, time) {
  @lattice.Lattice::partial_rollback(self, asset, time)
  asset.adjust_values()
}

///|
impl @lattice.Lattice for TestLattice with fn partial_rollback(
  self,
  asset,
  time,
) {
  let grid = self.base.time_grid()
  asset.set_time(grid[grid.index(time)])
}

///|
impl @lattice.Lattice for TestLattice with fn present_value(_self, asset) {
  asset.values()[0]
}

///|
impl @lattice.Lattice for TestLattice with fn grid(self, time) {
  @linear_algebra.QlArray::new(1, fill=self.base.time_grid().closest_time(time))
}

///|
struct PaymentAsset {
  base : @lattice.DiscretizedAssetBase
}

///|
impl @lattice.DiscretizedAsset for PaymentAsset with fn base(self) {
  self.base
}

///|
impl @lattice.DiscretizedAsset for PaymentAsset with fn reset(self, size) {
  @lattice.DiscretizedAsset::set_values(
    self,
    @linear_algebra.QlArray::new(size, fill=2.0),
  )
}

///|
impl @lattice.DiscretizedAsset for PaymentAsset with fn mandatory_times(_self) {
  [2.0]
}

///|
impl @lattice.DiscretizedAsset for PaymentAsset with fn pre_adjust_values_impl(
  self,
) {
  @lattice.DiscretizedAsset::values_mut(self).add_scalar_assign(3.0)
}

///|
impl @lattice.DiscretizedAsset for PaymentAsset with fn post_adjust_values_impl(
  self,
) {
  @lattice.DiscretizedAsset::values_mut(self).add_scalar_assign(7.0)
}

///|
struct FailingTimesAsset {
  base : @lattice.DiscretizedAssetBase
}

///|
impl @lattice.DiscretizedAsset for FailingTimesAsset with fn base(self) {
  self.base
}

///|
impl @lattice.DiscretizedAsset for FailingTimesAsset with fn reset(self, _size) {
  ()
}

///|
impl @lattice.DiscretizedAsset for FailingTimesAsset with fn mandatory_times(
  _self,
) raise {
  @base.ql_fail("date conversion failed")
}

///|
test "discretized option exercises between underlying adjustments" {
  let lattice = TestLattice::{
    base: @lattice.LatticeBase::new(@lattice.TimeGrid::new(2.0, 2)),
    identity: @lattice.LatticeIdentity::new(),
  }
  let underlying : &@lattice.DiscretizedAsset = PaymentAsset::{
    base: @lattice.DiscretizedAssetBase::new(),
  }
  underlying.initialize(lattice, 2.0)
  let option : &@lattice.DiscretizedAsset = @lattice.DiscretizedOption::new(
    underlying,
    Bermudan,
    [-3.0, 1.0, -2.0][:],
  )
  assert_eq(option.mandatory_times(), [2.0, 1.0, -2.0])
  option.initialize(lattice, 2.0)
  assert_eq(option.present_value(), 0.0)
  assert_eq(underlying.present_value(), 12.0)

  option.partial_rollback(1.0)
  assert_eq(option.present_value(), 0.0)
  assert_eq(underlying.time(), 2.0)
  option.adjust_values()
  assert_eq(option.present_value(), 15.0)
  assert_eq(underlying.present_value(), 22.0)
  option.adjust_values()
  assert_eq(underlying.present_value(), 22.0)
  assert_eq(option.present_value(), 15.0)
}

///|
test "discretized option requires the underlying lattice instance" {
  let grid = @lattice.TimeGrid::new(2.0, 2)
  let shared_base = @lattice.LatticeBase::new(grid)
  let lattice = TestLattice::{
    base: shared_base,
    identity: @lattice.LatticeIdentity::new(),
  }
  let other_lattice = TestLattice::{
    base: shared_base,
    identity: @lattice.LatticeIdentity::new(),
  }
  let bond : &@lattice.DiscretizedAsset = @lattice.DiscretizedDiscountBond::new()
  let live_values = bond.values_mut()
  bond.initialize(lattice, 2.0)
  assert_eq(live_values[0], 1.0)
  let snapshot = bond.values()
  live_values[0] = 4.0
  assert_eq(snapshot[0], 1.0)

  let option : &@lattice.DiscretizedAsset = @lattice.DiscretizedOption::new(
    bond,
    American,
    [1.0, 2.0][:],
  )
  let result = Ok(option.initialize(other_lattice, 2.0)) catch {
    error => Err(error)
  }
  assert_true(
    result
    is Err(
      @base.QlError::Requirement(
        "option and underlying were initialized on different methods",
      ),
    ),
  )
  option.initialize(lattice, 2.0)
  assert_eq(option.present_value(), 4.0)
  live_values[0] = 6.0
  option.rollback(1.0)
  assert_eq(option.present_value(), 6.0)
  live_values[0] = 8.0
  option.rollback(0.0)
  assert_eq(option.present_value(), 6.0)
}

///|
test "discretized option propagates underlying mandatory time errors" {
  let underlying : &@lattice.DiscretizedAsset = FailingTimesAsset::{
    base: @lattice.DiscretizedAssetBase::new(),
  }
  let option : &@lattice.DiscretizedAsset = @lattice.DiscretizedOption::new(
    underlying,
    European,
    [1.0][:],
  )
  let result : Result[Array[Double], @base.QlError] = Ok(
    option.mandatory_times(),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Failure("date conversion failed")))
}
