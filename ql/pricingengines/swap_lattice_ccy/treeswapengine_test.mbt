///|
test "tree swap engine uses the model curve with either constructor" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)))
    let model = @onefactormodels.HullWhite::new(curve)
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let calendar = @curvebase.Index::fixing_calendar(index)
    let start_date = @time.Date::new(2026, 2, 17)
    let end_date = @time.Date::new(2026, 8, 17)
    let schedule = @schedules.MakeSchedule::new()
      .from(start_date)
      .to(end_date)
      .with_calendar(calendar)
      .with_frequency(@time.Semiannual)
      .build()
    let swap = @coupons_swaps.VanillaSwap::new(
      @swapbase.Payer,
      1000.0,
      schedule,
      0.02,
      day_counter,
      schedule,
      index,
      0.0,
      day_counter,
      use_indexed_coupons=false,
    )
    let start_time = day_counter.year_fraction(today, start_date)
    let end_time = day_counter.year_fraction(today, end_date)
    let grid = @lattice.TimeGrid::from_iter_with_steps(
      [start_time, end_time].iter(),
      20,
    )
    let empty_curve = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    let engines = [
      @swap_lattice_ccy.TreeVanillaSwapEngine::new(model, 20),
      @swap_lattice_ccy.TreeVanillaSwapEngine::with_time_grid(
        model,
        grid,
        term_structure=empty_curve,
      ),
    ]
    let expected_npv = () => {
      let discount = curve.get()
      let start_discount = discount.discount(start_date)
      let end_discount = discount.discount(end_date)
      1000.0 *
      (
        start_discount -
        end_discount -
        0.02 * (end_time - start_time) * end_discount
      )
    }
    for engine in engines {
      @swapbase.set_fixed_vs_floating_swap_pricing_engine(swap, engine)
      let expected = expected_npv()
      @testkit.assert_close_fraction(
        @valuation.Instrument::npv(swap),
        expected,
        1.0e-10,
      )
      // Relinking the model curve invalidates the instrument and explicit tree.
      curve.link_to(
        Some(@yield.FlatForward::with_rate(today, 0.04, day_counter)),
      )
      let repriced = @valuation.Instrument::npv(swap)
      assert_true(repriced > expected)
      @testkit.assert_close_fraction(repriced, expected_npv(), 1.0e-10)
      curve.link_to(
        Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)),
      )
    }
  })
}

///|
test "short-rate model curve queries dispatch through the trait" {
  let today = @time.Date::new(2026, 1, 15)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)))
  let consistent_models : Array[&@models.ShortRateModel] = [
    @onefactormodels.HullWhite::new(curve),
    @onefactormodels.BlackKarasinski::new(curve),
    @onefactormodels.ExtendedCoxIngersollRoss::new(curve),
  ]
  for model in consistent_models {
    guard @models.ShortRateModel::as_term_structure_consistent_model(model)
      is Some(consistent) else {
      fail("expected a term-structure-consistent model")
    }
    let model_curve = @models.TermStructureConsistentModel::term_structure(
      consistent,
    )
    assert_true(physical_equal(model_curve, curve))
  }
  let vasicek = @onefactormodels.Vasicek::new()
  assert_true(
    @models.ShortRateModel::as_term_structure_consistent_model(vasicek) is None,
  )
  let cir = @onefactormodels.CoxIngersollRoss::new()
  assert_true(
    @models.ShortRateModel::as_term_structure_consistent_model(cir) is None,
  )
  let engine = @swap_lattice_ccy.TreeVanillaSwapEngine::new(
    vasicek,
    20,
    term_structure=curve,
  )
  let core = @swapbase.FixedVsFloatingSwapEngine::core(engine)
  let arguments = core.get_arguments()
  arguments.fixed_reset_dates = [today]
  arguments.fixed_pay_dates = [today.add_days(365)]
  arguments.fixed_coupons = [10.0]
  engine.calculate()
  let grid = @lattice.TimeGrid::from_iter_with_steps([0.0, 1.0].iter(), 20)
  let lattice = @models.ShortRateModel::tree(vasicek, grid)
  let bond = @lattice.DiscretizedDiscountBond::new()
  @lattice.DiscretizedAsset::initialize(bond, lattice, 1.0)
  @lattice.DiscretizedAsset::rollback(bond, 0.0)
  let expected = 10.0 * @lattice.DiscretizedAsset::present_value(bond)
  guard core.get_results().swap_results.instrument_results.value is Some(value) else {
    fail("expected a swap value")
  }
  @testkit.assert_close_fraction(value, expected, 1.0e-12)
}
