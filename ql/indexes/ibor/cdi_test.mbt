// Ported from QuantLib v1.44 ql/indexes/ibor/cdi.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Sotirios Papathanasopoulos

///|
test "cdi::forecast_fixing_annualizes_discount_factor_ratio" {
  let reference_date = @time.Date::new(2024, 7, 1)
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let index = Cdi::new(forwarding=handle)
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.08, day_counter,
  )
  handle.link_to(Some(curve))

  let fixing_date = reference_date
  let start_date = @indexes.InterestRateIndex::value_date(index, fixing_date)
  let end_date = @indexes.InterestRateIndex::maturity_date(index, start_date)
  let year_fraction = @indexes.InterestRateIndex::day_counter(index).year_fraction(
    start_date, end_date,
  )
  let discount_start = @yield.YieldTermStructure::discount(curve, start_date)
  let discount_end = @yield.YieldTermStructure::discount(curve, end_date)
  let expected = @math.pow(discount_start / discount_end, 1.0 / year_fraction) -
    1.0

  @testkit.assert_golden(
    index.forecast_fixing(fixing_date),
    expected,
    atol=1.0e-12,
    rtol=0.0,
  )
}
