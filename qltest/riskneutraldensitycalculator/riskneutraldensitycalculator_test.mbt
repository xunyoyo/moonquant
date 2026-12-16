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
fn rnd_abs(actual : Double, expected : Double, tol : Double) -> Unit raise {
  @testkit.assert_golden(actual, expected, atol=tol, rtol=0.0)
}

///|
fn rnd_heston_surface(
  process : @heston.HestonProcess,
  formula : @heston_engine.ComplexLogFormula,
  integration : @integrals.FourierIntegration,
) -> &@equityfx.BlackVolTermStructure raise @base.QlError {
  let model = @equity_models.HestonModel::new(process)
  let handle : @observe.Handle[@equity_models.HestonModel] = @observe.Handle::new(model => {
      @observe.Observable::node(model)
    },
  )
  handle.link_to(Some(model))
  @equityfx_models.HestonBlackVolSurface::new(
    handle,
    cpx_log_formula=formula,
    integration~,
  )
}

///|
priv struct RndDumasSurface {
  state : @equityfx.BlackVolTermStructureBase
  spot : &@quotes.Quote
  r : &@yield.YieldTermStructure
  q : &@yield.YieldTermStructure
}

///|
impl @observe.Observable for RndDumasSurface with fn node(self) {
  self.state.volatility_base().term_structure().node
}

///|
impl @curvebase.TermStructure for RndDumasSurface with fn base(self) {
  self.state.volatility_base().term_structure()
}

///|
impl @curvebase.TermStructure for RndDumasSurface with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @volatility.VolatilityTermStructure for RndDumasSurface with fn volatility_base(
  self,
) {
  self.state.volatility_base()
}

///|
impl @volatility.VolatilityTermStructure for RndDumasSurface with fn min_strike(
  _,
) {
  0.0
}

///|
impl @volatility.VolatilityTermStructure for RndDumasSurface with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
impl @equityfx.BlackVolTermStructure for RndDumasSurface with fn black_vol_base(
  self,
) {
  self.state
}

///|
impl @equityfx.BlackVolTermStructure for RndDumasSurface with fn black_vol_impl(
  self,
  t,
  k,
) {
  @base.ql_require(t >= 0.0, "t must be >= 0")
  if t < @base.QL_EPSILON {
    return 0.25
  }
  let fwd = self.spot.value() *
    self.q.discount_time(t) /
    self.r.discount_time(t)
  let mn = @math.ln(fwd / k) / t.sqrt()
  0.25 + 0.03 * mn + 0.005 * mn * mn - 0.02 * t - 0.005 * mn * t
}

///|
test "riskneutraldensitycalculator.cpp::testLocalVolatilityRND" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2012, 12, 28)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.make_quote_handle(100.0)
    let r = rnd_curve(today, 0.015)
    let q = rnd_curve(today, 0.025)
    let grid = @lattice.TimeGrid::new(1.0, 101)
    let calc = @models.LocalVolRNDCalculator::with_time_grid(
      spot.get(),
      r.get(),
      q.get(),
      @equityfx.LocalConstantVol::new(today, 0.25, dc),
      grid,
      x_grid=201,
    )
    for t = 0.1; t < 0.99; t = t + 0.015 {
      let sd = 0.25 * t.sqrt()
      let xm = -0.5 * sd * sd +
        @math.ln(100.0 * q.get().discount_time(t) / r.get().discount_time(t))
      let pdf = @distributions.NormalDistribution::new(average=xm, sigma=sd)
      let cdf = @distributions.CumulativeNormalDistribution::new(
        average=xm,
        sigma=sd,
      )
      for x = xm - 3.0 * sd; x < xm + 3.0 * sd; x = x + 0.05 {
        let expected = pdf.evaluate(x)
        let actual = calc.pdf(x, t)
        rnd_abs(actual, expected, 0.005)
        rnd_abs((actual - expected).abs() / expected, 0.0, 0.01)
        let p = cdf.evaluate(x)
        rnd_abs(calc.cdf(x, t), p, 0.005)
        let inv = calc.invcdf(p, t)
        rnd_abs(inv, x, 0.005)
        rnd_abs((inv - x).abs() / x, 0.0, 0.01)
      }
    }
    let tl = grid[grid.size() - 5]
    let xl = calc.mesher(tl).locations()[0]
    assert_true(
      calc.pdf(xl + 0.0001, tl) > 0.0 && calc.pdf(xl - 0.0001, tl) == 0.0,
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let surface = rnd_vol_handle(RndDumasSurface::{
      state: @equityfx.BlackVolTermStructureBase::with_settlement_days(
        0,
        calendar,
        day_counter=dc,
      ),
      spot: spot.get(),
      r: r.get(),
      q: q.get(),
    })
    let process = @equity.GeneralizedBlackScholesProcess::new(
      spot, q, r, surface,
    )
    let lv = @equityfx.NoExceptLocalVolSurface::with_underlying_quote(
      surface, r, q, spot, 0.25,
    )
    let times = [0.0]
    let mut t = 0.0
    while t < 3.0 {
      let w = @math.exp(-5.0 * t)
      t += 1.0 / 400.0 * w + 1.0 / 50.0 * (1.0 - w)
      times.push(t.min(3.0))
    }
    let adaptive = @lattice.TimeGrid::from_iter(times.iter())
    let dumas = @models.LocalVolRNDCalculator::with_time_grid(
      spot.get(),
      r.get(),
      q.get(),
      lv,
      adaptive,
      x_grid=401,
      x0_density=0.1,
      eps=1.0e-8,
    )
    for
      (n, unit) in [
        (1, @time.Weeks),
        (1, @time.Months),
        (3, @time.Months),
        (6, @time.Months),
        (12, @time.Months),
        (18, @time.Months),
        (2, @time.Years),
        (3, @time.Years),
      ] {
      let maturity = today.add_period(@time.Period::new(n, unit))
      let expiry = dc.year_fraction(today, maturity)
      let engine = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
        process,
        t_grid=(expiry * 101.0).to_int().max(51),
        x_grid=201,
        damping_steps=0,
        scheme_desc=@solvers.FdmSchemeDesc::douglas(),
        local_vol=true,
        illegal_local_vol_overwrite=0.25,
      )
      let exercise = @valuation.EuropeanExercise::new(maturity)
      for k in [25.0, 50.0, 95.0, 100.0, 105.0, 150.0, 200.0, 400.0] {
        let payoff = @instruments.PlainVanillaPayoff::new(
          if k > spot.get().value() {
            Call
          } else {
            Put
          },
          k,
        )
        let option = @options.VanillaOption::new(payoff, exercise)
        option.set_pricing_engine(engine)
        let expected = @valuation.Instrument::npv(option)
        let tx = adaptive[1].max(adaptive.closest_time(expiry))
        let x = dumas.mesher(tx).locations()
        let intg : &@integrals.Integrator = @integrals.GaussLobattoIntegral::new(
          10000, 1.0e-10,
        )
        let calculated = intg.call(
            y => {
              dumas.pdf(y, expiry) *
              @valuation.Payoff::evaluate(payoff, @math.exp(y))
            },
            x[0],
            x[x.length() - 1],
          ) *
          r.get().discount_time(expiry)
        rnd_abs(calculated, expected, 0.5 * 0.005)
      }
    }
  })
}

///|
test "riskneutraldensitycalculator.cpp::testBlackScholesWithSkew" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2016, 10, 3)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let t = dc.year_fraction(
      today,
      today.add_period(@time.Period::new(3, Months)),
    )
    let r = rnd_curve(today, 0.08)
    let q = rnd_curve(today, 0.03)
    let spot = @quotes.make_quote_handle(100.0)
    let process = @heston.HestonProcess::new(
      r, q, spot, 0.06, 1.0, 0.06, 0.4, -0.75,
    )
    let surface = rnd_vol_handle(
      rnd_heston_surface(
        process,
        @heston_engine.AndersenPiterbarg,
        @integrals.FourierIntegration::discrete_trapezoid(evaluations=128),
      ),
    )
    let lv = @equityfx.NoExceptLocalVolSurface::with_underlying_quote(
      surface,
      r,
      q,
      spot,
      0.06.sqrt(),
    )
    let local = @models.LocalVolRNDCalculator::with_time_grid(
      spot.get(),
      r.get(),
      q.get(),
      lv,
      @lattice.TimeGrid::new(t, 51),
      x_grid=151,
      x0_density=0.25,
    )
    let heston = @models.HestonRNDCalculator::new(process)
    let gbsm = @models.GBSMRNDCalculator::new(
      @equity.BlackScholesMertonProcess::new(spot, q, r, surface),
    )
    for k in [85.0, 75.0, 90.0, 110.0, 125.0, 150.0] {
      let x = @math.ln(k)
      let cdf = heston.cdf(x, t)
      rnd_abs(gbsm.cdf(k, t), cdf, 1.0e-5)
      rnd_abs(local.cdf(x, t), cdf, 1.0e-3)
      let pdf = heston.pdf(x, t) / k
      rnd_abs(gbsm.pdf(k, t), pdf, 1.0e-5)
      rnd_abs(local.pdf(x, t) / k, pdf, 1.0e-4)
    }
    for p in [0.05, 0.25, 0.5, 0.75, 0.95] {
      let expected = @math.exp(heston.invcdf(p, t))
      rnd_abs(gbsm.invcdf(p, t), expected, 1.0e-3)
      rnd_abs(@math.exp(local.invcdf(p, t)), expected, 0.2)
    }
  })
}

///|
test "riskneutraldensitycalculator.cpp::testSmileSectionRNDvsHeston" {
  let today = @time.Date::new(2016, 10, 3)
  let maturity = today.add_period(@time.Period::new(1, Years))
  let r = rnd_curve(today, 0.05)
  let q = rnd_curve(today, 0.02)
  let process = @heston.HestonProcess::new(
    r,
    q,
    @quotes.make_quote_handle(100.0),
    0.04,
    1.0,
    0.04,
    0.3,
    -0.5,
  )
  let heston = @models.HestonRNDCalculator::new(process)
  let surface = rnd_heston_surface(
    process,
    @heston_engine.AngledContour,
    @integrals.FourierIntegration::gauss_laguerre(integration_order=160),
  )
  let t = @curvebase.TermStructure::time_from_reference(surface, maturity)
  let fwd = 100.0 * q.get().discount(maturity) / r.get().discount(maturity)
  let smile = @volatility.AtmSmileSection::new(
    surface.smile_section_time(t),
    atm=fwd,
  )
  let rnd = @models.SmileSectionRNDCalculator::new(smile)
  for offset in [-0.3, -0.15, 0.0, 0.15, 0.3] {
    let x = @math.ln(fwd) + offset
    rnd_abs(rnd.cdf(x, t~), heston.cdf(x, t), 5.0e-3)
    rnd_abs(rnd.pdf(x, t~), heston.pdf(x, t), 1.0e-3)
  }
}

///|
test "riskneutraldensitycalculator.cpp::testSmileSectionRNDLowVolFatWings" {
  let smile = @svi.SviSmileSection::with_exercise_time(1.0, 50.0, [
    -0.7124561725, 0.2210528950, 3.2365013812, -0.0171352352, -0.0547257886,
  ])
  let rnd = @models.SmileSectionRNDCalculator::new(
    smile,
    n_strikes=200,
    n_std=8.0,
  )
  let phi = @distributions.CumulativeNormalDistribution::new()
  let edge = rnd.invcdf(phi.evaluate(-8.0))
  rnd_abs(
    @distributions.InverseCumulativeNormal::standard_value(rnd.cdf(edge)),
    -8.0,
    1.0e-3,
  )
  rnd_abs(rnd.invcdf(phi.evaluate(-9.0)), edge, 1.0e-3)
}

///|
test "riskneutraldensitycalculator.cpp::testSmileSectionRNDMartingale" {
  let t = 1.0
  let gh = @integrals.GaussHermiteIntegration::new(64)
  let nodes = @integrals.QuadratureRule::x(gh)
  let weights = @integrals.QuadratureRule::weights(gh)
  let phi = @distributions.CumulativeNormalDistribution::new()
  for c in [0.7, 1.0, 1.5, 2.0, 2.5] {
    let smile = @svi.SviSmileSection::with_exercise_time(t, 50.0, [
      c * c * 0.1125,
      c * c * 0.10,
      0.10,
      0.525,
      0.0,
    ])
    let rnd = @models.SmileSectionRNDCalculator::new(smile)
    let mut mean = 0.0
    for i in 0..<@integrals.QuadratureRule::order(gh) {
      let x = nodes[i]
      let u = phi
        .evaluate(@base.M_SQRT2 * x)
        .max(@base.QL_EPSILON)
        .min(1.0 - @base.QL_EPSILON)
      mean += weights[i] * @math.exp(-x * x) * @math.exp(rnd.invcdf(u))
    }
    rnd_abs((mean / @base.M_PI.sqrt() - 50.0).abs() / 50.0, 0.0, 5.0e-3)
  }
}

///|
test "riskneutraldensitycalculator.cpp::testSmileSectionRNDLeftTailCdf" {
  let flat = @volatility.FlatSmileSection::with_exercise_time(
    1.0,
    0.2,
    @time.DayCounter::new(),
    atm_level=50.0,
  )
  let flat_rnd = @models.SmileSectionRNDCalculator::new(flat)
  let phi = @distributions.CumulativeNormalDistribution::new()
  for n in [2.0, 3.0, 4.0, 5.0, 6.0] {
    let x = @math.ln(50.0) - n * 0.2
    let expected = phi.evaluate(-((@math.ln(50.0) - x) / 0.2 - 0.1))
    assert_true(expected > 0.0)
    rnd_abs((flat_rnd.cdf(x, t=1.0) - expected).abs() / expected, 0.0, 1.0e-4)
  }
  let smile : &@volatility.SmileSection = @svi.SviSmileSection::with_exercise_time(
    1.0,
    50.0,
    [0.1125, 0.10, 0.10, 0.525, 0.0],
  )
  let rnd = @models.SmileSectionRNDCalculator::new(smile)
  for offset in [-2.0, -3.0, -4.0, -5.0, -6.0] {
    let x = @math.ln(50.0) + offset
    let k = @math.exp(x)
    let expected = smile.digital_option_price(
      k,
      option_type=Put,
      discount=1.0,
      gap=k.abs() * 2.0e-6,
    )
    assert_true(expected > 0.0)
    rnd_abs((rnd.cdf(x, t=1.0) - expected).abs() / expected, 0.0, 1.0e-6)
  }
}
