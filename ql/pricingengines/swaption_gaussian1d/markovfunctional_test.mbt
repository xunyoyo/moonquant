// Ported from QuantLib v1.44 test-suite/markovfunctional.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Peter Caspers

///|
test "markovfunctional.cpp::testMfStateProcess" {
  let tolerance = 1.0e-10
  let sp1 = @mfstate.MfStateProcess::new(
    0.0,
    @linear_algebra.QlArray::from_buffer([]),
    @linear_algebra.QlArray::from_buffer([1.0]),
  )
  for (dt, expected) in [(1.0, 1.0), (2.0, 2.0)] {
    let actual = @processes.StochasticProcess1D::variance(sp1, 0.0, 0.0, dt)
    @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
  }

  let times = @linear_algebra.QlArray::from_buffer([1.0, 2.0])
  let vols = @linear_algebra.QlArray::from_buffer([1.0, 2.0, 3.0])
  let sp2 = @mfstate.MfStateProcess::new(0.0, times, vols)
  for
    (time, expected) in [
      (0.0, 1.0),
      (0.99, 1.0),
      (1.0, 2.0),
      (1.9, 2.0),
      (2.0, 3.0),
      (3.0, 3.0),
      (5.0, 3.0),
    ] {
    let actual = @processes.StochasticProcess1D::diffusion(sp2, time, 0.0)
    @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
  }

  let sp3 = @mfstate.MfStateProcess::new(0.01, times, vols)
  for
    (start, dt, expected2, expected3) in [
      (0.0, 0.0, 0.0, 0.0),
      (0.0, 0.5, 0.5, 0.502508354208),
      (0.0, 1.0, 1.0, 1.01006700134),
      (0.0, 1.5, 3.0, 3.06070578669),
      (0.0, 3.0, 14.0, 14.5935513933),
      (0.0, 5.0, 32.0, 34.0940185819),
      (1.2, 1.0, 5.0, 5.18130257358),
    ] {
    let actual2 = @processes.StochasticProcess1D::variance(sp2, start, 0.0, dt)
    let actual3 = @processes.StochasticProcess1D::variance(sp3, start, 0.0, dt)
    @testkit.assert_golden(actual2, expected2, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(actual3, expected3, atol=tolerance, rtol=0.0)
  }
}

///|
fn mf_smile_strikes() -> Array[Double] {
  [0.01, 0.02, 0.03, 0.04, 0.05, 0.06, 0.07, 0.08, 0.09, 0.10]
}

///|
fn mf_interpolated_smile(
  time : Double,
  atm : Double,
  strikes : Array[Double],
  calls : ArrayView[Double],
) -> @volatility.InterpolatedSmileSection raise {
  let std_devs = []
  for i, call in calls {
    std_devs.push(
      @formulas.black_formula_implied_std_dev(
        @valuation.Call,
        strikes[i],
        atm,
        call,
        discount=1.0,
        displacement=0.0,
        guess=0.2,
        accuracy=1.0e-8,
        max_iterations=1000U,
      ),
    )
  }
  @volatility.InterpolatedSmileSection::new(time, strikes, std_devs, atm)
}

///|
fn mf_check_smile_digitals(
  first : &@volatility.SmileSection,
  second : &@volatility.SmileSection,
  last_strike : Double,
  tolerance : Double,
) -> Unit raise {
  let mut previous_first = 1.0
  let mut previous_second = 1.0
  for strike = 0.0010
      strike <= 2.0 * last_strike + tolerance
      strike = strike + 0.0001 {
    let digital_first = first.digital_option_price(strike)
    let digital_second = second.digital_option_price(strike)
    assert_true(
      digital_first <= previous_first + tolerance && digital_first >= 0.0,
      msg="first smile digital at strike \{strike}: \{digital_first} after \{previous_first}",
    )
    assert_true(
      digital_second <= previous_second + tolerance && digital_second >= 0.0,
      msg="second smile digital at strike \{strike}: \{digital_second} after \{previous_second}",
    )
    previous_first = digital_first
    previous_second = digital_second
  }
}

///|
test "markovfunctional.cpp::testKahaleSmileSection" {
  let tolerance = 1.0e-8
  let atm = 0.05
  let time = 1.0
  let strikes = mf_smile_strikes()
  let last_strike = strikes[strikes.length() - 1]
  let moneyness_grid = strikes.map(strike => strike / atm)
  let calls = []
  for strike in strikes {
    calls.push(
      @formulas.black_formula(
        @valuation.Call,
        strike,
        atm,
        0.50 * time.sqrt(),
        discount=1.0,
        displacement=0.0,
      ),
    )
  }
  let section1 = mf_interpolated_smile(time, atm, strikes, calls[:])
  let smile11 = @volatility.KahaleSmileSection::new(
    section1,
    atm~,
    moneyness_grid~,
  )
  @testkit.assert_golden(
    smile11.left_core_strike(),
    0.01,
    atol=tolerance,
    rtol=0.0,
  )
  @testkit.assert_golden(
    smile11.right_core_strike(),
    0.10,
    atol=tolerance,
    rtol=0.0,
  )
  for strike = strikes[0]
      strike <= last_strike + tolerance
      strike = strike + 0.0001 {
    @testkit.assert_golden(
      @volatility.SmileSection::option_price(smile11, strike),
      @volatility.SmileSection::option_price(section1, strike),
      atol=tolerance,
      rtol=0.0,
    )
  }

  let smile12 = @volatility.KahaleSmileSection::new(
    section1,
    atm~,
    interpolate=true,
    moneyness_grid~,
  )
  let left12 = smile12.left_core_strike()
  // The left extrapolation check can accept either strike on different platforms.
  assert_true(
    (left12 - 0.02).abs() <= tolerance || (left12 - 0.01).abs() <= tolerance,
  )
  @testkit.assert_golden(
    smile12.right_core_strike(),
    0.10,
    atol=tolerance,
    rtol=0.0,
  )
  for i in 1..<strikes.length() {
    @testkit.assert_golden(
      @volatility.SmileSection::option_price(smile12, strikes[i]),
      @volatility.SmileSection::option_price(section1, strikes[i]),
      atol=tolerance,
      rtol=0.0,
    )
  }
  mf_check_smile_digitals(smile11, smile12, last_strike, tolerance)

  let smile13 = @volatility.KahaleSmileSection::new(
    section1,
    atm~,
    exponential_extrapolation=true,
    moneyness_grid~,
  )
  let digital_before_wing = @volatility.SmileSection::digital_option_price(
    smile13,
    last_strike - 0.0010,
  )
  for strike = last_strike
      strike <= 10.0 * last_strike + tolerance
      strike = strike + 0.0001 {
    let digital = @volatility.SmileSection::digital_option_price(
      smile13, strike,
    )
    assert_true(digital <= digital_before_wing + tolerance && digital >= 0.0)
  }

  let calls_with_left_arbitrage = calls.copy()
  calls_with_left_arbitrage[0] = atm - strikes[0] + 0.0010
  let section2 = mf_interpolated_smile(
    time,
    atm,
    strikes,
    calls_with_left_arbitrage[:],
  )
  let smile21 = @volatility.KahaleSmileSection::new(
    section2,
    atm~,
    moneyness_grid~,
  )
  let smile22 = @volatility.KahaleSmileSection::new(
    section2,
    atm~,
    interpolate=true,
    delete_arbitrage_points=true,
    moneyness_grid~,
  )
  @testkit.assert_golden(
    smile21.left_core_strike(),
    0.02,
    atol=tolerance,
    rtol=0.0,
  )
  @testkit.assert_golden(
    smile22.left_core_strike(),
    0.02,
    atol=tolerance,
    rtol=0.0,
  )
  @testkit.assert_golden(
    smile21.right_core_strike(),
    0.10,
    atol=tolerance,
    rtol=0.0,
  )
  @testkit.assert_golden(
    smile22.right_core_strike(),
    0.10,
    atol=tolerance,
    rtol=0.0,
  )
  mf_check_smile_digitals(smile21, smile22, last_strike, tolerance)

  let calls_with_right_arbitrage = calls.copy()
  calls_with_right_arbitrage[8] = 0.9 * calls[9] + 0.1 * calls[8]
  let section3 = mf_interpolated_smile(
    time,
    atm,
    strikes,
    calls_with_right_arbitrage[:],
  )
  let smile31 = @volatility.KahaleSmileSection::new(
    section3,
    atm~,
    moneyness_grid~,
  )
  let smile32 = @volatility.KahaleSmileSection::new(
    section3,
    atm~,
    interpolate=true,
    delete_arbitrage_points=true,
    moneyness_grid~,
  )
  @testkit.assert_golden(
    smile31.left_core_strike(),
    0.01,
    atol=tolerance,
    rtol=0.0,
  )
  let left32 = smile32.left_core_strike()
  assert_true(
    (left32 - 0.02).abs() <= tolerance || (left32 - 0.01).abs() <= tolerance,
  )
  @testkit.assert_golden(
    smile31.right_core_strike(),
    0.08,
    atol=tolerance,
    rtol=0.0,
  )
  @testkit.assert_golden(
    smile32.right_core_strike(),
    0.10,
    atol=tolerance,
    rtol=0.0,
  )
  mf_check_smile_digitals(smile31, smile32, last_strike, tolerance)
}

///|
test "markovfunctional.cpp::testSmileSectionUtilsWShapedSmile" {
  let atm = 0.05
  let time = 1.0
  let strikes = mf_smile_strikes()
  let vols = [0.35, 0.15, 0.40, 0.15, 0.35, 0.15, 0.40, 0.15, 0.35, 0.20]
  let moneyness_grid = strikes.map(strike => strike / atm)
  let calls = []
  for i, strike in strikes {
    calls.push(
      @formulas.black_formula(
        @valuation.Call,
        strike,
        atm,
        vols[i] * time.sqrt(),
        discount=1.0,
        displacement=0.0,
      ),
    )
  }
  let section = mf_interpolated_smile(time, atm, strikes, calls[:])
  let utils = @volatility.SmileSectionUtils::new(section, moneyness_grid~, atm~)
  let (left, right) = utils.arbitragefree_indices()
  assert_true(
    right > left,
    msg="arbitrage-free region is empty: \{left}, \{right}",
  )
}

///|
fn mf_target_calendar() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
}

///|
fn mf_years(years : Int32) -> @time.Period {
  @time.Period::new(years, @time.Years)
}

///|
fn mf_actual_365() -> @time.DayCounter {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
fn mf_actual_360() -> @time.DayCounter {
  @daycounters.Actual360::new().to_day_counter()
}

///|
fn[T : @observe.Observable] mf_handle(
  value : T,
) -> @observe.Handle[T] raise @base.QlError {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(value))
  handle
}

///|
fn mf_flat_yield() -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
    0,
    mf_target_calendar(),
    0.03,
    mf_actual_365(),
  )
  mf_handle(curve)
}

///|
fn mf_flat_swaption_vol() -> @observe.Handle[
  &@swaption.SwaptionVolatilityStructure,
] raise {
  let vol : &@swaption.SwaptionVolatilityStructure = @swaption.ConstantSwaptionVolatility::with_settlement_days(
    0,
    mf_target_calendar(),
    @time.ModifiedFollowing,
    0.20,
    mf_actual_365(),
  )
  mf_handle(vol)
}

///|
fn mf_flat_optionlet_vol() -> @observe.Handle[
  &@optionlet.OptionletVolatilityStructure,
] raise {
  let vol : &@optionlet.OptionletVolatilityStructure = @optionlet.ConstantOptionletVolatility::with_settlement_days(
    0,
    mf_target_calendar(),
    @time.ModifiedFollowing,
    0.20,
    mf_actual_365(),
  )
  mf_handle(vol)
}

///|
fn mf_market_yield() -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let quotes = [
    0.0001, 0.0001, 0.0001, 0.0003, 0.00055, 0.0009, 0.0014, 0.0019, 0.0025, 0.0031,
    0.00325, 0.00313, 0.0031, 0.00307, 0.00309, 0.00339, 0.00316, 0.00326, 0.00335,
    0.00343, 0.00358, 0.00351, 0.00388, 0.00404, 0.00425, 0.00442, 0.00462, 0.00386,
    0.00491, 0.00647, 0.00837, 0.01033, 0.01218, 0.01382, 0.01527, 0.01654, 0.0177,
    0.01872, 0.01959, 0.0203, 0.02088, 0.02132, 0.02164, 0.02186, 0.02202, 0.02213,
    0.02222, 0.02229, 0.02234, 0.02238, 0.02241, 0.02243, 0.02244, 0.02245, 0.02247,
    0.0225, 0.02284, 0.02336, 0.02407, 0.0245,
  ]
  let calendar = mf_target_calendar()
  let dc = mf_actual_360()
  let deposits = [
    @time.Period::new(1, @time.Days),
    @time.Period::new(1, @time.Days),
    @time.Period::new(1, @time.Days),
    @time.Period::new(1, @time.Weeks),
    @time.Period::new(1, @time.Months),
    @time.Period::new(2, @time.Months),
    @time.Period::new(3, @time.Months),
    @time.Period::new(4, @time.Months),
    @time.Period::new(5, @time.Months),
    @time.Period::new(6, @time.Months),
  ]
  let helpers : Array[@rate_helpers.RateHelper] = []
  for i, tenor in deposits {
    helpers.push(
      @rate_helpers.DepositRateHelper::new(
        @quotes.Value(quotes[i]),
        tenor,
        if i < 2 {
          i
        } else {
          2
        },
        calendar,
        @time.ModifiedFollowing,
        false,
        dc,
      ),
    )
  }
  for i in 0..<18 {
    if (i + 1) % 6 != 0 {
      helpers.push(
        @rate_helpers.FraRateHelper::new_months(
          @quotes.Value(quotes[10 + i]),
          i + 1,
          i + 7,
          2,
          calendar,
          @time.ModifiedFollowing,
          false,
          dc,
        ),
      )
    }
  }
  let euribor = @ibor.Euribor6M::new().as_ibor_index()
  let swap_tenors = [mf_years(1), @time.Period::new(18, @time.Months)]
  for year in 2..<=30 {
    swap_tenors.push(mf_years(year))
  }
  for year in [35, 40, 50, 60] {
    swap_tenors.push(mf_years(year))
  }
  for i, tenor in swap_tenors {
    // The 1Y and 18M quotes occupy slots 5 and 11 in the FRA/swap block.
    let quote_index = if i == 0 { 15 } else if i == 1 { 21 } else { 25 + i }
    helpers.push(
      @rate_helpers.SwapRateHelper::with_index(
        @quotes.Value(quotes[quote_index]),
        tenor,
        calendar,
        @time.Annual,
        @time.ModifiedFollowing,
        dc,
        euribor,
      ),
    )
  }
  let curve : &@yield.YieldTermStructure = @piecewise.PiecewiseYieldCurve::new_with_settlement_days(
    0,
    calendar,
    helpers,
    mf_actual_365(),
    traits=@piecewise.PiecewiseYieldCurveTraits::Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  @curvebase.TermStructure::enable_extrapolation(curve)
  mf_handle(curve)
}

///|
fn mf_market_data_rows(rows : ArrayView[String]) -> Array[Array[Double]] raise {
  let values = []
  for row in rows {
    let numbers = []
    for value in row.split(",") {
      numbers.push(@string.parse_double(value))
    }
    values.push(numbers)
  }
  values
}

///|
fn mf_market_swaption_vol() -> @observe.Handle[
  &@swaption.SwaptionVolatilityStructure,
] raise {
  let option_tenors = [
    @time.Period::new(1, @time.Months),
    @time.Period::new(2, @time.Months),
    @time.Period::new(3, @time.Months),
    @time.Period::new(6, @time.Months),
    @time.Period::new(9, @time.Months),
    mf_years(1),
    @time.Period::new(18, @time.Months),
  ]
  for year in 2..<=10 {
    option_tenors.push(mf_years(year))
  }
  for year in [15, 20, 25, 30] {
    option_tenors.push(mf_years(year))
  }
  let swap_tenors = []
  for year in 1..<=10 {
    swap_tenors.push(mf_years(year))
  }
  for year in [15, 20, 25, 30] {
    swap_tenors.push(mf_years(year))
  }

  // ATM rows by option tenor, columns by swap tenor.
  let atm_vols = mf_market_data_rows([
    "1.81,0.897,0.819,0.692,0.551,0.47,0.416,0.379,0.357,0.335,0.283,0.279,0.283,0.287",
    "1.717,0.886,0.79,0.69,0.562,0.481,0.425,0.386,0.359,0.339,0.29,0.287,0.292,0.296",
    "1.762,0.903,0.804,0.693,0.582,0.5,0.448,0.411,0.387,0.365,0.31,0.307,0.312,0.317",
    "1.662,0.882,0.764,0.67,0.586,0.513,0.468,0.432,0.408,0.388,0.331,0.325,0.33,0.334",
    "1.53,0.854,0.728,0.643,0.565,0.503,0.464,0.435,0.415,0.393,0.337,0.33,0.333,0.338",
    "1.344,0.786,0.683,0.609,0.54,0.488,0.453,0.429,0.411,0.39,0.335,0.329,0.332,0.336",
    "1.1,0.711,0.617,0.548,0.497,0.456,0.43,0.408,0.392,0.374,0.328,0.323,0.326,0.33",
    "0.956,0.638,0.553,0.496,0.459,0.427,0.403,0.385,0.371,0.359,0.321,0.318,0.323,0.327",
    "0.671,0.505,0.45,0.42,0.397,0.375,0.36,0.347,0.337,0.329,0.305,0.303,0.309,0.313",
    "0.497,0.406,0.378,0.36,0.348,0.334,0.323,0.315,0.309,0.304,0.289,0.289,0.294,0.297",
    "0.404,0.352,0.334,0.322,0.313,0.304,0.296,0.291,0.288,0.286,0.278,0.277,0.281,0.282",
    "0.345,0.312,0.302,0.294,0.286,0.28,0.276,0.274,0.273,0.273,0.267,0.265,0.268,0.269",
    "0.305,0.285,0.277,0.271,0.266,0.262,0.26,0.259,0.26,0.262,0.259,0.256,0.257,0.256",
    "0.282,0.265,0.259,0.254,0.251,0.25,0.25,0.251,0.253,0.256,0.253,0.25,0.249,0.246",
    "0.263,0.248,0.244,0.241,0.24,0.24,0.242,0.245,0.249,0.252,0.249,0.245,0.243,0.238",
    "0.242,0.234,0.232,0.232,0.233,0.235,0.239,0.243,0.247,0.249,0.246,0.242,0.237,0.231",
    "0.233,0.234,0.241,0.246,0.249,0.253,0.257,0.261,0.263,0.264,0.251,0.236,0.222,0.214",
    "0.262,0.26,0.262,0.263,0.263,0.266,0.268,0.269,0.269,0.265,0.237,0.214,0.202,0.196",
    "0.26,0.26,0.261,0.261,0.258,0.255,0.252,0.248,0.245,0.24,0.207,0.187,0.182,0.176",
    "0.236,0.223,0.221,0.218,0.214,0.21,0.207,0.204,0.202,0.2,0.175,0.167,0.163,0.158",
  ])
  let atm_quotes = atm_vols.map(row => row.map(@quotes.make_quote_handle))
  let atm_vol : &@swaption.SwaptionVolatilityStructure = @swaption.SwaptionVolatilityMatrix::with_settlement_days_quote(
    mf_target_calendar(),
    @time.ModifiedFollowing,
    option_tenors,
    swap_tenors,
    atm_quotes,
    mf_actual_365(),
  )
  let atm_handle = mf_handle(atm_vol)
  let smile_option_tenors = [
    @time.Period::new(3, @time.Months),
    mf_years(1),
    mf_years(5),
    mf_years(10),
    mf_years(20),
    mf_years(30),
  ]
  let smile_swap_tenors = [2, 5, 10, 20, 30].map(mf_years)
  let strike_spreads = [
    -0.02, -0.01, -0.0050, -0.0025, 0.0, 0.0025, 0.0050, 0.01, 0.02,
  ]
  // Rows in option-tenor then swap-tenor order, columns by strike spread.
  let smile_vols = mf_market_data_rows([
    "2.2562,2.2562,2.2562,0.1851,0.0,-0.0389,-0.0507,-0.0571,-0.06", "14.9619,14.9619,0.1249,0.0328,0.0,-0.0075,-0.005,0.0078,0.0328",
    "0.2296,0.2296,0.0717,0.0267,0.0,-0.0115,-0.0126,-0.0002,0.0345", "0.6665,0.1607,0.0593,0.0245,0.0,-0.0145,-0.0204,-0.0164,0.0102",
    "0.6509,0.1649,0.0632,0.027,0.0,-0.018,-0.0278,-0.0303,-0.0105", "0.6303,0.6303,0.6303,0.1169,0.0,-0.0469,-0.0699,-0.091,-0.1065",
    "0.4437,0.4437,0.0944,0.0348,0.0,-0.0206,-0.0327,-0.0439,-0.0472", "2.1557,0.1501,0.0531,0.0225,0.0,-0.0161,-0.0272,-0.0391,-0.0429",
    "0.4365,0.1077,0.0414,0.0181,0.0,-0.0137,-0.0237,-0.0354,-0.0401", "0.4415,0.1117,0.0437,0.0193,0.0,-0.015,-0.0264,-0.0407,-0.0491",
    "0.4301,0.0776,0.0283,0.0122,0.0,-0.0094,-0.0165,-0.0262,-0.035", "0.2496,0.0637,0.0246,0.0109,0.0,-0.0086,-0.0153,-0.0247,-0.0334",
    "0.1912,0.0569,0.023,0.0104,0.0,-0.0085,-0.0155,-0.0256,-0.0361", "0.2095,0.06,0.0239,0.0107,0.0,-0.0087,-0.0156,-0.0254,-0.0348",
    "0.2357,0.0669,0.0267,0.012,0.0,-0.0097,-0.0174,-0.0282,-0.0383", "0.1291,0.0397,0.0158,0.007,0.0,-0.0056,-0.01,-0.0158,-0.0203",
    "0.1281,0.0397,0.0159,0.0071,0.0,-0.0057,-0.0102,-0.0164,-0.0215", "0.1547,0.0468,0.0189,0.0085,0.0,-0.0069,-0.0125,-0.0205,-0.0283",
    "0.1851,0.0522,0.0208,0.0093,0.0,-0.0075,-0.0135,-0.0221,-0.0304", "0.1782,0.0506,0.02,0.0089,0.0,-0.0071,-0.0128,-0.0206,-0.0276",
    "0.2665,0.0654,0.0255,0.0113,0.0,-0.0091,-0.0163,-0.0265,-0.0367", "0.2873,0.0686,0.0269,0.0121,0.0,-0.0098,-0.0179,-0.0298,-0.043",
    "0.2993,0.0688,0.0273,0.0123,0.0,-0.0103,-0.0189,-0.0324,-0.0494", "0.1869,0.0501,0.0202,0.0091,0.0,-0.0076,-0.014,-0.0239,-0.0358",
    "0.1573,0.0441,0.0178,0.008,0.0,-0.0066,-0.0121,-0.0202,-0.0294", "0.196,0.0525,0.0204,0.009,0.0,-0.0071,-0.0125,-0.0197,-0.0253",
    "0.1795,0.0497,0.0197,0.0088,0.0,-0.0071,-0.0128,-0.0208,-0.0286", "0.1401,0.0415,0.0171,0.0078,0.0,-0.0066,-0.0122,-0.0209,-0.0318",
    "0.112,0.0344,0.0142,0.0065,0.0,-0.0055,-0.01,-0.0171,-0.0256", "0.1077,0.0328,0.0134,0.0061,0.0,-0.005,-0.0091,-0.0152,-0.0216",
  ])
  let smile_quotes = smile_vols.map(row => row.map(@quotes.make_quote_handle))
  let parameter_guess = Array::makei(30, _ => {
    [0.01, 0.2, 0.8, -0.2].map(@quotes.make_quote_handle)
  })
  let long_index = @swap_indexes.EuriborSwapIsdaFixA::new(
    mf_years(30),
    forwarding=mf_market_yield(),
  )
  let short_index = @swap_indexes.EuriborSwapIsdaFixA::new(
    mf_years(1),
    forwarding=mf_market_yield(),
  )
  let cube : &@swaption.SwaptionVolatilityStructure = @swaption_cube.SabrSwaptionVolatilityCube::new(
    atm_handle,
    smile_option_tenors,
    smile_swap_tenors,
    strike_spreads,
    smile_quotes,
    long_index,
    short_index,
    true,
    parameter_guess,
    [false, false, false, false],
    true,
    end_criteria=@optimization.EndCriteria::new(
      50000, 250, 1.0e-6, 1.0e-6, 1.0e-6,
    ),
    max_error_tolerance=0.0050,
  )
  @curvebase.TermStructure::enable_extrapolation(cube)
  mf_handle(cube)
}

///|
fn mf_market_optionlet_vol() -> @observe.Handle[
  &@optionlet.OptionletVolatilityStructure,
] raise {
  let option_tenors = [
    mf_years(1),
    @time.Period::new(18, @time.Months),
    mf_years(2),
    mf_years(3),
    mf_years(4),
    mf_years(5),
    mf_years(6),
    mf_years(7),
    mf_years(8),
    mf_years(9),
    mf_years(10),
    mf_years(12),
    mf_years(15),
    mf_years(20),
    mf_years(25),
    mf_years(30),
  ]
  let strikes = [
    0.0025, 0.0050, 0.0100, 0.0150, 0.0200, 0.0225, 0.0250, 0.0300, 0.0350, 0.0400,
    0.0500, 0.0600,
  ]
  // The source stores these by strike. Its 10% row is excluded from stripping.
  let by_strike = mf_market_data_rows([
    "1.3378,1.3032,1.2514,1.081,1.019,0.961,0.907,0.862,0.822,0.788,0.758,0.709,0.66,0.619,0.597,0.579",
    "1.1882,1.1057,0.9823,0.879,0.828,0.779,0.736,0.7,0.67,0.644,0.621,0.582,0.544,0.513,0.496,0.482",
    "1.1646,1.0356,0.857,0.742,0.682,0.626,0.585,0.553,0.527,0.506,0.488,0.459,0.43,0.408,0.396,0.386",
    "1.1932,1.0364,0.8291,0.691,0.618,0.553,0.509,0.477,0.452,0.433,0.417,0.391,0.367,0.35,0.342,0.335",
    "1.2233,1.0489,0.8268,0.666,0.582,0.51,0.463,0.43,0.405,0.387,0.372,0.348,0.326,0.312,0.306,0.301",
    "1.2369,1.0555,0.8283,0.659,0.57,0.495,0.447,0.414,0.388,0.37,0.355,0.331,0.31,0.298,0.293,0.289",
    "1.2498,1.0622,0.8307,0.653,0.56,0.483,0.434,0.4,0.374,0.356,0.341,0.318,0.297,0.286,0.282,0.279",
    "1.2719,1.0747,0.8368,0.646,0.546,0.465,0.415,0.38,0.353,0.335,0.32,0.296,0.277,0.268,0.265,0.263",
    "1.2905,1.0858,0.8438,0.643,0.536,0.453,0.403,0.367,0.339,0.32,0.305,0.281,0.262,0.255,0.254,0.252",
    "1.3063,1.0953,0.8508,0.642,0.53,0.445,0.395,0.358,0.329,0.31,0.294,0.271,0.252,0.246,0.246,0.244",
    "1.332,1.1108,0.8631,0.642,0.521,0.436,0.386,0.348,0.319,0.298,0.282,0.258,0.24,0.237,0.237,0.236",
    "1.3513,1.1226,0.8732,0.645,0.517,0.43,0.381,0.344,0.314,0.293,0.277,0.252,0.235,0.233,0.234,0.233",
  ])
  let rows = Array::makei(option_tenors.length(), i => {
    Array::makei(strikes.length(), j => by_strike[j][i])
  })
  let surface = @capfloor_vol.CapFloorTermVolSurface::with_settlement_days_volatilities(
    0,
    mf_target_calendar(),
    @time.ModifiedFollowing,
    option_tenors,
    strikes,
    @linear_algebra.Matrix::from_rows(rows),
    day_counter=mf_actual_365(),
  )
  let index = @ibor.Euribor6M::new(forwarding=mf_market_yield()).as_ibor_index()
  let stripper = @optionlet_stripping.OptionletStripper1::new(surface, index)
  let adapter : &@optionlet.OptionletVolatilityStructure = @optionlet_stripping.StrippedOptionletAdapter::new(
    stripper,
  )
  mf_handle(adapter)
}

///|
priv struct MfMarket {
  curve : @observe.Handle[&@yield.YieldTermStructure]
  swaption_vol : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  optionlet_vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure]
}

///|
fn mf_markets() -> (MfMarket, MfMarket) raise {
  let flat_curve = mf_flat_yield()
  let market_curve = mf_market_yield()
  let flat_swaption_vol = mf_flat_swaption_vol()
  let market_swaption_vol = mf_market_swaption_vol()
  let flat_optionlet_vol = mf_flat_optionlet_vol()
  let market_optionlet_vol = mf_market_optionlet_vol()
  (
    {
      curve: flat_curve,
      swaption_vol: flat_swaption_vol,
      optionlet_vol: flat_optionlet_vol,
    },
    {
      curve: market_curve,
      swaption_vol: market_swaption_vol,
      optionlet_vol: market_optionlet_vol,
    },
  )
}

///|
fn mf_expiries(
  today : @time.Date,
  count : Int32,
  step : Int32,
  unit : @time.TimeUnit,
) -> Array[@time.Date] raise @base.QlError {
  let calendar = mf_target_calendar()
  let expiries = []
  for i in 1..<=count {
    expiries.push(calendar.advance(today, i * step, unit))
  }
  expiries
}

///|
fn mf_settings(
  y_grid_points : Int32,
  gauss_hermite_points : Int32,
) -> @gaussian.ModelSettings {
  @gaussian.ModelSettings::new(
    y_grid_points~,
    y_std_devs=7.0,
    gauss_hermite_points~,
    digital_gap=1.0e-5,
    market_rate_accuracy=1.0e-7,
    lower_rate_bound=0.0,
    upper_rate_bound=2.0,
  )
}

///|
fn mf_settings_with_moneyness(
  y_grid_points : Int32,
  gauss_hermite_points : Int32,
) -> @gaussian.ModelSettings {
  mf_settings(y_grid_points, gauss_hermite_points).with_smile_moneyness_checkpoints([
      0.1, 0.25, 0.50, 0.75, 1.0, 1.25, 1.50, 2.0, 5.0,
    ],
  )
}

///|
fn mf_check_calibration_outputs(outputs : @gaussian.ModelOutputs) -> Unit raise {
  let zero_tolerance = 0.0001
  let premium_tolerance = 0.0001
  for i in 0..<outputs.expiries.length() {
    @testkit.assert_golden(
      outputs.model_zero_rate[i],
      outputs.market_zero_rate[i],
      atol=zero_tolerance,
      rtol=0.0,
    )
  }
  for i, strikes in outputs.smile_strikes {
    for j in 0..<strikes.length() {
      @testkit.assert_golden(
        outputs.model_call_premium[i][j],
        outputs.market_call_premium[i][j],
        atol=premium_tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        outputs.model_put_premium[i][j],
        outputs.market_put_premium[i][j],
        atol=premium_tolerance,
        rtol=0.0,
      )
    }
  }
}

///|
test "markovfunctional.cpp::testCalibrationOneInstrumentSet" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2012, 11, 14)
    @observe.Settings::set(evaluation_date=Some(today))
    let (flat, market) = mf_markets()
    let swap_index = @swap_indexes.EuriborSwapIsdaFixA::new(mf_years(1))
    let ibor_index = @ibor.Euribor6M::new().as_ibor_index()
    let swaption_expiries = mf_expiries(today, 5, 1, @time.Years)
    let swaption_tenors = Array::makei(5, _ => mf_years(10))
    let caplet_expiries = mf_expiries(today, 10, 6, @time.Months)

    let flat_swaptions = @gaussian.MarkovFunctional::new(
      flat.curve,
      0.01,
      [],
      [1.0],
      flat.swaption_vol,
      swaption_expiries,
      swaption_tenors,
      swap_index,
      model_settings=mf_settings_with_moneyness(64, 32).with_adjustments(
        @gaussian.Adjustments::KahaleSmile.mask() |
        @gaussian.Adjustments::SmileExponentialExtrapolation.mask(),
      ),
    )
    mf_check_calibration_outputs(flat_swaptions.model_outputs())

    let flat_caplets = @gaussian.MarkovFunctional::with_caplets(
      flat.curve,
      0.01,
      [],
      [1.0],
      flat.optionlet_vol,
      caplet_expiries,
      ibor_index,
      model_settings=mf_settings_with_moneyness(64, 32).with_adjustments(
        @gaussian.Adjustments::AdjustNone.mask(),
      ),
    )
    mf_check_calibration_outputs(flat_caplets.model_outputs())

    let market_swaptions = @gaussian.MarkovFunctional::new(
      market.curve,
      0.01,
      [],
      [1.0],
      market.swaption_vol,
      swaption_expiries,
      swaption_tenors,
      swap_index,
      model_settings=mf_settings_with_moneyness(128, 64),
    )
    mf_check_calibration_outputs(market_swaptions.model_outputs())

    let market_caplets = @gaussian.MarkovFunctional::with_caplets(
      market.curve,
      0.01,
      [],
      [1.0],
      market.optionlet_vol,
      caplet_expiries,
      ibor_index,
      model_settings=mf_settings_with_moneyness(64, 32),
    )
    mf_check_calibration_outputs(market_caplets.model_outputs())
  })
}

///|
fn mf_check_vanilla_swaption_engine(
  market : MfMarket,
  model : @gaussian.MarkovFunctional,
  index : @indexes.IborIndex,
  adjust_market_smile : Bool,
) -> Unit raise {
  let model_engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
    model,
    integration_points=64,
    std_devs=7.0,
  )
  let black_engine = @swaption_basic.BlackSwaptionEngine::new(
    market.curve,
    market.swaption_vol,
  )
  let outputs = model.model_outputs()
  let calendar = mf_target_calendar()
  for i, expiry in outputs.expiries {
    let effective_date = calendar.advance(expiry, 2, @time.Days)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    for j in 0..<outputs.smile_strikes[0].length() {
      let strike = outputs.smile_strikes[i][j]
      for receive_fixed in [false, true] {
        let underlying = @coupons_swaps.MakeVanillaSwap::new(
            outputs.tenors[i],
            index,
            fixed_rate=strike,
          )
          .with_effective_date(effective_date)
          .receive_fixed(flag=receive_fixed)
          .build()
        let swaption = @rates_options.Swaption::new(underlying, exercise)
        swaption.set_pricing_engine(black_engine)
        let black_price = @valuation.Instrument::npv(swaption)
        swaption.set_pricing_engine(model_engine)
        let model_price = @valuation.Instrument::npv(swaption)
        let correction = if !adjust_market_smile {
          0.0
        } else if receive_fixed {
          outputs.market_put_premium[i][j] -
          outputs.market_raw_put_premium[i][j]
        } else {
          outputs.market_call_premium[i][j] -
          outputs.market_raw_call_premium[i][j]
        }
        @testkit.assert_golden(
          black_price - model_price + correction,
          0.0,
          atol=0.0001,
          rtol=0.0,
        )
      }
    }
  }
}

///|
fn mf_check_vanilla_capfloor_engine(
  market : MfMarket,
  model : @gaussian.MarkovFunctional,
  index : @indexes.IborIndex,
  strikes : ArrayView[Double],
) -> Unit raise {
  ignore(model.model_outputs())
  let black_engine = @capfloor.BlackCapFloorEngine::new(
    market.curve,
    market.optionlet_vol,
  )
  let model_engine = @capfloor_models.Gaussian1dCapFloorEngine::new(
    model,
    integration_points=64,
    stddevs=7.0,
  )
  for
    capfloor_type in [
      @capfloor.CapFloorType::Cap,
      @capfloor.CapFloorType::Floor,
    ] {
    for strike in strikes {
      let capfloor = @builders.MakeCapFloor::new(
          capfloor_type,
          mf_years(5),
          index,
        )
        .with_strike(strike)
        .build()
      capfloor.set_pricing_engine(black_engine)
      let black_price = @valuation.Instrument::npv(capfloor)
      capfloor.set_pricing_engine(model_engine)
      let model_price = @valuation.Instrument::npv(capfloor)
      @testkit.assert_golden(model_price, black_price, atol=0.0001, rtol=0.0)
    }
  }
}

///|
test "markovfunctional.cpp::testVanillaEngines" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2012, 11, 14)
    @observe.Settings::set(evaluation_date=Some(today))
    let (flat, market) = mf_markets()
    let swap_index = @swap_indexes.EuriborSwapIsdaFixA::new(mf_years(1))
    let swaption_expiries = mf_expiries(today, 5, 1, @time.Years)
    let swaption_tenors = Array::makei(5, _ => mf_years(10))
    let caplet_expiries = mf_expiries(today, 10, 6, @time.Months)
    for
      (data, market_smile, gh_points, strikes) in [
        (flat, false, 16, [0.01, 0.02, 0.03, 0.04, 0.05, 0.07, 0.10]),
        (market, true, 32, [0.01, 0.02, 0.03, 0.04, 0.05, 0.06]),
      ] {
      let swap_ibor = @ibor.Euribor6M::new(forwarding=data.curve).as_ibor_index()
      let swaption_model = @gaussian.MarkovFunctional::new(
        data.curve,
        0.01,
        [],
        [1.0],
        data.swaption_vol,
        swaption_expiries,
        swaption_tenors,
        swap_index,
        model_settings=mf_settings_with_moneyness(64, 32),
      )
      mf_check_vanilla_swaption_engine(
        data, swaption_model, swap_ibor, market_smile,
      )

      let caplet_ibor = @ibor.Euribor6M::new(forwarding=data.curve).as_ibor_index()
      let caplet_model = @gaussian.MarkovFunctional::with_caplets(
        data.curve,
        0.01,
        [],
        [1.0],
        data.optionlet_vol,
        caplet_expiries,
        caplet_ibor,
        model_settings=mf_settings_with_moneyness(64, gh_points),
      )
      mf_check_vanilla_capfloor_engine(data, caplet_model, caplet_ibor, strikes)
    }
  })
}

///|
fn mf_calibrate_secondary_swaptions(
  market : MfMarket,
  today : @time.Date,
  swap_index : &@coupons_swaps.SwapIndex,
  market_smile : Bool,
) -> Unit raise {
  let model = @gaussian.MarkovFunctional::new(
    market.curve,
    0.01,
    mf_expiries(today, 4, 1, @time.Years),
    [1.0, 1.0, 1.0, 1.0, 1.0],
    market.swaption_vol,
    mf_expiries(today, 5, 1, @time.Years),
    Array::makei(5, _ => mf_years(10)),
    swap_index,
    model_settings=mf_settings_with_moneyness(64, 32),
  )
  let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
    model,
    integration_points=64,
    std_devs=7.0,
  )
  let index = @ibor.Euribor6M::new(forwarding=market.curve).as_ibor_index()
  let fixed_dc = @daycounters.Thirty360::new(BondBasis).to_day_counter()
  let helpers : Array[&@models.BlackCalibrationHelper] = []
  let market_vols = []
  for year in 1..<=4 {
    let expiry = mf_years(year)
    let tenor = mf_years(5 - year)
    let vol = if market_smile {
      let surface = market.swaption_vol.get()
      let cube = match @swaption_cube.as_swaption_volatility_cube(surface) {
        Some(cube) => cube
        None => fail("Expected the market swaption volatility cube")
      }
      surface.volatility_period_tenor(
        expiry,
        tenor,
        cube.atm_strike_from_tenors(expiry, tenor),
      )
    } else {
      0.20
    }
    market_vols.push(vol)
    let helper : &@models.BlackCalibrationHelper = @calibrationhelpers.SwaptionHelper::new(
      expiry,
      tenor,
      @quotes.make_quote_handle(vol),
      index,
      mf_years(1),
      fixed_dc,
      mf_actual_360(),
      market.curve,
    )
    helper.set_pricing_engine(Some(engine))
    helpers.push(helper)
  }
  model.calibrate_black_helpers(
    helpers,
    @optimization.LevenbergMarquardt::new(),
    @optimization.EndCriteria::new(1000, 500, 1.0e-2, 1.0e-2, 1.0e-2),
  )
  for i, vol in market_vols {
    let index = @swap_indexes.EuriborSwapIsdaFixA::new(
      mf_years(4 - i),
      forwarding=market.curve,
    )
    let swaption = @builders.MakeSwaption::new(index, mf_years(i + 1)).build()
    let black_engine = @swaption_basic.BlackSwaptionEngine::with_constant_vol(
      market.curve,
      vol,
    )
    swaption.set_pricing_engine(black_engine)
    let black_price = @valuation.Instrument::npv(swaption)
    let vega = match @valuation.Instrument::result(swaption, "vega") {
      @valuation.Real(value) => value
      _ => fail("Expected a real Black swaption vega")
    }
    swaption.set_pricing_engine(engine)
    let model_price = @valuation.Instrument::npv(swaption)
    // QuantLib reports these comparisons as diagnostics.
    if (black_price - model_price).abs() / vega > 0.1 {
      println(
        "Secondary swaption \{i} (market smile \{market_smile}): Black premium \{black_price}, model premium \{model_price}, market vega \{vega}",
      )
    }
  }
}

///|
test "markovfunctional.cpp::testCalibrationTwoInstrumentSets" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2012, 11, 14)
    @observe.Settings::set(evaluation_date=Some(today))
    let (flat, market) = mf_markets()
    let swap_index = @swap_indexes.EuriborSwapIsdaFixA::new(mf_years(1))
    mf_calibrate_secondary_swaptions(flat, today, swap_index, false)
    mf_calibrate_secondary_swaptions(market, today, swap_index, true)
  })
}

///|
test "markovfunctional.cpp::testBermudanSwaption" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2012, 11, 14)
    @observe.Settings::set(evaluation_date=Some(today))
    let (_, market) = mf_markets()
    let swap_index = @swap_indexes.EuriborSwapIsdaFixA::new(mf_years(1))
    let index = @ibor.Euribor6M::new(forwarding=market.curve).as_ibor_index()
    let expiries = mf_expiries(today, 9, 1, @time.Years)
    let tenors = Array::makei(9, i => mf_years(9 - i))
    let model = @gaussian.MarkovFunctional::new(
      market.curve,
      0.01,
      [],
      [1.0],
      market.swaption_vol,
      expiries,
      tenors,
      swap_index,
      model_settings=mf_settings(32, 16),
    )
    let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=64,
      std_devs=7.0,
    )
    let underlying = @coupons_swaps.MakeVanillaSwap::new(
        mf_years(10),
        index,
        fixed_rate=0.03,
      )
      .with_effective_date(mf_target_calendar().advance(today, 2, @time.Days))
      .receive_fixed(flag=false)
      .build()
    let european_swaptions = []
    for expiry in expiries {
      let swaption = @rates_options.Swaption::new(
        underlying,
        @valuation.EuropeanExercise::new(expiry),
      )
      swaption.set_pricing_engine(engine)
      european_swaptions.push(swaption)
    }
    let bermudan = @rates_options.Swaption::new(
      underlying,
      @valuation.BermudanExercise::new(expiries),
    )
    bermudan.set_pricing_engine(engine)
    let cached_values = [
      0.0030757, 0.0107344, 0.0179862, 0.0225881, 0.0243215, 0.0229148, 0.0191415,
      0.0139035, 0.0076354,
    ]
    for i, european in european_swaptions {
      @testkit.assert_golden(
        @valuation.Instrument::npv(european),
        cached_values[i],
        atol=0.0001,
        rtol=0.0,
      )
    }
    @testkit.assert_golden(
      @valuation.Instrument::npv(bermudan),
      0.0327776,
      atol=0.0001,
      rtol=0.0,
    )
  })
}
