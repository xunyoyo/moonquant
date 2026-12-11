// Ported from QuantLib v1.44 ql/pricingengines/lookback/mclookbackengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao

///|
test "lookback path pricers use the QuantLib monitoring indices" {
  let grid = @lattice.TimeGrid::new(1.0, 4)
  let path = @montecarlo.Path::new(grid)
  for index, value in [150.0, 80.0, 130.0, 100.0, 110.0] {
    path[index] = value
  }
  let call = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
  let put = @instruments.PlainVanillaPayoff::new(@valuation.Put, 120.0)
  let discount = 0.5
  assert_eq(fixed_lookback_pricer(call, None, discount).call(path), 15.0)
  assert_eq(fixed_lookback_pricer(put, None, discount).call(path), 20.0)
  assert_eq(fixed_lookback_pricer(call, Some(0.5), discount).call(path), 5.0)
  assert_eq(fixed_lookback_pricer(put, Some(0.375), discount).call(path), 10.0)
  assert_eq(
    floating_lookback_pricer(@valuation.Call, None, discount).call(path),
    15.0,
  )
  assert_eq(
    floating_lookback_pricer(@valuation.Put, None, discount).call(path),
    10.0,
  )
  assert_eq(
    floating_lookback_pricer(@valuation.Call, Some(0.0), discount).call(path),
    15.0,
  )
  assert_eq(
    floating_lookback_pricer(@valuation.Put, Some(0.5), discount).call(path),
    10.0,
  )
}

///|
test "unusable lookback paths raise a requirement error" {
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0)
  let empty = @montecarlo.Path::new(@lattice.TimeGrid::default())
  let full = fixed_lookback_pricer(payoff, None, 1.0)
  assert_true(
    (Ok(full.call(empty)) catch { error => Err(error) })
    is Err(@base.QlError::Requirement("the path cannot be empty")),
  )
  let grid = @lattice.TimeGrid::new(1.0, 1)
  let path = @montecarlo.Path::new(grid)
  let partial = fixed_lookback_pricer(payoff, Some(1.0), 1.0)
  assert_true(
    (Ok(partial.call(path)) catch { error => Err(error) })
    is Err(
      @base.QlError::Requirement(
        "Monte Carlo lookback path pricer: observation range starts at path.end()",
      ),
    ),
  )
}
