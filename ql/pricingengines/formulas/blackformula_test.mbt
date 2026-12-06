// Ported from QuantLib v1.44 test-suite/blackformula.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Gary Kennedy
// Copyright (C) 2015, 2024 Peter Caspers
// Copyright (C) 2017 Klaus Spanderen
// Copyright (C) 2020 Marcin Rybacki

///|
let option_types : ReadOnlyArray[@valuation.OptionType] = [Call, Put]

///|
test "blackformula.cpp::testBachelierImpliedVol" {
  let forward = 1.0
  let vol = 0.01
  let tte = 10.0
  let std_dev = vol * tte.sqrt()
  let discount = 0.95
  for i in [-3.0, -2.0, -1.0, -0.5, 0.0, 0.5, 1.0, 2.0, 3.0] {
    let strike = forward - i * vol * tte.sqrt()
    let price = @formulas.bachelier_black_formula(
      Call,
      strike,
      forward,
      std_dev,
      discount~,
    )
    let choi = @formulas.bachelier_black_formula_implied_vol_choi(
      Call,
      strike,
      forward,
      tte,
      price,
      discount~,
    )
    @testkit.assert_golden(choi, vol, atol=1.0e-12, rtol=0.0)
    let exact = @formulas.bachelier_black_formula_implied_vol(
      Call,
      strike,
      forward,
      tte,
      price,
      discount~,
    )
    @testkit.assert_golden(exact, vol, atol=1.0e-15, rtol=0.0)
  }
}

///|
test "blackformula.cpp::testChambersImpliedVol" {
  let displacements = [0.0000, 0.0010, 0.0050, 0.0100, 0.0200]
  let forwards = [-0.0010, 0.0000, 0.0050, 0.0100, 0.0200, 0.0500]
  let strikes = [
    -0.0100, -0.0050, -0.0010, 0.0000, 0.0010, 0.0050, 0.0100, 0.0200, 0.0500, 0.1000,
  ]
  let std_devs = [
    0.10, 0.15, 0.20, 0.30, 0.50, 0.60, 0.70, 0.80, 1.00, 1.50, 2.00,
  ]
  let discounts = [1.00, 0.95, 0.80, 1.10]
  let tol = 5.0e-4
  for option_type in option_types {
    for displacement in displacements {
      for forward in forwards {
        for strike in strikes {
          for std_dev in std_devs {
            for discount in discounts {
              if forward + displacement > 0.0 && strike + displacement > 0.0 {
                let price = @formulas.black_formula(
                  option_type,
                  strike,
                  forward,
                  std_dev,
                  discount~,
                  displacement~,
                )
                let atm = @formulas.black_formula(
                  option_type,
                  forward,
                  forward,
                  std_dev,
                  discount~,
                  displacement~,
                )
                let implied = @formulas.black_formula_implied_std_dev_chambers(
                  option_type,
                  strike,
                  forward,
                  price,
                  atm,
                  discount~,
                  displacement~,
                )
                let moneyness = (strike + displacement) /
                  (forward + displacement)
                let moneyness = if moneyness > 1.0 {
                  1.0 / moneyness
                } else {
                  moneyness
                }
                let error = (implied - std_dev) / std_dev * moneyness
                assert_true(error <= tol)
              }
            }
          }
        }
      }
    }
  }
}

///|
test "blackformula.cpp::testRadoicicStefanicaImpliedVol" {
  let tte = 1.7
  let rate = 0.1
  let discount = @math.exp(-rate * tte)
  let forward = 100.0
  let vol = 0.3
  let std_dev = vol * tte.sqrt()
  let strikes = [
    50.0, 60.0, 70.0, 80.0, 90.0, 100.0, 110.0, 125.0, 150.0, 200.0, 300.0,
  ]
  let tol = 0.02
  for strike in strikes {
    for option_type in option_types {
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
      let price = @formulas.black_formula_from_payoff(
        payoff,
        forward,
        std_dev,
        discount~,
      )
      let estimate = @formulas.black_formula_implied_std_dev_approximation_rs_from_payoff(
          payoff,
          forward,
          price,
          discount~,
        ) /
        tte.sqrt()
      @testkit.assert_golden(estimate, vol, atol=tol, rtol=0.0)
    }
  }
}

///|
test "blackformula.cpp::testRadoicicStefanicaLowerBound" {
  let forward = 1.0
  let k = 1.2
  for s = 0.17; s < 2.9; s = s + 0.01 {
    let strike = @math.exp(k) * forward
    let price = @formulas.black_formula(Call, strike, forward, s)
    let estimate = @formulas.black_formula_implied_std_dev_approximation_rs(
      Call,
      strike,
      forward,
      price,
    )
    let error = s - estimate
    assert_false(estimate.is_nan())
    @testkit.assert_golden(estimate, s, atol=0.05, rtol=0.0)
    if price > 1.0e-6 {
      assert_true(error >= 0.0)
    }
  }
}

///|
test "blackformula.cpp::testImpliedVolAdaptiveSuccessiveOverRelaxation" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2017, 7, 12)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise = today.add_period(@time.Period::new(15, Months))
    let dc = @daycounters.Actual365Fixed::new()
    let tte = dc.year_fraction(today, exercise)
    let r_ts = @yield.FlatForward::new(
      today,
      @quotes.make_quote_handle(0.10),
      day_counter=dc.to_day_counter(),
    )
    let q_ts = @yield.FlatForward::new(
      today,
      @quotes.make_quote_handle(0.06),
      day_counter=dc.to_day_counter(),
    )
    let discount = @yield.YieldTermStructure::discount(r_ts, exercise)
    let vol = 0.20
    let std_dev = vol * tte.sqrt()
    let spot = 100.0
    let forward = spot *
      @yield.YieldTermStructure::discount(q_ts, exercise) /
      discount
    let strikes = [
      50.0, 60.0, 70.0, 80.0, 90.0, 100.0, 110.0, 125.0, 150.0, 200.0,
    ]
    let displacements = [0.0, 25.0, 50.0, 100.0]
    let tol = 1.0e-8
    for strike in strikes {
      for option_type in option_types {
        let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
        for displacement in displacements {
          let price = @formulas.black_formula_from_payoff(
            payoff,
            forward,
            std_dev,
            discount~,
            displacement~,
          )
          let implied = @formulas.black_formula_implied_std_dev_li_rs_from_payoff(
            payoff,
            forward,
            price,
            discount~,
            displacement~,
            omega=1.0,
            accuracy=tol,
            max_iterations=100,
          )
          @testkit.assert_golden(implied, std_dev, atol=10.0 * tol, rtol=0.0)
        }
      }
    }
  })
}

///|
fn assert_forward_derivative(
  strikes : ArrayView[Double],
  vol : Double,
  price : (@valuation.OptionType, Double, Double, Double, Double) -> Double raise,
  derivative : (@valuation.OptionType, Double, Double, Double, Double) -> Double raise,
) -> Unit raise {
  let forward = 1.0
  let tte = 10.0
  let std_dev = vol * tte.sqrt()
  let discount = 0.95
  let bump = 0.0001
  let epsilon = 1.0e-10
  for option_type in option_types {
    for strike in strikes {
      let delta = derivative(option_type, strike, forward, std_dev, discount)
      let bumped_delta = derivative(
        option_type,
        strike,
        forward + bump,
        std_dev,
        discount,
      )
      let base_premium = price(option_type, strike, forward, std_dev, discount)
      let bumped_premium = price(
        option_type,
        strike,
        forward + bump,
        std_dev,
        discount,
      )
      let approx = (bumped_premium - base_premium) / bump
      assert_true(
        delta.max(bumped_delta) + epsilon > approx &&
        approx > delta.min(bumped_delta) - epsilon,
      )
    }
  }
}

///|
fn assert_black_forward_derivative(
  strikes : ArrayView[Double],
  vol : Double,
) -> Unit raise {
  let displacement = 0.01
  assert_forward_derivative(
    strikes,
    vol,
    fn(option_type, strike, forward, std_dev, discount) raise {
      @formulas.black_formula(
        option_type,
        strike,
        forward,
        std_dev,
        discount~,
        displacement~,
      )
    },
    fn(option_type, strike, forward, std_dev, discount) raise {
      @formulas.black_formula_forward_derivative(
        option_type,
        strike,
        forward,
        std_dev,
        discount~,
        displacement~,
      )
    },
  )
}

///|
fn assert_bachelier_forward_derivative(
  strikes : ArrayView[Double],
  vol : Double,
) -> Unit raise {
  assert_forward_derivative(
    strikes,
    vol,
    fn(option_type, strike, forward, std_dev, discount) raise {
      @formulas.bachelier_black_formula(
        option_type,
        strike,
        forward,
        std_dev,
        discount~,
      )
    },
    fn(option_type, strike, forward, std_dev, discount) raise {
      @formulas.bachelier_black_formula_forward_derivative(
        option_type,
        strike,
        forward,
        std_dev,
        discount~,
      )
    },
  )
}

///|
test "blackformula.cpp::testBlackFormulaForwardDerivative" {
  assert_black_forward_derivative([0.1, 0.5, 1.0, 2.0, 3.0], 0.1)
}

///|
test "blackformula.cpp::testBlackFormulaForwardDerivativeWithZeroStrike" {
  assert_black_forward_derivative([0.0], 0.1)
}

///|
test "blackformula.cpp::testBlackFormulaForwardDerivativeWithZeroVolatility" {
  assert_black_forward_derivative([0.1, 0.5, 1.0, 2.0, 3.0], 0.0)
}

///|
test "blackformula.cpp::testBachelierBlackFormulaForwardDerivative" {
  assert_bachelier_forward_derivative(
    [-3.0, -2.0, -1.0, -0.5, 0.0, 0.5, 1.0, 2.0, 3.0],
    0.001,
  )
}

///|
test "blackformula.cpp::testBachelierBlackFormulaForwardDerivativeWithZeroVolatility" {
  assert_bachelier_forward_derivative(
    [-3.0, -2.0, -1.0, -0.5, 0.0, 0.5, 1.0, 2.0, 3.0],
    0.0,
  )
}

///|
test "blackformula.cpp::testItmProbabilitiesWithZeroVolatility" {
  let cases : Array[(@valuation.OptionType, Double, Double)] = [
    (Call, 0.03, 0.05),
    (Call, 0.05, 0.03),
    (Put, 0.03, 0.05),
    (Put, 0.05, 0.03),
    (Call, 90.0, 100.0),
    (Put, 90.0, 100.0),
  ]
  let tiny = 1.0e-8
  for (option_type, strike, forward) in cases {
    let theta = if option_type is Call { 1.0 } else { -1.0 }
    let expected = if theta * (forward - strike) > 0.0 { 1.0 } else { 0.0 }
    let results = [
      @formulas.black_formula_cash_itm_probability(
        option_type, strike, forward, 0.0,
      ),
      @formulas.black_formula_asset_itm_probability(
        option_type, strike, forward, 0.0,
      ),
      @formulas.bachelier_black_formula_asset_itm_probability(
        option_type, strike, forward, 0.0,
      ),
    ]
    let limits = [
      @formulas.black_formula_cash_itm_probability(
        option_type, strike, forward, tiny,
      ),
      @formulas.black_formula_asset_itm_probability(
        option_type, strike, forward, tiny,
      ),
      @formulas.bachelier_black_formula_asset_itm_probability(
        option_type, strike, forward, tiny,
      ),
    ]
    for i = 0; i < 3; i = i + 1 {
      @testkit.assert_golden(limits[i], expected, atol=1.0e-12, rtol=0.0)
      @testkit.assert_golden(results[i], expected, atol=1.0e-12, rtol=0.0)
    }
  }
}

///|
test "blackformula.cpp::testBachelierImpliedVolAtIntrinsic" {
  let tte = 0.01
  let vol = 1.0e-5
  for forward in [-0.01, 0.005, 0.05, 1.0] {
    for offset in [0.01, 0.03, 0.07] {
      for option_type in option_types {
        let strike = if option_type is Call {
          forward - offset
        } else {
          forward + offset
        }
        let price = @formulas.bachelier_black_formula(
          option_type,
          strike,
          forward,
          vol * tte.sqrt(),
        )
        let implied = @formulas.bachelier_black_formula_implied_vol(
          option_type, strike, forward, tte, price,
        )
        assert_true(implied >= 0.0)
      }
    }
  }
}

///|
test "blackformula.cpp::testDeepInTheMoneyPricesNotBelowIntrinsic" {
  let cases : Array[(@valuation.OptionType, Double, Double)] = [
    (Call, 50.0, 100.0),
    (Put, 100.0, 50.0),
    (Call, 0.03, 0.05),
    (Put, 0.05, 0.03),
    (Call, 1000.0, 1234.5),
    (Put, 1234.5, 1000.0),
  ]
  for (option_type, strike, forward) in cases {
    let theta = if option_type is Call { 1.0 } else { -1.0 }
    let moneyness = theta * (forward - strike)
    for discount in [1.0, 0.97] {
      let intrinsic = discount * moneyness.max(0.0)
      let black = @formulas.black_formula(
        option_type,
        strike,
        forward,
        0.01,
        discount~,
      )
      assert_true(black >= intrinsic)
      let bachelier = @formulas.bachelier_black_formula(
        option_type,
        strike,
        forward,
        moneyness / 20.0,
        discount~,
      )
      assert_true(bachelier >= intrinsic)
    }
  }
}

///|
test "blackformula.cpp::testImpliedStdDevApproximationRSStaysFinite" {
  let forward = 1.0
  let discount = 1.0
  for ratio in [1.01, 1.1, 1.5, 2.0, 3.0, 5.0, 10.0] {
    let strike = forward / ratio
    for std_dev in [0.01, 0.05, 0.1, 0.2, 0.4, 0.8, 1.5] {
      for option_type in option_types {
        let price = @formulas.black_formula(
          option_type,
          strike,
          forward,
          std_dev,
          discount~,
        )
        let approx = @formulas.black_formula_implied_std_dev_approximation_rs(
          option_type,
          strike,
          forward,
          price,
          discount~,
        )
        assert_true(approx.is_finite())
        assert_true(approx >= 0.0)
      }
    }
  }
}

///|
test "blackformula.cpp::testImpliedStdDevLiRSAtIntrinsic" {
  let forward = 1.0
  let discount = 1.0
  for ratio in [1.5, 2.0, 5.0, 10.0] {
    let strike = forward / ratio
    for std_dev in [1.0e-7, 1.0e-4, 0.01] {
      let price = @formulas.black_formula(
        Call,
        strike,
        forward,
        std_dev,
        discount~,
      )
      let expected = @formulas.black_formula_implied_std_dev(
        Call,
        strike,
        forward,
        price,
        discount~,
      )
      if expected != 0.0 {
        continue
      }
      let calculated = @formulas.black_formula_implied_std_dev_li_rs(
        Call,
        strike,
        forward,
        price,
        discount~,
      )
      assert_eq(calculated, expected)
    }
  }
}
