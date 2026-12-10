// Ported from QuantLib v1.44 test-suite/zerocouponswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Marcin Rybacki

///|
struct ZeroCouponSwapTestData {
  today : @time.Date
  settlement : @time.Date
  calendar : @time.Calendar
  settlement_days : Int32
  payment_delay : Int32
  day_count : @time.DayCounter
  business_convention : @time.BusinessDayConvention
  base_nominal : Double
  final_payment : Double
  index : @indexes.IborIndex
  engine : @swap.DiscountingSwapEngine
}

///|
fn zero_coupon_swap_test_data() -> ZeroCouponSwapTestData raise @base.QlError {
  let settlement_days = 2
  let payment_delay = 1
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let day_count = @daycounters.Actual365Fixed::new().to_day_counter()
  let business_convention = @time.ModifiedFollowing
  let base_nominal = 1.0e6
  let final_payment = 1.2e6
  let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  let index = @ibor.Euribor6M::new(forwarding~).as_ibor_index()
  let today = calendar.adjust(@time.Date::new(2021, 3, 15))
  @observe.Settings::set(evaluation_date=Some(today))
  @curvebase.Index::add_fixing(index, @time.Date::new(2021, 2, 10), 0.0085)
  let settlement = calendar.advance(today, settlement_days, @time.Days)
  forwarding.link_to(
    Some(@yield.FlatForward::with_rate(settlement, 0.007, day_count)),
  )
  let engine = @swap.DiscountingSwapEngine::new(discount_curve=forwarding)
  {
    today,
    settlement,
    calendar,
    settlement_days,
    payment_delay,
    day_count,
    business_convention,
    base_nominal,
    final_payment,
    index,
    engine,
  }
}

///|
fn make_zero_coupon_swap(
  data : ZeroCouponSwapTestData,
  type_ : @swap.SwapType,
  start : @time.Date,
  end : @time.Date,
  base_nominal : Double,
  final_payment : Double,
) -> ZeroCouponSwap raise @base.QlError {
  let swap = ZeroCouponSwap::new(
    type_,
    base_nominal,
    start,
    end,
    final_payment,
    data.index,
    data.calendar,
    payment_convention=data.business_convention,
    payment_lag=data.payment_delay,
  )
  @swap.set_swap_pricing_engine(swap, data.engine)
  swap
}

///|
fn make_zero_coupon_swap_at_rate(
  data : ZeroCouponSwapTestData,
  start : @time.Date,
  end : @time.Date,
  rate : Double,
) -> ZeroCouponSwap raise @base.QlError {
  let swap = ZeroCouponSwap::with_fixed_rate(
    @swap.Receiver,
    data.base_nominal,
    start,
    end,
    rate,
    data.day_count,
    data.index,
    data.calendar,
    payment_convention=data.business_convention,
    payment_lag=data.payment_delay,
  )
  @swap.set_swap_pricing_engine(swap, data.engine)
  swap
}

///|
fn make_expected_multiple_resets_coupon(
  data : ZeroCouponSwapTestData,
  start : @time.Date,
  end : @time.Date,
) -> @coupons_swaps.MultipleResetsCouponBase raise @base.QlError {
  let schedule = @schedules.Schedule::new(
    start,
    end,
    @indexes.InterestRateIndex::tenor(data.index),
    @indexes.InterestRateIndex::fixing_calendar(data.index),
    @indexes.IborIndex::business_day_convention(data.index),
    @indexes.IborIndex::business_day_convention(data.index),
    @time.Backward,
    @indexes.IborIndex::end_of_month(data.index),
  )
  let payment_date = data.calendar.advance(
    end,
    data.payment_delay,
    @time.Days,
    convention=data.business_convention,
  )
  let coupon = @coupons_swaps.MultipleResetsCouponBase::new(
    payment_date,
    data.base_nominal,
    schedule,
    data.settlement_days,
    data.index,
    day_counter=@indexes.InterestRateIndex::day_counter(data.index),
  )
  @coupons_swaps.FloatingRateCoupon::setPricer(
    coupon,
    @coupons_swaps.CompoundingMultipleResetsPricer::new(),
  )
  coupon
}

///|
fn check_zero_coupon_swap_replication(
  start : @time.Date,
  end : @time.Date,
  type_ : @swap.SwapType,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => {
    @observe.with_saved_settings(() => {
      @curvebase.IndexManager::instance().clear_histories()
      let data = zero_coupon_swap_test_data()
      let swap = make_zero_coupon_swap(
        data,
        type_,
        start,
        end,
        data.base_nominal,
        data.final_payment,
      )
      let actual_npv = @valuation.Instrument::npv(swap)
      let actual_fixed_npv = swap.fixedLegNPV()
      let actual_floating_npv = swap.floatingLegNPV()
      let payment_date = data.calendar.advance(
        end,
        data.payment_delay,
        @time.Days,
        convention=data.business_convention,
      )
      let discount = if payment_date < data.settlement {
        0.0
      } else {
        @yield.YieldTermStructure::discount(
          data.engine.discount_curve().get(),
          payment_date,
        )
      }
      let expected_fixed_npv = -type_.to_int().to_double() *
        discount *
        data.final_payment
      let coupon = make_expected_multiple_resets_coupon(data, start, end)
      let expected_floating_npv = if payment_date < data.settlement {
        0.0
      } else {
        type_.to_int().to_double() * discount * @core.CashFlow::amount(coupon)
      }
      let expected_npv = expected_fixed_npv + expected_floating_npv
      @testkit.assert_golden(actual_npv, expected_npv, atol=1.0e-8, rtol=0.0)
      @testkit.assert_golden(
        actual_fixed_npv,
        expected_fixed_npv,
        atol=1.0e-8,
        rtol=0.0,
      )
      @testkit.assert_golden(
        actual_floating_npv,
        expected_floating_npv,
        atol=1.0e-8,
        rtol=0.0,
      )
    })
  })
}

///|
fn check_zero_coupon_fair_payment(
  start : @time.Date,
  end : @time.Date,
  type_ : @swap.SwapType,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => {
    @observe.with_saved_settings(() => {
      @curvebase.IndexManager::instance().clear_histories()
      let data = zero_coupon_swap_test_data()
      let swap = make_zero_coupon_swap(
        data,
        type_,
        start,
        end,
        data.base_nominal,
        data.final_payment,
      )
      let fair_payment = swap.fairFixedPayment()
      let par_swap = make_zero_coupon_swap(
        data,
        type_,
        start,
        end,
        data.base_nominal,
        fair_payment,
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(par_swap),
        0.0,
        atol=1.0e-8,
        rtol=0.0,
      )
    })
  })
}

///|
fn check_zero_coupon_fair_rate(
  start : @time.Date,
  end : @time.Date,
  type_ : @swap.SwapType,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => {
    @observe.with_saved_settings(() => {
      @curvebase.IndexManager::instance().clear_histories()
      let data = zero_coupon_swap_test_data()
      let swap = make_zero_coupon_swap(
        data,
        type_,
        start,
        end,
        data.base_nominal,
        data.final_payment,
      )
      let fair_rate = swap.fairFixedRate(data.day_count)
      let par_swap = make_zero_coupon_swap_at_rate(data, start, end, fair_rate)
      @testkit.assert_golden(
        @valuation.Instrument::npv(par_swap),
        0.0,
        atol=1.0e-8,
        rtol=0.0,
      )
    })
  })
}

///|
test "zerocouponswap.cpp::testInstrumentValuation" {
  check_zero_coupon_swap_replication(
    @time.Date::new(2021, 2, 12),
    @time.Date::new(2041, 2, 12),
    @swap.Receiver,
  )
  check_zero_coupon_swap_replication(
    @time.Date::new(2021, 4, 15),
    @time.Date::new(2041, 2, 12),
    @swap.Payer,
  )
  check_zero_coupon_swap_replication(
    @time.Date::new(2000, 2, 12),
    @time.Date::new(2020, 2, 12),
    @swap.Receiver,
  )
}

///|
test "zerocouponswap.cpp::testFairFixedPayment" {
  check_zero_coupon_fair_payment(
    @time.Date::new(2021, 2, 12),
    @time.Date::new(2041, 2, 12),
    @swap.Receiver,
  )
  check_zero_coupon_fair_payment(
    @time.Date::new(2021, 3, 17),
    @time.Date::new(2041, 2, 12),
    @swap.Payer,
  )
}

///|
test "zerocouponswap.cpp::testFairFixedRate" {
  check_zero_coupon_fair_rate(
    @time.Date::new(2021, 2, 12),
    @time.Date::new(2041, 2, 12),
    @swap.Receiver,
  )
  check_zero_coupon_fair_rate(
    @time.Date::new(2021, 3, 17),
    @time.Date::new(2041, 2, 12),
    @swap.Payer,
  )
}

///|
test "zerocouponswap.cpp::testFixedPaymentFromRate" {
  @observe.with_saved_settings(() => {
    @curvebase.IndexManager::instance().clear_histories()
    let data = zero_coupon_swap_test_data()
    let start = @time.Date::new(2021, 2, 12)
    let end = @time.Date::new(2041, 2, 12)
    let fixed_rate = 0.01
    let swap = make_zero_coupon_swap_at_rate(data, start, end, fixed_rate)
    let actual = swap.fixedPayment()
    let time = data.day_count.year_fraction(start, end)
    let expected = swap.baseNominal() *
      (@core_math.pow(1.0 + fixed_rate, time) - 1.0)
    @testkit.assert_golden(actual, expected, atol=1.0e-8, rtol=0.0)
  })
}

///|
test "zerocouponswap.cpp::testArgumentsValidation" {
  @observe.with_saved_settings(() => {
    @curvebase.IndexManager::instance().clear_histories()
    let data = zero_coupon_swap_test_data()
    let start = @time.Date::new(2021, 2, 12)
    let end = @time.Date::new(2041, 2, 12)
    let negative = Ok(
      make_zero_coupon_swap(data, @swap.Payer, start, end, -1.0e6, 1.0e6),
    ) catch {
      error => Err(error)
    }
    assert_true(negative is Err(@base.QlError::Requirement(_)))
    let reversed = Ok(make_zero_coupon_swap_at_rate(data, end, start, 0.01)) catch {
      error => Err(error)
    }
    assert_true(reversed is Err(@base.QlError::Requirement(_)))
  })
}

///|
test "zerocouponswap.cpp::testExpectedCashFlowsInLegs" {
  @observe.with_saved_settings(() => {
    @curvebase.IndexManager::instance().clear_histories()
    let data = zero_coupon_swap_test_data()
    let start = @time.Date::new(2021, 2, 12)
    let end = @time.Date::new(2041, 2, 12)
    let swap = make_zero_coupon_swap_at_rate(data, start, end, 0.01)
    let fixed_cashflow = swap.fixedLeg()[0]
    let floating_cashflow = swap.floatingLeg()[0]
    let payment_date = data.calendar.advance(
      end,
      data.payment_delay,
      @time.Days,
      convention=data.business_convention,
    )
    let expected_coupon = make_expected_multiple_resets_coupon(data, start, end)
    @testkit.assert_golden(
      @core.CashFlow::amount(fixed_cashflow),
      swap.fixedPayment(),
      atol=1.0e-8,
      rtol=0.0,
    )
    assert_eq(@observe.Event::date(fixed_cashflow), payment_date)
    @testkit.assert_golden(
      @core.CashFlow::amount(floating_cashflow),
      @core.CashFlow::amount(expected_coupon),
      atol=1.0e-8,
      rtol=0.0,
    )
    assert_eq(@observe.Event::date(floating_cashflow), payment_date)
  })
}
