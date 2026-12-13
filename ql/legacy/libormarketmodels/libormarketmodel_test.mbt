// Ported from QuantLib v1.44 test-suite/libormarketmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
fn lfm_market_index(
  end_date~ : @time.Date = @time.Date::new(2018, 9, 4),
  rates~ : Array[Double] = [0.039, 0.041],
) -> (@indexes.IborIndex, @observe.Handle[&@yield_curve.YieldTermStructure]) raise @base.QlError {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let forwarding : @observe.Handle[&@yield_curve.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let index = @ibor.Euribor6M::new(forwarding~).as_ibor_index()
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let today = calendar.adjust(@time.Date::new(2005, 9, 4))
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = calendar.advance(
    today,
    @indexes.InterestRateIndex::fixing_days(index),
    @time.Days,
  )
  forwarding.link_to(
    Some(
      @yield_curve.InterpolatedZeroCurve::new(
        [settlement, end_date],
        rates,
        day_counter,
      ),
    ),
  )
  (index, forwarding)
}

///|
fn lfm_market_caplet_volatility(
  today : @time.Date,
) -> @optionlet.CapletVarianceCurve raise @base.QlError {
  let (index, _) = lfm_market_index()
  let process = @libormarketmodels.LiborForwardModelProcess::new(10, index)
  let vols = [14.40, 17.15, 16.81, 16.64, 16.17, 15.78, 15.40, 15.21, 14.86]
  @optionlet.CapletVarianceCurve::new(
    today,
    process.fixingDates()[1:10].to_owned(),
    vols.map(vol => vol / 100.0),
    @daycounters.Actual360::new().to_day_counter(),
  )
}

///|
test "libormarketmodel.cpp::testSimpleCovarianceModels" {
  @observe.with_saved_settings(() => {
    let size = 10
    let tolerance = 1.0e-14
    let state = @linear_algebra.QlArray::new(0)
    let corr_model : &@libormarketmodels.LmCorrelationModel = @libormarketmodels.LmExponentialCorrelationModel::new(
      size, 0.1,
    )
    let root = corr_model.pseudo_sqrt(0.0, state)
    let recon = corr_model
      .correlation(0.0, state)
      .sub_checked(root.mul_checked(@linear_algebra.transpose(root)))
    for i in 0..<size {
      for j in 0..<size {
        @testkit.assert_golden(recon[(i, j)], 0.0, atol=tolerance, rtol=0.0)
      }
    }
    let fixing_times = Array::makei(size, i => 0.5 * i.to_double())
    let a = 0.2
    let b = 0.1
    let c = 2.1
    let d = 0.3
    let vol_model : &@libormarketmodels.LmVolatilityModel = @libormarketmodels.LmLinearExponentialVolatilityModel::new(
      fixing_times, a, b, c, d,
    )
    let proxy : &@libormarketmodels.LfmCovarianceParameterization = @libormarketmodels.LfmCovarianceProxy::new(
      vol_model, corr_model,
    )
    let (index, _) = lfm_market_index()
    let process = @libormarketmodels.LiborForwardModelProcess::new(size, index)
    ignore(
      @libormarketmodels.LiborForwardModel::new(process, vol_model, corr_model),
    )
    for t = 0.0; t < 4.6; t = t + 0.31 {
      let diffusion = proxy.diffusion(t, state)
      let recon = proxy
        .covariance(t, state)
        .sub_checked(
          diffusion.mul_checked(@linear_algebra.transpose(diffusion)),
        )
      for i in 0..<size {
        for j in 0..<size {
          @testkit.assert_golden(recon[(i, j)], 0.0, atol=tolerance, rtol=0.0)
        }
      }
      let volatility = vol_model.volatility(t, state)
      for k in 0..<size {
        let expected = if k.to_double() > 2.0 * t {
          let time_to_fixing = fixing_times[k] - t
          (a * time_to_fixing + d) * @core_math.exp(-b * time_to_fixing) + c
        } else {
          0.0
        }
        @testkit.assert_golden(
          volatility[k],
          expected,
          atol=tolerance,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "libormarketmodel.cpp::testCapletPricing" {
  @observe.with_saved_settings(() => {
    let size = 10
    let tolerance = if @coupons_swaps.usingAtParCoupons() {
      1.0e-12
    } else {
      1.0e-5
    }
    let (index, curve) = lfm_market_index()
    let process = @libormarketmodels.LiborForwardModelProcess::new(size, index)
    let today = @observe.Settings::current().evaluation_date().unwrap()
    let cap_vol_curve = lfm_market_caplet_volatility(today)
    let covariance = @libormarketmodels.LfmHullWhiteParameterization::new(
      process, cap_vol_curve,
    )
    let variances = @libormarketmodels.LfmCovarianceParameterization::covariance(
      covariance,
      0.0,
      @linear_algebra.QlArray::new(0),
    ).diagonal()
    let vol_model = @libormarketmodels.LmFixedVolatilityModel::new(
      variances.sqrt(),
      process.fixingTimes(),
    )
    let corr_model = @libormarketmodels.LmExponentialCorrelationModel::new(
      size, 0.3,
    )
    let model = @libormarketmodels.LiborForwardModel::new(
      process, vol_model, corr_model,
    )
    let engine = @capfloor_models.AnalyticCapFloorEngine::new(
      model,
      term_structure=curve,
    )
    let cap = @capfloor.Cap::new(process.cashFlows(), Array::make(size, 0.04))
    cap.set_pricing_engine(engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(cap),
      0.015853935178,
      atol=tolerance,
      rtol=0.0,
    )
  })
}

///|
// Use the base helper's implied-volatility calibration error with the two
// pricing callbacks needed by this fixture (K0049).
priv struct LfmCalibrationFixture {
  base : @models.BlackCalibrationHelperBase
  model_price : () -> Double raise
  black_price : (Double) -> Double raise
}

///|
impl @observe.Observable for LfmCalibrationFixture with fn node(self) {
  self.base.lazy_base().node()
}

///|
impl @observe.LazyObjectBehavior for LfmCalibrationFixture with fn base(self) {
  self.base.lazy_base()
}

///|
impl @observe.LazyObjectBehavior for LfmCalibrationFixture with fn perform_calculations(
  self,
) raise {
  let volatility = self.base.volatility_handle().get().value()
  self.base.set_market_value((self.black_price)(volatility))
}

///|
impl @models.CalibrationHelper for LfmCalibrationFixture with fn calibration_error(
  self,
) raise {
  @models.BlackCalibrationHelper::calibration_error(self)
}

///|
impl @models.BlackCalibrationHelper for LfmCalibrationFixture with fn black_helper_base(
  self,
) {
  self.base
}

///|
impl @models.BlackCalibrationHelper for LfmCalibrationFixture with fn model_value(
  self,
) raise {
  (self.model_price)()
}

///|
impl @models.BlackCalibrationHelper for LfmCalibrationFixture with fn black_price(
  self,
  volatility,
) raise {
  (self.black_price)(volatility)
}

///|
impl @models.BlackCalibrationHelper for LfmCalibrationFixture with fn add_times_to(
  _self,
  _times,
) raise {
  // These fixtures use analytic engines and require no lattice time grid.
}

///|
fn lfm_calibration_fixture(
  market_volatility : Double,
  model_price : () -> Double raise,
  black_price : (Double) -> Double raise,
) -> LfmCalibrationFixture raise @base.QlError {
  let base = @models.BlackCalibrationHelperBase::new(
    @quotes.make_quote_handle(market_volatility),
    calibration_error_type=@models.ImpliedVolError,
  )
  { base, model_price, black_price, }
}

///|
fn lfm_calibration_cap(
  maturity : @time.Period,
  volatility : Double,
  index : @indexes.IborIndex,
  curve : @observe.Handle[&@yield_curve.YieldTermStructure],
  model_engine : @capfloor_models.AnalyticCapFloorEngine,
) -> LfmCalibrationFixture raise {
  let start = @curvebase.TermStructure::reference_date(curve.get())
  let end = start.add_period(maturity)
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let tenor = @indexes.InterestRateIndex::tenor(index)
  let convention = index.business_day_convention()
  let day_counter = @indexes.InterestRateIndex::day_counter(index)
  let float_schedule = @schedules.Schedule::new(
    start,
    end,
    tenor,
    calendar,
    convention,
    convention,
    @time.Forward,
    false,
  )
  let floating_leg = @coupons_swaps.IborLeg::new(float_schedule, index)
    .with_notional(1.0)
    .with_payment_adjustment(convention)
    .with_fixing_days(0)
    .build()
  let fixed_schedule = @schedules.Schedule::new(
    start,
    end,
    @time.Period::from_frequency(@time.Annual),
    calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Forward,
    false,
  )
  // QuantLib v1.44 CapHelper::performCalculations (caphelper.cpp:94, 135–140)
  // uses 4% as the temporary swap coupon and sets the cap strike to its fair rate.
  let dummy_fixed_rate = 0.04
  let fixed_leg = @core.FixedRateLeg::new(fixed_schedule)
    .with_notional(1.0)
    .with_coupon_rate(dummy_fixed_rate, day_counter)
    .with_payment_adjustment(convention)
    .build()
  let swap = @swapbase.SwapBase::new(floating_leg, fixed_leg)
  @swapbase.set_swap_pricing_engine(
    swap,
    @swapbase.DiscountingSwapEngine::new(
      discount_curve=curve,
      include_settlement_date_flows=false,
    ),
  )
  let fair_rate = dummy_fixed_rate -
    @valuation.Instrument::npv(swap) /
    (@swapbase.Swap::leg_bps(swap, 1) / 1.0e-4)
  let cap = @capfloor.Cap::new(floating_leg, [fair_rate])
  cap.set_pricing_engine(model_engine)
  let black_cap = @capfloor.Cap::new(floating_leg, [fair_rate])
  let quote = @quotes.SimpleQuote::new(Some(volatility))
  black_cap.set_pricing_engine(
    @capfloor.BlackCapFloorEngine::with_quote(
      curve,
      @quotes.quote_handle(quote),
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    ),
  )
  lfm_calibration_fixture(volatility, () => @valuation.Instrument::npv(cap), sigma => {
    quote.set_value(sigma)
    @valuation.Instrument::npv(black_cap)
  })
}

///|
fn lfm_calibration_swaption(
  maturity : @time.Period,
  length : @time.Period,
  volatility : Double,
  index : @indexes.IborIndex,
  curve : @observe.Handle[&@yield_curve.YieldTermStructure],
  model_engine : @libormarketmodels.LfmSwaptionEngine,
) -> LfmCalibrationFixture raise {
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let convention = index.business_day_convention()
  let tenor = @indexes.InterestRateIndex::tenor(index)
  let term_structure = curve.get()
  let settlement = @curvebase.TermStructure::reference_date(term_structure)
  let exercise_date = calendar.advance_period(settlement, maturity, convention~)
  let start = index.value_date(calendar.adjust(exercise_date))
  let end = calendar.advance_period(start, length, convention~)
  let schedule = @schedules.Schedule::new(
    start,
    end,
    tenor,
    calendar,
    convention,
    convention,
    @time.Forward,
    false,
  )
  let day_counter = @curvebase.TermStructure::day_counter(term_structure)
  let index_day_counter = @indexes.InterestRateIndex::day_counter(index)
  let temporary = @coupons_swaps.VanillaSwap::new(
    @swapbase.Receiver,
    1.0,
    schedule,
    0.0,
    day_counter,
    schedule,
    index,
    0.0,
    index_day_counter,
  )
  @swapbase.set_swap_pricing_engine(
    temporary,
    @swapbase.DiscountingSwapEngine::new(
      discount_curve=curve,
      include_settlement_date_flows=false,
    ),
  )
  let forward = @swapbase.FixedVsFloatingSwap::fair_rate(temporary)
  let annuity = @swapbase.FixedVsFloatingSwap::fixed_leg_bps(temporary).abs() /
    1.0e-4
  let swap = @coupons_swaps.VanillaSwap::new(
    @swapbase.Receiver,
    1.0,
    schedule,
    forward,
    day_counter,
    schedule,
    index,
    0.0,
    index_day_counter,
  )
  let exercise = @valuation.EuropeanExercise::new(exercise_date)
  let swaption = @rates_options.Swaption::new(swap, exercise)
  swaption.set_pricing_engine(model_engine)
  // The market leg is a physical, zero-spread ATM receiver swaption.
  let today = @observe.Settings::current().evaluation_date().unwrap()
  let expiry = @daycounters.Actual365Fixed::new()
    .to_day_counter()
    .year_fraction(today, exercise_date)
  lfm_calibration_fixture(
    volatility,
    () => @valuation.Instrument::npv(swaption),
    sigma => {
      @formulas.black_formula(
        @valuation.Put,
        forward,
        forward,
        sigma * expiry.sqrt(),
        discount=annuity,
      )
    },
  )
}

///|
test "libormarketmodel.cpp::testCalibration" {
  @observe.with_saved_settings(() => {
    let size = 14
    let tolerance = 8.0e-3
    let cap_vols = [
      0.145708, 0.158465, 0.166248, 0.168672, 0.169007, 0.167956, 0.166261, 0.164239,
      0.162082, 0.159923, 0.157781, 0.155745, 0.153776, 0.151950, 0.150189, 0.148582,
      0.147034, 0.145598, 0.144248,
    ]
    let swaption_vols = [
      0.170595, 0.166844, 0.158306, 0.147444, 0.136930, 0.126833, 0.118135, 0.175963,
      0.166359, 0.155203, 0.143712, 0.132769, 0.122947, 0.114310, 0.174455, 0.162265,
      0.150539, 0.138734, 0.128215, 0.118470, 0.110540, 0.169780, 0.156860, 0.144821,
      0.133537, 0.123167, 0.114363, 0.106500, 0.164521, 0.151223, 0.139670, 0.128632,
      0.119123, 0.110330, 0.103114, 0.158956, 0.146036, 0.134555, 0.124393, 0.115038,
      0.106996, 0.100064,
    ]
    let (index, curve) = lfm_market_index()
    let process = @libormarketmodels.LiborForwardModelProcess::new(size, index)
    let vol_model = @libormarketmodels.LmExtLinearExponentialVolModel::new(
      process.fixingTimes(),
      0.5,
      0.6,
      0.1,
      0.1,
    )
    let corr_model = @libormarketmodels.LmLinearExponentialCorrelationModel::new(
      size, 0.5, 0.8,
    )
    let model = @libormarketmodels.LiborForwardModel::new(
      process, vol_model, corr_model,
    )
    let tenor = @indexes.InterestRateIndex::tenor(index)
    let helpers : Array[&@models.CalibrationHelper] = []
    let mut swaption_vol_index = 0
    for i in 2..<size {
      let maturity = tenor.multiply(i)
      let cap_engine = @capfloor_models.AnalyticCapFloorEngine::new(
        model,
        term_structure=curve,
      )
      helpers.push(
        lfm_calibration_cap(maturity, cap_vols[i - 2], index, curve, cap_engine),
      )
      if i <= size / 2 {
        for j in 1..<=(size / 2) {
          let length = tenor.multiply(j)
          let swaption_vol = swaption_vols[swaption_vol_index]
          swaption_vol_index += 1
          let swaption_engine = @libormarketmodels.LfmSwaptionEngine::new(
            model, curve,
          )
          helpers.push(
            lfm_calibration_swaption(
              maturity, length, swaption_vol, index, curve, swaption_engine,
            ),
          )
        }
      }
    }
    let optimizer = @optimization.LevenbergMarquardt::new(
      epsfcn=1.0e-6,
      xtol=1.0e-6,
      gtol=1.0e-6,
    )
    let end_criteria = @optimization.EndCriteria::new(
      2000, 100, 1.0e-6, 1.0e-6, 1.0e-6,
    )
    @models.CalibratedModel::calibrate(
      model,
      helpers[:],
      optimizer,
      end_criteria,
    )
    let mut squared_error = 0.0
    for helper in helpers {
      let error = @models.CalibrationHelper::calibration_error(helper)
      squared_error += error * error
    }
    @testkit.assert_golden(squared_error.sqrt(), 0.0, atol=tolerance, rtol=0.0)
  })
}

///|
test "libormarketmodel.cpp::testSwaptionPricing" {
  @observe.with_saved_settings(() => {
    let size = 10
    let steps = 8 * size
    let tolerance = if @coupons_swaps.usingAtParCoupons() {
      1.0e-12
    } else {
      1.0e-6
    }
    let (index, curve) = lfm_market_index(
      end_date=@time.Date::new(2011, 9, 4),
      rates=[0.04, 0.08],
    )
    let process = @libormarketmodels.LiborForwardModelProcess::new(size, index)
    let corr_model = @libormarketmodels.LmExponentialCorrelationModel::new(
      size, 0.5,
    )
    let fixing_times = process.fixingTimes()
    let vol_model = @libormarketmodels.LmLinearExponentialVolatilityModel::new(
      fixing_times, 0.291, 1.483, 0.116, 0.00001,
    )
    process.setCovarParam(
      Some(@libormarketmodels.LfmCovarianceProxy::new(vol_model, corr_model)),
    )
    let grid = @lattice.TimeGrid::from_iter_with_steps(
      fixing_times.iter(),
      steps,
    )
    let locations = fixing_times.map(t => grid.index(t))
    let sequence = @randomnumbers.pseudo_random().make_sequence_generator(
      process.factors_checked() * (grid.size() - 1),
      seed=42UL,
    )
    let generator = @montecarlo.MultiPathGenerator::new(
      process,
      grid,
      sequence,
      brownian_bridge=false,
    )
    let model = @libormarketmodels.LiborForwardModel::new(
      process, vol_model, corr_model,
    )
    let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
    let day_counter = @curvebase.TermStructure::day_counter(curve.get())
    let index_day_counter = @indexes.InterestRateIndex::day_counter(index)
    let convention = index.business_day_convention()
    let settlement = @curvebase.TermStructure::reference_date(curve.get())
    let tenor = @indexes.InterestRateIndex::tenor(index)
    let accrual_starts = process.accrualStartTimes()
    let accrual_ends = process.accrualEndTimes()
    let fixing_dates = process.fixingDates()
    for i in 1..<size {
      for j in 1..<=(size - i) {
        let start = settlement.add_period(
          @time.Period::new(6 * i, @time.Months),
        )
        let maturity = start.add_period(@time.Period::new(6 * j, @time.Months))
        let schedule = @schedules.Schedule::new(
          start,
          maturity,
          tenor,
          calendar,
          convention,
          convention,
          @time.Forward,
          false,
        )
        let forward_swap = @coupons_swaps.VanillaSwap::new(
          @swapbase.Receiver,
          1.0,
          schedule,
          0.0404,
          day_counter,
          schedule,
          index,
          0.0,
          index_day_counter,
        )
        @swapbase.set_swap_pricing_engine(
          forward_swap,
          @swapbase.DiscountingSwapEngine::new(discount_curve=curve),
        )
        let swap_rate = @swapbase.FixedVsFloatingSwap::fair_rate(forward_swap)
        @testkit.assert_golden(
          model.s_0(i - 1, i + j - 1),
          swap_rate,
          atol=tolerance,
          rtol=0.0,
        )
        let atm_swap = @coupons_swaps.VanillaSwap::new(
          @swapbase.Receiver,
          1.0,
          schedule,
          swap_rate,
          day_counter,
          schedule,
          index,
          0.0,
          index_day_counter,
        )
        @swapbase.set_swap_pricing_engine(
          atm_swap,
          @swapbase.DiscountingSwapEngine::new(discount_curve=curve),
        )
        if i == j && i <= size / 2 {
          let engine = @libormarketmodels.LfmSwaptionEngine::new(model, curve)
          let exercise = @valuation.EuropeanExercise::new(fixing_dates[i])
          let swaption = @rates_options.Swaption::new(atm_swap, exercise)
          swaption.set_pricing_engine(engine)
          let stat = @statistics.GeneralStatistics::new()
          for n in 0..<5000 {
            let path = if n % 2 == 0 {
              generator.next().value
            } else {
              generator.antithetic().value
            }
            let rates = Array::makei(size, k => path[k][locations[i]])
            let discounts = process.discountBond(rates)
            let mut npv = 0.0
            for m in i..<(i + j) {
              npv += (swap_rate - rates[m]) *
                (accrual_ends[m] - accrual_starts[m]) *
                discounts[m]
            }
            stat.add(npv.max(0.0))
          }
          let expected = @valuation.Instrument::npv(swaption)
          @testkit.assert_golden(
            stat.mean(),
            expected,
            atol=stat.error_estimate() * 2.35,
            rtol=0.0,
          )
        }
      }
    }
  })
}
