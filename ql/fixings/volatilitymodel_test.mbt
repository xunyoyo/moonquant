// Ported from QuantLib v1.44 ql/volatilitymodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang

///|
struct FirstDateCompositor {}

///|
impl @fixings.VolatilityCompositor for FirstDateCompositor with fn calculate(
  _,
  volatility_series,
) {
  let _ = volatility_series.first_date()
  volatility_series
}

///|
impl @fixings.VolatilityCompositor for FirstDateCompositor with fn calibrate(
  _,
  volatility_series,
) {
  let _ = volatility_series.first_date()
  ()
}

///|
test "volatility estimator returns an independent time series" {
  let date = @time.Date::new(2024, 1, 2)
  let quotes = @fixings.TimeSeries::from_dates([date], [0.2])
  let estimator = @fixings.LocalVolatilityEstimator::new(fn(
    series : @fixings.TimeSeries[Double],
  ) {
    series
  })

  let calculated = estimator.calculate(quotes)
  calculated.set(date, 0.3)

  assert_eq(quotes.get(date), 0.2)
  assert_eq(calculated.get(date), 0.3)
}

///|
test "volatility callbacks propagate empty series errors" {
  let estimator = @fixings.LocalVolatilityEstimator::new(fn(
    series : @fixings.TimeSeries[Double],
  ) raise {
    let _ = series.first_date()
    series
  })
  let empty_quotes : @fixings.TimeSeries[Double] = @fixings.TimeSeries::new()
  let estimate = Ok(estimator.calculate(empty_quotes)) catch {
    error => Err(error)
  }

  let compositor = FirstDateCompositor::{ }
  let empty_volatilities : @fixings.TimeSeries[Double] = @fixings.TimeSeries::new()
  let calculated = Ok(
    @fixings.VolatilityCompositor::calculate(compositor, empty_volatilities),
  ) catch {
    error => Err(error)
  }
  let calibrated = Ok(
    @fixings.VolatilityCompositor::calibrate(compositor, empty_volatilities),
  ) catch {
    error => Err(error)
  }

  assert_true(estimate is Err(@base.QlError::Requirement(_)))
  assert_true(calculated is Err(@base.QlError::Requirement(_)))
  assert_true(calibrated is Err(@base.QlError::Requirement(_)))
}
