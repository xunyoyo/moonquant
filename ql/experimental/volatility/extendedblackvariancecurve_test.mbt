// Ported from QuantLib v1.44 ql/experimental/volatility/extendedblackvariancecurve.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/extendedblackvariancecurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Frank Hövermann

///|
test "extended curve refreshes installed interpolation after quote changes" {
  let today = @time.Date::new(2026, 1, 15)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let quote = @quotes.SimpleQuote::new(Some(0.20))
  let curve = @volatility.ExtendedBlackVarianceCurve::new(
    today,
    [today.add_days(365), today.add_days(730)],
    [@quotes.quote_handle(quote), @quotes.make_quote_handle(0.25)],
    dc,
  )
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(curve))
  let revision = observer.verify()
  curve.set_interpolation(
    @interpolations.InterpolationFactory::with_update_flag((
      times,
      variances,
      update,
    ) => @interpolations.CubicNaturalSpline::new(times, variances, update~)),
  )
  assert_true(observer.verify() > revision)
  let black : &@equityfx.BlackVolTermStructure = curve
  quote.set_value(0.40)
  let invalid = Ok(black.black_variance_time(1.0, 100.0)) catch {
    error => Err(error)
  }
  assert_true(invalid is Err(@base.QlError::Requirement(_)))
  quote.set_value(0.30)
  @testkit.assert_golden(
    black.black_variance_time(1.0, 100.0),
    0.09,
    atol=1.0e-12,
    rtol=0.0,
  )
  @testkit.assert_golden(
    black.black_variance_time(3.0, 100.0, extrapolate=true),
    0.1875,
    atol=1.0e-12,
    rtol=0.0,
  )
}
