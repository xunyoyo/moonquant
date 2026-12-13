///|
priv struct TfTestTree {
  base : @lattices.BinomialTreeBase
  up : Double
}

///|
impl @lattices.Tree for TfTestTree with fn base(self) {
  self.base.tree_base()
}

///|
impl @lattices.BinomialTree for TfTestTree with fn binomial_tree_base(self) {
  self.base
}

///|
impl @lattices.BinomialTree for TfTestTree with fn underlying(
  _self,
  _level,
  node,
) {
  90.0 + 5.0 * node.to_double()
}

///|
impl @lattices.BinomialTree for TfTestTree with fn probability(
  self,
  _level,
  _node,
  branch,
) {
  if branch == 0 {
    1.0 - self.up
  } else {
    self.up
  }
}

///|
fn tf_test_lattice(
  up : Double,
) -> @convertible.TsiveriotisFernandesLattice raise @base.QlError {
  let tree : TfTestTree = {
    base: @lattices.BinomialTreeBase::from_values(90.0, 0.0, 0.5, 2),
    up,
  }
  @convertible.TsiveriotisFernandesLattice::new(
    tree, 0.1, 1.0, 2, 0.2, 0.3, 0.0,
  )
}

///|
test "convertible downcast preserves state through two lattice rollback steps" {
  @observe.with_saved_settings(() => {
    let settlement = @time.Date::new(2025, 1, 2)
    let expiry = settlement.add_days(360)
    @observe.Settings::set(evaluation_date=Some(settlement.sub_days(1)))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(settlement, 0.1, dc)))
    let vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    vol.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          settlement,
          @time.Calendar::new(),
          0.3,
          dc,
        ),
      ),
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(90.0),
      curve,
      curve,
      vol,
    )
    let lattice = tf_test_lattice(0.75)
    let args = @bond.ConvertibleBondArguments::new()
    args.exercise = Some(@valuation.EuropeanExercise::new(expiry))
    args.settlement_date = settlement
    args.conversion_ratio = 1.0
    args.redemption = 100.0
    args.cashflows = [
      @core.SimpleCashFlow::new(5.0, settlement.add_days(1)),
      @core.SimpleCashFlow::new(7.0, settlement.add_days(180)),
      @core.SimpleCashFlow::new(100.0, expiry),
    ]
    let asset = @convertible.DiscretizedConvertible::new(
      args,
      process,
      [],
      @quotes.make_quote_handle(0.2),
      grid=@lattice.Lattice::time_grid(lattice),
    )
    let erased : &@lattice.DiscretizedAsset = asset
    erased.initialize(lattice, 1.0)
    assert_eq(lattice.creditSpread(), 0.2)
    assert_eq(@lattice.Lattice::grid(lattice, 1.0).iter().collect(), [
      90.0, 95.0, 100.0,
    ])
    guard @convertible.as_discretized_convertible(erased) is Some(recovered) else {
      fail("expected the discretized convertible")
    }
    let values = erased.values_mut()
    let probabilities = asset.conversion_probability_mut()
    let rates = asset.spread_adjusted_rate_mut()
    for
      j, (value, probability, rate) in [
        (80.0, 0.0, 0.3),
        (120.0, 0.5, 0.2),
        (160.0, 1.0, 0.1),
      ] {
      values[j] = value
      recovered.conversion_probability_mut()[j] = probability
      recovered.spread_adjusted_rate_mut()[j] = rate
    }
    assert_eq(probabilities.iter().collect(), [0.0, 0.5, 1.0])
    assert_eq(rates.iter().collect(), [0.3, 0.2, 0.1])
    let unrelated = @lattice.DiscretizedDiscountBond::new()
    assert_true(@convertible.as_discretized_convertible(unrelated) is None)
    assert_true(@convertible.as_discretized_convertible(erased) is Some(_))

    // The coupon at the intermediate level enters continuation values. The
    // coupon at the target is applied only by full rollback.
    let first = 20.0 / 1.15 + 90.0 / 1.1 + 7.0
    let second = 30.0 / 1.1 + 120.0 / 1.05 + 7.0
    let expected = 0.25 * first / 1.1125 + 0.75 * second / 1.0625
    erased.partial_rollback(0.0)
    assert_eq(erased.time(), 0.0)
    assert_eq(values.length(), 1)
    assert_eq(probabilities.iter().collect(), [0.75])
    assert_eq(rates.length(), 1)
    assert_true(@math.close(rates[0], 0.15))
    assert_true(@math.close(values[0], expected))
    @lattices.TreeLattice::rollback(lattice, erased, 0.0)
    assert_true(@math.close(erased.present_value(), expected + 5.0))
    erased.rollback(0.0)
    assert_true(@math.close(erased.present_value(), expected + 5.0))
  })
}

///|
test "convertible rollback rejects an unrelated discretized asset" {
  let lattice = tf_test_lattice(0.75)
  let asset : &@lattice.DiscretizedAsset = @lattice.DiscretizedDiscountBond::new()
  asset.initialize(lattice, 1.0)
  asset.partial_rollback(1.0)
  let forward = Ok(asset.partial_rollback(1.5)) catch { error => Err(error) }
  assert_true(forward is Err(@base.QlError::Requirement(_)))
  let backward = Ok(
    @lattices.TreeLattice::partial_rollback(lattice, asset, 0.0),
  ) catch {
    error => Err(error)
  }
  assert_true(
    backward
    is Err(
      @base.QlError::Failure(
        "TsiveriotisFernandesLattice requires a DiscretizedConvertible asset",
      ),
    ),
  )
  let full_rollback = Ok(asset.rollback(0.0)) catch { error => Err(error) }
  assert_true(full_rollback is Err(@base.QlError::Failure(_)))
  assert_eq(asset.time(), 1.0)
  assert_eq(asset.values().iter().collect(), [1.0, 1.0, 1.0])
}

///|
test "convertible lattice validates both bounds of the cached up probability" {
  assert_eq(tf_test_lattice(0.0).probability(0, 0, 1), 0.0)
  assert_eq(tf_test_lattice(1.0).probability(0, 0, 1), 1.0)
  let high = Ok(tf_test_lattice(1.25)) catch { error => Err(error) }
  assert_true(
    high
    is Err(@base.QlError::Requirement("probability (1.25) higher than one")),
  )
  let negative = Ok(tf_test_lattice(-0.25)) catch { error => Err(error) }
  assert_true(
    negative is Err(@base.QlError::Requirement("negative (-0.25) probability")),
  )
}
