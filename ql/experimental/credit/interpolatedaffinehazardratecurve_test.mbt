///|
test "Affine hazard curve honors its configured interpolation factory" {
  @observe.with_saved_settings(fn() raise {
    let reference = @time.Date::new(2026, 1, 1)
    let dates = [reference, reference.add_days(365), reference.add_days(730)]
    let factory = @interpolations.InterpolationFactory::with_update_flag((
      times,
      rates,
      update,
    ) => @interpolations.BackwardFlat::interpolate(times, rates, update~))
    let curve = @credit.AffineHazardRate::curve(
      dates,
      [0.01, 0.03, 0.05],
      @daycounters.Actual365Fixed::new().to_day_counter(),
      @onefactormodels.Vasicek::new(),
      jumps=[@quotes.make_quote_handle(0.8)],
      jump_dates=[reference.add_days(30)],
      interpolator=factory,
    )
    assert_eq(curve.max_date(), dates[2])
    assert_eq(curve.hazard_rates(), [0.01, 0.03, 0.05])
    assert_true(
      (@credit_ts.DefaultProbabilityTermStructure::hazard_rate(
        curve,
        dates[1],
        extrapolate=true,
      ) -
      0.03).abs() <
      1.0e-12,
    )
    let base : &@credit_ts.DefaultProbabilityTermStructure = curve
    assert_eq(base.hazard_rate_time(0.5), 0.03)
    let conditional = @credit.OneFactorAffineSurvival::conditional_survival_probability_time(
      curve, 0.0, 0.5, 0.0,
    )
    assert_true(
      (base.survival_probability_time(0.5) - 0.8 * conditional).abs() < 1.0e-12,
    )
  })
}
