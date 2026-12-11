// Ported from QuantLib v1.44 test-suite/svivolatility.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2022 Skandinaviska Enskilda Banken AB (publ)

///|
test "svivolatility.cpp::testSviSmileSection" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let forward = 123.45
    let a = -0.0666
    let b = 0.229
    let sigma = 0.337
    let rho = 0.439
    let m = 0.193
    let parameters = [a, b, sigma, rho, m]
    let strike = forward * @core_math.exp(m)
    let by_time : &@vol_base.SmileSection = @volatility.SviSmileSection::with_exercise_time(
      11.0 / 365.0,
      forward,
      parameters,
    )
    assert_eq(by_time.atm_level(), forward)
    @testkit.assert_close_percent(
      by_time.variance(strike),
      a + b * sigma,
      1.0e-10,
    )
    let by_date : &@vol_base.SmileSection = @volatility.SviSmileSection::with_exercise_date(
      today.add_days(11),
      forward,
      parameters,
    )
    assert_eq(by_date.atm_level(), forward)
    @testkit.assert_close_percent(
      by_date.variance(strike),
      a + b * sigma,
      1.0e-10,
    )
  })
}
