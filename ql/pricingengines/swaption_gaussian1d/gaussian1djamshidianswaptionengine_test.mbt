///|
test "Gaussian1dJamshidianSwaptionEngine prices the remaining OIS coupons with and without payment lag" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let flat = @yield.FlatForward::with_rate(today, 0.04, day_counter)
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(flat))
    let model = @gaussian.Gsr::new(curve, [], [0.01], 0.03)
    let engine = @swaption_gaussian1d.Gaussian1dJamshidianSwaptionEngine::new(
      model,
    )
    let abstract_engine : &@valuation.AbstractPricingEngine = engine
    let swaption_engine = match
      @rates_options.as_swaption_engine(abstract_engine) {
      Some(engine) => engine
      None =>
        fail(
          "Gaussian1dJamshidianSwaptionEngine is not exposed as a SwaptionEngine",
        )
    }
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let start = @time.Date::new(2025, 7, 7)
    let expiry = @time.Date::new(2026, 7, 6)
    let middle = @time.Date::new(2027, 7, 6)
    let maturity = @time.Date::new(2028, 7, 6)
    let schedule = @schedules.Schedule::from_dates(
      [start, expiry, middle, maturity],
      calendar~,
    )
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let nominal = 100.0
    let fixed_rate = 0.04
    for payment_lag in [0, 10] {
      let prices : Array[Double] = []
      for swap_type in [@swapbase.Payer, @swapbase.Receiver] {
        let swap = @coupons_swaps.OvernightIndexedSwap::new(
          swap_type,
          nominal,
          schedule,
          fixed_rate,
          day_counter,
          overnight,
          payment_lag~,
        )
        let swaption = @rates_options.Swaption::new(swap, exercise)
        swaption.set_pricing_engine(swaption_engine)
        let price = @valuation.Instrument::npv(swaption)
        assert_true(price > 0.0)
        prices.push(price)
      }
      // Payer–receiver parity uses the forward swap from expiry. The coupon
      // that began before expiry is excluded even when its payment is delayed.
      let mut forward_swap = 0.0
      for (accrual_start, accrual_end) in [(expiry, middle), (middle, maturity)] {
        let discount_at_end = flat.discount(accrual_end)
        let discount_at_payment = flat.discount(
          accrual_end.add_days(payment_lag),
        )
        let floating_rate = flat.discount(accrual_start) / discount_at_end - 1.0
        let fixed_accrual = day_counter.year_fraction(
          accrual_start, accrual_end,
        )
        forward_swap += nominal *
          (floating_rate - fixed_rate * fixed_accrual) *
          discount_at_payment
      }
      assert_true((prices[0] - prices[1] - forward_swap).abs() < 1.0e-3)
    }
  })
}
