// Ported from QuantLib v1.44 test-suite/volatilitymodels.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang

///|
test "volatilitymodels.cpp::testConstruction" {
  let ts = @fixings.TimeSeries::new()
  ts.set(@time.Date::new(2005, 3, 25), 1.2)
  ts.set(@time.Date::new(2005, 3, 29), 2.3)
  ts.set(@time.Date::new(2005, 3, 15), 0.3)

  let simple_local_estimator = @volatility.SimpleLocalEstimator::new(
    1.0 / 360.0,
  )
  let locale = simple_local_estimator.calculate(ts)

  let constant_estimator = @volatility.ConstantEstimator::new(1)
  let sv = constant_estimator.calculate(locale)
  let _ = sv.iter()
}
