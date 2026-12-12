///|
priv suberror CPIPriceSurfaceTestError {
  DuplicateTime
}

///|
test "CPI price surface preserves overlapping quotes and recalculates parity prices" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    let base_date = @time.Date::new(2024, 12, 1)
    let last_fixing_date = @time.Date::new(2026, 12, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let zero_curve = @curves.InterpolatedZeroInflationCurve::new(
      today,
      [base_date, last_fixing_date],
      [0.03, 0.03],
      @time.Monthly,
      dc,
    )
    let inflation_handle : @observe.Handle[
      &@inflation_term.ZeroInflationTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    inflation_handle.link_to(Some(zero_curve))
    let lag = @time.Period::new(1, @time.Months)
    let index = @inflation_term.ZeroInflationIndex::new(
      "CPI price surface regression",
      @inflation.GenericRegion::new().as_region(),
      false,
      @time.Monthly,
      lag,
      Default::default(),
      term_structure=inflation_handle,
    )
    @curvebase.Index::add_fixing(index, base_date, 100.0)
    defer (@curvebase.Index::clear_fixings(index) catch { _ => () })

    let discount_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount_handle.link_to(Some(@yield.FlatForward::with_rate(today, 0.0, dc)))
    let cap_prices = @linear_algebra.Matrix::from_rows([
      [10.0, 20.0],
      [8.0, 16.0],
    ])
    let floor_prices = @linear_algebra.Matrix::from_rows([
      [7.0, 14.0],
      [9.0, 18.0],
    ])
    let tenor = @time.Period::new(12, @time.Months)
    let factory_results : Array[@interpolations.Interpolation2D] = []
    let surface = @inflation.InterpolatedCPICapFloorTermPriceSurface::new(
      100.0,
      0.025,
      lag,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Unadjusted,
      dc,
      index,
      @inflation_term.AsIndex,
      discount_handle,
      [0.03, 0.04],
      [0.02, 0.03],
      [tenor, @time.Period::new(24, @time.Months)],
      cap_prices,
      floor_prices,
      interpolator=(times, strikes, prices) => {
        let result = @interpolations.Bilinear::interpolate(
          times, strikes, prices,
        )
        factory_results.push(result)
        result
      },
    )
    let factory_error = Ok(
      @inflation.InterpolatedCPICapFloorTermPriceSurface::new(
        100.0,
        0.025,
        lag,
        @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
        @time.Unadjusted,
        dc,
        index,
        @inflation_term.AsIndex,
        discount_handle,
        [0.03, 0.04],
        [0.02, 0.03],
        [tenor, @time.Period::new(24, @time.Months)],
        @linear_algebra.Matrix::from_rows([[10.0, 20.0], [8.0, 16.0]]),
        @linear_algebra.Matrix::from_rows([[7.0, 14.0], [9.0, 18.0]]),
        interpolator=(_, _, _) => raise CPIPriceSurfaceTestError::DuplicateTime,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(factory_error is Err(CPIPriceSurfaceTestError::DuplicateTime))
    let view : &@inflation.CPICapFloorTermPriceSurface = surface
    let expiry = view.cpi_option_date_from_tenor(tenor)
    assert_eq(factory_results.length(), 2)
    for result in factory_results {
      assert_false(result.allows_extrapolation())
      result.enable_extrapolation()
      result.disable_extrapolation()
    }
    let t = @curvebase.TermStructure::time_from_reference(view, expiry)
    assert_eq(
      view.cap_price(expiry, 0.05),
      factory_results[0].call(t, 0.05, allow_extrapolation=true),
    )
    assert_eq(
      view.floor_price(expiry, 0.01),
      factory_results[1].call(t, 0.01, allow_extrapolation=true),
    )
    assert_true(expiry == @time.Date::new(2026, 1, 2))
    assert_true(view.min_date() == expiry)
    assert_true(view.base_date() == base_date)
    assert_eq(view.strikes(), [0.02, 0.03, 0.04])
    let atm = view.atm_rate(expiry)
    assert_true((atm - 0.03).abs() < 1.0e-12)
    assert_eq(view.atm_rate(today), 0.025)

    cap_prices[(0, 0)] = 100.0
    let cap_snapshot = view.cap_prices()
    cap_snapshot[(0, 0)] = 200.0
    assert_eq(view.cap_price_tenor(tenor, 0.03), 10.0)
    assert_eq(surface.floor_price(expiry, 0.03), 9.0)
    assert_eq(view.price_tenor(tenor, 0.02), 7.0)
    assert_eq(view.price_tenor(tenor, 0.04), 8.0)
    assert_eq(view.price(expiry, atm), view.floor_price(expiry, atm))
    // The parity exponent is the raw period length (12 months).
    let cap_parity = @core_math.pow(1.0 + atm, 12.0) -
      @core_math.pow(1.02, 12.0)
    let floor_parity = @core_math.pow(1.04, 12.0) -
      @core_math.pow(1.0 + atm, 12.0)
    assert_true(
      (view.cap_price(expiry, 0.02) - (7.0 + cap_parity)).abs() < 1.0e-12,
    )
    assert_true(
      (view.floor_price(expiry, 0.04) - (8.0 + floor_parity)).abs() < 1.0e-12,
    )
    assert_true(view.cap_price(expiry, 0.05) < view.cap_price(expiry, 0.04))

    let new_discount = @yield.FlatForward::with_rate(today, 0.02, dc)
    discount_handle.link_to(Some(new_discount))
    surface.perform_calculations()
    let updated = view.cap_price(expiry, 0.02)
    assert_true(
      (updated - (7.0 + cap_parity * new_discount.discount(expiry))).abs() <
      1.0e-12,
    )
    assert_eq(view.cap_price(expiry, 0.03), 10.0)
    discount_handle.reset()
    let failed = Ok(surface.perform_calculations()) catch {
      error => Err(error)
    }
    assert_true(failed is Err(@base.Requirement("Yts is empty!!!")))
    assert_true(
      @base.is_null(surface.interpolated_data().cap_price_grid()[(0, 0)]),
    )
    assert_true(
      @base.is_null(surface.interpolated_data().floor_price_grid()[(0, 0)]),
    )
    assert_true(
      @base.is_null(
        surface.interpolated_data().cap_interpolation_.z_data()[(0, 0)],
      ),
    )
    assert_true(
      @base.is_null(
        surface.interpolated_data().floor_interpolation_.z_data()[(0, 0)],
      ),
    )
    assert_true(@base.is_null(view.cap_price(expiry, 0.02)))
  })
}

///|
struct DerivedInterpolatedCpiSurface {
  wrapped : InterpolatedCPICapFloorTermPriceSurface
  data : InterpolatedCPICapFloorTermPriceSurfaceData
}

///|
impl @observe.Observable for DerivedInterpolatedCpiSurface with fn node(self) {
  @observe.Observable::node(self.wrapped)
}

///|
impl @curvebase.TermStructure for DerivedInterpolatedCpiSurface with fn base(
  self,
) {
  @curvebase.TermStructure::base(self.wrapped)
}

///|
impl @curvebase.TermStructure for DerivedInterpolatedCpiSurface with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self.wrapped)
}

///|
impl CPICapFloorTermPriceSurface for DerivedInterpolatedCpiSurface with fn surface_base(
  self,
) {
  self.wrapped.surface_base_
}

///|
impl CPICapFloorTermPriceSurface for DerivedInterpolatedCpiSurface with fn cpi_option_date_from_tenor(
  self,
  tenor,
) raise @base.QlError {
  self.wrapped
  .cpi_option_date_from_tenor(tenor)
  .add_period(@time.Period::new(1, @time.Days))
}

///|
impl CPICapFloorTermPriceSurface for DerivedInterpolatedCpiSurface with fn price(
  self,
  date,
  strike,
) raise @base.QlError {
  interpolated_cpi_price(self, date, strike)
}

///|
impl CPICapFloorTermPriceSurface for DerivedInterpolatedCpiSurface with fn cap_price(
  self,
  date,
  strike,
) raise @base.QlError {
  self.data.cap_price(self, date, strike) + 1.0
}

///|
impl CPICapFloorTermPriceSurface for DerivedInterpolatedCpiSurface with fn floor_price(
  self,
  date,
  strike,
) raise @base.QlError {
  self.data.floor_price(self, date, strike) - 1.0
}

///|
test "derived CPI surface reuse dispatches overridden prices and tenor conversion" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    let base_date = @time.Date::new(2024, 12, 1)
    let last_fixing_date = @time.Date::new(2027, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let zero_curve = @curves.InterpolatedZeroInflationCurve::new(
      today,
      [base_date, last_fixing_date],
      [0.03, 0.03],
      @time.Monthly,
      dc,
    )
    let inflation_handle : @observe.Handle[
      &@inflation_term.ZeroInflationTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    inflation_handle.link_to(Some(zero_curve))
    let lag = @time.Period::new(1, @time.Months)
    let index = @inflation_term.ZeroInflationIndex::new(
      "CPI derived surface",
      @inflation.GenericRegion::new().as_region(),
      false,
      @time.Monthly,
      lag,
      Default::default(),
      term_structure=inflation_handle,
    )
    @curvebase.Index::add_fixing(index, base_date, 100.0)
    defer (@curvebase.Index::clear_fixings(index) catch { _ => () })
    let discount_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount_handle.link_to(Some(@yield.FlatForward::with_rate(today, 0.0, dc)))
    let wrapped = @inflation.InterpolatedCPICapFloorTermPriceSurface::new(
      100.0,
      0.025,
      lag,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Unadjusted,
      dc,
      index,
      @inflation_term.AsIndex,
      discount_handle,
      [0.03, 0.04],
      [0.02, 0.03],
      [@time.Period::new(12, @time.Months), @time.Period::new(24, @time.Months)],
      @linear_algebra.Matrix::from_rows([[10.0, 20.0], [8.0, 16.0]]),
      @linear_algebra.Matrix::from_rows([[7.0, 14.0], [9.0, 18.0]]),
    )
    let derived : DerivedInterpolatedCpiSurface = {
      wrapped,
      data: @inflation.InterpolatedCPICapFloorTermPriceSurfaceData::new(),
    }
    let parent : &@inflation.CPICapFloorTermPriceSurface = derived
    @inflation.perform_interpolated_cpi_price_calculations(parent, derived.data)
    let date = @time.Date::new(2026, 1, 3)
    let aligned_date = date.sub_period(@time.Period::new(1, @time.Days))
    let inherited_cap = wrapped.cap_price(aligned_date, 0.04)
    assert_eq(parent.cap_price(date, 0.04), inherited_cap + 1.0)
    assert_eq(parent.price(date, 0.04), inherited_cap + 1.0)
    assert_eq(
      parent.floor_price(date, 0.02),
      wrapped.floor_price(aligned_date, 0.02) - 1.0,
    )
    assert_eq(
      parent.price(date, 0.02),
      wrapped.floor_price(aligned_date, 0.02) - 1.0,
    )
    assert_true(
      parent.cpi_option_date_from_tenor(@time.Period::new(12, @time.Months)) ==
      @time.Date::new(2026, 1, 3),
    )
    let derived_state = derived.data
    @inflation.perform_interpolated_cpi_price_calculations(
      parent, derived_state,
    )
    assert_true(derived_state.cap_price_grid().rows() == 3)

    let protected_base = @inflation.CPICapFloorTermPriceSurface::surface_base(
      parent,
    )
    let alternate_index = @inflation_term.ZeroInflationIndex::new(
      "CPI derived surface alternate history",
      @inflation.GenericRegion::new().as_region(),
      false,
      @time.Monthly,
      lag,
      Default::default(),
      term_structure=inflation_handle,
    )
    @curvebase.Index::add_fixing(alternate_index, base_date, 200.0)
    @curvebase.Index::add_fixing(
      alternate_index,
      @time.Date::new(2025, 1, 1),
      201.0,
    )
    defer (@curvebase.Index::clear_fixings(alternate_index) catch { _ => () })
    let alternate_discount = @yield.FlatForward::with_rate(today, 0.02, dc)
    let alternate_discount_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    alternate_discount_handle.link_to(Some(alternate_discount))
    let prior_parity_price = derived_state.cap_price_grid()[(0, 0)]

    let times = protected_base.maturity_times_
    let cap_quotes = @interpolations.Bilinear::interpolate(
      times,
      protected_base.cap_strikes_,
      protected_base.cap_prices_,
    )
    let floor_quotes = @interpolations.Bilinear::interpolate(
      times,
      protected_base.floor_strikes_,
      protected_base.floor_prices_,
    )
    assert_eq(cap_quotes.call(times[0], 0.03), 10.0)
    assert_eq(floor_quotes.call(times[0], 0.03), 9.0)
    let new_caps = @linear_algebra.Matrix::from_rows([[11.0, 22.0], [8.0, 16.0]])
    let new_floors = @linear_algebra.Matrix::from_rows([
      [7.0, 14.0],
      [10.0, 20.0],
    ])
    protected_base.set_cap_prices(new_caps)
    protected_base.set_floor_prices(new_floors)
    new_caps[(0, 0)] = 99.0
    new_floors[(1, 0)] = 99.0
    assert_eq(cap_quotes.call(times[0], 0.03), 11.0)
    assert_eq(floor_quotes.call(times[0], 0.03), 10.0)

    protected_base.set_zero_inflation_index(alternate_index)
    protected_base.set_nominal_ts(alternate_discount_handle)
    protected_base.set_cap_strikes([0.035, 0.045])
    protected_base.set_floor_strikes([0.02, 0.035])
    protected_base.set_maturities([
      @time.Period::new(12, @time.Months),
      @time.Period::new(23, @time.Months),
    ])
    protected_base.set_maturity_times([99.0])
    protected_base.set_strikes([0.02, 0.035, 0.045])
    assert_eq(protected_base.maturity_times_, [99.0])
    let mut factory_calls = 0
    derived_state.set_interpolator((times, strikes, prices) => {
      factory_calls += 1
      @interpolations.Bilinear::interpolate(times, strikes, prices)
    })
    derived_state.set_cap_price_grid(
      @linear_algebra.Matrix::from_rows([[1.0, 2.0], [3.0, 4.0], [5.0, 6.0]]),
    )
    derived_state.set_floor_price_grid(
      @linear_algebra.Matrix::from_rows([[6.0, 5.0], [4.0, 3.0], [2.0, 1.0]]),
    )
    assert_eq(derived_state.cap_interpolation_.z_data()[(0, 0)], 1.0)
    assert_eq(derived_state.floor_interpolation_.z_data()[(0, 0)], 6.0)
    let cap_input = @interpolations.Bilinear::interpolate(
      [1.0, 2.0],
      [0.02, 0.03, 0.04],
      derived_state.cap_price_grid(),
    )
    let floor_input = @interpolations.Bilinear::interpolate(
      [1.0, 2.0],
      [0.02, 0.03, 0.04],
      derived_state.floor_price_grid(),
    )
    floor_input.enable_extrapolation()
    derived_state.set_cap_interpolation(cap_input)
    derived_state.set_floor_interpolation(floor_input)
    cap_input.enable_extrapolation()
    floor_input.disable_extrapolation()
    let cap_outside = Ok(derived_state.cap_price(parent, aligned_date, 0.05)) catch {
      error => Err(error)
    }
    assert_true(cap_outside is Err(@base.Requirement(_)))
    let t = @curvebase.TermStructure::time_from_reference(parent, aligned_date)
    assert_eq(
      derived_state.floor_price(parent, aligned_date, 0.05),
      floor_input.call(t, 0.05, allow_extrapolation=true),
    )
    derived_state.cap_interpolation_.enable_extrapolation()
    derived_state.floor_interpolation_.disable_extrapolation()
    cap_input.disable_extrapolation()
    floor_input.enable_extrapolation()
    assert_true(derived_state.cap_interpolation_.allows_extrapolation())
    assert_false(derived_state.floor_interpolation_.allows_extrapolation())
    assert_eq(derived_state.cap_price_grid()[(0, 0)], 1.0)
    assert_eq(derived_state.floor_price_grid()[(0, 0)], 6.0)
    assert_true(
      (derived_state.cap_price(parent, @time.Date::new(2026, 1, 2), 0.02) - 1.0).abs() <
      1.0e-12,
    )
    assert_eq(derived_state.floor_price(parent, aligned_date, 0.02), 6.0)
    protected_base.set_interpolation_type(@inflation_term.Flat)
    @inflation.perform_interpolated_cpi_price_calculations(
      parent, derived_state,
    )
    let flat_parity_price = derived_state.cap_price_grid()[(0, 0)]
    let flat_atm = parent.atm_rate(date)
    let discount = alternate_discount.discount(date)
    let expected_cap = 7.0 +
      @core_math.pow(1.0 + flat_atm, 12.0) * discount -
      @core_math.pow(1.02, 12.0) * discount
    assert_true((flat_parity_price - expected_cap).abs() < 1.0e-12)
    assert_eq(
      @yield.YieldTermStructure::discount(discount_handle.get(), date),
      1.0,
    )
    protected_base.set_interpolation_type(@inflation_term.Linear)
    @inflation.perform_interpolated_cpi_price_calculations(
      parent, derived_state,
    )
    assert_eq(factory_calls, 4)
    assert_true(
      @inflation_term.InflationIndex::family_name(parent.zero_inflation_index()) ==
      "CPI derived surface alternate history",
    )
    assert_true(protected_base.interpolation_type_ == @inflation_term.Linear)
    assert_true(protected_base.maturity_times_.length() == 2)
    assert_true(protected_base.maturity_times_[0] != 99.0)
    assert_true(
      (derived_state.cap_price_grid()[(0, 0)] - prior_parity_price).abs() >
      1.0e-6,
    )
    assert_true(
      (derived_state.cap_price_grid()[(0, 0)] - flat_parity_price).abs() >
      1.0e-6,
    )
    assert_eq(parent.cap_strikes(), [0.035, 0.045])
    assert_eq(parent.floor_strikes(), [0.02, 0.035])
    assert_eq(parent.strikes(), [0.02, 0.035, 0.045])
    assert_eq(parent.maturities()[1].length(), 23)
    assert_eq(parent.cap_price(date, 0.035), 12.0)
    assert_eq(parent.floor_price(date, 0.035), 9.0)
    let cap_grid = derived_state.cap_price_grid()
    cap_grid[(1, 0)] = 15.0
    derived_state.set_cap_price_grid(cap_grid)
    cap_grid[(1, 0)] = 99.0
    assert_eq(parent.cap_price(date, 0.035), 16.0)
    let floor_grid = derived_state.floor_price_grid()
    floor_grid[(1, 0)] = 20.0
    derived_state.set_floor_price_grid(floor_grid)
    floor_grid[(1, 0)] = 99.0
    assert_eq(parent.floor_price(date, 0.035), 19.0)

    for fail_at in 1..<=2 {
      let mut calls = 0
      derived_state.set_interpolator((times, strikes, prices) => {
        calls += 1
        if calls == fail_at {
          raise CPIPriceSurfaceTestError::DuplicateTime
        }
        @interpolations.Bilinear::interpolate(times, strikes, prices)
      })
      let result = Ok(
        @inflation.perform_interpolated_cpi_price_calculations(
          parent, derived_state,
        ),
      ) catch {
        error => Err(error)
      }
      assert_true(result is Err(CPIPriceSurfaceTestError::DuplicateTime))
      assert_eq(calls, fail_at)
    }
  })
}
