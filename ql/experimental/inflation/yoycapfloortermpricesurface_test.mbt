///|
priv suberror YoYPriceSurfaceTestError {
  FactoryUnavailable
  FloorFactoryUnavailable
}

///|
test "YoY price surface falls back for a short tenor and bootstraps annual rates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let lag = @time.Period::new(3, @time.Months)
    let index = @inflation_term.YoYInflationIndex::new(
      "YoY price surface regression",
      @inflation.GenericRegion::new().as_region(),
      false,
      @time.Monthly,
      lag,
      Default::default(),
    )
    let nominal : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    nominal.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let one_year = @time.Period::new(1, @time.Years)
    let two_years = @time.Period::new(2, @time.Years)
    let three_years = @time.Period::new(3, @time.Years)
    let caps = @linear_algebra.Matrix::from_rows([
      [350.0, 120.0, 140.0],
      [300.0, 40.0, 60.0],
    ])
    let floors = @linear_algebra.Matrix::from_rows([
      [50.0, 20.0, 40.0],
      [100.0, 80.0, 100.0],
    ])
    let factory_available = @ref.Ref(true)
    let surface = @inflation.InterpolatedYoYCapFloorTermPriceSurface::new(
      2U,
      lag,
      index,
      @inflation_term.Flat,
      nominal,
      day_counter,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Unadjusted,
      [0.02, 0.04],
      [0.0, 0.02],
      [one_year, two_years, three_years],
      caps,
      floors,
      interpolator2d=(times, strikes, prices) => {
        if !factory_available.val {
          raise YoYPriceSurfaceTestError::FactoryUnavailable
        }
        @interpolations.Bilinear::interpolate(times, strikes, prices)
      },
      interpolator1d=@interpolations.InterpolationFactory::without_update_flag((
        times,
        rates,
      ) => @interpolations.Linear::interpolate(times, rates)),
    )
    let view : &@inflation.YoYCapFloorTermPriceSurface = surface
    let first = today.add_period(one_year)
    let second = today.add_period(two_years)
    let third = today.add_period(three_years)
    let crossing = 0.02 + 40.0 / 7000.0
    let (dates, date_rates) = view.atm_yoy_swap_date_rates()
    let (times, rates) = view.atm_yoy_swap_time_rates()
    // QuantLib 1.44 indexes valid dates by the number of earlier crossings.
    assert_eq(dates, [first, first, second])
    assert_eq(times, [1.0, 2.0, 3.0])
    assert_eq(rates, date_rates)
    @testkit.assert_golden(rates[0], 0.011, atol=1.0e-12, rtol=0.0)
    @testkit.assert_golden(rates[1], crossing, atol=1.0e-7, rtol=0.0)
    @testkit.assert_golden(rates[2], crossing, atol=1.0e-7, rtol=0.0)
    assert_eq(view.atm_yoy_swap_rate_tenor(two_years), rates[1])
    assert_eq(view.atm_yoy_rate_tenor(two_years), view.atm_yoy_rate(second))
    @testkit.assert_golden(
      view.atm_yoy_rate(second),
      2.0 * crossing - rates[0],
      atol=2.0e-7,
      rtol=0.0,
    )
    assert_eq(
      view.atm_yoy_rate(second, obs_lag=@time.Period::new(-1, @time.Days)),
      view.atm_yoy_rate(second),
    )
    assert_eq(
      view.atm_yoy_rate(second, obs_lag=@time.Period::new(0, @time.Days)),
      view.yoy_ts().yoy_rate(second, extrapolate=true),
    )
    let out_of_range = Ok(view.atm_yoy_swap_rate(today, extrapolate=false)) catch {
      error => Err(error)
    }
    assert_true(out_of_range is Err(@base.QlError::Requirement(_)))
    assert_eq(view.strikes(), [0.0, 0.02, 0.04])
    assert_eq(view.fixing_days(), 2U)
    assert_eq(view.frequency(), @time.Monthly)
    assert_false(view.index_is_interpolated())
    assert_eq(view.min_maturity(), first)
    assert_eq(view.max_maturity(), third)
    assert_eq(view.base_date(), today.sub_period(lag))
    assert_eq(@curvebase.TermStructure::max_date(view), third.sub_period(lag))
    assert_eq(surface.max_date_checked(), third.sub_period(lag))
    assert_eq(view.price_tenor(two_years, 0.04), 40.0)
    assert_eq(view.price(second, 0.0), 20.0)
    assert_eq(view.floor_price_tenor(two_years, 0.02), 80.0)
    assert_eq(view.price(first, rates[0]), view.floor_price(first, rates[0]))

    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let default_surface = @inflation.InterpolatedYoYCapFloorTermPriceSurface::new(
      2U,
      lag,
      index,
      @inflation_term.AsIndex,
      nominal,
      day_counter,
      calendar,
      @time.Unadjusted,
      [0.02, 0.04],
      [0.0, 0.02],
      [one_year, two_years, three_years],
      caps,
      floors,
    )
    @testkit.assert_golden(
      default_surface.atm_yoy_swap_rate(second),
      crossing,
      atol=1.0e-7,
      rtol=0.0,
    )
    let long_maturity = @time.Period::new(6, @time.Years)
    let no_long_end_crossing = Ok(
      @inflation.InterpolatedYoYCapFloorTermPriceSurface::new(
        2U,
        lag,
        index,
        @inflation_term.Flat,
        nominal,
        day_counter,
        calendar,
        @time.Unadjusted,
        [0.02, 0.04],
        [0.0, 0.02],
        [one_year, long_maturity],
        @linear_algebra.Matrix::from_rows([[350.0, 350.0], [300.0, 300.0]]),
        @linear_algebra.Matrix::from_rows([[50.0, 50.0], [100.0, 100.0]]),
      ),
    ) catch {
      error => Err(error)
    }
    match no_long_end_crossing {
      Err(@base.QlError::Failure(message)) =>
        assert_true(
          message.contains("no interection found inside the admissible range"),
        )
      _ => fail("expected an intersection failure at a long maturity")
    }

    caps[(1, 1)] = 99.0
    rates[1] = 0.50
    two_years.mul_assign(2)
    assert_eq(view.maturities()[1].length(), 2)
    assert_eq(view.cap_price(second, 0.04), 40.0)
    @testkit.assert_golden(
      view.atm_yoy_swap_rate(second),
      crossing,
      atol=1.0e-7,
      rtol=0.0,
    )

    let original_curve = view.yoy_ts()
    let watcher = @observe.Node::new()
    watcher.register_with(@observe.Observable::node(view))
    let revision = watcher.verify()
    factory_available.val = false
    @curvebase.TermStructure::update(view)
    assert_true(watcher.verify() > revision)
    assert_true(physical_equal(view.yoy_ts(), original_curve))
    @observe.Settings::set(evaluation_date=Some(today.add_days(1)))
    assert_eq(@curvebase.TermStructure::reference_date(view), today)
    @observe.Settings::set(evaluation_date=Some(today))
    let failed_recalculation = Ok(surface.perform_calculations()) catch {
      error => Err(error)
    }
    assert_true(
      failed_recalculation is Err(YoYPriceSurfaceTestError::FactoryUnavailable),
    )
    assert_true(physical_equal(view.yoy_ts(), original_curve))
    assert_eq(view.cap_price(second, 0.04), 40.0)
    factory_available.val = true
    surface.perform_calculations()
    assert_false(physical_equal(view.yoy_ts(), original_curve))
    assert_eq(view.cap_price(second, 0.04), 40.0)

    let protected_base = view.surface_base()
    let base_date = today.sub_period(lag)
    let end_date = second.sub_period(lag)
    let replacement : &@inflation_term.YoYInflationTermStructure = @curves.InterpolatedYoYInflationCurve::new(
      today,
      [base_date, end_date],
      [0.033, 0.033],
      @time.Monthly,
      day_counter,
    )
    let curve_before_replacement = view.yoy_ts()
    protected_base.set_yoy_ts(replacement)
    let term : &@curvebase.TermStructure = view
    assert_true(physical_equal(view.yoy_ts(), replacement))
    assert_eq(view.base_date(), base_date)
    @testkit.assert_golden(
      view.atm_yoy_rate(second),
      0.033,
      atol=1.0e-12,
      rtol=0.0,
    )
    assert_eq(surface.max_date_checked(), end_date)
    assert_eq(surface.max_date(), end_date)
    assert_eq(term.max_date(), end_date)
    assert_eq(term.max_time(), day_counter.year_fraction(today, end_date))

    // Running the two original stages independently also uses the protected slot.
    surface.intersect()
    assert_true(physical_equal(view.yoy_ts(), replacement))
    assert_eq(surface.max_date_checked(), end_date)
    let data = surface.interpolated_data()
    let (swap_times, _) = view.atm_yoy_swap_time_rates()
    data.atm_yoy_swap_rate_curve_ = @interpolations.interpolate_with_default_update(
      data.interpolator1d_,
      swap_times,
      [0.031, 0.031, 0.031],
    )
    surface.calculate_yoy_term_structure()
    assert_false(physical_equal(view.yoy_ts(), replacement))
    assert_false(physical_equal(view.yoy_ts(), curve_before_replacement))
    assert_eq(surface.max_date(), third.sub_period(lag))
    @testkit.assert_golden(
      view.atm_yoy_rate(second),
      0.031,
      atol=1.0e-10,
      rtol=0.0,
    )

    let objective = @inflation.YoYCapFloorIntersection::new(
      swap_times[1],
      () => data.cap_price_,
      () => data.floor_price_,
    )
    assert_eq(objective.value(0.02), 40.0)
    protected_base.cap_prices_[(0, 1)] = 130.0
    surface.intersect()
    assert_eq(objective.value(0.02), 50.0)

    protected_base.floor_prices_[(1, 1)] = 90.0
    surface.perform_calculations()
    assert_eq(objective.value(0.02), 40.0)
    let rebuilt_crossing = @solvers1d.Brent::new().solve_with_bracket(
      objective, 1.0e-7, 0.03, 0.02, 0.04,
    )
    @testkit.assert_golden(rebuilt_crossing, 0.025, atol=1.0e-7, rtol=0.0)
    @testkit.assert_golden(
      view.atm_yoy_swap_rate(second),
      rebuilt_crossing,
      atol=1.0e-7,
      rtol=0.0,
    )
  })
}

///|
test "Reinstalling a YoY curve preserves its checked maximum date" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let lag = @time.Period::new(3, @time.Months)
    let index = @inflation_term.YoYInflationIndex::new(
      "YoY price surface curve reinstallation",
      @inflation.GenericRegion::new().as_region(),
      false,
      @time.Monthly,
      lag,
      Default::default(),
    )
    let nominal : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    nominal.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let maturities = [1, 2, 3].map(years => {
      @time.Period::new(years, @time.Years)
    })
    let surface = @inflation.InterpolatedYoYCapFloorTermPriceSurface::new(
      0U,
      lag,
      index,
      @inflation_term.Flat,
      nominal,
      day_counter,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Unadjusted,
      [0.02, 0.04],
      [0.0, 0.02],
      maturities,
      @linear_algebra.Matrix::from_rows([
        [350.0, 120.0, 140.0],
        [300.0, 40.0, 60.0],
      ]),
      @linear_algebra.Matrix::from_rows([
        [50.0, 20.0, 40.0],
        [100.0, 80.0, 100.0],
      ]),
    )
    let view : &@inflation.YoYCapFloorTermPriceSurface = surface
    let curve = view.yoy_ts()
    view.surface_base().set_yoy_ts(curve)

    let short_nominal = @yield.InterpolatedDiscountCurve::new(
      [today, today.add_period(maturities[0])],
      [1.0, 1.0],
      day_counter,
    )
    @curvebase.TermStructure::disable_extrapolation(short_nominal)
    nominal.link_to(Some(short_nominal))
    let checked_date = Ok(surface.max_date_checked()) catch {
      error => Err(error)
    }
    match checked_date {
      Err(@base.QlError::Failure(message)) =>
        assert_true(
          message.contains("failed at 2nd alive instrument") &&
          message.contains("bootstrap solver failed"),
          msg=message,
        )
      _ =>
        fail(
          "expected the reinstalled curve to propagate its bootstrap failure",
        )
    }
  })
}

///|
test "YoY explicit recalculation exposes each completed stage after a failure" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let lag = @time.Period::new(3, @time.Months)
    let index = @inflation_term.YoYInflationIndex::new(
      "YoY price surface recalculation",
      @inflation.GenericRegion::new().as_region(),
      false,
      @time.Monthly,
      lag,
      Default::default(),
    )
    let nominal : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    nominal.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let maturities = [1, 2, 3].map(years => {
      @time.Period::new(years, @time.Years)
    })
    let caps = @linear_algebra.Matrix::from_rows([
      [350.0, 120.0, 140.0],
      [300.0, 40.0, 60.0],
    ])
    let floors = @linear_algebra.Matrix::from_rows([
      [50.0, 20.0, 40.0],
      [100.0, 80.0, 100.0],
    ])
    let fail_floor = @ref.Ref(false)
    let fail_swap = @ref.Ref(false)
    let surface = @inflation.InterpolatedYoYCapFloorTermPriceSurface::new(
      0U,
      lag,
      index,
      @inflation_term.Flat,
      nominal,
      day_counter,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Unadjusted,
      [0.02, 0.04],
      [0.0, 0.02],
      maturities,
      caps,
      floors,
      interpolator2d=(times, strikes, prices) => {
        if fail_floor.val {
          if strikes[0] == 0.0 {
            raise YoYPriceSurfaceTestError::FloorFactoryUnavailable
          }
          return @interpolations.Bicubic::interpolate(times, strikes, prices)
        }
        @interpolations.Bilinear::interpolate(times, strikes, prices)
      },
      interpolator1d=@interpolations.InterpolationFactory::without_update_flag((
        times,
        rates,
      ) => {
        if fail_swap.val {
          @base.ql_fail("swap interpolation factory unavailable")
        }
        @interpolations.Linear::interpolate(times, rates)
      }),
    )
    let view : &@inflation.YoYCapFloorTermPriceSurface = surface
    let original_curve = view.yoy_ts()
    let date_nodes = view.atm_yoy_swap_date_rates()
    let time_nodes = view.atm_yoy_swap_time_rates()
    let first = today.add_period(maturities[0])
    let between = first.add_days(182)
    let first_yoy_rate = view.atm_yoy_rate(first)
    let original_mid_cap = view.cap_price(between, 0.03)
    let original_mid_floor = view.floor_price(between, 0.01)

    // Cap installation precedes the floor factory and the ATM node reset.
    fail_floor.val = true
    let floor_failure = Ok(surface.perform_calculations()) catch {
      error => Err(error)
    }
    assert_true(
      floor_failure is Err(YoYPriceSurfaceTestError::FloorFactoryUnavailable),
    )
    let bicubic = @interpolations.Bicubic::interpolate(
      time_nodes.0,
      [0.02, 0.04],
      caps,
    )
    let expected_cap = bicubic.call(
      day_counter.year_fraction(today, between),
      0.03,
    )
    assert_true((expected_cap - original_mid_cap).abs() > 1.0)
    assert_eq(view.cap_price(between, 0.03), expected_cap)
    assert_eq(view.floor_price(between, 0.01), original_mid_floor)
    assert_eq(view.atm_yoy_swap_date_rates(), date_nodes)
    assert_eq(view.atm_yoy_swap_time_rates(), time_nodes)
    assert_true(physical_equal(view.yoy_ts(), original_curve))

    // Both price factories complete before the two-year discount fails.
    fail_floor.val = false
    nominal.link_to(
      Some(
        @yield.InterpolatedDiscountCurve::new(
          [today, first],
          [1.0, 1.0],
          day_counter,
        ),
      ),
    )
    let term : &@curvebase.TermStructure = view
    let checked_date = Ok(surface.max_date_checked()) catch {
      error => Err(error)
    }
    let bootstrap_message = match checked_date {
      Err(@base.QlError::Failure(message)) => message
      _ => fail("expected max_date_checked to propagate the bootstrap failure")
    }
    assert_true(
      bootstrap_message.contains("failed at 2nd alive instrument") &&
      bootstrap_message.contains("bootstrap solver failed"),
      msg=bootstrap_message,
    )
    let checked_time = Ok(term.max_time()) catch { error => Err(error) }
    match checked_time {
      Err(@base.QlError::Failure(message)) =>
        assert_eq(message, bootstrap_message)
      _ => fail("expected max_time to propagate the bootstrap failure")
    }
    assert_true(@base.is_null(surface.max_date()))
    assert_true(@base.is_null(term.max_date()))
    assert_true(physical_equal(view.yoy_ts(), original_curve))
    let discount_failure = Ok(surface.perform_calculations()) catch {
      error => Err(error)
    }
    match discount_failure {
      Err(@base.QlError::Requirement(message)) =>
        assert_true(message.contains("past max curve time"))
      _ => fail("expected the two-year nominal discount to fail")
    }
    assert_eq(view.atm_yoy_swap_date_rates(), ([], []))
    assert_eq(view.atm_yoy_swap_time_rates(), ([], []))
    assert_eq(view.cap_price(between, 0.03), original_mid_cap)
    assert_eq(view.floor_price(between, 0.01), original_mid_floor)
    assert_eq(view.atm_yoy_swap_rate(first), time_nodes.1[0])
    assert_true(physical_equal(view.yoy_ts(), original_curve))

    // The rebuilt ATM nodes are visible even if their interpolator fails.
    let steeper_nominal = @yield.FlatForward::with_rate(
      today, 0.10, day_counter,
    )
    nominal.link_to(Some(steeper_nominal))
    let original_end = today.add_period(maturities[2]).sub_period(lag)
    assert_eq(surface.max_date_checked(), original_end)
    assert_eq(term.max_time(), day_counter.year_fraction(today, original_end))
    fail_swap.val = true
    let swap_failure = Ok(surface.perform_calculations()) catch {
      error => Err(error)
    }
    assert_true(
      swap_failure
      is Err(@base.QlError::Failure("swap interpolation factory unavailable")),
    )
    let (new_times, new_rates) = view.atm_yoy_swap_time_rates()
    let (new_dates, new_date_rates) = view.atm_yoy_swap_date_rates()
    let discount = @yield.YieldTermStructure::discount_time(
      steeper_nominal, 1.0,
    )
    let fallback = 0.02 - 100.0 / (discount * 10000.0) + 0.001
    assert_eq(new_times, time_nodes.0)
    assert_eq(new_dates, date_nodes.0)
    assert_eq(new_rates, new_date_rates)
    @testkit.assert_golden(new_rates[0], fallback, atol=1.0e-12, rtol=0.0)
    assert_true((new_rates[0] - time_nodes.1[0]).abs() > 1.0e-4)
    assert_eq(view.atm_yoy_swap_rate(first), time_nodes.1[0])
    assert_true(physical_equal(view.yoy_ts(), original_curve))

    // A nominal reference date too far in the past makes the helpers invalid
    // after successful ATM swap interpolation and before a curve is installed.
    fail_swap.val = false
    nominal.link_to(
      Some(
        @yield.FlatForward::with_rate(
          today.sub_period(maturities[1]),
          0.10,
          day_counter,
        ),
      ),
    )
    let helper_failure = Ok(surface.perform_calculations()) catch {
      error => Err(error)
    }
    assert_true(helper_failure is Err(@base.QlError::_))
    @testkit.assert_golden(
      view.atm_yoy_swap_rate(first),
      fallback,
      atol=1.0e-12,
      rtol=0.0,
    )
    assert_true(physical_equal(view.yoy_ts(), original_curve))

    // A smaller reference-date difference allows bootstrap but fails the
    // repricing comparison at the surface's annual maturities.
    let nominal_reference = @time.Date::new(2024, 12, 1)
    nominal.link_to(
      Some(@yield.FlatForward::with_rate(nominal_reference, 0.10, day_counter)),
    )
    let repricing_failure = Ok(surface.perform_calculations()) catch {
      error => Err(error)
    }
    match repricing_failure {
      Err(@base.QlError::Requirement(message)) =>
        assert_true(message.contains("could not reprice helper 0"))
      _ =>
        fail(
          "expected the bootstrapped helper to fail the surface repricing check",
        )
    }
    let new_curve = view.yoy_ts()
    assert_false(physical_equal(new_curve, original_curve))
    assert_eq(
      @curvebase.TermStructure::reference_date(new_curve),
      nominal_reference,
    )
    assert_eq(view.base_date(), nominal_reference.sub_period(lag))
    let max_date = nominal_reference.add_period(maturities[2]).sub_period(lag)
    assert_eq(@curvebase.TermStructure::max_date(view), max_date)
    assert_eq(surface.max_date_checked(), max_date)
    let new_yoy_rate = view.atm_yoy_rate(first)
    assert_eq(
      new_yoy_rate,
      new_curve.yoy_rate(first.sub_period(lag), extrapolate=true),
    )
    assert_true((new_yoy_rate - first_yoy_rate).abs() > 1.0e-4)

    nominal.link_to(Some(steeper_nominal))
    surface.perform_calculations()
    assert_eq(view.base_date(), today.sub_period(lag))
    assert_false(physical_equal(view.yoy_ts(), new_curve))
    @testkit.assert_golden(
      view.atm_yoy_swap_rate(first),
      fallback,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
priv struct DerivedYoYPriceSurface {
  base : @inflation.YoYCapFloorTermPriceSurfaceBase
  data : @inflation.InterpolatedYoYCapFloorTermPriceSurfaceData
}

///|
impl @observe.Observable for DerivedYoYPriceSurface with fn node(self) {
  self.base.term_structure_.node
}

///|
impl @curvebase.TermStructure for DerivedYoYPriceSurface with fn base(self) {
  self.base.term_structure_
}

///|
impl @curvebase.TermStructure for DerivedYoYPriceSurface with fn max_date(self) {
  self.base.max_date_checked() catch {
    _ => @base.null()
  }
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn surface_base(
  self,
) {
  self.base
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn yoy_ts(
  self,
) {
  self.base.yoy_ts()
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn atm_yoy_swap_date_rates(
  self,
) {
  let (dates, rates) = self.base.atm_yoy_swap_date_rates_
  (dates.copy(), rates.copy())
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn atm_yoy_swap_time_rates(
  self,
) {
  let (times, rates) = self.base.atm_yoy_swap_time_rates_
  (times.copy(), rates.copy())
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn base_date(
  self,
) {
  @inflation_term.InflationTermStructure::base_date(
    @inflation.YoYCapFloorTermPriceSurface::yoy_ts(self),
  )
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn atm_yoy_swap_rate(
  self,
  date,
  extrapolate?,
) {
  self.data.atm_yoy_swap_rate_curve_.call(
    @curvebase.TermStructure::time_from_reference(self, date),
    allow_extrapolation=extrapolate.unwrap_or(true),
  )
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn atm_yoy_rate(
  self,
  date,
  obs_lag?,
  extrapolate?,
) {
  let curve = @inflation.YoYCapFloorTermPriceSurface::yoy_ts(self)
  curve.yoy_rate(
    date.sub_period(obs_lag.unwrap_or(self.base.observation_lag_)),
    extrapolate=extrapolate.unwrap_or(true),
  )
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn price(
  self,
  date,
  strike,
) {
  if strike >
    @inflation.YoYCapFloorTermPriceSurface::atm_yoy_swap_rate(self, date) {
    @inflation.YoYCapFloorTermPriceSurface::cap_price(self, date, strike)
  } else {
    @inflation.YoYCapFloorTermPriceSurface::floor_price(self, date, strike)
  }
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn cap_price(
  self,
  date,
  strike,
) {
  let time = @curvebase.TermStructure::time_from_reference(self, date)
  @base.ql_wrap(() => self.data.cap_price_.call(time, strike))
}

///|
impl @inflation.YoYCapFloorTermPriceSurface for DerivedYoYPriceSurface with fn floor_price(
  self,
  date,
  strike,
) {
  let time = @curvebase.TermStructure::time_from_reference(self, date)
  @base.ql_wrap(() => self.data.floor_price_.call(time, strike))
}

///|
test "Downstream YoY surface reuses prices, the intersection objective, and bootstrap independently" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let lag = @time.Period::new(3, @time.Months)
    let index = @inflation_term.YoYInflationIndex::new(
      "Derived YoY price surface",
      @inflation.GenericRegion::new().as_region(),
      false,
      @time.Monthly,
      lag,
      Default::default(),
    )
    let nominal : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    nominal.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let base = @inflation.YoYCapFloorTermPriceSurfaceBase::new(
      0U,
      lag,
      index,
      @inflation_term.Flat,
      nominal,
      day_counter,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Unadjusted,
      [0.02, 0.04],
      [0.0, 0.02],
      [@time.Period::new(1, @time.Years), @time.Period::new(2, @time.Years)],
      @linear_algebra.Matrix::from_rows([[120.0, 140.0], [40.0, 60.0]]),
      @linear_algebra.Matrix::from_rows([[20.0, 40.0], [80.0, 100.0]]),
    )
    let data = @inflation.InterpolatedYoYCapFloorTermPriceSurfaceData::new(interpolator2d=(
      times,
      strikes,
      prices,
    ) => @interpolations.Bilinear::interpolate(times, strikes, prices))
    let derived : DerivedYoYPriceSurface = { base, data, }
    let view : &@inflation.YoYCapFloorTermPriceSurface = derived
    data.intersect(view)
    let missing_curve = Ok(view.yoy_ts()) catch { error => Err(error) }
    assert_true(missing_curve is Err(@base.QlError::Failure(_)))
    let (times, rates) = view.atm_yoy_swap_time_rates()
    assert_eq(times, [1.0, 2.0])
    assert_eq(view.atm_yoy_swap_date_rates().1, rates)

    let objective = @inflation.YoYCapFloorIntersection::new(
      times[0],
      () => data.cap_price_,
      () => data.floor_price_,
    )
    let cap_at_low_strike = data.cap_price_.call(times[0], 0.0)
    let floor_at_low_strike = data.floor_price_.call(times[0], 0.0)
    assert_eq(objective.value(0.0), cap_at_low_strike - floor_at_low_strike)
    let crossing = @solvers1d.Brent::new().solve_with_bracket(
      objective, 1.0e-7, 0.03, 0.02, 0.04,
    )
    @testkit.assert_golden(crossing, rates[0], atol=1.0e-7, rtol=0.0)

    assert_eq(objective.value(0.02), 40.0)
    data.cap_price_ = (data.interpolator2d_)(
      base.maturity_times_,
      base.cap_strikes_,
      @linear_algebra.Matrix::from_rows([[130.0, 140.0], [40.0, 60.0]]),
    )
    assert_eq(objective.value(0.02), 50.0)
    data.floor_price_ = (data.interpolator2d_)(
      base.maturity_times_,
      base.floor_strikes_,
      @linear_algebra.Matrix::from_rows([[20.0, 40.0], [85.0, 100.0]]),
    )
    assert_eq(objective.value(0.02), 45.0)
    data.intersect(view)
    assert_eq(objective.value(0.02), 40.0)

    let first = today.add_period(base.maturities_[0])
    assert_eq(view.cap_price(first, 0.04), 40.0)
    assert_eq(view.floor_price(first, 0.0), 20.0)
    assert_eq(data.atm_yoy_swap_rate_curve_.call(times[0]), rates[0])
    let custom_rate = 0.035
    data.atm_yoy_swap_rate_curve_ = @interpolations.interpolate_with_default_update(
      data.interpolator1d_,
      times,
      [custom_rate, custom_rate],
    )
    assert_eq(view.atm_yoy_swap_rate(first), custom_rate)
    @inflation.calculate_yoy_term_structure(view)
    @testkit.assert_golden(
      view.atm_yoy_rate(first),
      custom_rate,
      atol=1.0e-10,
      rtol=0.0,
    )
    assert_eq(view.base_date(), today.sub_period(lag))
    assert_eq(view.atm_yoy_swap_time_rates().1, rates)
  })
}
