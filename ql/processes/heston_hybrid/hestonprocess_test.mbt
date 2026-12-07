///|
fn test_heston_process(
  discretization : @heston_hybrid.Discretization,
) -> @heston_hybrid.HestonProcess raise {
  let today = @time.Date::new(2026, 1, 1)
  let risk_free = @yield.FlatForward::new(
    today,
    @quotes.make_quote_handle(0.05),
  )
  let dividend = @yield.FlatForward::new(today, @quotes.make_quote_handle(0.02))
  let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve,
    ) {
      @observe.Observable::node(curve)
    },
  )
  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve,
    ) {
      @observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free))
  dividend_handle.link_to(Some(dividend))
  @heston_hybrid.HestonProcess::new(
    risk_free_handle,
    dividend_handle,
    @quotes.make_quote_handle(100.0),
    0.04,
    2.0,
    0.04,
    0.3,
    -0.7,
    discretization~,
  )
}

///|
test "Heston discretization dimensions and base evolution" {
  let state = @linear_algebra.QlArray::from_iter([100.0, 0.04].iter())
  let shocks = @linear_algebra.QlArray::from_iter([0.1, -0.2, 0.3].iter())
  let schemes = [
    @heston_hybrid.PartialTruncation,
    @heston_hybrid.FullTruncation,
    @heston_hybrid.Reflection,
    @heston_hybrid.NonCentralChiSquareVariance,
    @heston_hybrid.QuadraticExponential,
    @heston_hybrid.QuadraticExponentialMartingale,
  ]
  for scheme in schemes {
    let process = test_heston_process(scheme)
    assert_eq(process.size(), 2)
    assert_eq(process.factors(), 2)
    let result = @processes.StochasticProcess::evolve(
      process, 0.0, state, 0.25, shocks,
    )
    assert_eq(result.length(), 2)
    assert_true(result.at(0).is_finite())
    assert_true(result.at(1).is_finite())
  }
}

///|
test "Heston exact schemes expose three factors" {
  let schemes = [
    @heston_hybrid.BroadieKayaExactSchemeLobatto,
    @heston_hybrid.BroadieKayaExactSchemeLaguerre,
    @heston_hybrid.BroadieKayaExactSchemeTrapezoidal,
  ]
  for scheme in schemes {
    let process = test_heston_process(scheme)
    assert_eq(process.factors(), 3)
    let state = @linear_algebra.QlArray::from_iter([100.0, 0.04].iter())
    let shocks = @linear_algebra.QlArray::from_iter([0.1, -0.2, 0.3].iter())
    let result = @processes.StochasticProcess::evolve(
      process, 0.0, state, 0.1, shocks,
    )
    assert_true(result.at(0).is_finite())
    assert_true(result.at(1).is_finite())
  }
}

///|
test "Heston reflection evolution returns the state dimension" {
  let process = test_heston_process(@heston_hybrid.Reflection)
  let state = @linear_algebra.QlArray::from_iter([100.0, -0.04].iter())
  let shocks = @linear_algebra.QlArray::from_iter([0.1, -0.2].iter())
  let result = @processes.StochasticProcess::evolve(
    process, 0.0, state, 0.25, shocks,
  )
  assert_eq(result.length(), process.size())
}

///|
test "Heston PDF remains finite when its moment estimate is negative" {
  let process = test_heston_process(@heston_hybrid.QuadraticExponential)
  let density = process.pdf(@math.ln(100.0), 0.04, 0.5)
  assert_true((density - 52.03525140502254).abs() < 1.0e-6)
  assert_true(density.is_finite())
  assert_true(density >= 0.0)
}

///|
