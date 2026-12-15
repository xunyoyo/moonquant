///|
test "Heston forward equity drift with and without leverage" {
  let today = @time.Date::new(2004, 3, 28)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
  )
  dividend.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)),
  )
  let process = @heston.HestonProcess::new(
    risk_free,
    dividend,
    @quotes.make_quote_handle(100.0),
    0.04,
    1.0,
    0.03,
    0.4,
    -0.6,
  )
  let leverage = @equityfx.LocalConstantVol::new(today, 1.4, day_counter)
  let unit_leverage = @equityfx.LocalConstantVol::new(today, 1.0, day_counter)
  let layout = @grid.FdmLinearOpLayout::new([4, 3])
  let transformations : Array[@models.TransformationType] = [Plain, Power, Log]
  for transform in transformations {
    let variance_bounds = if transform == Log {
      (@math.ln(0.04), @math.ln(0.16))
    } else {
      (0.04, 0.12)
    }
    let mesher = @grid.UniformGridMesher::new(layout, [
      (3.8, 5.0),
      variance_bounds,
    ])
    let bare = @models.FdmHestonFwdOp::new(
      mesher,
      process,
      type_=transform,
      mixing_factor=0.75,
    )
    let scaled = @models.FdmHestonFwdOp::new(
      mesher,
      process,
      type_=transform,
      leverage_fct=Some(leverage),
      mixing_factor=0.75,
    )
    let unit = @models.FdmHestonFwdOp::new(
      mesher,
      process,
      type_=transform,
      leverage_fct=Some(unit_leverage),
      mixing_factor=0.75,
    )
    bare.set_time(0.25, 0.75)
    scaled.set_time(0.25, 0.75)
    unit.set_time(0.25, 0.75)

    // The second equity derivative of x vanishes, and its first derivative is one.
    // Interior variance rows exclude the zero-flux correction.
    let x = mesher.locations(0)
    let variance = mesher.locations(1)[4]
    let (half_variance, correlation_drift) = match transform {
      Plain => (0.5 * variance, -0.6 * (0.75 * 0.4))
      Power => (0.5 * variance, -0.6 * 2.0 * 1.0 * 0.03 / (0.75 * 0.4))
      Log => (0.5 * @math.exp(variance), 0.0)
    }
    let bare_equity = bare.apply_direction(0, x)
    let scaled_equity = scaled.apply_direction(0, x)
    for index in 4..<8 {
      @testkit.assert_golden(
        bare_equity[index],
        -0.05 + 0.02 + correlation_drift + half_variance,
        atol=1.0e-12,
        rtol=0.0,
      )
      @testkit.assert_golden(
        scaled_equity[index],
        -0.05 + 0.02 + correlation_drift * 1.4 + half_variance * (1.4 * 1.4),
        atol=1.0e-12,
        rtol=0.0,
      )
    }

    // Unit leverage produces the same operator, including both variance boundaries.
    let values = x.mul_checked(mesher.locations(1))
    let bare_values = bare.apply(values)
    let unit_values = unit.apply(values)
    for index in 0..<values.length() {
      @testkit.assert_golden(
        unit_values[index],
        bare_values[index],
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  }
}
