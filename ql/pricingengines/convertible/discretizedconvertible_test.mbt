///|
test "convertible lattice events, blended rates and mutable rollback arrays" {
  @observe.with_saved_settings(() => {
    let settlement = @time.Date::new(2025, 1, 2)
    let expiry = settlement.add_days(360)
    @observe.Settings::set(evaluation_date=Some(settlement.sub_days(1)))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(settlement, 0.04, dc)))
    let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    volatility.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          settlement,
          @time.Calendar::new(),
          0.2,
          dc,
        ),
      ),
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      curve,
      curve,
      volatility,
    )
    let tree = @lattices.CoxRossRubinstein::new(process, 1.0, 2, 100.0)
    let lattice = @lattices.BlackScholesLattice::new(tree, 0.04, 1.0, 2)
    let args = @bond.ConvertibleBondArguments::new()
    args.exercise = Some(@valuation.EuropeanExercise::new(expiry))
    args.settlement_date = settlement
    args.redemption = 100.0
    args.conversion_ratio = 1.0
    args.callability_dates = [expiry, settlement.add_days(179)]
    args.callability_types = [Put, Call]
    args.callability_prices = [104.0, 94.0]
    args.callability_triggers = [@base.null(), @base.null()]
    args.cashflows = [
      @core.SimpleCashFlow::new(11.0, settlement),
      @core.SimpleCashFlow::new(3.0, expiry),
      @core.SimpleCashFlow::new(100.0, expiry),
    ]
    let asset = @convertible.DiscretizedConvertible::new(
      args,
      process,
      [
        @core.FixedDividend::new(10.0, settlement),
        @core.FixedDividend::new(4.0, expiry),
      ],
      @quotes.make_quote_handle(0.02),
      grid=@lattice.Lattice::time_grid(lattice),
    )
    args.conversion_ratio = 2.0
    args.callability_prices[0] = 92.0
    assert_eq(asset.mandatory_times(), [1.0, 1.0, 0.5, 1.0])
    let dividends = asset.dividend_values_mut()
    assert_eq(dividends.length(), 1)
    assert_eq(dividends[0], 4.0 * curve.get().discount(expiry))
    let dividend_snapshot = asset.dividend_values()
    dividends[0] = 0.0
    assert_true(dividend_snapshot[0] > 0.0)
    assert_eq(asset.dividend_values()[0], 0.0)
    let probabilities = asset.conversion_probability_mut()
    let rates = asset.spread_adjusted_rate_mut()
    @lattice.DiscretizedAsset::initialize(asset, lattice, 1.0)
    let values = @lattice.DiscretizedAsset::values(asset)
    let grid = @lattice.Lattice::grid(lattice, 1.0)
    assert_eq(values[0], 107.0)
    assert_eq(values[1], 107.0)
    assert_eq(values[2], grid[2] + 4.0)
    assert_eq(probabilities.iter().collect(), [0.0, 0.0, 1.0])
    let rate = curve
      .get()
      .zero_rate_date(
        expiry,
        dc,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    assert_eq(rates.iter().collect(), [rate + 0.02, rate + 0.02, rate])
    let probability_snapshot = asset.conversion_probability()
    let rate_snapshot = asset.spread_adjusted_rate()
    probabilities[0] = 0.25
    rates[0] = 0.03
    assert_eq(asset.conversion_probability()[0], 0.25)
    assert_eq(asset.spread_adjusted_rate()[0], 0.03)
    assert_eq(probability_snapshot[0], 0.0)
    assert_eq(rate_snapshot[0], rate + 0.02)
    @lattice.DiscretizedAsset::initialize(asset, lattice, 0.5)
    assert_eq(@lattice.DiscretizedAsset::values(asset).iter().collect(), [
      94.0, 94.0,
    ])
    assert_eq(probabilities.iter().collect(), [0.0, 0.0])
    assert_eq(rates.iter().collect(), [rate + 0.02, rate + 0.02])
  })
}
