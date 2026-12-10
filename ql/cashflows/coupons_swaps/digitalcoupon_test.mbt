// Ported from QuantLib v1.44 test-suite/digitalcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2007 Giorgio Facchinetti

///|
test "digitalcoupon.cpp::testCallPutParity" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    let settlement = calendar.advance(today, 2, @time.Days)
    forwarding.link_to(
      Some(@yield.FlatForward::with_rate(settlement, 0.05, day_counter)),
    )
    discount.link_to(
      Some(@yield.FlatForward::with_rate(settlement, 0.05, day_counter)),
    )
    let index = @ibor.Euribor6M::new(forwarding~).as_ibor_index()
    let nominal = 1000000.0
    for volatility_value in [0.05, 0.15, 0.30] {
      let volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(value => {
          @observe.Observable::node(value)
        },
      )
      volatility.link_to(
        Some(
          @optionlet.ConstantOptionletVolatility::with_reference_date(
            today,
            calendar,
            @time.Following,
            volatility_value,
            @daycounters.Actual360::new().to_day_counter(),
          ),
        ),
      )
      let pricer = BlackIborCouponPricer::new(volatility~)
      for strike in [0.01, 0.02, 0.03, 0.04, 0.05, 0.06, 0.07] {
        for year in 0..<10 {
          let start = calendar.advance(settlement, year + 1, @time.Years)
          let end = calendar.advance(settlement, year + 2, @time.Years)
          let underlying = IborCouponBase::new(
            end, nominal, start, end, 2, index,
          )
          FloatingRateCoupon::setPricer(underlying, pricer)
          let accrual = @core.Coupon::accrual_period(underlying)
          let discount_factor = discount.get().discount(end)
          let cash_payoff = 0.01
          let call_cash = DigitalCouponBase::new(
            underlying,
            call_strike=strike,
            call_position=@valuation.Long,
            call_digital_payoff=cash_payoff,
          )
          let put_cash = DigitalCouponBase::new(
            underlying,
            put_strike=strike,
            put_position=@valuation.Short,
            put_digital_payoff=cash_payoff,
          )
          FloatingRateCoupon::setPricer(call_cash, pricer)
          FloatingRateCoupon::setPricer(put_cash, pricer)
          let accrued_date = start.add_days(10)
          @testkit.assert_golden(
            @core.Coupon::accrued_amount(call_cash, accrued_date),
            @core.Coupon::nominal(call_cash) *
            FloatingRateCoupon::rate(call_cash) *
            @core.Coupon::accrued_period(call_cash, accrued_date),
            atol=1.0e-10,
            rtol=0.0,
          )
          let call_cash_value = FloatingRateCoupon::price(call_cash, discount)
          let put_cash_value = FloatingRateCoupon::price(put_cash, discount)
          @testkit.assert_golden(
            call_cash_value - put_cash_value,
            cash_payoff * nominal * accrual * discount_factor,
            atol=1.0e-8,
            rtol=0.0,
          )
          let call_asset = DigitalCouponBase::new(
            underlying,
            call_strike=strike,
            call_position=@valuation.Long,
          )
          let put_asset = DigitalCouponBase::new(
            underlying,
            put_strike=strike,
            put_position=@valuation.Short,
          )
          FloatingRateCoupon::setPricer(call_asset, pricer)
          FloatingRateCoupon::setPricer(put_asset, pricer)
          let call_asset_value = FloatingRateCoupon::price(call_asset, discount)
          let put_asset_value = FloatingRateCoupon::price(put_asset, discount)
          @testkit.assert_golden(
            call_asset_value - put_asset_value,
            FloatingRateCoupon::rate(underlying) *
            nominal *
            accrual *
            discount_factor,
            atol=1.0e-7,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
test "digitalcoupon.cpp::testAssetOrNothingDeepInTheMoney" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let settlement = calendar.advance(today, 2, @time.Days)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(settlement, 0.05, dc)))
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    volatility.link_to(
      Some(
        @optionlet.ConstantOptionletVolatility::with_reference_date(
          today,
          calendar,
          @time.Following,
          0.0001,
          @daycounters.Actual360::new().to_day_counter(),
        ),
      ),
    )
    let pricer = BlackIborCouponPricer::new(volatility~)
    for year in 0..<10 {
      let start = calendar.advance(settlement, year + 1, @time.Years)
      let end = calendar.advance(settlement, year + 2, @time.Years)
      let underlying = IborCouponBase::new(end, 1000000.0, start, end, 2, index)
      FloatingRateCoupon::setPricer(underlying, pricer)
      let base_price = FloatingRateCoupon::price(underlying, curve)
      let nominal = @core.Coupon::nominal(underlying)
      let accrual = @core.Coupon::accrual_period(underlying)
      let discount = curve.get().discount(end)
      let deep_call = DigitalCouponBase::new(
        underlying,
        call_strike=0.001,
        call_position=@valuation.Short,
      )
      let deep_put = DigitalCouponBase::new(
        underlying,
        put_strike=0.99,
        put_position=@valuation.Long,
      )
      FloatingRateCoupon::setPricer(deep_call, pricer)
      FloatingRateCoupon::setPricer(deep_put, pricer)
      @testkit.assert_golden(
        FloatingRateCoupon::price(deep_call, curve),
        0.0,
        atol=1.0e-8,
        rtol=0.0,
      )
      @testkit.assert_golden(
        DigitalCoupon::callOptionRate(deep_call) * nominal * accrual * discount,
        base_price,
        atol=1.0e-8,
        rtol=0.0,
      )
      @testkit.assert_golden(
        FloatingRateCoupon::price(deep_put, curve),
        2.0 * base_price,
        atol=2.5e-6,
        rtol=0.0,
      )
      @testkit.assert_golden(
        DigitalCoupon::putOptionRate(deep_put) * nominal * accrual * discount,
        base_price,
        atol=2.5e-6,
        rtol=0.0,
      )
    }
  })
}

///|
test "digitalcoupon.cpp::testAssetOrNothingDeepOutTheMoney" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let settlement = calendar.advance(today, 2, @time.Days)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(settlement, 0.05, dc)))
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    volatility.link_to(
      Some(
        @optionlet.ConstantOptionletVolatility::with_reference_date(
          today,
          calendar,
          @time.Following,
          0.0001,
          @daycounters.Actual360::new().to_day_counter(),
        ),
      ),
    )
    let pricer = BlackIborCouponPricer::new(volatility~)
    for year in 0..<10 {
      let start = calendar.advance(settlement, year + 1, @time.Years)
      let end = calendar.advance(settlement, year + 2, @time.Years)
      let underlying = IborCouponBase::new(end, 1000000.0, start, end, 2, index)
      FloatingRateCoupon::setPricer(underlying, pricer)
      let base_price = FloatingRateCoupon::price(underlying, curve)
      let call = DigitalCouponBase::new(
        underlying,
        call_strike=0.99,
        call_position=@valuation.Short,
      )
      let put = DigitalCouponBase::new(
        underlying,
        put_strike=0.01,
        put_position=@valuation.Long,
      )
      FloatingRateCoupon::setPricer(call, pricer)
      FloatingRateCoupon::setPricer(put, pricer)
      @testkit.assert_golden(
        FloatingRateCoupon::price(call, curve),
        base_price,
        atol=1.0e-10,
        rtol=0.0,
      )
      @testkit.assert_golden(
        DigitalCoupon::callOptionRate(call) *
        @core.Coupon::nominal(underlying) *
        @core.Coupon::accrual_period(underlying) *
        curve.get().discount(end),
        0.0,
        atol=1.0e-8,
        rtol=0.0,
      )
      @testkit.assert_golden(
        FloatingRateCoupon::price(put, curve),
        base_price,
        atol=1.0e-8,
        rtol=0.0,
      )
      @testkit.assert_golden(
        DigitalCoupon::putOptionRate(put) *
        @core.Coupon::nominal(underlying) *
        @core.Coupon::accrual_period(underlying) *
        curve.get().discount(end),
        0.0,
        atol=1.0e-8,
        rtol=0.0,
      )
    }
  })
}

///|
test "digitalcoupon.cpp::testCashOrNothingDeepInTheMoney" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let settlement = calendar.advance(today, 2, @time.Days)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(v => {
        @observe.Observable::node(v)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(settlement, 0.05, dc)))
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(v => {
        @observe.Observable::node(v)
      },
    )
    vol.link_to(
      Some(
        @optionlet.ConstantOptionletVolatility::with_reference_date(
          today,
          calendar,
          @time.Following,
          0.0001,
          @daycounters.Actual360::new().to_day_counter(),
        ),
      ),
    )
    let pricer = BlackIborCouponPricer::new(volatility=vol)
    for year in 0..<10 {
      let start = calendar.advance(settlement, year + 1, @time.Years)
      let end = calendar.advance(settlement, year + 2, @time.Years)
      let underlying = IborCouponBase::new(end, 1000000.0, start, end, 2, index)
      FloatingRateCoupon::setPricer(underlying, pricer)
      let base = FloatingRateCoupon::price(underlying, curve)
      let accrual = @core.Coupon::accrual_period(underlying)
      let option_value = 0.01 *
        @core.Coupon::nominal(underlying) *
        accrual *
        curve.get().discount(end)
      let call = DigitalCouponBase::new(
        underlying,
        call_strike=0.001,
        call_position=@valuation.Short,
        call_digital_payoff=0.01,
      )
      let put = DigitalCouponBase::new(
        underlying,
        put_strike=0.99,
        put_position=@valuation.Long,
        put_digital_payoff=0.01,
      )
      FloatingRateCoupon::setPricer(call, pricer)
      FloatingRateCoupon::setPricer(put, pricer)
      @testkit.assert_golden(
        FloatingRateCoupon::price(call, curve),
        base - option_value,
        atol=1.0e-7,
        rtol=0.0,
      )
      @testkit.assert_golden(
        DigitalCoupon::callOptionRate(call) *
        @core.Coupon::nominal(underlying) *
        accrual *
        curve.get().discount(end),
        option_value,
        atol=1.0e-7,
        rtol=0.0,
      )
      @testkit.assert_golden(
        FloatingRateCoupon::price(put, curve),
        base + option_value,
        atol=1.0e-7,
        rtol=0.0,
      )
      @testkit.assert_golden(
        DigitalCoupon::putOptionRate(put) *
        @core.Coupon::nominal(underlying) *
        accrual *
        curve.get().discount(end),
        option_value,
        atol=1.0e-7,
        rtol=0.0,
      )
    }
  })
}

///|
test "digitalcoupon.cpp::testCashOrNothingDeepOutTheMoney" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let settlement = calendar.advance(today, 2, @time.Days)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(v => {
        @observe.Observable::node(v)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(settlement, 0.05, dc)))
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(v => {
        @observe.Observable::node(v)
      },
    )
    vol.link_to(
      Some(
        @optionlet.ConstantOptionletVolatility::with_reference_date(
          today,
          calendar,
          @time.Following,
          0.0001,
          @daycounters.Actual360::new().to_day_counter(),
        ),
      ),
    )
    let pricer = BlackIborCouponPricer::new(volatility=vol)
    for year in 0..<10 {
      let start = calendar.advance(settlement, year + 1, @time.Years)
      let end = calendar.advance(settlement, year + 2, @time.Years)
      let underlying = IborCouponBase::new(end, 1000000.0, start, end, 2, index)
      FloatingRateCoupon::setPricer(underlying, pricer)
      let base = FloatingRateCoupon::price(underlying, curve)
      let accrual = @core.Coupon::accrual_period(underlying)
      let call = DigitalCouponBase::new(
        underlying,
        call_strike=0.99,
        call_position=@valuation.Short,
        call_digital_payoff=0.01,
      )
      let put = DigitalCouponBase::new(
        underlying,
        put_strike=0.01,
        put_position=@valuation.Long,
        put_digital_payoff=0.01,
      )
      FloatingRateCoupon::setPricer(call, pricer)
      FloatingRateCoupon::setPricer(put, pricer)
      @testkit.assert_golden(
        FloatingRateCoupon::price(call, curve),
        base,
        atol=1.0e-10,
        rtol=0.0,
      )
      @testkit.assert_golden(
        DigitalCoupon::callOptionRate(call) *
        @core.Coupon::nominal(underlying) *
        accrual *
        curve.get().discount(end),
        0.0,
        atol=1.0e-10,
        rtol=0.0,
      )
      @testkit.assert_golden(
        FloatingRateCoupon::price(put, curve),
        base,
        atol=1.0e-9,
        rtol=0.0,
      )
      @testkit.assert_golden(
        DigitalCoupon::putOptionRate(put) *
        @core.Coupon::nominal(underlying) *
        accrual *
        curve.get().discount(end),
        0.0,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  })
}

///|
test "digitalcoupon.cpp::testAssetOrNothing" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let settlement = calendar.advance(today, 2, @time.Days)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(v => {
        @observe.Observable::node(v)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(settlement, 0.05, dc)))
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let replication = @core.DigitalReplication::new(gap=1.0e-7)
    let vol_day_counter = @daycounters.Actual360::new().to_day_counter()
    let normal = @distributions.CumulativeNormalDistribution::new()
    for vol_value in [0.05, 0.15, 0.30] {
      let vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(v => {
          @observe.Observable::node(v)
        },
      )
      vol.link_to(
        Some(
          @optionlet.ConstantOptionletVolatility::with_reference_date(
            today,
            calendar,
            @time.Following,
            vol_value,
            vol_day_counter,
          ),
        ),
      )
      let pricer = BlackIborCouponPricer::new(volatility=vol)
      for strike in [0.01, 0.02, 0.03, 0.04, 0.05, 0.06, 0.07] {
        let start = calendar.advance(settlement, 10, @time.Years)
        let end = calendar.advance(settlement, 11, @time.Years)
        let payment = end
        for (gearing, spread) in [(1.0, 0.0), (2.8, 0.005)] {
          let underlying = IborCouponBase::new(
            payment,
            1000000.0,
            start,
            end,
            2,
            index,
            gearing~,
            spread~,
          )
          FloatingRateCoupon::setPricer(underlying, pricer)
          let call = DigitalCouponBase::new(
            underlying,
            call_strike=strike,
            call_position=@valuation.Short,
            replication~,
          )
          let put = DigitalCouponBase::new(
            underlying,
            put_strike=strike,
            put_position=@valuation.Long,
            replication~,
          )
          FloatingRateCoupon::setPricer(call, pricer)
          FloatingRateCoupon::setPricer(put, pricer)
          let fixing = IborCoupon::fixingDate(underlying)
          let eff_fwd = (FloatingRateCoupon::rate(underlying) - spread) /
            gearing
          let eff_strike = (strike - spread) / gearing
          let std_dev = @optionlet.OptionletVolatilityStructure::black_variance_date(
            vol.get(),
            fixing,
            eff_strike,
          ).sqrt()
          let d1 = @math.ln(eff_fwd / eff_strike) / std_dev + 0.5 * std_dev
          let d2 = d1 - std_dev
          let accrual = @core.Coupon::accrual_period(underlying)
          let df = curve.get().discount(payment)
          let scale = @core.Coupon::nominal(underlying) * accrual * df
          let call_expected = (
              gearing * eff_fwd * normal.evaluate(d1) +
              spread * normal.evaluate(d2)
            ) *
            scale
          let put_expected = (
              gearing * eff_fwd * normal.evaluate(-d1) +
              spread * normal.evaluate(-d2)
            ) *
            scale
          @testkit.assert_golden(
            DigitalCoupon::callOptionRate(call) * scale,
            call_expected,
            atol=1.0e-4,
            rtol=0.0,
          )
          @testkit.assert_golden(
            DigitalCoupon::putOptionRate(put) * scale,
            put_expected,
            atol=1.0e-4,
            rtol=0.0,
          )
          if spread == 0.0 {
            let fixing_discount = curve.get().discount(fixing)
            let option_time = vol_day_counter.year_fraction(today, fixing)
            let option_std_dev = (vol_value * vol_value * option_time).sqrt()
            let forward = FloatingRateCoupon::rate(underlying)
            for
              (direction, expected) in [
                (@valuation.Call, call_expected),
                (@valuation.Put, put_expected),
              ] {
              let payoff = @payoffs.AssetOrNothingPayoff::new(
                direction, eff_strike,
              )
              let npv = digital_coupon_european_value(
                payoff, eff_fwd, option_std_dev, fixing_discount,
              )
              let option_price = @core.Coupon::nominal(underlying) *
                gearing *
                accrual *
                npv *
                df /
                fixing_discount *
                forward /
                eff_fwd
              @testkit.assert_golden(
                option_price,
                expected,
                atol=1.0e-10,
                rtol=0.0,
              )
            }
          }
        }
      }
    }
  })
}

///|
test "digitalcoupon.cpp::testCashOrNothing" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let settlement = calendar.advance(today, 2, @time.Days)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(v => {
        @observe.Observable::node(v)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(settlement, 0.05, dc)))
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let gap = 1.0e-8
    let replication = @core.DigitalReplication::new(gap~)
    let vol_day_counter = @daycounters.Actual360::new().to_day_counter()
    for vol_value in [0.05, 0.15, 0.30] {
      let vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(v => {
          @observe.Observable::node(v)
        },
      )
      vol.link_to(
        Some(
          @optionlet.ConstantOptionletVolatility::with_reference_date(
            today,
            calendar,
            @time.Following,
            vol_value,
            vol_day_counter,
          ),
        ),
      )
      let pricer = BlackIborCouponPricer::new(volatility=vol)
      for strike in [0.01, 0.02, 0.03, 0.04, 0.05, 0.06, 0.07] {
        for year in 0..<10 {
          let start = calendar.advance(settlement, year + 1, @time.Years)
          let end = calendar.advance(settlement, year + 2, @time.Years)
          let gearing = 3.0
          let spread = -0.0002
          let cash = 0.01
          let underlying = IborCouponBase::new(
            end,
            1000000.0,
            start,
            end,
            2,
            index,
            gearing~,
            spread~,
          )
          FloatingRateCoupon::setPricer(underlying, pricer)
          let call = DigitalCouponBase::new(
            underlying,
            call_strike=strike,
            call_position=@valuation.Short,
            call_digital_payoff=cash,
            replication~,
          )
          let put = DigitalCouponBase::new(
            underlying,
            put_strike=strike,
            put_position=@valuation.Long,
            put_digital_payoff=cash,
            replication~,
          )
          FloatingRateCoupon::setPricer(call, pricer)
          FloatingRateCoupon::setPricer(put, pricer)
          let fixing = IborCoupon::fixingDate(underlying)
          let eff_fwd = (FloatingRateCoupon::rate(underlying) - spread) /
            gearing
          let eff_strike = (strike - spread) / gearing
          let std_dev = @optionlet.OptionletVolatilityStructure::black_variance_date(
            vol.get(),
            fixing,
            eff_strike,
          ).sqrt()
          let call_probability = @formulas.black_formula_cash_itm_probability(
            @valuation.Call,
            eff_strike,
            eff_fwd,
            std_dev,
          )
          let put_probability = @formulas.black_formula_cash_itm_probability(
            @valuation.Put,
            eff_strike,
            eff_fwd,
            std_dev,
          )
          let nominal = @core.Coupon::nominal(underlying)
          let accrual = @core.Coupon::accrual_period(underlying)
          let discount = curve.get().discount(end)
          let scale = nominal * accrual * discount
          let fixing_discount = curve.get().discount(fixing)
          let option_time = vol_day_counter.year_fraction(today, fixing)
          let option_std_dev = (vol_value * vol_value * option_time).sqrt()
          @testkit.assert_golden(
            DigitalCoupon::callOptionRate(call) * scale,
            cash * call_probability * scale,
            atol=1.0e-4,
            rtol=0.0,
          )
          @testkit.assert_golden(
            DigitalCoupon::putOptionRate(put) * scale,
            cash * put_probability * scale,
            atol=1.0e-4,
            rtol=0.0,
          )
          for
            (direction, probability) in [
              (@valuation.Call, call_probability),
              (@valuation.Put, put_probability),
            ] {
            let payoff = @payoffs.CashOrNothingPayoff::new(
              direction, eff_strike, cash,
            )
            let npv = digital_coupon_european_value(
              payoff, eff_fwd, option_std_dev, fixing_discount,
            )
            let option_price = nominal *
              accrual *
              npv *
              discount /
              fixing_discount
            @testkit.assert_golden(
              option_price,
              probability * scale * cash,
              atol=1.0e-10,
              rtol=0.0,
            )
          }
        }
      }
    }
  })
}

///|
// Match AnalyticEuropeanEngine with a unit dividend discount and the same
// curve for forward estimation and payoff discounting.
fn digital_coupon_european_value(
  payoff : &@payoffs.StrikedTypePayoff,
  forward : Double,
  std_dev : Double,
  fixing_discount : Double,
) -> Double raise {
  let spot = forward * fixing_discount
  let option_forward = spot / fixing_discount
  @formulas.BlackCalculator::from_payoff(
    payoff,
    option_forward,
    std_dev,
    discount=fixing_discount,
  ).value()
}

///|
test "digitalcoupon.cpp::testReplicationType" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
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
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    for volatility_value in [0.05, 0.15, 0.30] {
      let volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(value => {
          @observe.Observable::node(value)
        },
      )
      volatility.link_to(
        Some(
          @optionlet.ConstantOptionletVolatility::with_reference_date(
            today,
            calendar,
            @time.Following,
            volatility_value,
            @daycounters.Actual360::new().to_day_counter(),
          ),
        ),
      )
      let pricer = BlackIborCouponPricer::new(volatility~)
      for strike in [0.01, 0.02, 0.03, 0.04, 0.05, 0.06, 0.07] {
        for year in 0..<10 {
          let start = calendar.advance(settlement, year + 1, @time.Years)
          let end = calendar.advance(settlement, year + 2, @time.Years)
          let underlying = IborCouponBase::new(
            end, 1000000.0, start, end, 2, index,
          )
          for direction in [@valuation.Call, @valuation.Put] {
            for position in [@valuation.Long, @valuation.Short] {
              let prices : Array[Double] = []
              for replication_type in [@core.Sub, @core.Central, @core.Super] {
                let replication = @core.DigitalReplication::new(
                  replication_type~,
                  gap=1.0e-4,
                )
                let coupon = match direction {
                  @valuation.Call =>
                    DigitalCouponBase::new(
                      underlying,
                      call_strike=strike,
                      call_position=position,
                      call_digital_payoff=0.005,
                      replication~,
                    )
                  @valuation.Put =>
                    DigitalCouponBase::new(
                      underlying,
                      put_strike=strike,
                      put_position=position,
                      put_digital_payoff=0.005,
                      replication~,
                    )
                }
                FloatingRateCoupon::setPricer(coupon, pricer)
                prices.push(FloatingRateCoupon::price(coupon, curve))
              }
              @testkit.assert_golden(
                @cmp.maximum(prices[0] - prices[1], 0.0),
                0.0,
                atol=1.0e-9,
                rtol=0.0,
              )
              @testkit.assert_golden(
                @cmp.maximum(prices[1] - prices[2], 0.0),
                0.0,
                atol=1.0e-9,
                rtol=0.0,
              )
            }
          }
        }
      }
    }
  })
}
