///|
struct TestProcess {
  node : @observe.Node
}

///|
impl @observe.Observable for TestProcess with fn node(self) {
  self.node
}

///|
impl @processes.StochasticProcess1D for TestProcess with fn base_1d(_self) {
  @processes.StochasticProcess1DBase::new()
}

///|
impl @processes.StochasticProcess1D for TestProcess with fn x0(_self) raise {
  0.04
}

///|
impl @processes.StochasticProcess1D for TestProcess with fn drift(_self, _, _) raise {
  0.0
}

///|
impl @processes.StochasticProcess1D for TestProcess with fn diffusion(
  _self,
  _,
  _,
) raise {
  0.0
}

///|
impl @processes.StochasticProcess1D for TestProcess with fn variance(
  _self,
  _,
  _,
  dt,
) raise {
  0.01 * dt
}

///|
impl @processes.StochasticProcess1D for TestProcess with fn expectation(
  _self,
  _time,
  state,
  dt,
) raise {
  state + 0.01 * dt
}

///|
struct TestDynamics {
  base : ShortRateDynamicsBase
}

///|
impl ShortRateDynamics for TestDynamics with fn base(self) {
  self.base
}

///|
impl ShortRateDynamics for TestDynamics with fn variable(_self, _, rate) {
  rate
}

///|
impl ShortRateDynamics for TestDynamics with fn short_rate(_self, _, state) {
  state + 0.01
}

///|
struct FittingProcess {
  node : @observe.Node
}

///|
impl @observe.Observable for FittingProcess with fn node(self) {
  self.node
}

///|
impl @processes.StochasticProcess1D for FittingProcess with fn base_1d(_self) {
  @processes.StochasticProcess1DBase::new()
}

///|
impl @processes.StochasticProcess1D for FittingProcess with fn x0(_self) raise {
  0.0
}

///|
impl @processes.StochasticProcess1D for FittingProcess with fn drift(
  _self,
  _,
  _,
) raise {
  0.0
}

///|
impl @processes.StochasticProcess1D for FittingProcess with fn diffusion(
  _self,
  _,
  _,
) raise {
  0.1
}

///|
impl @processes.StochasticProcess1D for FittingProcess with fn variance(
  _self,
  _,
  _,
  dt,
) raise {
  0.01 * dt
}

///|
impl @processes.StochasticProcess1D for FittingProcess with fn expectation(
  _self,
  _time,
  state,
  _dt,
) raise {
  state
}

///|
struct FittingDynamics {
  base : ShortRateDynamicsBase
  theta : @models.NumericalImpl
}

///|
impl ShortRateDynamics for FittingDynamics with fn base(self) {
  self.base
}

///|
impl ShortRateDynamics for FittingDynamics with fn variable(self, time, rate) raise {
  rate -
  @models.ParameterImpl::value(
    self.theta,
    @linear_algebra.QlArray::new(0),
    time,
  )
}

///|
impl ShortRateDynamics for FittingDynamics with fn short_rate(self, time, state) raise {
  state +
  @models.ParameterImpl::value(
    self.theta,
    @linear_algebra.QlArray::new(0),
    time,
  )
}

///|
struct TestAffineModel {
  node : @observe.Node
  model_base : @models.CalibratedModelBase
  dynamics : TestDynamics
}

///|
impl @observe.Observable for TestAffineModel with fn node(self) {
  self.node
}

///|
impl @models.CalibratedModel for TestAffineModel with fn calibrated_model_base(
  self,
) {
  self.model_base
}

///|
impl @models.ShortRateModel for TestAffineModel with fn tree(self, grid) raise {
  OneFactorModel::one_factor_tree(self, grid)
}

///|
impl OneFactorModel for TestAffineModel with fn dynamics(self) {
  self.dynamics
}

///|
impl OneFactorAffineModel for TestAffineModel with fn a(_self, _, _) {
  0.95
}

///|
impl OneFactorAffineModel for TestAffineModel with fn b(_self, _, _) {
  1.2
}

///|
impl @models.AffineModel for TestAffineModel with fn discount(self, t) raise {
  OneFactorAffineModel::affine_discount(self, t)
}

///|
impl @models.AffineModel for TestAffineModel with fn discount_bond(
  self,
  now,
  maturity,
  factors,
) raise {
  OneFactorAffineModel::affine_discount_bond(self, now, maturity, factors)
}

///|
impl @models.AffineModel for TestAffineModel with fn discount_bond_option(
  _self,
  _,
  _,
  _,
  _,
) raise {
  // Test-only placeholder. Option pricing belongs to concrete affine models.
  abort("test-only discount bond option placeholder")
}

///|
fn test_affine_model() -> TestAffineModel {
  let process : &@processes.StochasticProcess1D = TestProcess::{
    node: @observe.Node::new(),
  }
  {
    node: @observe.Node::new(),
    model_base: @models.CalibratedModelBase::new(0),
    dynamics: TestDynamics::{ base: ShortRateDynamicsBase::new(process), },
  }
}

///|
test "one factor affine discount bond mappings" {
  let model = test_affine_model()
  let expected_bond = 0.95 * @math.exp(-1.2 * 0.03)
  assert_eq(
    OneFactorAffineModel::affine_discount_bond_rate(model, 0.2, 1.0, 0.03),
    expected_bond,
  )
  let factors = @linear_algebra.QlArray::from_iter([0.03].iter())
  assert_eq(
    @models.AffineModel::discount_bond(model, 0.2, 1.0, factors),
    expected_bond,
  )
}

///|
test "one factor affine discount uses initial process state" {
  let model = test_affine_model()
  let expected_discount = 0.95 * @math.exp(-1.2 * 0.05)
  assert_eq(
    OneFactorAffineModel::affine_discount(model, 2.0),
    expected_discount,
  )
  assert_eq(@models.AffineModel::discount(model, 2.0), expected_discount)
}

///|
test "one factor model builds a short rate trinomial lattice" {
  let model = test_affine_model()
  let grid = @lattice.TimeGrid::from_iter([0.0, 0.5, 1.0].iter())
  let tree = OneFactorModel::one_factor_tree(model, grid)
  assert_eq(tree.size(0), 1)
  assert_eq(tree.underlying(0, 0), 0.04)
  let probabilities = tree.probability(0, 0, 0) +
    tree.probability(0, 0, 1) +
    tree.probability(0, 0, 2)
  assert_true((probabilities - 1.0).abs() < 1.0e-12)
  let undiscounted = tree.discount(0, 0)
  tree.set_spread(0.005)
  let spread_discounted = tree.discount(0, 0)
  assert_true(spread_discounted < undiscounted)
  assert_true(
    (spread_discounted / undiscounted - @math.exp(-0.005 * 0.5)).abs() < 1.0e-12,
  )
  let model_tree = @models.ShortRateModel::tree(model, grid)
  let first_level = @lattice.Lattice::grid(model_tree, 0.0)
  assert_eq(first_level[0], 0.04)
}

///|
test "fitted tree preserves first-year state prices while fitting next step" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.03, day_counter,
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  handle.link_to(Some(curve))
  let theta = @models.NumericalImpl::new(handle)
  let process : &@processes.StochasticProcess1D = FittingProcess::{
    node: @observe.Node::new(),
  }
  let dynamics = FittingDynamics::{
    base: ShortRateDynamicsBase::new(process),
    theta,
  }
  let grid = @lattice.TimeGrid::from_iter([0.0, 1.0, 2.0].iter())
  let trinomial = @lattices.TrinomialTree::new(process, grid)
  let tree = ShortRateTree::new_fitted(trinomial, dynamics, theta, grid)
  let state_prices = @lattices.TreeLattice::state_prices(tree, 1)
  let mut total = 0.0
  for index in 0..<state_prices.length() {
    total += state_prices[index]
  }
  assert_true((total - @math.exp(-0.03)).abs() < 1.0e-6)
  assert_true(
    (@models.ParameterImpl::value(theta, @linear_algebra.QlArray::new(0), 0.0) -
    0.03).abs() <
    1.0e-6,
  )
}

///|
test "short rate tree conversion preserves the tree and rejects other lattices" {
  let model = test_affine_model()
  let grid = @lattice.TimeGrid::new(1.0, 2)
  let original = @shortrate.OneFactorModel::one_factor_tree(model, grid)
  let other = @shortrate.OneFactorModel::one_factor_tree(model, grid)
  let original_discount = original.discount(0, 0)
  let other_discount = other.discount(0, 0)
  guard @shortrate.as_short_rate_tree(original) is Some(tree) else {
    fail("expected the original one-factor short-rate tree")
  }
  tree.set_spread(0.005)
  assert_true(
    (original.discount(0, 0) / original_discount - @math.exp(-0.005 * 0.5)).abs() <
    1.0e-12,
  )
  assert_eq(other.discount(0, 0), other_discount)

  let process = @core.OrnsteinUhlenbeckProcess::new(0.05, 0.01, x0=0.04)
  let binomial = @lattices.JarrowRudd::new(process, 1.0, 2, 0.04)
  let unrelated = @lattices.BlackScholesLattice::new(binomial, 0.04, 1.0, 2)
  assert_true(@shortrate.as_short_rate_tree(unrelated) is None)
  guard @shortrate.as_short_rate_tree(other) is Some(other_view) else {
    fail("expected the second one-factor short-rate tree")
  }
  assert_eq(other_view.discount(0, 0), other_discount)
}
