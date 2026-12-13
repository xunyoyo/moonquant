// Ported from QuantLib v1.44 test-suite/floatfloatswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Shubham Gaur

///|
priv struct FloatFloatSwapTestData {
  settlement : @time.Date
  calendar : @time.Calendar
  curve : @observe.Handle[&@yield.YieldTermStructure]
  index1 : @indexes.IborIndex
  index2 : @indexes.IborIndex
}

///|
fn float_float_swap_test_data() -> FloatFloatSwapTestData raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let today = calendar.adjust(@time.Date::new(2025, 1, 6))
  @observe.Settings::set(
    evaluation_date=Some(today),
    enforces_todays_historic_fixings=false,
  )
  let settlement = calendar.advance(today, 2, @time.Days)
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  curve.link_to(
    Some(
      @yield.FlatForward::with_rate(
        settlement,
        0.05,
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
  )
  let index1 = @ibor.Euribor::new(
    @time.Period::new(3, @time.Months),
    forwarding=curve,
  )
  let index2 = @ibor.Euribor::new(
    @time.Period::new(6, @time.Months),
    forwarding=curve,
  )
  {
    settlement,
    calendar,
    curve,
    index1: index1.as_ibor_index(),
    index2: index2.as_ibor_index(),
  }
}

///|
fn FloatFloatSwapTestData::schedule(
  self : Self,
  index : @indexes.IborIndex,
  length_in_years : Int32,
) -> @schedules.Schedule raise @base.QlError {
  let maturity = self.calendar.advance(
    self.settlement,
    length_in_years,
    @time.Years,
    convention=@time.ModifiedFollowing,
  )
  @schedules.Schedule::new(
    self.settlement,
    maturity,
    @indexes.InterestRateIndex::tenor(index),
    self.calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Forward,
    false,
  )
}

///|
fn FloatFloatSwapTestData::make_swap(
  self : Self,
  swap_type : @swap.SwapType,
  spread1 : Double,
  spread2 : Double,
  nominal~ : Double = 100.0,
  length_in_years~ : Int32 = 10,
) -> @swaps.FloatFloatSwap raise @base.QlError {
  let swap = @swaps.FloatFloatSwap::new(
    swap_type,
    nominal,
    nominal,
    self.schedule(self.index1, length_in_years),
    self.index1,
    @indexes.InterestRateIndex::day_counter(self.index1),
    self.schedule(self.index2, length_in_years),
    self.index2,
    @indexes.InterestRateIndex::day_counter(self.index2),
    spread1~,
    spread2~,
  )
  let engine = @swap.DiscountingSwapEngine::new(discount_curve=self.curve)
  @swap.set_swap_pricing_engine(swap, engine)
  let pricer = @coupons_swaps.BlackIborCouponPricer::new()
  @coupons_swaps.setCouponPricer(swap.leg1(), pricer)
  @coupons_swaps.setCouponPricer(swap.leg2(), pricer)
  swap
}

///|
test "floatfloatswap.cpp::testFairSpread1" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    for swap_type in [@swap.Payer, @swap.Receiver] {
      for spread2 in [-0.002, 0.0, 0.002, 0.005] {
        let swap = data.make_swap(swap_type, 0.0, spread2)
        let fair = swap.fairSpread1()
        let repriced = data.make_swap(swap_type, fair, spread2)
        @testkit.assert_golden(
          @valuation.Instrument::npv(repriced),
          0.0,
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "floatfloatswap.cpp::testFairSpread2" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    for swap_type in [@swap.Payer, @swap.Receiver] {
      for spread1 in [-0.002, 0.0, 0.002, 0.005] {
        let swap = data.make_swap(swap_type, spread1, 0.0)
        let fair = swap.fairSpread2()
        let repriced = data.make_swap(swap_type, spread1, fair)
        @testkit.assert_golden(
          @valuation.Instrument::npv(repriced),
          0.0,
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "floatfloatswap.cpp::testPayerReceiverSymmetry" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let payer = data.make_swap(@swap.Payer, 0.001, 0.003)
    let receiver = data.make_swap(@swap.Receiver, 0.001, 0.003)
    @testkit.assert_golden(
      @valuation.Instrument::npv(payer) + @valuation.Instrument::npv(receiver),
      0.0,
      atol=1.0e-10,
      rtol=0.0,
    )
  })
}

///|
test "floatfloatswap.cpp::testFairSpreadPayerReceiverConsistency" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let spread2 = 0.002
    let payer = data.make_swap(@swap.Payer, 0.0, spread2)
    let receiver = data.make_swap(@swap.Receiver, 0.0, spread2)
    @testkit.assert_golden(
      payer.fairSpread1(),
      receiver.fairSpread1(),
      atol=1.0e-10,
      rtol=0.0,
    )
    let payer2 = data.make_swap(@swap.Payer, spread2, 0.0)
    let receiver2 = data.make_swap(@swap.Receiver, spread2, 0.0)
    @testkit.assert_golden(
      payer2.fairSpread2(),
      receiver2.fairSpread2(),
      atol=1.0e-10,
      rtol=0.0,
    )
  })
}

///|
fn assert_fair_spread_unavailable(swap : @swaps.FloatFloatSwap) -> Unit raise {
  let first = Ok(swap.fairSpread1()) catch { error => Err(error) }
  let second = Ok(swap.fairSpread2()) catch { error => Err(error) }
  assert_true(
    first is Err(@base.QlError::Requirement("fair spread 1 not available")),
  )
  assert_true(
    second is Err(@base.QlError::Requirement("fair spread 2 not available")),
  )
}

///|
test "floatfloatswap.cpp::testZeroBpsFairSpread" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let swap = data.make_swap(@swap.Payer, 0.0, 0.0, nominal=0.0)
    assert_false(@valuation.Instrument::is_expired(swap))
    assert_eq(@swap.Swap::leg_bps(swap, 0), 0.0)
    assert_eq(@swap.Swap::leg_bps(swap, 1), 0.0)
    assert_fair_spread_unavailable(swap)
  })
}

///|
test "floatfloatswap.cpp::testExpiredSwapFairSpread" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let swap = data.make_swap(@swap.Payer, 0.0, 0.0, length_in_years=10)
    let expired_date = data.settlement.add_period(
      @time.Period::new(20, @time.Years),
    )
    @observe.Settings::set(evaluation_date=Some(expired_date))
    assert_true(@valuation.Instrument::is_expired(swap))
    assert_fair_spread_unavailable(swap)
  })
}

///|
fn FloatFloatSwapTestData::make_index_swap(
  self : Self,
  first : &@indexes.InterestRateIndex,
  second : &@indexes.InterestRateIndex,
) -> @swaps.FloatFloatSwap raise @base.QlError {
  @swaps.FloatFloatSwap::new(
    @swap.Payer,
    100.0,
    100.0,
    self.schedule(self.index1, 1),
    first,
    @indexes.InterestRateIndex::day_counter(first),
    self.schedule(self.index2, 1),
    second,
    @indexes.InterestRateIndex::day_counter(second),
  )
}

///|
fn FloatFloatSwapTestData::cms_index(
  self : Self,
  tenor_years : Int32,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  @coupons_swaps.SwapIndexBase::new(
    "EuriborSwap",
    @time.Period::new(tenor_years, @time.Years),
    2,
    @indexes.InterestRateIndex::currency(self.index2),
    self.calendar,
    @time.Period::new(1, @time.Years),
    @time.ModifiedFollowing,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    self.index2,
  )
}

///|
test "FloatFloatSwap builds Ibor coupons on both legs" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let swap = data.make_index_swap(data.index1, data.index2)
    assert_true(@coupons_swaps.as_ibor_coupon(swap.leg1()[0]) is Some(_))
    assert_true(@coupons_swaps.as_ibor_coupon(swap.leg2()[0]) is Some(_))
  })
}

///|
test "FloatFloatSwap accepts OvernightIndex directly on either leg" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let day_count = @daycounters.Actual365Fixed::new().to_day_counter()
    let overnight = @indexes.OvernightIndex::new(
      "FloatFloat Overnight",
      0,
      @indexes.InterestRateIndex::currency(data.index1),
      data.calendar,
      day_count,
      forwarding=data.curve,
    )
    let indexes : Array[
      (&@indexes.InterestRateIndex, &@indexes.InterestRateIndex),
    ] = [(overnight, data.index2), (data.index1, overnight)]
    let schedule1 = data.schedule(data.index1, 1)
    let schedule2 = data.schedule(data.index2, 1)
    for overnight_leg, (first, second) in indexes {
      let scalar_swap = data.make_index_swap(first, second)
      let vector_swap = @swaps.FloatFloatSwap::with_notionals(
        @swap.Payer,
        Array::make(schedule1.size() - 1, 100.0),
        Array::make(schedule2.size() - 1, 100.0),
        schedule1,
        first,
        @indexes.InterestRateIndex::day_counter(first),
        schedule2,
        second,
        @indexes.InterestRateIndex::day_counter(second),
      )
      for swap in [scalar_swap, vector_swap] {
        for leg, cashflows in [swap.leg1(), swap.leg2()] {
          assert_false(cashflows.is_empty())
          for cashflow in cashflows {
            guard @coupons_swaps.as_ibor_coupon(cashflow) is Some(coupon) else {
              fail("expected an Ibor coupon on leg \{leg + 1}")
            }
            assert_eq(coupon.ibor_index.is_overnight(), leg == overnight_leg)
            if leg == overnight_leg {
              assert_true(
                physical_equal(coupon.ibor_index, overnight.as_ibor_index()),
              )
            }
          }
        }
      }
    }
  })
}

///|
test "FloatFloatSwap builds CMS coupons on both legs" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let swap = data.make_index_swap(data.cms_index(5), data.cms_index(10))
    assert_true(@coupons_swaps.as_cms_coupon(swap.leg1()[0]) is Some(_))
    assert_true(@coupons_swaps.as_cms_coupon(swap.leg2()[0]) is Some(_))
  })
}

///|
test "FloatFloatSwap builds CMS spread coupons on both legs" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let index = @coupons_swaps.SwapSpreadIndex::new(
      "CMS spread",
      data.cms_index(10),
      data.cms_index(5),
    )
    let swap = data.make_index_swap(index, index)
    assert_true(@coupons_swaps.as_cms_spread_coupon(swap.leg1()[0]) is Some(_))
    assert_true(@coupons_swaps.as_cms_spread_coupon(swap.leg2()[0]) is Some(_))
  })
}

///|
test "FloatFloatSwap rejects unsupported indexes on either leg" {
  @testkit.with_saved_settings(() => {
    let data = float_float_swap_test_data()
    let unsupported = @indexes.BMAIndex::new()
    let first = Ok(data.make_index_swap(unsupported, data.index2)) catch {
      error => Err(error)
    }
    let second = Ok(data.make_index_swap(data.index1, unsupported)) catch {
      error => Err(error)
    }
    assert_true(
      first
      is Err(@base.QlError::Failure("index1 must be ibor or cms or cms spread")),
    )
    assert_true(
      second is Err(@base.QlError::Failure("index2 must be ibor or cms")),
    )
  })
}
