///|
test "D0285::underlyingVanillaSwap" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    let ibor = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let calendar = @curvebase.Index::fixing_calendar(ibor)
    let swap_index = @coupons_swaps.SwapIndexBase::new(
      "typed-underlying",
      @time.Period::new(5, @time.Years),
      2,
      @currencies.eur_currency(),
      calendar,
      @time.Period::new(1, @time.Years),
      @time.ModifiedFollowing,
      day_counter,
      ibor,
    )
    let effective_date = @indexes.InterestRateIndex::value_date(
      swap_index, today,
    )
    curve.link_to(
      Some(@yield.FlatForward::with_rate(effective_date, 0.03, day_counter)),
    )
    let underlying = @coupons_swaps.SwapIndex::underlying_vanilla_swap(
      swap_index, today,
    )
    assert_eq(@swapbase.Swap::start_date(underlying), effective_date)
    assert_eq(@swapbase.FixedVsFloatingSwap::fixed_rate(underlying), 0.0)
    assert_true(
      @swapbase.FixedVsFloatingSwap::fixed_schedule(underlying).size() > 1,
    )
  })
}

///|
fn observer_pricer(
  numeric : Bool,
  volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  mean_reversion : @observe.Handle[&@quotes.Quote],
) -> &@cms_pricers.HaganPricer raise @base.QlError {
  if numeric {
    return @cms_pricers.NumericHaganPricer::new(
      volatility,
      NonParallelShifts,
      mean_reversion,
    )
  } else {
    return @cms_pricers.AnalyticHaganPricer::new(
      volatility,
      NonParallelShifts,
      mean_reversion,
    )
  }
}

///|
fn observer_volatility(
  today : @time.Date,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  value : Double,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] raise @base.QlError {
  let handle : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  handle.link_to(
    Some(
      @swaption.ConstantSwaptionVolatility::with_reference_date(
        today,
        calendar,
        @time.ModifiedFollowing,
        value,
        day_counter,
      ),
    ),
  )
  handle
}

///|
fn check_coupon_input_change(
  pricer : &@cms_pricers.HaganPricer,
  coupon : @coupons_swaps.CmsCouponBase,
  downstream : @observe.Node,
  change : () -> Unit raise,
  rate_changes~ : Bool,
) -> Unit raise {
  let rate_before = @core.Coupon::rate(coupon)
  assert_true(@observe.LazyObjectBehavior::is_calculated(coupon))
  let nodes = [
    @observe.Observable::node(pricer),
    @observe.Observable::node(coupon),
    downstream,
  ]
  let revisions = nodes.map(node => node.verify())
  change()
  for i in 0..<nodes.length() {
    assert_true(nodes[i].verify() > revisions[i])
  }
  assert_false(@observe.LazyObjectBehavior::is_calculated(coupon))
  let rate_after = @core.Coupon::rate(coupon)
  assert_true(@observe.LazyObjectBehavior::is_calculated(coupon))
  if rate_changes {
    assert_true((rate_after - rate_before).abs() > 1.0e-10)
  } else {
    assert_eq(rate_after, rate_before)
  }
}

///|
test "Hagan input replacement invalidates cached CMS coupons at every observer depth" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)))
    let ibor = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let calendar = @curvebase.Index::fixing_calendar(ibor)
    let swap_index = @coupons_swaps.SwapIndexBase::new(
      "observer-cms",
      @time.Period::new(5, @time.Years),
      2,
      @currencies.eur_currency(),
      calendar,
      @time.Period::new(1, @time.Years),
      @time.ModifiedFollowing,
      day_counter,
      ibor,
    )
    for numeric in [false, true] {
      let old_quote = @quotes.SimpleQuote::new(Some(0.01))
      let old_mean = @quotes.quote_handle(old_quote)
      let old_volatility = observer_volatility(
        today, calendar, day_counter, 0.2,
      )
      let pricer = observer_pricer(numeric, old_volatility, old_mean)
      let coupon = @coupons_swaps.CmsCouponBase::new(
        @time.Date::new(2026, 7, 6),
        1.0,
        @time.Date::new(2026, 1, 6),
        @time.Date::new(2026, 7, 6),
        2,
        swap_index,
        day_counter~,
      )
      @coupons_swaps.FloatingRateCoupon::setPricer(coupon, pricer)
      let downstream = @observe.Node::new()
      downstream.register_with(@observe.Observable::node(coupon))
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => old_quote.set_value(0.02),
        rate_changes=true,
      )
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => @observe.Observable::node(old_volatility.get()).touch(),
        rate_changes=false,
      )
      let replacement_quote = @quotes.SimpleQuote::new(Some(0.10))
      let replacement_mean = @quotes.quote_handle(replacement_quote)
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => {
          @coupons_swaps.MeanRevertingPricer::setMeanReversion(
            pricer, replacement_mean,
          )
        },
        rate_changes=true,
      )
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => {
          @coupons_swaps.MeanRevertingPricer::setMeanReversion(
            pricer, replacement_mean,
          )
        },
        rate_changes=false,
      )
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => replacement_quote.set_value(0.20),
        rate_changes=true,
      )
      let relinked_quote = @quotes.SimpleQuote::new(Some(0.30))
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => replacement_mean.link_to(Some(relinked_quote)),
        rate_changes=true,
      )
      let revision = downstream.verify()
      old_quote.set_value(0.5)
      old_mean.link_to(Some(@quotes.SimpleQuote::new(Some(0.6))))
      replacement_quote.set_value(0.4)
      assert_eq(downstream.verify(), revision)
      assert_true(@observe.LazyObjectBehavior::is_calculated(coupon))
      let replacement_volatility = observer_volatility(
        today, calendar, day_counter, 0.3,
      )
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => {
          @coupons_swaps.CmsCouponPricer::setSwaptionVolatility(
            pricer, replacement_volatility,
          )
        },
        rate_changes=true,
      )
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => {
          @coupons_swaps.CmsCouponPricer::setSwaptionVolatility(
            pricer, replacement_volatility,
          )
        },
        rate_changes=false,
      )
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => @observe.Observable::node(replacement_volatility.get()).touch(),
        rate_changes=false,
      )
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => {
          replacement_volatility.link_to(
            Some(
              @swaption.ConstantSwaptionVolatility::with_reference_date(
                today,
                calendar,
                @time.ModifiedFollowing,
                0.4,
                day_counter,
              ),
            ),
          )
        },
        rate_changes=true,
      )
      let revision = downstream.verify()
      @observe.Observable::node(old_volatility.get()).touch()
      old_volatility.reset()
      assert_eq(downstream.verify(), revision)
      assert_true(@observe.LazyObjectBehavior::is_calculated(coupon))
      check_coupon_input_change(
        pricer,
        coupon,
        downstream,
        () => @coupons_swaps.FloatingRateCouponPricer::update(pricer),
        rate_changes=false,
      )
    }
  })
}

///|
test "Hagan constructors and setters observe initially empty handles and resets" {
  @observe.with_saved_settings(() => {
    for numeric in [false, true] {
      let volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(value => {
          @observe.Observable::node(value)
        },
      )
      let mean : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      })
      let pricer = observer_pricer(numeric, volatility, mean)
      let node = @observe.Observable::node(pricer)
      let first = @observe.Node::new()
      first.register_with(node)
      let second = @observe.Node::new()
      second.register_with(first)
      let nodes = [node, first, second]
      let check_change = fn(change : () -> Unit raise) raise {
        let revisions = nodes.map(node => node.verify())
        change()
        for i in 0..<nodes.length() {
          assert_true(nodes[i].verify() > revisions[i])
        }
      }
      let today = @time.Date::new(2025, 1, 2)
      let dc = @daycounters.Actual365Fixed::new().to_day_counter()
      let calendar = @time.Calendar::new(
        implementation=Some(@time.NullCalendar::new()),
      )
      check_change(() => {
        mean.link_to(Some(@quotes.SimpleQuote::new(Some(0.01))))
      })
      let source = observer_volatility(today, calendar, dc, 0.2).get()
      check_change(() => volatility.link_to(Some(source)))
      check_change(() => mean.reset())
      check_change(() => volatility.reset())
      let new_mean : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      })
      let new_volatility : @observe.Handle[
        &@swaption.SwaptionVolatilityStructure,
      ] = @observe.Handle::new(value => @observe.Observable::node(value))
      check_change(() => {
        @coupons_swaps.MeanRevertingPricer::setMeanReversion(pricer, new_mean)
      })
      check_change(() => {
        @coupons_swaps.CmsCouponPricer::setSwaptionVolatility(
          pricer, new_volatility,
        )
      })
      check_change(() => {
        new_mean.link_to(Some(@quotes.SimpleQuote::new(Some(0.02))))
      })
      check_change(() => new_volatility.link_to(Some(source)))
      check_change(() => new_mean.reset())
      check_change(() => new_volatility.reset())
    }
  })
}
