///|
struct OneAssetEngineCastFixture {
  core : @valuation.GenericEngine[
    @valuation.OptionArguments,
    OneAssetOptionResults,
  ]
  last_receiver : Ref[OneAssetEngineCastFixture?]
}

///|
impl @observe.Observable for OneAssetEngineCastFixture with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for OneAssetEngineCastFixture with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for OneAssetEngineCastFixture with fn calculate(
  self,
) {
  self.last_receiver.val = Some(self)
}

///|
impl @valuation.AbstractPricingEngine for OneAssetEngineCastFixture with fn publish_self(
  self,
) {
  @base.publish_one_asset_option_engine(self)
}

///|
impl OneAssetOptionEngine for OneAssetEngineCastFixture with fn core(self) {
  self.core
}

///|
struct UnrelatedEngineCastFixture {
  node_ : @observe.Node
}

///|
impl @observe.Observable for UnrelatedEngineCastFixture with fn node(self) {
  self.node_
}

///|
impl @valuation.AbstractPricingEngine for UnrelatedEngineCastFixture with fn reset(
  _self,
) {
  ()
}

///|
impl @valuation.AbstractPricingEngine for UnrelatedEngineCastFixture with fn calculate(
  _self,
) {
  ()
}

///|
test "one-asset engine cross-package cast" {
  let last_receiver = Ref(None)
  let first : OneAssetEngineCastFixture = {
    core: @valuation.GenericEngine::new(
      @valuation.OptionArguments::new(),
      OneAssetOptionResults::new(),
    ),
    last_receiver,
  }
  let second : OneAssetEngineCastFixture = { core: first.core, last_receiver, }
  assert_false(physical_equal(first, second))
  let unrelated : UnrelatedEngineCastFixture = { node_: @observe.Node::new(), }
  fn check_cast(input : OneAssetEngineCastFixture) -> Unit raise {
    last_receiver.val = None
    guard @base.as_one_asset_option_engine(input) is Some(engine) else {
      fail("expected a one-asset engine")
    }
    // Compare the concrete receiver because each trait conversion can box it anew.
    @valuation.AbstractPricingEngine::calculate(engine)
    guard last_receiver.val is Some(actual) else { fail("missing receiver") }
    assert_true(physical_equal(actual, input))
  }
  check_cast(first)
  check_cast(second)
  assert_true(@base.as_one_asset_option_engine(unrelated) is None)
  check_cast(first)
  assert_true(@base.as_one_asset_option_engine(unrelated) is None)
}
