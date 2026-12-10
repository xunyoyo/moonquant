///|
fn double_barrier_test_process(
  today : @time.Date,
  spot : Double,
  dividend : Double,
  rate : Double,
) -> @equity.GeneralizedBlackScholesProcess raise {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, dividend, dc,
  )
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, rate, dc,
  )
  let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(),
    0.2,
    dc,
  )
  let dividends = @observe.Handle::new(curve => @observe.Observable::node(curve))
  dividends.link_to(Some(dividend_curve))
  let risk_free = @observe.Handle::new(curve => @observe.Observable::node(curve))
  risk_free.link_to(Some(risk_free_curve))
  let vol = @observe.Handle::new(curve => @observe.Observable::node(curve))
  vol.link_to(Some(volatility))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(spot),
    dividends,
    risk_free,
    vol,
  )
}

///|
test "double barrier lattice adjusts a node next to the lower barrier" {
  let today = @time.Date::new(2026, 1, 1)
  let exercise = @valuation.EuropeanExercise::new(today.add_days(365))
  let process = double_barrier_test_process(today, 100.0, 0.0, 0.0)
  let process_1d : &@processes.StochasticProcess1D = process
  let tree = @lattices.CoxRossRubinstein::new(process_1d, 1.0, 2, 80.0)
  let lattice = @lattices.BlackScholesLattice::new(tree, 0.0, 1.0, 2)
  let nodes = @lattice.Lattice::grid(lattice, 0.5)
  let low = (nodes[0] + nodes[1]) / 2.0
  let option = @options.DoubleBarrierOption::new(
    @instruments.KnockOut,
    low,
    200.0,
    2.0,
    @instruments.PlainVanillaPayoff::new(@valuation.Call, 80.0),
    exercise,
  )
  let arguments = @options.DoubleBarrierOptionArguments::new()
  option.setup_arguments(arguments)
  let process_view = process_1d.stochastic_process_1d_as_process()
  let standard = @barrieroption.DiscretizedDoubleBarrierOption::new(
    arguments, process_view,
  )
  let enhanced = @barrieroption.DiscretizedDermanKaniDoubleBarrierOption::new(
    arguments, process_view,
  )
  arguments.barrier_lo = Some(10.0)
  let snapshot = standard.arguments()
  snapshot.barrier_lo = Some(11.0)
  assert_eq(standard.arguments().barrier_lo, Some(low))
  assert_eq(standard.mandatory_times(), [1.0])
  @lattice.DiscretizedAsset::initialize(standard, lattice, 1.0)
  @lattice.DiscretizedAsset::initialize(enhanced, lattice, 1.0)
  @lattice.DiscretizedAsset::rollback(standard, 0.5)
  @lattice.DiscretizedAsset::rollback(enhanced, 0.5)
  let values = @lattice.DiscretizedAsset::values(standard)
  let adjusted = @lattice.DiscretizedAsset::values(enhanced)
  assert_eq(values[0], 2.0)
  assert_true(values[1] > 2.0)
  assert_eq(adjusted[0], 2.0)
  @testkit.assert_golden(
    adjusted[1],
    0.5 * (2.0 + values[1]),
    atol=1.0e-12,
    rtol=0.0,
  )
}
