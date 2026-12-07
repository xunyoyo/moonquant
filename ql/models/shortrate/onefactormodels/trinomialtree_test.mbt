// Ported from QuantLib v1.44 test-suite/trinomialtree.cpp.
// Copyright (C) 2026 Richard Amaya

///|
test "trinomialtree.cpp::testSmallMandatoryGapDoesNotExplode" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today,
      0.05,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    term_structure.link_to(Some(curve))
    let model = @onefactormodels.HullWhite::new(
      term_structure,
      a=0.1,
      sigma=0.01,
    )
    let dynamics = @shortrate.OneFactorModel::dynamics(model)
    let process = @shortrate.ShortRateDynamics::process(dynamics)
    let grid = @lattice.TimeGrid::from_iter(
      [1.0, 1.0 + 1.0e-3, 2.0, 3.0].iter(),
    ) catch {
      _ => abort("grid construction failed")
    }
    let tree = @lattices.TrinomialTree::new(process, grid)
    let mut max_nodes = 0
    for index in 0..<grid.size() {
      max_nodes = max_nodes.max(tree.size(index))
    }
    let n_steps = grid.size() - 1
    let expected_bound = 2 * n_steps + 1
    assert_true(max_nodes <= expected_bound)
  })
}

///|
test "trinomialtree.cpp::testFloorThresholdBoundary" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today,
      0.05,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    term_structure.link_to(Some(curve))
    let model = @onefactormodels.HullWhite::new(
      term_structure,
      a=0.1,
      sigma=0.01,
    )
    let dynamics = @shortrate.OneFactorModel::dynamics(model)
    let process = @shortrate.ShortRateDynamics::process(dynamics)
    let run_probe = fn(gap_ratio) raise {
      let grid = @lattice.TimeGrid::from_iter(
        [1.0, 1.0 + gap_ratio, 2.0, 3.0].iter(),
      ) catch {
        _ => abort("grid construction failed")
      }
      let tree = @lattices.TrinomialTree::new(process, grid)
      let mut short_index = 0
      for index in 1..<(grid.size() - 1) {
        if grid.dt(index) < grid.dt(short_index) {
          short_index = index
        }
      }
      let short_dt = grid.dt(short_index)
      let short_variance = @processes.StochasticProcess1D::variance(
        process,
        grid.get(short_index),
        0.0,
        short_dt,
      )
      let short_natural = short_variance.sqrt() * 3.0.sqrt()
      let mut max_nodes = 0
      for index in 0..<grid.size() {
        max_nodes = max_nodes.max(tree.size(index))
      }
      (max_nodes, grid.size() - 1, tree.dx(short_index + 1), short_natural)
    }

    let below_result = run_probe(0.0099)
    let below_bound = 2 * below_result.1 + 1
    assert_true(below_result.0 <= below_bound)
    assert_true(below_result.2 > below_result.3)

    let above_result = run_probe(0.0101)
    assert_eq(above_result.2, above_result.3)
  })
}
