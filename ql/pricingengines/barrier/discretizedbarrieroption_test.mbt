// Ported from QuantLib v1.44 ql/pricingengines/barrier/discretizedbarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Thema Consulting SA

///|
test "discretized barrier and Derman-Kani adjust neighboring lattice nodes" {
  let today = @test_time.Date::new(2025, 8, 8)
  let expiry = today.add_days(180)
  let dc = @test_daycounters.Actual360::new().to_day_counter()
  let rate = @test_quotes.SimpleQuote::new(Some(0.0))
  let curve = haug_yield_curve(today, rate, dc)
  let vol = haug_vol_curve(today, @test_quotes.SimpleQuote::new(Some(0.2)), dc)
  let process = @test_equity.GeneralizedBlackScholesProcess::new(
    @test_quotes.make_quote_handle(100.0),
    curve,
    curve,
    vol,
  )
  let process_1d : &@test_processes.StochasticProcess1D = process
  let tree = @test_lattices.CoxRossRubinstein::new(process_1d, 0.5, 2, 80.0)
  let lattice = @test_lattices.BlackScholesLattice::new(tree, 0.0, 0.5, 2)
  let grid = @test_lattice.Lattice::grid(lattice, 0.25)
  let low = grid[0]
  let high = grid[1]
  let barrier = (low + high) / 2.0
  let option = @test_options.BarrierOption::new(
    @test_instruments.DownOut,
    barrier,
    2.0,
    @test_instruments.PlainVanillaPayoff::new(@test_valuation.Call, 80.0),
    @test_valuation.EuropeanExercise::new(expiry),
  )
  let arguments = @test_options.BarrierOptionArguments::new()
  option.setup_arguments(arguments)
  let process_view = process_1d.stochastic_process_1d_as_process()
  let ordinary = @barrier.DiscretizedBarrierOption::new(arguments, process_view)
  let enhanced = @barrier.DiscretizedDermanKaniBarrierOption::new(
    arguments, process_view,
  )
  let replacement = @test_options.BarrierOption::new(
    @test_instruments.UpIn,
    120.0,
    1.0,
    @test_instruments.PlainVanillaPayoff::new(@test_valuation.Put, 100.0),
    @test_valuation.EuropeanExercise::new(expiry),
  )
  replacement.setup_arguments(arguments)
  assert_eq(ordinary.arguments().barrier, Some(barrier))
  let snapshot = ordinary.arguments()
  replacement.setup_arguments(snapshot)
  assert_eq(ordinary.arguments().barrier, Some(barrier))
  assert_eq(ordinary.mandatory_times(), [0.5])
  assert_eq(enhanced.mandatory_times(), [0.5])
  @test_lattice.DiscretizedAsset::initialize(ordinary, lattice, 0.5)
  @test_lattice.DiscretizedAsset::initialize(enhanced, lattice, 0.5)
  @test_lattice.DiscretizedAsset::rollback(ordinary, 0.25)
  @test_lattice.DiscretizedAsset::rollback(enhanced, 0.25)
  let ordinary_values = @test_lattice.DiscretizedAsset::values(ordinary)
  let enhanced_values = @test_lattice.DiscretizedAsset::values(enhanced)
  assert_eq(ordinary_values[0], 2.0)
  assert_true(ordinary_values[1] > 2.0)
  assert_eq(enhanced_values[0], 2.0)
  @testkit.assert_golden(
    enhanced_values[1],
    ((barrier - low) * 2.0 + (high - barrier) * ordinary_values[1]) /
    (high - low),
    atol=1.0e-12,
    rtol=0.0,
  )
}
