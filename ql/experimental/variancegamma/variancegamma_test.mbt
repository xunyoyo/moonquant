// Ported from QuantLib v1.44 test-suite/variancegamma.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill
// Copyright (C) 2018 Roy Zywina

///|
fn variance_gamma_test_curve_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
test "variancegamma.cpp::testVarianceGamma" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2017, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let process_data = [
      (6000.0, 0.00, 0.05, 0.20, 0.05, -0.50),
      (6000.0, 0.02, 0.05, 0.15, 0.01, -0.50),
    ]
    let strikes = [
      5550.0, 5600.0, 5650.0, 5700.0, 5750.0, 5800.0, 5850.0, 5900.0, 5950.0, 6000.0,
      6050.0, 6100.0, 6150.0, 6200.0, 6250.0, 6300.0, 6350.0, 6400.0, 6450.0, 6500.0,
      6550.0, 5550.0,
    ]
    let expected = [
      [
        955.1637, 922.7529, 890.9872, 859.8739, 829.4197, 799.6303, 770.5104, 742.0640,
        714.2943, 687.2032, 660.7921, 635.0613, 610.0103, 585.6379, 561.9416, 538.9186,
        516.5649, 494.8760, 473.8464, 453.4700, 433.7400, 234.4870,
      ],
      [
        732.8705, 698.5542, 665.1404, 632.6498, 601.1002, 570.5068, 540.8824, 512.2367,
        484.5766, 457.9064, 432.2273, 407.5381, 383.8346, 361.1102, 339.3559, 318.5599,
        298.7087, 279.7864, 261.7751, 244.6552, 228.4057, 130.9974,
      ],
    ]
    for i in 0..<process_data.length() {
      let (spot, dividend, interest, sigma, nu, theta) = process_data[i]
      let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
        today, dividend, day_counter,
      )
      let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
        today, interest, day_counter,
      )
      let process = @variancegamma.VarianceGammaProcess::new(
        @quotes.make_quote_handle(spot),
        variance_gamma_test_curve_handle(dividend_curve),
        variance_gamma_test_curve_handle(risk_free_curve),
        sigma,
        nu,
        theta,
      )
      let analytic = @variancegamma.VarianceGammaEngine::new(process)
      let fft = @variancegamma.FFTVarianceGammaEngine::new(process)
      let options : Array[@options.VanillaOption] = []
      let expiry = today.add_days(360)
      for j in 0..<strikes.length() {
        let payoff = @instruments.PlainVanillaPayoff::new(
          if j == strikes.length() - 1 {
            @valuation.Put
          } else {
            @valuation.Call
          },
          strikes[j],
        )
        options.push(
          @options.VanillaOption::new(
            payoff,
            @valuation.EuropeanExercise::new(expiry),
          ),
        )
      }
      for j in 0..<options.length() {
        options[j].set_pricing_engine(analytic)
        @testkit.assert_golden(
          @valuation.Instrument::npv(options[j]),
          expected[i][j],
          atol=0.01,
          rtol=0.0,
        )
      }
      let option_instruments : Array[&@valuation.Instrument] = []
      for option in options {
        let instrument : &@valuation.Instrument = option
        option_instruments.push(instrument)
      }
      @variancegamma.FFTEngine::precalculate(fft, option_instruments)
      for j in 0..<options.length() {
        options[j].set_pricing_engine(fft)
        @testkit.assert_golden(
          @valuation.Instrument::npv(options[j]),
          expected[i][j],
          atol=0.01,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "variancegamma.cpp::testSingularityAtZero" {
  @observe.with_saved_settings(fn() raise {
    let valuation = @time.Date::new(2017, 1, 1)
    let maturity = @time.Date::new(2017, 1, 10)
    @observe.Settings::set(evaluation_date=Some(valuation))
    let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 98.0)
    let option = @options.VanillaOption::new(payoff, exercise)
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      valuation, 0.0, day_counter,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      valuation, 0.05, day_counter,
    )
    let process = @variancegamma.VarianceGammaProcess::new(
      @quotes.make_quote_handle(100.0),
      variance_gamma_test_curve_handle(dividend_curve),
      variance_gamma_test_curve_handle(risk_free_curve),
      0.12,
      0.2,
      -0.14,
    )
    option.set_pricing_engine(@variancegamma.VarianceGammaEngine::new(process))
    // The source case intentionally has no assertion. Its regression condition
    // is that integration around zero terminates.
    ignore(@valuation.Instrument::npv(option))
  })
}
