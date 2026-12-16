// Ported from QuantLib v1.44 test-suite/squarerootclvmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
fn clv_handles(
  today : @time.Date,
  spot_value : Double,
  r : Double,
  q : Double,
  day_counter : @time.DayCounter,
) -> (
  @observe.Handle[&@quotes.Quote],
  @observe.Handle[&@yield.YieldTermStructure],
  @observe.Handle[&@yield.YieldTermStructure],
) raise @base.QlError {
  let spot = @quotes.make_quote_handle(spot_value)
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(Some(@yield.FlatForward::with_rate(today, r, day_counter)))
  dividend.link_to(Some(@yield.FlatForward::with_rate(today, q, day_counter)))
  (spot, risk_free, dividend)
}

///|
fn clv_process(
  spot : @observe.Handle[&@quotes.Quote],
  risk_free : @observe.Handle[&@yield.YieldTermStructure],
  dividend : @observe.Handle[&@yield.YieldTermStructure],
  vol : &@equityfx.BlackVolTermStructure,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
      @observe.Observable::node(surface)
    },
  )
  volatility.link_to(Some(vol))
  @equity.GeneralizedBlackScholesProcess::new(
    spot, dividend, risk_free, volatility,
  )
}

///|
test "squarerootclvmodel.cpp::testSquareRootCLVVanillaPricing" {
  let today = @time.Date::new(2016, 10, 5)
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let maturity_date = today.add_period(@time.Period::new(3, @time.Months))
    let maturity = dc.year_fraction(today, maturity_date)
    let (spot, r_ts, q_ts) = clv_handles(today, 100.0, 0.08, 0.03, dc)
    let vol : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.3,
      dc,
    )
    let process = clv_process(spot, r_ts, q_ts, vol)
    let kernel = @process_core.SquareRootProcess::new(0.06, 1.0, 0.2, x0=0.09)
    let model = @models.SquareRootCLVModel::new(
      process,
      kernel,
      [maturity_date],
      14,
      p_max=1.0 - 1.0e-14,
      p_min=1.0e-14,
    )
    let mapping = model.g()
    let df = 4.0 * 0.06 / (0.2 * 0.2)
    let decay = @math.exp(-maturity)
    let ncp = 4.0 * decay / (0.2 * 0.2 * (1.0 - decay)) * 0.09
    let r_curve = r_ts.get()
    let q_curve = q_ts.get()
    let discount = @yield.YieldTermStructure::discount_time(r_curve, maturity)
    let forward = 100.0 *
      @yield.YieldTermStructure::discount_time(q_curve, maturity) /
      discount
    let x = model.collocationPointsX(maturity_date)
    let integrator = @integrals.GaussLobattoIntegral::new(1000, 1.0e-6)
    for strike in [50.0, 75.0, 100.0, 125.0, 150.0, 200.0] {
      let option_type = if strike > forward {
        @valuation.Call
      } else {
        @valuation.Put
      }
      let variance = @equityfx.BlackVolTermStructure::black_variance_time(
        vol, maturity, strike,
      )
      let expected = @formulas.black_formula(
        option_type,
        strike,
        forward,
        variance.sqrt(),
        discount~,
      )
      let calculated = @integrals.Integrator::integrate(
          integrator,
          xi => {
            let asset = mapping(maturity, xi)
            let payoff = if option_type == @valuation.Call {
              if asset > strike {
                asset - strike
              } else {
                0.0
              }
            } else if strike > asset {
              strike - asset
            } else {
              0.0
            }
            payoff * @distributions.noncentral_chi_square_pdf(df, ncp, xi)
          },
          x[0],
          x[x.length() - 1],
        ) *
        discount
      @testkit.assert_golden(calculated, expected, atol=5.0e-3, rtol=0.0)
    }
  })
}

///|
test "squarerootclvmodel.cpp::testSquareRootCLVMappingFunction" {
  let today = @time.Date::new(2016, 10, 16)
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let (spot, r_ts, q_ts) = clv_handles(today, 100.0, 0.05, 0.02, dc)
    let sabr : &@equityfx.BlackVolTermStructure = @volatility.SABRVolTermStructure::new(
      0.2, 0.95, 0.8, -0.9, 100.0, 0.05, today, dc,
    )
    let process = clv_process(spot, r_ts, q_ts, sabr)
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let calibration_dates = [
      today.add_period(@time.Period::new(3, @time.Months)),
    ]
    while calibration_dates[calibration_dates.length() - 1] < expiry {
      calibration_dates.push(
        calibration_dates[calibration_dates.length() - 1].add_period(
          @time.Period::new(1, @time.Weeks),
        ),
      )
    }
    let kernel = @process_core.SquareRootProcess::new(0.09, 1.0, 0.2, x0=0.09)
    let model = @models.SquareRootCLVModel::new(
      process,
      kernel,
      calibration_dates,
      14,
      p_max=1.0 - 1.0e-10,
      p_min=1.0e-10,
    )
    let mapping = model.g()
    let integrator = @integrals.GaussLobattoIntegral::new(1000, 1.0e-3)
    for offset in [92, 182, 183, 184, 185, 186, 365] {
      let maturity_date = today.add_days(offset)
      let t = dc.year_fraction(today, maturity_date)
      let decay = @math.exp(-t)
      let df = 4.0 * 0.09 / (0.2 * 0.2)
      let ncp = 4.0 * decay / (0.2 * 0.2 * (1.0 - decay)) * 0.09
      let discount = @yield.YieldTermStructure::discount_time(r_ts.get(), t)
      let forward = 100.0 *
        @yield.YieldTermStructure::discount_time(q_ts.get(), t) /
        discount
      let x = model.collocationPointsX(maturity_date)
      for strike in [80.0, 100.0, 120.0] {
        let option_type = if strike > forward {
          @valuation.Call
        } else {
          @valuation.Put
        }
        let variance = @equityfx.BlackVolTermStructure::black_variance(
          sabr, maturity_date, strike,
        )
        let expected = @formulas.black_formula(
          option_type,
          strike,
          forward,
          variance.sqrt(),
          discount~,
        )
        let calculated = @integrals.Integrator::integrate(
            integrator,
            xi => {
              let asset = mapping(t, xi)
              let payoff = if option_type == @valuation.Call {
                if asset > strike {
                  asset - strike
                } else {
                  0.0
                }
              } else if strike > asset {
                strike - asset
              } else {
                0.0
              }
              payoff * @distributions.noncentral_chi_square_pdf(df, ncp, xi)
            },
            x[0],
            x[x.length() - 1],
          ) *
          discount
        if expected.abs() > 0.01 {
          assert_true(((calculated - expected) / calculated).abs() <= 0.075)
        }
      }
    }
  })
}
