// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/hestonrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
test "HestonRNDCalculator CDF and inverse CDF round trip" {
  let today = @time.Date::new(2016, 6, 22)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.1, day_counter)),
  )
  dividend.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
  )
  let process = @heston.HestonProcess::new(
    risk_free,
    dividend,
    @quotes.make_quote_handle(100.0),
    0.01,
    2.0,
    0.09,
    0.4,
    -0.75,
  )
  let calculator = @models.HestonRNDCalculator::new(process)
  let t = 1.0
  let x = @math.ln(100.0)
  let probability = calculator.cdf(x, t)
  assert_true(probability > 0.0 && probability < 1.0)
  @testkit.assert_golden(
    calculator.invcdf(probability, t),
    x,
    atol=1.0e-4,
    rtol=0.0,
  )
  assert_true(calculator.pdf(x, t) > 0.0)
}
