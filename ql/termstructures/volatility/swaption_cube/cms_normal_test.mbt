// Ported from QuantLib v1.44 test-suite/cms_normal.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2006 Giorgio Facchinetti
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2023 Andre Miemiec

///|
priv struct CmsNormalFixture {
  curve : @observe.Handle[&@yield.YieldTermStructure]
  ibor : @indexes.IborIndex
  swap_index : &@coupons_swaps.SwapIndex
  atm : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  sabr : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  interpolated : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  models : Array[@cms_pricers.YieldCurveModel]
}

///|
fn cms_normal_fixture() -> CmsNormalFixture raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let today = calendar.adjust(@time.Date::todays_date())
  @observe.Settings::set(evaluation_date=Some(today))
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(y => {
      @observe.Observable::node(y)
    },
  )
  curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)))
  let atm_values = @linear_algebra.Matrix::from_rows(
    [
      [0.0085, 0.0120, 0.0102, 0.0095],
      [0.0106, 0.0104, 0.0095, 0.0092],
      [0.0104, 0.0099, 0.0092, 0.0088],
      [0.0091, 0.0086, 0.0080, 0.0070],
      [0.0077, 0.0073, 0.0068, 0.0060],
      [0.0057, 0.0055, 0.0050, 0.0039],
    ][:],
  )
  let atm_option_tenors = [
    @time.Period::new(1, Months),
    @time.Period::new(6, Months),
  ]
  for years in [1, 5, 10, 30] {
    atm_option_tenors.push(@time.Period::new(years, Years))
  }
  let atm_swap_tenors = [1, 5, 10, 30].map(years => {
    @time.Period::new(years, Years)
  })
  let atm : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  atm.link_to(
    Some(
      @swaption.SwaptionVolatilityMatrix::with_settlement_days(
        calendar,
        Following,
        atm_option_tenors,
        atm_swap_tenors,
        atm_values,
        day_counter,
        volatility_type=Normal,
      ),
    ),
  )
  let option_tenors = [1, 10, 30].map(years => @time.Period::new(years, Years))
  let swap_tenors = [2, 10, 30].map(years => @time.Period::new(years, Years))
  let strikes = [-0.020, -0.005, 0.000, 0.005, 0.020]
  let spreads = [
    [-0.0016, -0.0008, 0.0000, 0.0009, 0.0038],
    [0.0009, -0.0003, 0.0000, 0.0007, 0.0035],
    [0.0025, 0.0002, 0.0000, 0.0002, 0.0024],
    [-0.0009, -0.0003, 0.0000, 0.0003, 0.0013],
    [-0.0001, -0.0001, 0.0000, 0.0001, 0.0007],
    [0.0003, 0.0000, 0.0000, 0.0001, 0.0005],
    [-0.0004, -0.0001, 0.0000, 0.0001, 0.0006],
    [-0.0001, 0.0000, 0.0000, 0.0000, 0.0002],
    [-0.0002, -0.0001, 0.0000, 0.0001, 0.0002],
  ].map(row => row.map(@quotes.make_quote_handle))
  let ibor = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
  fn index(
    name : String,
    years : Int32,
  ) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
    @coupons_swaps.SwapIndexBase::new(
      name,
      @time.Period::new(years, Years),
      @indexes.InterestRateIndex::fixing_days(ibor),
      @indexes.InterestRateIndex::currency(ibor),
      @indexes.InterestRateIndex::fixing_calendar(ibor),
      @time.Period::new(1, Years),
      ModifiedFollowing,
      @daycounters.Thirty360::new(EurobondBasis).to_day_counter(),
      ibor,
      discounting=curve,
    )
  }
  let long = index("swapIndexBase", 2)
  let short = index("shortSwapIndexBase", 1)
  let interpolated_cube = @swaption_cube.InterpolatedSwaptionVolatilityCube::new(
    atm, option_tenors, swap_tenors, strikes, spreads, long, short, false,
  )
  @curvebase.TermStructure::enable_extrapolation(interpolated_cube)
  let guesses = Array::makei(9, _ => {
    [0.01, 0.0, 0.3, 0.5].map(@quotes.make_quote_handle)
  })
  let sabr_cube = @swaption_cube.SabrSwaptionVolatilityCube::new(
    atm,
    option_tenors,
    swap_tenors,
    strikes,
    spreads,
    long,
    short,
    false,
    guesses,
    [false, true, false, false],
    false,
  )
  @curvebase.TermStructure::enable_extrapolation(sabr_cube)
  let sabr : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  sabr.link_to(Some(sabr_cube))
  let interpolated : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  interpolated.link_to(Some(interpolated_cube))
  {
    curve,
    ibor,
    swap_index: index("CMS10Y", 10),
    atm,
    sabr,
    interpolated,
    models: [Standard, ExactYield, ParallelShifts, NonParallelShifts],
  }
}

///|
fn CmsNormalFixture::pricers(
  self : CmsNormalFixture,
  model : @cms_pricers.YieldCurveModel,
) -> (&@coupons_swaps.CmsCouponPricer, &@coupons_swaps.CmsCouponPricer) raise @base.QlError {
  let zero_mean_reversion = @quotes.make_quote_handle(0.0)
  (
    @cms_pricers.NumericHaganPricer::new(self.atm, model, zero_mean_reversion),
    @cms_pricers.AnalyticHaganPricer::new(self.atm, model, zero_mean_reversion),
  )
}

///|
fn CmsNormalFixture::coupon(
  self : CmsNormalFixture,
  start_date : @time.Date,
  payment_date : @time.Date,
  cap? : Double,
  floor? : Double,
) -> @coupons_swaps.CappedFlooredCouponBase raise @base.QlError {
  let underlying = @coupons_swaps.CmsCouponBase::new(
    payment_date,
    1.0,
    start_date,
    payment_date,
    @indexes.InterestRateIndex::fixing_days(self.swap_index),
    self.swap_index,
    gearing=1.0,
    spread=0.0,
    reference_period_start=start_date,
    reference_period_end=payment_date,
    day_counter=@indexes.InterestRateIndex::day_counter(self.ibor),
  )
  @coupons_swaps.CappedFlooredCouponBase::new(underlying, cap?, floor?)
}

///|
test "cms_normal.cpp::testFairRate" {
  @observe.with_saved_settings(() => {
    let fixture = cms_normal_fixture()
    let reference_date = @curvebase.TermStructure::reference_date(
      fixture.curve.get(),
    )
    let start_date = reference_date.add_period(@time.Period::new(20, Years))
    let payment_date = start_date.add_period(@time.Period::new(1, Years))
    let coupon = fixture.coupon(start_date, payment_date)
    for model in fixture.models {
      let (numeric, analytic) = fixture.pricers(model)
      numeric.setSwaptionVolatility(fixture.atm)
      @coupons_swaps.FloatingRateCoupon::setPricer(coupon, numeric)
      let rate0 = @coupons_swaps.FloatingRateCoupon::rate(coupon)
      analytic.setSwaptionVolatility(fixture.atm)
      @coupons_swaps.FloatingRateCoupon::setPricer(coupon, analytic)
      let rate1 = @coupons_swaps.FloatingRateCoupon::rate(coupon)
      let difference = (rate1 - rate0).abs()
      let tolerance = 2.0e-4
      assert_true((10.0 * (difference - tolerance)).round() / 10.0 <= 0.0)
    }
  })
}

///|
test "cms_normal.cpp::testCmsSwap" {
  @observe.with_saved_settings(() => {
    let fixture = cms_normal_fixture()
    let swaps = []
    for years in [1, 5, 6, 10] {
      swaps.push(
        @builders.MakeCms::new(
          @time.Period::new(years, Years),
          fixture.swap_index,
          ibor_index=fixture.ibor,
        )
        .with_ibor_spread(0.0)
        .build(),
      )
    }
    for model in fixture.models {
      let (numeric, analytic) = fixture.pricers(model)
      numeric.setSwaptionVolatility(fixture.atm)
      analytic.setSwaptionVolatility(fixture.atm)
      for swap in swaps {
        let leg = @swapbase.Swap::leg(swap, 0)
        @coupons_swaps.setCouponPricer(leg, numeric)
        let price_num = @valuation.Instrument::npv(swap)
        @coupons_swaps.setCouponPricer(leg, analytic)
        let price_an = @valuation.Instrument::npv(swap)
        let difference = (price_num - price_an).abs()
        let tolerance = 2.0e-4
        assert_true((10.0 * (difference - tolerance)).round() / 10.0 <= 0.0)
      }
    }
  })
}

///|
test "cms_normal.cpp::testParity" {
  @observe.with_saved_settings(() => {
    let fixture = cms_normal_fixture()
    let curve = fixture.curve.get()
    let start_date = @curvebase.TermStructure::reference_date(curve).add_period(
      @time.Period::new(20, Years),
    )
    let payment_date = start_date.add_period(@time.Period::new(1, Years))
    let discount = curve.discount(payment_date)
    let plain = fixture.coupon(start_date, payment_date)
    let pricers = []
    for model in fixture.models {
      pricers.push(fixture.pricers(model))
    }
    for strike = -0.005; strike <= 0.035; strike = strike + 0.01 {
      let capped = fixture.coupon(start_date, payment_date, cap=strike)
      let floored = fixture.coupon(start_date, payment_date, floor=strike)
      for surface in [fixture.atm, fixture.sabr, fixture.interpolated] {
        for (numeric, analytic) in pricers {
          numeric.setSwaptionVolatility(surface)
          analytic.setSwaptionVolatility(surface)
          for pricer in [numeric, analytic] {
            @coupons_swaps.FloatingRateCoupon::setPricer(plain, pricer)
            @coupons_swaps.FloatingRateCoupon::setPricer(capped, pricer)
            @coupons_swaps.FloatingRateCoupon::setPricer(floored, pricer)
            let plain_price = @coupons_swaps.FloatingRateCoupon::price(
              plain,
              fixture.curve,
            )
            let capped_price = @coupons_swaps.FloatingRateCoupon::price(
              capped,
              fixture.curve,
            )
            let floored_price = @coupons_swaps.FloatingRateCoupon::price(
              floored,
              fixture.curve,
            )
            let accrual = @core.Coupon::accrual_period(plain)
            let difference = (capped_price +
            floored_price -
            plain_price -
            1.0 * strike * accrual * discount).abs()
            assert_true(difference <= 4.0e-5)
          }
        }
      }
    }
  })
}
