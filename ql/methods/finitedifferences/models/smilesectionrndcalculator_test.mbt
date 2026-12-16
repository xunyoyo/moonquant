// Ported from QuantLib v1.44 test-suite/riskneutraldensitycalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015, 2016 Klaus Spanderen
// Copyright (C) 2026 Yassine Idyiahia

///|
fn rnd_curve(
  today : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let h : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(c => {
    @observe.Observable::node(c)
  })
  h.link_to(
    Some(
      @yield.FlatForward::with_rate(
        today,
        rate,
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
  )
  h
}

///|
fn rnd_vol_handle(
  v : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise {
  let h : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(c => {
      @observe.Observable::node(c)
    },
  )
  h.link_to(Some(v))
  h
}

///|
fn rnd_bsm(
  today : @time.Date,
  spot : @observe.Handle[&@quotes.Quote],
  r : @observe.Handle[&@yield.YieldTermStructure],
  q : @observe.Handle[&@yield.YieldTermStructure],
  v : Double,
) -> @models.BSMRNDCalculator raise {
  let vol = @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    v,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  @models.BSMRNDCalculator::new(
    @equity.BlackScholesMertonProcess::new(spot, q, r, rnd_vol_handle(vol)),
  )
}

///|
fn rnd_abs(actual : Double, expected : Double, tol : Double) -> Unit raise {
  @testkit.assert_golden(actual, expected, atol=tol, rtol=0.0)
}

///|
test "riskneutraldensitycalculator.cpp::testSmileSectionRNDvsBSM" {
  let today = @time.Date::new(2016, 10, 3)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let maturity = today.add_period(@time.Period::new(1, Years))
  let r = rnd_curve(today, 0.05)
  let q = rnd_curve(today, 0.02)
  let bsm = rnd_bsm(today, @quotes.make_quote_handle(100.0), r, q, 0.2)
  let fwd = 100.0 * q.get().discount(maturity) / r.get().discount(maturity)
  let smile : &@volatility.SmileSection = @volatility.FlatSmileSection::with_exercise_date(
    maturity,
    0.20,
    dc,
    reference_date=today,
    atm_level=fwd,
  )
  let rnd : &@densities.RiskNeutralDensityCalculator = @models.SmileSectionRNDCalculator::new(
    smile,
  )
  let t = smile.exercise_time()
  for offset in [-0.3, -0.15, 0.0, 0.15, 0.3] {
    let x = @math.ln(fwd) + offset
    rnd_abs(rnd.cdf(x, t), bsm.cdf(x, t), 1.0e-3)
    rnd_abs(rnd.pdf(x, t), bsm.pdf(x, t), 1.0e-3)
  }
  for p in [0.05, 0.25, 0.5, 0.75, 0.95] {
    rnd_abs(rnd.invcdf(p, t), bsm.invcdf(p, t), 1.0e-3)
  }
}

///|
test "riskneutraldensitycalculator.cpp::testSmileSectionRNDQuantileRange" {
  let smile = @volatility.FlatSmileSection::with_exercise_time(
    1.0,
    0.20,
    @time.DayCounter::new(),
    atm_level=100.0,
  )
  let rnd = @models.SmileSectionRNDCalculator::new(
    smile,
    n_strikes=200,
    n_std=1.0,
  )
  let phi = @distributions.CumulativeNormalDistribution::new()
  for sign in [-1.0, 1.0] {
    rnd_abs(
      rnd.invcdf(phi.evaluate(sign * 2.0)),
      @math.ln(100.0) - 0.5 * 0.2 * 0.2 + sign * 0.2,
      1.0e-6,
    )
  }
}

///|
test "riskneutraldensitycalculator.cpp::testSmileSectionRNDMissingAtmLevel" {
  let today = @time.Date::new(2016, 10, 3)
  let maturity = today.add_period(@time.Period::new(1, Years))
  let smile : &@volatility.SmileSection = @volatility.FlatSmileSection::with_exercise_date(
    maturity,
    0.2,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    reference_date=today,
  )
  let rnd = @models.SmileSectionRNDCalculator::new(smile)
  let t = smile.exercise_time()
  let result : Result[Double, @base.QlError] = Ok(rnd.invcdf(0.5, t~)) catch {
    e => Err(e)
  }
  guard result is Err(@base.QlError::Requirement(message)) else {
    fail("expected missing ATM level error")
  }
  assert_true(message.contains("AtmSmileSection"))
}
