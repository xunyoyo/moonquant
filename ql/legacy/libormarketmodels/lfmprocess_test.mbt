// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmprocess.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
test "LIBOR process reproduces forwarding discounts and freezes reset rates" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2020, 1, 15)
    @observe.Settings::set(evaluation_date=Some(reference))
    let day_counter = @daycounters.SimpleDayCounter::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let curve = @yield_curve.FlatForward::with_rate(
      reference, 0.03, day_counter,
    )
    let link : @observe.Handle[&@yield_curve.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    link.link_to(Some(curve))
    let currency : @currency.Currency = Default::default()
    let index = @indexes.IborIndex::new(
      "LFM test",
      @time.Period::new(6, Months),
      0,
      currency,
      calendar,
      Unadjusted,
      false,
      day_counter,
      forwarding=link,
    )
    let process = @libormarketmodels.LiborForwardModelProcess::new(3, index)
    let model : &@processes.StochasticProcess = process
    assert_eq(model.size(), 3)
    assert_eq(process.fixingTimes(), [0.0, 0.5, 1.0])
    assert_eq(process.accrualStartTimes(), [0.0, 0.5, 1.0])
    assert_eq(process.accrualEndTimes(), [0.5, 1.0, 1.5])
    assert_eq(process.nextIndexReset(-0.1), 0)
    assert_eq(process.nextIndexReset(0.0), 1)
    assert_eq(process.nextIndexReset(1.0), 3)
    let x = model.initial_values()
    let discounts = process.discountBond(x.iter().collect())
    let leg = process.cashFlows(amount=2.0)
    for i in 0..<3 {
      assert_true(
        (discounts[i] - curve.discount(@observe.Event::date(leg[i]))).abs() <
        1.0e-14,
      )
      assert_true((@core.CashFlow::amount(leg[i]) - x[i]).abs() < 1.0e-14)
    }
    let volatility = @libormarketmodels.LmLinearExponentialVolatilityModel::new(
      process.fixingTimes(),
      0.5,
      0.6,
      0.1,
      0.1,
    )
    let correlation = @libormarketmodels.LmExponentialCorrelationModel::new(
      3, 0.2,
    )
    process.setCovarParam(
      Some(@libormarketmodels.LfmCovarianceProxy::new(volatility, correlation)),
    )
    assert_eq(model.factors(), 3)
    let dw = @linear_algebra.QlArray::new(3, fill=0.25)
    let evolved = model.evolve(0.0, x, 0.25, dw)
    assert_eq(evolved[0], x[0])
    assert_true(evolved[1] != x[1])
    assert_true(model.evolve(1.0, x, 0.25, dw) == x)
    process.setCovarParam(None)
    assert_true(process.covarParam() is None)
    let missing = Ok(process.factors_checked()) catch { error => Err(error) }
    assert_true(missing is Err(@base.Failure(_)))
  })
}
