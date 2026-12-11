// Ported from QuantLib v1.44 test-suite/swaptionvolatilitymatrix.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2007 Cristina Duminuco

///|
struct SwaptionMatrixTestFixture {
  matrix : @swaption.SwaptionVolatilityMatrix
  quotes : Array[Array[@quotes.SimpleQuote]]
  option_tenors : Array[@time.Period]
  swap_tenors : Array[@time.Period]
  expected_vols : Array[Array[Double]]
  evaluation_date : @time.Date
}

///|
fn swaption_matrix_test_fixture(
  fixed_reference_date : Bool,
  floating_market_data : Bool,
) -> SwaptionMatrixTestFixture raise @base.QlError {
  let evaluation_date = @time.Date::new(2020, 1, 2)
  @observe.Settings::set(evaluation_date=Some(evaluation_date))
  let calendar = @time.Calendar::new(
    implementation=Some(@test_calendars.TARGET::new()),
  )
  let option_tenors = [
    @time.Period::new(1, Months),
    @time.Period::new(6, Months),
    @time.Period::new(1, Years),
    @time.Period::new(5, Years),
    @time.Period::new(10, Years),
    @time.Period::new(30, Years),
  ]
  let swap_tenors = [1, 5, 10, 30].map(n => @time.Period::new(n, Years))
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let expected_vols = [
    [0.130, 0.156, 0.139, 0.122],
    [0.144, 0.158, 0.146, 0.126],
    [0.160, 0.159, 0.147, 0.129],
    [0.164, 0.147, 0.137, 0.122],
    [0.140, 0.130, 0.125, 0.110],
    [0.113, 0.109, 0.107, 0.093],
  ]
  let vols = @linear_algebra.Matrix::from_rows(expected_vols)
  let quotes = expected_vols.map(row => {
    row.map(v => @quotes.SimpleQuote::new(Some(v)))
  })
  let handles = quotes.map(row => row.map(q => @quotes.quote_handle(q)))
  let matrix = if floating_market_data {
    if fixed_reference_date {
      @swaption.SwaptionVolatilityMatrix::with_reference_date_quote(
        evaluation_date,
        calendar,
        @time.ModifiedFollowing,
        option_tenors,
        swap_tenors,
        handles,
        day_counter,
      )
    } else {
      @swaption.SwaptionVolatilityMatrix::with_settlement_days_quote(
        calendar,
        @time.ModifiedFollowing,
        option_tenors,
        swap_tenors,
        handles,
        day_counter,
      )
    }
  } else if fixed_reference_date {
    @swaption.SwaptionVolatilityMatrix::with_reference_date(
      evaluation_date,
      calendar,
      @time.ModifiedFollowing,
      option_tenors,
      swap_tenors,
      vols,
      day_counter,
    )
  } else {
    @swaption.SwaptionVolatilityMatrix::with_settlement_days(
      calendar,
      @time.ModifiedFollowing,
      option_tenors,
      swap_tenors,
      vols,
      day_counter,
    )
  }
  {
    matrix,
    quotes,
    evaluation_date,
    option_tenors,
    swap_tenors,
    expected_vols,
  }
}

///|
test "swaptionvolatilitymatrix.cpp::testSwaptionVolMatrixCoherence" {
  @observe.with_saved_settings(fn() raise {
    for fixed_reference_date in [false, true] {
      for floating_market_data in [false, true] {
        let fixture = swaption_matrix_test_fixture(
          fixed_reference_date, floating_market_data,
        )
        let structure : &@swaption.SwaptionVolatilityStructure = fixture.matrix
        let option_dates = @swaption.SwaptionVolatilityDiscrete::option_dates(
          fixture.matrix,
        )
        let option_times = @swaption.SwaptionVolatilityDiscrete::option_times(
          fixture.matrix,
        )
        let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(c => {
            @observe.Observable::node(c)
          },
        )
        curve.link_to(
          Some(
            @yield.FlatForward::with_rate(
              fixture.evaluation_date,
              0.05,
              @daycounters.Actual365Fixed::new().to_day_counter(),
            ),
          ),
        )
        let surface : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(v => {
            @observe.Observable::node(v)
          },
        )
        surface.link_to(Some(structure))
        let engine = @swaption_basic.BlackSwaptionEngine::new(curve, surface)
        for i, tenor in fixture.option_tenors {
          let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
            structure, tenor,
          )
          assert_eq(date, option_dates[i])
          assert_true(
            @ql_math.close(
              @curvebase.TermStructure::time_from_reference(structure, date),
              option_times[i],
            ),
          )
        }
        for j, tenor in fixture.swap_tenors {
          let length = structure.swap_length_tenor(tenor)
          assert_true(@ql_math.close(length, @time.years(tenor)))
          let index = @test_swap_indexes.EuriborSwapIsdaFixA::new(
            tenor,
            forwarding=curve,
          )
          for i, expiry in fixture.option_tenors {
            let date = @volatility.VolatilityTermStructure::option_date_from_tenor(
              structure, expiry,
            )
            let expected = fixture.expected_vols[i][j]
            for
              actual in [
                structure.volatility_period_tenor(
                  expiry,
                  tenor,
                  0.05,
                  extrapolate=true,
                ),
                structure.volatility_date_tenor(
                  date,
                  tenor,
                  0.05,
                  extrapolate=true,
                ),
                structure.volatility_time_length(
                  option_times[i],
                  length,
                  0.05,
                  extrapolate=true,
                ),
              ] {
              @testkit.assert_golden(actual, expected, atol=1.0e-16, rtol=0.0)
            }
            let option = @test_builders.MakeSwaption::new(index, expiry)
              .with_pricing_engine(Some(engine))
              .build()
            assert_eq(option.exercise().date(0), option_dates[i])
            let swap = option.underlying()
            assert_true(
              @ql_math.close(
                structure.swap_length_dates(
                  @swapbase.Swap::start_date(swap),
                  @swapbase.Swap::maturity_date(swap),
                ),
                length,
              ),
            )
            let npv = @valuation.Instrument::npv(option)
            let recovered = recover_swaption_vol(
              option,
              curve,
              npv,
              expected * 0.98,
              1.0e-6,
              1.0e-6,
              Spot,
            )
            @testkit.assert_golden(recovered, expected, atol=1.0e-6, rtol=0.0)
          }
        }
      }
    }
  })
}

///|
test "swaptionvolatilitymatrix.cpp::testSwaptionVolMatrixObservability" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2020, 1, 2)
    let option_date = reference_date.add_period(
      @time.Period::new(1, @time.Months),
    )
    for fixed_reference_date in [false, true] {
      for floating_market_data in [false, true] {
        let fixture = swaption_matrix_test_fixture(
          fixed_reference_date, floating_market_data,
        )
        let structure : &@swaption.SwaptionVolatilityStructure = fixture.matrix
        let initial_vol = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
          structure,
          option_date,
          @time.Period::new(1, @time.Years),
          0.02,
        )
        @observe.Settings::set(
          evaluation_date=Some(
            reference_date.sub_period(@time.Period::new(1, @time.Years)),
          ),
        )
        let revised_reference_vol = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
          structure,
          option_date,
          @time.Period::new(1, @time.Years),
          0.02,
        )
        if fixed_reference_date {
          assert_eq(revised_reference_vol, initial_vol)
        } else {
          assert_true(revised_reference_vol != initial_vol)
        }
        @observe.Settings::set(evaluation_date=Some(reference_date))
        if floating_market_data {
          fixture.quotes[0][0].set_value(10.0)
          let revised_market_vol = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
            structure,
            option_date,
            @time.Period::new(1, @time.Years),
            0.02,
          )
          fixture.quotes[0][0].set_value(fixture.expected_vols[0][0])
          assert_true(revised_market_vol != initial_vol)
        } else {
          fixture.quotes[0][0].set_value(10.0)
          let unchanged_market_vol = @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
            structure,
            option_date,
            @time.Period::new(1, @time.Years),
            0.02,
          )
          assert_eq(unchanged_market_vol, initial_vol)
        }
      }
    }
  })
}
