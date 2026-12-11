// Ported from QuantLib v1.44 test-suite/constnotionalcrosscurrencyfixedvsfloatingswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Quaternion Risk Management Ltd

///|
struct LocalCrossCurrencyDiscountingEngine {
  core : @valuation.GenericEngine[
    @swaps.CrossCurrencySwapArguments,
    @swaps.CrossCurrencySwapResults,
  ]
  domestic_currency : @currency.Currency
  domestic_curve : @observe.Handle[&@yield.YieldTermStructure]
  foreign_currency : @currency.Currency
  foreign_curve : @observe.Handle[&@yield.YieldTermStructure]
  spot_fx : Double
}

///|
impl @observe.Observable for LocalCrossCurrencyDiscountingEngine with fn node(
  self,
) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for LocalCrossCurrencyDiscountingEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for LocalCrossCurrencyDiscountingEngine with fn calculate(
  self,
) raise {
  let args = self.core.get_arguments()
  let results = self.core.get_results()
  let valuation_date = @curvebase.TermStructure::reference_date(
    self.domestic_curve.get(),
  )
  let swap_results = results.swap_results
  swap_results.instrument_results.set_values(value=0.0, valuation_date~)
  swap_results.leg_npv = Array::make(args.legs.length(), 0.0)
  swap_results.leg_bps = Array::make(args.legs.length(), 0.0)
  swap_results.start_discounts = Array::make(args.legs.length(), @base.null())
  swap_results.end_discounts = Array::make(args.legs.length(), @base.null())
  results.in_ccy_leg_npv = Array::make(args.legs.length(), 0.0)
  results.in_ccy_leg_bps = Array::make(args.legs.length(), 0.0)
  results.npv_date_discounts = Array::make(args.legs.length(), 0.0)
  let mut value = 0.0
  for i in 0..<args.legs.length() {
    let currency = args.currencies[i]
    let domestic = currency == self.domestic_currency
    @base.ql_require(
      domestic || currency == self.foreign_currency,
      "unsupported currency",
    )
    let curve = if domestic {
      self.domestic_curve.get()
    } else {
      self.foreign_curve.get()
    }
    let (npv, bps) = @core.CashFlows::npvbps(
      args.legs[i],
      curve,
      include_settlement_date_flows=Some(false),
      settlement_date=valuation_date,
      npv_date=valuation_date,
    )
    let fx = if domestic { 1.0 } else { self.spot_fx }
    let signed_npv = npv * args.payer[i] * fx
    let signed_bps = bps * args.payer[i] * fx
    results.in_ccy_leg_npv[i] = npv * args.payer[i]
    results.in_ccy_leg_bps[i] = bps * args.payer[i]
    results.npv_date_discounts[i] = @yield.YieldTermStructure::discount(
      curve, valuation_date,
    )
    swap_results.leg_npv[i] = signed_npv
    swap_results.leg_bps[i] = signed_bps
    swap_results.start_discounts[i] = @yield.YieldTermStructure::discount(
      curve,
      @core.CashFlows::startDate(args.legs[i]),
    )
    swap_results.end_discounts[i] = @yield.YieldTermStructure::discount(
      curve,
      @core.CashFlows::maturityDate(args.legs[i]),
    )
    value += signed_npv
    swap_results.instrument_results.set_values(value~, valuation_date~)
  }
}

///|
impl @swaps.CrossCurrencySwapEngine for LocalCrossCurrencyDiscountingEngine with fn core(
  self,
) {
  self.core
}

///|

///|
fn local_cross_currency_engine(
  domestic : @currency.Currency,
  domestic_curve : @observe.Handle[&@yield.YieldTermStructure],
  foreign : @currency.Currency,
  foreign_curve : @observe.Handle[&@yield.YieldTermStructure],
  spot_fx : Double,
) -> LocalCrossCurrencyDiscountingEngine {
  {
    core: @valuation.GenericEngine::new(
      @swaps.CrossCurrencySwapArguments::new(),
      @swaps.CrossCurrencySwapResults::new(),
    ),
    domestic_currency: domestic,
    domestic_curve,
    foreign_currency: foreign,
    foreign_curve,
    spot_fx,
  }
}

///|
fn cross_currency_try_discount() -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  cross_currency_test_curve([
    (2018, 9, 11, 1.0),
    (2018, 10, 15, 0.979316826759248),
    (2018, 11, 13, 0.959997676372812),
    (2018, 12, 13, 0.939987819768341),
    (2019, 1, 14, 0.917879348095857),
    (2019, 2, 13, 0.897309447005875),
    (2019, 3, 13, 0.878377243062539),
    (2019, 9, 13, 0.76374502801031),
    (2020, 9, 14, 0.595566112318217),
    (2021, 9, 13, 0.483132147134316),
    (2022, 9, 13, 0.402466076327945),
    (2023, 9, 13, 0.345531820837392),
    (2024, 9, 13, 0.298070398810781),
    (2025, 9, 13, 0.264039803303106),
    (2026, 9, 13, 0.237813130821584),
    (2027, 9, 13, 0.216456097559999),
    (2028, 9, 13, 0.200289181912326),
    (2033, 9, 13, 0.122659501286113),
  ])
}

///|
test "constnotionalcrosscurrencyfixedvsfloatingswap.cpp::testFixFloatXCCYSwapPricing" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2018, 9, 11)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
    )
    let calendar = cross_currency_test_calendar(include_turkey=true)
    let fixed_schedule = cross_currency_test_schedule(
      today,
      calendar,
      @time.Period::new(1, @time.Years),
    )
    let tenor = @time.Period::new(3, @time.Months)
    let float_schedule = cross_currency_test_schedule(today, calendar, tenor)
    let index = @ibor.USDLibor::new(
      tenor,
      forwarding=cross_currency_usd_projection(),
    ).as_ibor_index()
    let usd = @currencies.usd_currency()
    let try_currency = @currencies.try_currency()
    let spot_fx = 6.4304
    let engine = local_cross_currency_engine(
      usd,
      cross_currency_usd_discount(),
      try_currency,
      cross_currency_try_discount(),
      1.0 / spot_fx,
    )
    for at_par in [true, false] {
      let swap_result = Ok(
        @base.ql_wrap(() => {
          @swaps.ConstNotionalCrossCurrencyFixedVsFloatingSwap::new(
            @swap.Payer,
            1.0e7 * spot_fx,
            try_currency,
            fixed_schedule,
            0.249,
            @daycounters.Actual360::new().to_day_counter(),
            @time.Following,
            0,
            calendar,
            1.0e7,
            usd,
            float_schedule,
            index,
            0.0,
            @time.Following,
            0,
            calendar,
            use_indexed_coupons=Some(!at_par),
          )
        }),
      ) catch {
        error => Err(error)
      }
      let swap = match swap_result {
        Err(error) => {
          assert_eq(@base.QlError::message(error), "")
          abort("")
        }
        Ok(swap) => swap
      }
      @swaps.set_cross_currency_swap_pricing_engine(swap, engine)
      let expected_npv = if at_par { 129777.91 } else { 129767.99 }
      let expected_rec_npv = if at_par { 142064.36 } else { 142054.44 }
      let fair_rate = if at_par { 0.253937551076 } else { 0.253937173908 }
      let fair_spread = if at_par { -0.002740802104 } else { -0.002740592739 }
      let npv_result = Ok(@base.ql_wrap(() => @valuation.Instrument::npv(swap))) catch {
        error => Err(error)
      }
      match npv_result {
        Err(error) => assert_eq(@base.QlError::message(error), "")
        Ok(npv) =>
          @testkit.assert_golden(npv, expected_npv, atol=0.01, rtol=0.0)
      }
      @testkit.assert_golden(
        @swap.Swap::leg_npv(swap, 0),
        -12286.45,
        atol=0.01,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @swap.Swap::leg_bps(swap, 0),
        -2628.39,
        atol=0.01,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @swaps.CrossCurrencySwapSubclass::subclass_in_ccy_leg_npv(swap, 0),
        -12286.45 * spot_fx,
        atol=0.01 * spot_fx,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @swaps.CrossCurrencySwapSubclass::subclass_in_ccy_leg_bps(swap, 0),
        -2628.39 * spot_fx,
        atol=0.01 * spot_fx,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @swap.Swap::leg_npv(swap, 1),
        expected_rec_npv,
        atol=0.01,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @swap.Swap::leg_bps(swap, 1),
        4735.03,
        atol=0.01,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @swaps.CrossCurrencySwapSubclass::subclass_in_ccy_leg_npv(swap, 1),
        expected_rec_npv,
        atol=0.01,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @swaps.CrossCurrencySwapSubclass::subclass_in_ccy_leg_bps(swap, 1),
        4735.03,
        atol=0.01,
        rtol=0.0,
      )
      @testkit.assert_golden(swap.fairRate(), fair_rate, atol=1.0e-10, rtol=0.0)
      @testkit.assert_golden(
        swap.fairSpread(),
        fair_spread,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  })
}

///|
test "fixed-floating cross-currency floating coupons use the payment calendar and convention" {
  @testkit.with_saved_settings(() => {
    let start = @time.Date::new(2023, 1, 31)
    let end = @time.Date::new(2023, 4, 30)
    @observe.Settings::set(evaluation_date=Some(start.sub_days(7)))
    let schedule_calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let payment_calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let tenor = @time.Period::new(3, @time.Months)
    let schedule = @schedules.Schedule::new(
      start,
      end,
      tenor,
      schedule_calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Backward,
      false,
    )
    let ibor = @ibor.USDLibor::new(tenor).as_ibor_index()
    let overnight = @ibor.Sofr::new().as_overnight_index().as_ibor_index()
    let counter = @daycounters.Actual360::new().to_day_counter()
    for index in [ibor, overnight] {
      let swap_result = Ok(
        @base.ql_wrap(() => {
          @swaps.ConstNotionalCrossCurrencyFixedVsFloatingSwap::new(
            @swap.Payer,
            1.0e7,
            @currencies.try_currency(),
            schedule,
            0.249,
            counter,
            @time.Following,
            0,
            schedule_calendar,
            1.0e7,
            @currencies.usd_currency(),
            schedule,
            index,
            0.0,
            @time.Following,
            0,
            payment_calendar,
          )
        }),
      ) catch {
        error => Err(error)
      }
      let swap = match swap_result {
        Err(error) => {
          assert_eq(@base.QlError::message(error), "")
          abort("")
        }
        Ok(swap) => swap
      }
      let coupons = @swap.Swap::leg(swap, 1).filter(flow => {
        @core.CashFlow::as_coupon(flow) is Some(_)
      })
      assert_eq(coupons.length(), 1)
      assert_eq(@observe.Event::date(coupons[0]), @time.Date::new(2023, 5, 2))
    }
  })
}
