///|
test "discretized cap floor preserves mandatory order and resets empty values" {
  let today = @time.Date::new(2026, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let arguments = @capfloor.CapFloorArguments::new()
  set_model_test_arguments(arguments, today, start_days=-182)
  let asset = @capfloor_models.DiscretizedCapFloor::new(
    arguments, today, day_counter,
  )
  let times = asset.mandatoryTimes()
  assert_eq(times, [-182.0 / 365.0, 1.0])
  arguments.start_dates[0] = today
  arguments.end_dates[0] = today
  times[0] = 10.0
  assert_eq(@lattice.DiscretizedAsset::mandatory_times(asset), [
    -182.0 / 365.0,
    1.0,
  ])
  let empty_arguments = @capfloor.CapFloorArguments::new()
  empty_arguments.type_ = Some(@capfloor.Cap)
  let empty = @capfloor_models.DiscretizedCapFloor::new(
    empty_arguments, today, day_counter,
  )
  @lattice.DiscretizedAsset::reset(empty, 3)
  assert_eq(@lattice.DiscretizedAsset::values(empty).length(), 3)
  for value in @lattice.DiscretizedAsset::values(empty).iter() {
    assert_eq(value, 0.0)
  }
  @lattice.DiscretizedAsset::reset(empty, 1)
  assert_eq(@lattice.DiscretizedAsset::values(empty).length(), 1)
}

///|
test "discretized future cap floor adjustments match bond option payoffs" {
  let today = @time.Date::new(2026, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let model = @onefactor.HullWhite::new(model_test_curve(today))
  let start = 182.0 / 365.0
  let grid = @lattice.TimeGrid::from_iter_with_steps([start, 1.0].iter(), 8)
  let tree = @models.ShortRateModel::tree(model, grid)
  let bond = @lattice.DiscretizedDiscountBond::new()
  @lattice.DiscretizedAsset::initialize(bond, tree, 1.0)
  @lattice.DiscretizedAsset::rollback(bond, start)
  let discounts = @lattice.DiscretizedAsset::values(bond)
  for type_ in [@capfloor.Cap, @capfloor.Floor, @capfloor.Collar] {
    let arguments = @capfloor.CapFloorArguments::new()
    set_model_test_arguments(arguments, today, type_~)
    let asset = @capfloor_models.DiscretizedCapFloor::new(
      arguments, today, day_counter,
    )
    arguments.nominals[0] = 1.0
    arguments.cap_rates[0] = 10.0
    arguments.floor_rates[0] = -10.0
    @lattice.DiscretizedAsset::initialize(asset, tree, 1.0)
    for value in @lattice.DiscretizedAsset::values(asset).iter() {
      assert_eq(value, 0.0)
    }
    @lattice.DiscretizedAsset::rollback(asset, start)
    let values = @lattice.DiscretizedAsset::values(asset)
    assert_eq(values.length(), discounts.length())
    for i in 0..<values.length() {
      let cap_accrual = 1.0 + 0.02 * 0.5
      let floor_accrual = 1.0 + 0.04 * 0.5
      let cap = 1000.0 *
        cap_accrual *
        1.5 *
        (1.0 / cap_accrual - discounts[i]).max(0.0)
      let floor = 1000.0 *
        floor_accrual *
        1.5 *
        (discounts[i] - 1.0 / floor_accrual).max(0.0)
      let expected = match type_ {
        Cap => cap
        Floor => floor
        Collar => cap - floor
      }
      assert_true((values[i] - expected).abs() < 1.0e-12)
    }
    @lattice.DiscretizedAsset::adjust_values(asset)
    let adjusted = @lattice.DiscretizedAsset::values(asset)
    for i in 0..<values.length() {
      assert_eq(adjusted[i], values[i])
    }
  }
}
