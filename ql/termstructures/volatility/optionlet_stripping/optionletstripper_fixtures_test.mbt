// Ported from QuantLib v1.44 test-suite/optionletstripper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2007, 2008 Laurent Hoffmann
// Copyright (C) 2015, 2016 Michael von den Driesch
// Copyright (C) 2026 Kyrylo Protsenko

///|
priv struct StrippingMarket {
  today : @time.Date
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  tenors : Array[@time.Period]
  strikes : Array[Double]
  vols : @linear_algebra.Matrix
  surface : @capfloor_vol.CapFloorTermVolSurface
  forwarding : @observe.Handle[&@yield.YieldTermStructure]
  discount : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn stripping_target_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
}

///|
fn stripping_years(n : Int32) -> @time.Period {
  @time.Period::new(n, @time.Years)
}

///|
fn stripping_months(n : Int32) -> @time.Period {
  @time.Period::new(n, @time.Months)
}

///|
fn stripping_market_tenors() -> Array[@time.Period] {
  [
    stripping_years(1),
    stripping_months(18),
    stripping_years(2),
    stripping_years(3),
    stripping_years(4),
    stripping_years(5),
    stripping_years(6),
    stripping_years(7),
    stripping_years(8),
    stripping_years(9),
    stripping_years(10),
    stripping_years(12),
    stripping_years(15),
    stripping_years(20),
    stripping_years(25),
    stripping_years(30),
  ]
}

///|
fn stripping_flat_curve(
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  rate : Double,
) -> @yield.FlatForward raise @base.QlError {
  @yield.FlatForward::with_settlement_days_rate(0, calendar, rate, day_counter)
}

///|
fn stripping_yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn stripping_surface(
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  tenors : Array[@time.Period],
  strikes : Array[Double],
  vols : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
) -> @capfloor_vol.CapFloorTermVolSurface raise @base.QlError {
  @capfloor_vol.CapFloorTermVolSurface::with_settlement_days_volatilities(
    settlement_days,
    calendar,
    convention,
    tenors,
    strikes,
    vols,
    day_counter~,
  )
}

///|
fn stripping_atm_curve(
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  tenors : Array[@time.Period],
  vols : Array[Double],
  day_counter : @time.DayCounter,
) -> @observe.Handle[@capfloor_vol.CapFloorTermVolCurve] raise @base.QlError {
  let curve = @capfloor_vol.CapFloorTermVolCurve::with_settlement_days_handles(
    settlement_days,
    calendar,
    convention,
    tenors,
    vols.map(@quotes.make_quote_handle),
    day_counter~,
  )
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn stripping_adapter(
  source : &@optionlet_stripping.StrippedOptionletBase,
  extrapolate~ : Bool = true,
) -> @observe.Handle[&@optionlet.OptionletVolatilityStructure] raise @base.QlError {
  let adapter = @optionlet_stripping.StrippedOptionletAdapter::new(source)
  if extrapolate {
    @curvebase.TermStructure::enable_extrapolation(adapter)
  }
  let handle : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  handle.link_to(Some(adapter))
  handle
}

///|
fn stripping_market(
  flat : Bool,
  today : @time.Date,
  settlement_days~ : Int32 = 0,
) -> StrippingMarket raise @base.QlError {
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = stripping_target_calendar()
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let forwarding = stripping_yield_handle(
    stripping_flat_curve(calendar, day_counter, 0.04),
  )
  let tenors = if flat {
    Array::makei(10, i => stripping_years(i + 1))
  } else {
    stripping_market_tenors()
  }
  let strikes = if flat {
    Array::makei(10, i => (i + 1).to_double() / 100.0)
  } else {
    [
      0.015, 0.0175, 0.02, 0.0225, 0.025, 0.03, 0.035, 0.04, 0.05, 0.06, 0.07, 0.08,
      0.1,
    ]
  }
  let vols = if flat {
    @linear_algebra.Matrix::new(tenors.length(), strikes.length(), fill=0.18)
  } else {
    @linear_algebra.Matrix::from_rows([
      [
        0.287, 0.274, 0.256, 0.245, 0.227, 0.148, 0.096, 0.09, 0.11, 0.139, 0.166,
        0.19, 0.214,
      ],
      [
        0.303, 0.258, 0.22, 0.203, 0.19, 0.153, 0.126, 0.118, 0.147, 0.165, 0.18,
        0.192, 0.212,
      ],
      [
        0.303, 0.257, 0.216, 0.196, 0.182, 0.154, 0.134, 0.127, 0.149, 0.166, 0.18,
        0.192, 0.212,
      ],
      [
        0.305, 0.266, 0.226, 0.203, 0.19, 0.167, 0.151, 0.144, 0.16, 0.172, 0.183,
        0.193, 0.209,
      ],
      [
        0.294, 0.261, 0.216, 0.201, 0.19, 0.171, 0.158, 0.151, 0.163, 0.172, 0.181,
        0.188, 0.201,
      ],
      [
        0.276, 0.248, 0.212, 0.199, 0.189, 0.172, 0.16, 0.155, 0.162, 0.17, 0.177,
        0.183, 0.195,
      ],
      [
        0.26, 0.237, 0.21, 0.198, 0.188, 0.172, 0.161, 0.156, 0.161, 0.167, 0.173,
        0.179, 0.19,
      ],
      [
        0.25, 0.231, 0.208, 0.196, 0.187, 0.172, 0.162, 0.156, 0.16, 0.165, 0.17,
        0.175, 0.185,
      ],
      [
        0.244, 0.226, 0.206, 0.195, 0.186, 0.171, 0.161, 0.156, 0.158, 0.162, 0.166,
        0.171, 0.18,
      ],
      [
        0.239, 0.222, 0.204, 0.193, 0.185, 0.17, 0.16, 0.155, 0.156, 0.159, 0.163,
        0.168, 0.177,
      ],
      [
        0.235, 0.219, 0.202, 0.192, 0.183, 0.169, 0.159, 0.154, 0.154, 0.156, 0.16,
        0.164, 0.173,
      ],
      [
        0.227, 0.212, 0.197, 0.187, 0.179, 0.166, 0.156, 0.151, 0.149, 0.15, 0.153,
        0.157, 0.165,
      ],
      [
        0.22, 0.206, 0.192, 0.183, 0.175, 0.162, 0.153, 0.147, 0.144, 0.144, 0.147,
        0.151, 0.158,
      ],
      [
        0.211, 0.197, 0.185, 0.176, 0.168, 0.156, 0.147, 0.142, 0.138, 0.138, 0.14,
        0.144, 0.151,
      ],
      [
        0.204, 0.192, 0.18, 0.171, 0.164, 0.152, 0.143, 0.138, 0.134, 0.134, 0.137,
        0.14, 0.148,
      ],
      [
        0.2, 0.187, 0.176, 0.167, 0.16, 0.148, 0.14, 0.135, 0.131, 0.132, 0.135,
        0.139, 0.146,
      ],
    ])
  }
  let surface = stripping_surface(
    settlement_days,
    calendar,
    @time.Following,
    tenors,
    strikes,
    vols,
    day_counter,
  )
  {
    today,
    calendar,
    day_counter,
    tenors,
    strikes,
    vols,
    surface,
    forwarding,
    discount: forwarding,
  }
}

///|
fn stripping_zero_curve(
  dates : Array[@time.Date],
  rates : Array[Double],
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  stripping_yield_handle(
    @yield.InterpolatedZeroCurve::new(dates, rates, day_counter, calendar~),
  )
}

///|
fn stripping_real_market() -> StrippingMarket raise @base.QlError {
  let today = @time.Date::new(2015, 4, 30)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = stripping_target_calendar()
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let discount_dates : Array[Int32] = [
    42124, 42129, 42143, 42221, 42254, 42282, 42313, 42345, 42374, 42405, 42465,
    42495, 42587, 42681, 42772, 42860, 43227, 43956, 44321, 44686, 45051, 45418,
    45782, 46147, 46512, 47609, 49436, 51263, 53087, 56739, 60392,
  ]
  let discount_rates = [
    -0.00292, -0.00292, -0.001441, -0.00117, -0.001204, -0.001212, -0.001223, -0.001236,
    -0.001221, -0.001238, -0.001262, -0.00125, -0.001256, -0.001233, -0.00118, -0.001108,
    -0.000619, 0.000833, 0.001617, 0.002414, 0.003183, 0.003883, 0.004514, 0.005074,
    0.005606, 0.006856, 0.00813, 0.008709, 0.009136, 0.009601, 0.009384,
  ]
  let forwarding_dates : Array[Int32] = [
    42124, 42313, 42436, 42556, 42618, 42800, 42830, 42860, 43227, 43591, 43956,
    44321, 44686, 45051, 45418, 45782, 46147, 46512, 46878, 47245, 47609, 47973,
    48339, 48704, 49069, 49436, 49800, 50165, 50530, 50895, 51263, 51627, 51991,
    52356, 52722, 53087, 54913, 56739, 60392, 64045,
  ]
  let forwarding_rates = [
    0.000649, 0.000649, 0.000684, 0.000717, 0.000745, 0.000872, 0.000905, 0.000954,
    0.001532, 0.002319, 0.003147, 0.003949, 0.004743, 0.00551, 0.006198, 0.006798,
    0.007339, 0.007832, 0.008242, 0.008614, 0.008935, 0.009205, 0.009443, 0.009651,
    0.009818, 0.009952, 0.010054, 0.010146, 0.010206, 0.010266, 0.010315, 0.010365,
    0.010416, 0.010468, 0.010519, 0.010571, 0.010757, 0.010806, 0.010423, 0.010217,
  ]
  let discount = stripping_zero_curve(
    discount_dates.map(@time.Date::from_serial),
    discount_rates,
    day_counter,
    calendar,
  )
  let forwarding = stripping_zero_curve(
    forwarding_dates.map(@time.Date::from_serial),
    forwarding_rates,
    day_counter,
    calendar,
  )
  let tenors = stripping_market_tenors()
  let strikes = [
    -0.005, -0.0025, -0.00125, 0.0, 0.00125, 0.0025, 0.005, 0.01, 0.015, 0.02, 0.03,
    0.05, 0.1,
  ]
  let vols = @linear_algebra.Matrix::from_rows([
    [
      0.49, 0.39, 0.34, 0.31, 0.34, 0.37, 0.50, 0.75, 0.99, 1.21, 1.64, 2.44, 4.29,
    ],
    [
      0.44, 0.36, 0.33, 0.31, 0.33, 0.35, 0.45, 0.65, 0.83, 1.00, 1.32, 1.93, 3.30,
    ],
    [
      0.40, 0.35, 0.33, 0.31, 0.33, 0.34, 0.41, 0.55, 0.69, 0.82, 1.08, 1.56, 2.68,
    ],
    [
      0.42, 0.39, 0.38, 0.37, 0.38, 0.39, 0.43, 0.54, 0.64, 0.74, 0.94, 1.31, 2.18,
    ],
    [
      0.46, 0.43, 0.42, 0.41, 0.42, 0.43, 0.47, 0.56, 0.66, 0.75, 0.93, 1.28, 2.07,
    ],
    [
      0.49, 0.47, 0.46, 0.45, 0.46, 0.47, 0.51, 0.59, 0.68, 0.76, 0.93, 1.25, 1.99,
    ],
    [
      0.51, 0.49, 0.49, 0.48, 0.49, 0.50, 0.54, 0.62, 0.70, 0.78, 0.94, 1.24, 1.94,
    ],
    [
      0.52, 0.51, 0.51, 0.51, 0.52, 0.53, 0.56, 0.63, 0.71, 0.79, 0.94, 1.23, 1.89,
    ],
    [
      0.53, 0.52, 0.52, 0.52, 0.53, 0.54, 0.57, 0.65, 0.72, 0.79, 0.94, 1.21, 1.83,
    ],
    [
      0.55, 0.54, 0.54, 0.54, 0.55, 0.56, 0.59, 0.66, 0.72, 0.79, 0.91, 1.15, 1.71,
    ],
    [
      0.56, 0.56, 0.56, 0.56, 0.57, 0.58, 0.61, 0.67, 0.72, 0.78, 0.89, 1.09, 1.59,
    ],
    [
      0.59, 0.58, 0.58, 0.59, 0.59, 0.60, 0.63, 0.68, 0.73, 0.78, 0.86, 1.03, 1.45,
    ],
    [
      0.61, 0.61, 0.61, 0.61, 0.62, 0.62, 0.64, 0.69, 0.73, 0.77, 0.85, 1.02, 1.44,
    ],
    [
      0.62, 0.62, 0.63, 0.63, 0.64, 0.64, 0.65, 0.69, 0.72, 0.76, 0.82, 0.96, 1.32,
    ],
    [
      0.62, 0.63, 0.63, 0.63, 0.65, 0.66, 0.66, 0.68, 0.72, 0.74, 0.80, 0.93, 1.25,
    ],
    [
      0.62, 0.62, 0.62, 0.62, 0.66, 0.67, 0.67, 0.67, 0.72, 0.72, 0.78, 0.90, 1.25,
    ],
  ])
  for i in 0..<vols.rows() {
    for j in 0..<vols.columns() {
      vols[(i, j)] = vols[(i, j)] / 100.0
    }
  }
  let surface = stripping_surface(
    0,
    calendar,
    @time.Following,
    tenors,
    strikes,
    vols,
    day_counter,
  )
  {
    today,
    calendar,
    day_counter,
    tenors,
    strikes,
    vols,
    surface,
    forwarding,
    discount,
  }
}

///|
fn stripping_ibor(
  market : StrippingMarket,
) -> @indexes.IborIndex raise @base.QlError {
  @ibor.Euribor6M::new(forwarding=market.forwarding).as_ibor_index()
}

///|
fn stripping_ibor_leg(
  today : @time.Date,
  index : @indexes.IborIndex,
  tenor : @time.Period,
  payment_lag : Int32,
) -> @cashflows.Leg raise {
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let convention = index.business_day_convention()
  let start_date = index.value_date(calendar.adjust(today))
  let schedule = @schedules.Schedule::new(
    start_date,
    start_date.add_period(tenor),
    @indexes.InterestRateIndex::tenor(index),
    calendar,
    convention,
    convention,
    @time.Backward,
    false,
  )
  @coupons.IborLeg::new(schedule, index)
  .with_notional(1.0)
  .with_payment_day_counter(@indexes.InterestRateIndex::day_counter(index))
  .with_payment_adjustment(convention)
  .with_payment_lag(payment_lag)
  .build()
}

///|
fn stripping_price(
  cap : @capfloor_engine.CapFloor,
  engine : &@capfloor_engine.CapFloorEngine,
) -> Double raise {
  cap.set_pricing_engine(engine)
  @valuation.Instrument::npv(cap)
}
