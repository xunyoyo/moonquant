// Ported from QuantLib v1.44 ql/pricingengines/swaption/blackswaptionengine.hpp.
// Ported from QuantLib v1.44 test-suite/swaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2020 Marcin Rybacki

///|
test "Black-style swaption specializations agree with their pricing formulas" {
  let strike = 0.04
  let forward = 0.05
  let std_dev = 0.12
  let annuity = 125.0
  let exercise_time = 2.5
  let shift = 0.01
  let black = @swaption_basic.Black76Spec::new()
  let normal = @swaption_basic.BachelierSpec::new()
  let black_value = black.value(Call, strike, forward, std_dev, annuity, shift)
  let normal_value = normal.value(
    Call,
    strike,
    forward,
    std_dev,
    annuity,
    shift,
  )
  assert_true(black_value > 0.0)
  assert_true(normal_value > 0.0)
  assert_eq(
    black_value,
    @formulas.black_formula(
      Call,
      strike,
      forward,
      std_dev,
      discount=annuity,
      displacement=shift,
    ),
  )
  assert_eq(
    black.vega(strike, forward, std_dev, exercise_time, annuity, shift),
    exercise_time.sqrt() *
    @formulas.black_formula_std_dev_derivative(
      strike,
      forward,
      std_dev,
      discount=annuity,
      displacement=shift,
    ),
  )
  assert_eq(
    black.delta(Call, strike, forward, std_dev, annuity, shift),
    @formulas.black_formula_forward_derivative(
      Call,
      strike,
      forward,
      std_dev,
      discount=annuity,
      displacement=shift,
    ),
  )
  assert_eq(
    normal_value,
    @formulas.bachelier_black_formula(
      Call,
      strike,
      forward,
      std_dev,
      discount=annuity,
    ),
  )
  assert_eq(
    normal.vega(strike, forward, std_dev, exercise_time, annuity, shift),
    exercise_time.sqrt() *
    @formulas.bachelier_black_formula_std_dev_derivative(
      strike,
      forward,
      std_dev,
      discount=annuity,
    ),
  )
  assert_eq(
    normal.delta(Call, strike, forward, std_dev, annuity, shift),
    @formulas.bachelier_black_formula_forward_derivative(
      Call,
      strike,
      forward,
      std_dev,
      discount=annuity,
    ),
  )
}

///|
struct BlackSwaptionFixture {
  today : @time.Date
  curve : @observe.Handle[&@yield.YieldTermStructure]
  calendar : @time.Calendar
  index : @indexes.IborIndex
  fixed_day_count : @time.DayCounter
}

///|
fn black_swaption_fixture(
  today : @time.Date,
) -> BlackSwaptionFixture raise @base.QlError {
  @observe.Settings::set(evaluation_date=Some(today))
  let fixed_day_count = @daycounters.Thirty360::new(
    @daycounters.Thirty360Convention::BondBasis,
  ).to_day_counter()
  let floating_day_count = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@test_calendars.TARGET::new()),
  )
  let settlement = calendar.advance(today, 2, Days)
  let raw_curve = @yield.FlatForward::with_rate(
    settlement, 0.05, floating_day_count,
  )
  let curve : &@yield.YieldTermStructure = raw_curve
  let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  curve_handle.link_to(Some(curve))
  let index = @test_ibor.Euribor6M::new(forwarding=curve_handle).as_ibor_index()
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  { today, curve: curve_handle, calendar, index, fixed_day_count, }
}

///|
fn black_swap(
  fixture : BlackSwaptionFixture,
  tenor : @time.Period,
  exercise_date : @time.Date,
  strike : Double,
  spread : Double,
  swap_type : @swapbase.SwapType,
) -> @coupons_swaps.VanillaSwap raise @base.QlError {
  let start_date = fixture.calendar.advance(exercise_date, 2, @time.Days)
  @base.ql_wrap(fn() raise {
    @coupons_swaps.MakeVanillaSwap::new(tenor, fixture.index, fixed_rate=strike)
    .with_effective_date(start_date)
    .with_fixed_leg_tenor(@time.Period::new(1, @time.Years))
    .with_fixed_leg_day_count(fixture.fixed_day_count)
    .with_floating_leg_spread(spread)
    .with_type(swap_type)
    .build()
  })
}

///|
fn priced_swaption(
  fixture : BlackSwaptionFixture,
  swap : &@swapbase.FixedVsFloatingSwap,
  exercise_date : @time.Date,
  volatility : Double,
  settlement_type~ : @rates_options.SettlementType = @rates_options.SettlementType::Physical,
  settlement_method~ : @rates_options.SettlementMethod = @rates_options.SettlementMethod::PhysicalOTC,
  annuity_model~ : @swaption_basic.CashAnnuityModel = @swaption_basic.CashAnnuityModel::SwapRate,
) -> @rates_options.Swaption raise @base.QlError {
  let engine = @swaption_basic.BlackSwaptionEngine::with_quote(
    fixture.curve,
    @quotes.make_quote_handle(volatility),
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    annuity_model~,
  )
  let swaption = @rates_options.Swaption::new(
    swap,
    @valuation.EuropeanExercise::new(exercise_date),
    delivery=settlement_type,
    settlement_method~,
  )
  @rates_options.Swaption::set_pricing_engine(swaption, engine)
  swaption
}

///|
test "swaption.cpp::testBlackEngineCaching" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
    let exercise_date = fixture.calendar.advance(fixture.today, 1, @time.Years)
    let swap = black_swap(
      fixture,
      @time.Period::new(1, @time.Years),
      exercise_date,
      0.03,
      0.0,
      @swapbase.SwapType::Payer,
    )
    let swaption = priced_swaption(fixture, swap, exercise_date, 0.12)
    assert_false(@valuation.Instrument::is_calculated(swaption))
    let _ = @valuation.Instrument::npv(swaption)
    assert_true(@valuation.Instrument::is_calculated(swaption))
  })
}

///|
test "swaption.cpp::testCachedValue" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2002, 3, 13))
    let exercise_date = fixture.calendar.advance(
      @curvebase.TermStructure::reference_date(fixture.curve.get()),
      5,
      @time.Years,
    )
    let swap = black_swap(
      fixture,
      @time.Period::new(10, @time.Years),
      exercise_date,
      0.06,
      0.0,
      @swapbase.SwapType::Payer,
    )
    let swaption = priced_swaption(fixture, swap, exercise_date, 0.20)
    let npv = @valuation.Instrument::npv(swaption)
    let expected = if @coupons_swaps.usingAtParCoupons() {
      0.036418158579
    } else {
      0.036421429684
    }
    @testkit.assert_golden(npv, expected, atol=1.0e-12, rtol=0.0)
    let spreaded = @yield.ZeroSpreadedTermStructure::new(
      fixture.curve,
      @quotes.make_quote_handle(-0.01),
    )
    let overnight_curve : &@yield.YieldTermStructure = spreaded
    let overnight_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
        @observe.Observable::node(structure)
      },
    )
    overnight_handle.link_to(Some(overnight_curve))
    let overnight_index = @test_ibor.Eonia::new(forwarding=overnight_handle).as_overnight_index()
    let start_date = fixture.calendar.advance(exercise_date, 2, @time.Days)
    let ois = @coupons_swaps.MakeOIS::new(
        @time.Period::new(10, @time.Years),
        overnight_index,
        fixed_rate=0.06,
      )
      .with_effective_date(start_date)
      .with_payment_frequency(@time.Annual)
      .with_fixed_leg_day_count(fixture.fixed_day_count)
      .build()
    let ois_swap : &@swapbase.FixedVsFloatingSwap = ois
    let ois_swaption = priced_swaption(fixture, ois_swap, exercise_date, 0.20)
    let ois_npv = @valuation.Instrument::npv(ois_swaption)
    @testkit.assert_golden(ois_npv, 0.014101075767, atol=1.0e-12, rtol=0.0)
  })
}

///|
test "swaption.cpp::testMakeSwaptionFixingDateNominal" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2015, 10, 9)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = @yield.FlatForward::with_rate(today, 0.05, dc)
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
        @observe.Observable::node(structure)
      },
    )
    handle.link_to(Some(curve))
    let swap_index = @test_swap_indexes.EuriborSwapIsdaFixA::new(
      @time.Period::new(5, @time.Years),
      forwarding=handle,
    )
    let fixing_date = @indexes.InterestRateIndex::fixing_calendar(swap_index).advance(
      today,
      1,
      @time.Years,
    )
    let swaption = @test_builders.MakeSwaption::new_with_fixing_date(
      swap_index,
      fixing_date,
      strike=0.05,
    ).build()
    assert_eq(
      @swapbase.FixedVsFloatingSwap::nominal(
        @rates_options.Swaption::underlying(swaption),
      ),
      1.0,
    )
    let custom = @test_builders.MakeSwaption::new_with_fixing_date(
        swap_index,
        fixing_date,
        strike=0.05,
      )
      .with_nominal(1234.0)
      .build()
    assert_eq(
      @swapbase.FixedVsFloatingSwap::nominal(
        @rates_options.Swaption::underlying(custom),
      ),
      1234.0,
    )
  })
}

///|
test "swaption.cpp::testMakeSwaptionWithExerciseCalendar" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2015, 10, 9)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = @yield.FlatForward::with_rate(today, 0.05, dc)
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
        @observe.Observable::node(structure)
      },
    )
    handle.link_to(Some(curve))
    let swap_index : &@coupons_swaps.SwapIndex = @test_swap_indexes.EuriborSwapIsdaFixA::new(
      @time.Period::new(5, @time.Years),
      forwarding=handle,
    )
    let target = @indexes.InterestRateIndex::fixing_calendar(swap_index)
    let us_impl : &@time.CalendarImpl = @test_calendars.UnitedStates::new(
      market=@test_calendars.UnitedStatesMarket::Settlement,
    )
    let us = @time.Calendar::new(implementation=Some(us_impl))
    let default_swaption = @test_builders.MakeSwaption::new(
      swap_index,
      @time.Period::new(1, @time.Years),
      strike=0.05,
    ).build()
    let default_exercise = @valuation.Exercise::dates(
        @rates_options.Swaption::exercise(default_swaption),
      )[0]
    let expected = target.advance(
      target.adjust(today),
      1,
      @time.Years,
      convention=@time.ModifiedFollowing,
    )
    assert_eq(default_exercise, expected)
    let custom_swaption = @test_builders.MakeSwaption::new(
        swap_index,
        @time.Period::new(1, @time.Years),
        strike=0.05,
      )
      .with_exercise_calendar(us)
      .build()
    let custom_exercise = @valuation.Exercise::dates(
        @rates_options.Swaption::exercise(custom_swaption),
      )[0]
    let expected_custom = us.advance(
      us.adjust(today),
      1,
      @time.Years,
      convention=@time.ModifiedFollowing,
    )
    assert_eq(custom_exercise, expected_custom)
    assert_true(custom_exercise != default_exercise)
    let explicit_date = target.advance(today, 6, @time.Months)
    let fixing_date = target.advance(today, 1, @time.Years)
    let explicit_swaption = @test_builders.MakeSwaption::new_with_fixing_date(
        swap_index,
        fixing_date,
        strike=0.05,
      )
      .with_exercise_calendar(us)
      .with_exercise_date(explicit_date)
      .build()
    assert_eq(
      @valuation.Exercise::dates(
        @rates_options.Swaption::exercise(explicit_swaption),
      )[0],
      explicit_date,
    )
  })
}

///|
let exercise_tenors : Array[@time.Period] = [1, 2, 3, 5, 7, 10].map(n => {
  @time.Period::new(n, Years)
})

///|
let swap_tenors : Array[@time.Period] = [1, 2, 3, 5, 7, 10, 15, 20].map(n => {
  @time.Period::new(n, Years)
})

///|
test "swaption.cpp::testStrikeDependency" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
    let strikes = [0.03, 0.04, 0.05, 0.06, 0.07]
    for exercise_tenor in exercise_tenors {
      let exercise_date = fixture.calendar.advance(
        fixture.today,
        exercise_tenor.length(),
        exercise_tenor.units(),
      )
      for length in swap_tenors {
        for
          swap_type in [@swapbase.SwapType::Payer, @swapbase.SwapType::Receiver] {
          let physical_values = Array::make(0, 0.0)
          let cash_values = Array::make(0, 0.0)
          for strike in strikes {
            let swap = black_swap(
              fixture, length, exercise_date, strike, 0.0, swap_type,
            )
            physical_values.push(
              @valuation.Instrument::npv(
                priced_swaption(fixture, swap, exercise_date, 0.20),
              ),
            )
            cash_values.push(
              @valuation.Instrument::npv(
                priced_swaption(
                  fixture,
                  swap,
                  exercise_date,
                  0.20,
                  settlement_type=@rates_options.SettlementType::Cash,
                  settlement_method=@rates_options.SettlementMethod::ParYieldCurve,
                ),
              ),
            )
          }
          for i in 0..<(strikes.length() - 1) {
            if swap_type == @swapbase.SwapType::Payer {
              assert_true(physical_values[i + 1] <= physical_values[i])
              assert_true(cash_values[i + 1] <= cash_values[i])
            } else {
              assert_true(physical_values[i + 1] >= physical_values[i])
              assert_true(cash_values[i + 1] >= cash_values[i])
            }
          }
        }
      }
    }
  })
}

///|
test "swaption.cpp::testSpreadDependency" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
    let spreads = [-0.002, -0.001, 0.0, 0.001, 0.002]
    for exercise_tenor in exercise_tenors {
      let exercise_date = fixture.calendar.advance(
        fixture.today,
        exercise_tenor.length(),
        exercise_tenor.units(),
      )
      for length in swap_tenors {
        for
          swap_type in [@swapbase.SwapType::Payer, @swapbase.SwapType::Receiver] {
          let physical_values = Array::make(0, 0.0)
          let cash_values = Array::make(0, 0.0)
          for spread in spreads {
            let swap = black_swap(
              fixture, length, exercise_date, 0.06, spread, swap_type,
            )
            physical_values.push(
              @valuation.Instrument::npv(
                priced_swaption(fixture, swap, exercise_date, 0.20),
              ),
            )
            cash_values.push(
              @valuation.Instrument::npv(
                priced_swaption(
                  fixture,
                  swap,
                  exercise_date,
                  0.20,
                  settlement_type=@rates_options.SettlementType::Cash,
                  settlement_method=@rates_options.SettlementMethod::ParYieldCurve,
                ),
              ),
            )
          }
          for i in 0..<(spreads.length() - 1) {
            if swap_type == @swapbase.SwapType::Payer {
              assert_true(physical_values[i + 1] >= physical_values[i])
              assert_true(cash_values[i + 1] >= cash_values[i])
            } else {
              assert_true(physical_values[i + 1] <= physical_values[i])
              assert_true(cash_values[i + 1] <= cash_values[i])
            }
          }
        }
      }
    }
  })
}

///|
test "swaption.cpp::testSpreadTreatment" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
    let spreads = [-0.002, -0.001, 0.0, 0.001, 0.002]
    for exercise_tenor in exercise_tenors {
      let exercise_date = fixture.calendar.advance(
        fixture.today,
        exercise_tenor.length(),
        exercise_tenor.units(),
      )
      for length in swap_tenors {
        for
          swap_type in [@swapbase.SwapType::Receiver, @swapbase.SwapType::Payer] {
          for spread in spreads {
            let source_swap = black_swap(
              fixture, length, exercise_date, 0.06, spread, swap_type,
            )
            let correction = @base.ql_wrap(fn() raise {
              spread *
              @swapbase.FixedVsFloatingSwap::floating_leg_bps(source_swap) /
              @swapbase.FixedVsFloatingSwap::fixed_leg_bps(source_swap)
            })
            let equivalent_swap = black_swap(
              fixture,
              length,
              exercise_date,
              0.06 + correction,
              0.0,
              swap_type,
            )
            let physical_source = @valuation.Instrument::npv(
              priced_swaption(fixture, source_swap, exercise_date, 0.20),
            )
            let physical_equivalent = @valuation.Instrument::npv(
              priced_swaption(fixture, equivalent_swap, exercise_date, 0.20),
            )
            let cash_source = @valuation.Instrument::npv(
              priced_swaption(
                fixture,
                source_swap,
                exercise_date,
                0.20,
                settlement_type=@rates_options.SettlementType::Cash,
                settlement_method=@rates_options.SettlementMethod::ParYieldCurve,
              ),
            )
            let cash_equivalent = @valuation.Instrument::npv(
              priced_swaption(
                fixture,
                equivalent_swap,
                exercise_date,
                0.20,
                settlement_type=@rates_options.SettlementType::Cash,
                settlement_method=@rates_options.SettlementMethod::ParYieldCurve,
              ),
            )
            @testkit.assert_golden(
              physical_source,
              physical_equivalent,
              atol=1.0e-6,
              rtol=0.0,
            )
            @testkit.assert_golden(
              cash_source,
              cash_equivalent,
              atol=1.0e-6,
              rtol=0.0,
            )
          }
        }
      }
    }
  })
}

///|
fn result_real(
  instrument : &@valuation.Instrument,
  name : String,
) -> Double raise @base.QlError {
  match
    @base.ql_wrap(fn() raise { @valuation.Instrument::result(instrument, name) }) {
    @valuation.AdditionalResult::Real(value) => value
    _ => @base.ql_fail("expected a real additional result")
  }
}

///|
test "swaption.cpp::testCashSettledSwaptions" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
    let conventions = [
      (
        @time.Unadjusted,
        @daycounters.Thirty360::new(@daycounters.Thirty360Convention::BondBasis).to_day_counter(),
      ),
      (@time.Unadjusted, @daycounters.Actual365Fixed::new().to_day_counter()),
      (
        @time.ModifiedFollowing,
        @daycounters.Thirty360::new(@daycounters.Thirty360Convention::BondBasis).to_day_counter(),
      ),
      (
        @time.ModifiedFollowing,
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ]
    for exercise_tenor in exercise_tenors {
      let exercise_date = fixture.calendar.advance(
        fixture.today,
        exercise_tenor.length(),
        exercise_tenor.units(),
      )
      for swap_tenor in swap_tenors {
        for (fixed_convention, fixed_day_count) in conventions {
          let start_date = fixture.calendar.advance(
            exercise_date,
            2,
            @time.Days,
          )
          let float_convention = fixture.index.business_day_convention()
          let maturity = fixture.calendar.advance_period(
            start_date,
            swap_tenor,
            convention=float_convention,
          )
          let float_schedule = @schedules.Schedule::new(
            start_date,
            maturity,
            @indexes.InterestRateIndex::tenor(fixture.index),
            fixture.calendar,
            float_convention,
            float_convention,
            Forward,
            false,
          )
          let fixed_schedule = @schedules.Schedule::new(
            start_date,
            maturity,
            @time.Period::new(1, Years),
            fixture.calendar,
            fixed_convention,
            fixed_convention,
            Forward,
            true,
          )
          let swap = @coupons_swaps.VanillaSwap::new(
            Receiver,
            1_000_000.0,
            fixed_schedule,
            0.05,
            fixed_day_count,
            float_schedule,
            fixture.index,
            0.0,
            @indexes.InterestRateIndex::day_counter(fixture.index),
          )
          let physical = priced_swaption(fixture, swap, exercise_date, 0.20)
          let cash = priced_swaption(
            fixture,
            swap,
            exercise_date,
            0.20,
            settlement_type=@rates_options.SettlementType::Cash,
            settlement_method=@rates_options.SettlementMethod::ParYieldCurve,
            annuity_model=@swaption_basic.CashAnnuityModel::SwapRate,
          )
          let physical_npv = @valuation.Instrument::npv(physical)
          let cash_npv = @valuation.Instrument::npv(cash)
          let fixed_bps = @base.ql_wrap(fn() raise {
            @swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap)
          })
          let physical_annuity = (fixed_bps / 1.0e-4).abs()
          let par_curve = @yield.FlatForward::with_rate(
            @curvebase.TermStructure::reference_date(fixture.curve.get()),
            @swapbase.FixedVsFloatingSwap::fair_rate(swap),
            fixed_day_count,
            compounding=Compounded,
            frequency=Annual,
          )
          let mut cash_annuity = 0.0
          for payment in @swapbase.FixedVsFloatingSwap::fixed_leg(swap) {
            cash_annuity += payment.amount() /
              0.05 *
              par_curve.discount(@observe.Event::date(payment))
          }
          let npv_ratio = cash_npv / physical_npv
          let annuity_ratio = cash_annuity / physical_annuity
          @testkit.assert_golden(
            npv_ratio,
            annuity_ratio,
            atol=1.0e-10,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
fn check_swaption_delta_bump(use_bachelier : Bool) -> Unit raise {
  let today = @time.Date::new(2020, 1, 2)
  @observe.Settings::set(evaluation_date=Some(today))
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let projection_quote = @quotes.SimpleQuote::new(Some(0.01))
  let projection_handle = @quotes.quote_handle(projection_quote)
  let projection_curve = @yield.FlatForward::new(
    today,
    projection_handle,
    day_counter=dc,
  )
  let projection : &@yield.YieldTermStructure = projection_curve
  let projection_ts_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  projection_ts_handle.link_to(Some(projection))
  let discount_curve = @yield.FlatForward::with_rate(today, 0.0085, dc)
  let discount : &@yield.YieldTermStructure = discount_curve
  let discount_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  discount_handle.link_to(Some(discount))
  let index = @test_ibor.Euribor6M::new(forwarding=projection_ts_handle).as_ibor_index()
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let fixture : BlackSwaptionFixture = {
    today,
    curve: discount_handle,
    calendar,
    index,
    fixed_day_count: @daycounters.Thirty360::new(BondBasis).to_day_counter(),
  }
  let swap_engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=discount_handle,
  )
  let bump = 1.0e-4
  for vol in [0.0, 0.10, 0.20, 0.30, 0.70, 0.90] {
    let volatility = if use_bachelier { vol / 100.0 } else { vol }
    let engine : &@rates_options.SwaptionEngine = if use_bachelier {
      @swaption_basic.BachelierSwaptionEngine::with_quote(
        discount_handle,
        @quotes.make_quote_handle(volatility),
      )
      as &@rates_options.SwaptionEngine
    } else {
      @swaption_basic.BlackSwaptionEngine::with_quote(
        discount_handle,
        @quotes.make_quote_handle(volatility),
      )
      as &@rates_options.SwaptionEngine
    }
    for exercise in exercise_tenors {
      let date = calendar.advance_period(today, exercise)
      for tenor in swap_tenors {
        for strike in [0.03, 0.04, 0.05, 0.06, 0.07] {
          for
            (kind, delivery, settlement) in [
              (
                @swapbase.Receiver,
                @rates_options.Physical,
                @rates_options.PhysicalOTC,
              ),
              (Payer, Cash, CollateralizedCashPrice),
            ] {
            projection_handle.link_to(
              Some(@quotes.SimpleQuote::new(Some(0.01))),
            )
            let swap = black_swap(fixture, tenor, date, strike, 0.0, kind)
            @swapbase.set_swap_pricing_engine(swap, swap_engine)
            let fair = @swapbase.FixedVsFloatingSwap::fair_rate(swap)
            let option = @rates_options.Swaption::new(
              swap,
              @valuation.EuropeanExercise::new(date),
              delivery~,
              settlement_method=settlement,
            )
            option.set_pricing_engine(engine)
            let price = @valuation.Instrument::npv(option)
            let delta = result_real(option, "delta") * bump
            projection_handle.link_to(
              Some(@quotes.SimpleQuote::new(Some(0.01 + bump))),
            )
            let bumped_fair = @swapbase.FixedVsFloatingSwap::fair_rate(swap)
            let bumped_price = @valuation.Instrument::npv(option)
            let bumped_delta = result_real(option, "delta") * bump
            let estimate = (bumped_price - price) / (bumped_fair - fair) * bump
            assert_true(
              delta.min(bumped_delta) - 1.0e-10 < estimate &&
              estimate < delta.max(bumped_delta) + 1.0e-10,
            )
          }
        }
      }
    }
  }
}

///|
test "swaption.cpp::testSwaptionDeltaInBlackModel" {
  @observe.with_saved_settings(fn() raise { check_swaption_delta_bump(false) })
}

///|
test "swaption.cpp::testSwaptionDeltaInBachelierModel" {
  @observe.with_saved_settings(fn() raise { check_swaption_delta_bump(true) })
}

///|
test "swaption.cpp::testVega" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
    let shift = 1.0e-8
    for exercise in exercise_tenors {
      let date = fixture.calendar.advance_period(fixture.today, exercise)
      for tenor in swap_tenors {
        for strike in [0.03, 0.04, 0.05, 0.06, 0.07] {
          for
            (kind, delivery, settlement) in [
              (
                @swapbase.Receiver,
                @rates_options.Physical,
                @rates_options.PhysicalOTC,
              ),
              (Payer, Cash, ParYieldCurve),
            ] {
            let swap = black_swap(fixture, tenor, date, strike, 0.0, kind)
            for vol in [0.01, 0.20, 0.30, 0.70, 0.90] {
              let make_option = fn(v) raise {
                priced_swaption(
                  fixture,
                  swap,
                  date,
                  v,
                  settlement_type=delivery,
                  settlement_method=settlement,
                )
              }
              let option = make_option(vol)
              let npv = @valuation.Instrument::npv(option)
              let up = @valuation.Instrument::npv(make_option(vol + shift))
              let down = @valuation.Instrument::npv(make_option(vol - shift))
              let numerical = (up - down) / (200.0 * shift)
              if numerical / npv > 1.0e-7 {
                @testkit.assert_golden(
                  result_real(option, "vega") / 100.0,
                  numerical,
                  atol=0.0,
                  rtol=0.015,
                )
              }
            }
          }
        }
      }
    }
  })
}

///|
struct ImpliedVolFunction {
  engine : @swaption_basic.BlackSwaptionEngine
  quote : @quotes.SimpleQuote
  results : @valuation.InstrumentResults
  target : Double
}

///|
fn ImpliedVolFunction::price_at(self : Self, vol : Double) -> Unit raise {
  if @quotes.Quote::value(self.quote) != vol {
    self.quote.set_value(vol)
    self.engine.calculate()
  }
}

///|
impl @solvers1d.SolverFunction for ImpliedVolFunction with fn value(self, vol) {
  self.price_at(vol)
  guard self.results.value is Some(price) else {
    @base.ql_fail("missing swaption price")
  }
  price - self.target
}

///|
impl @solvers1d.SolverFunction for ImpliedVolFunction with fn derivative(
  self,
  vol,
) {
  self.price_at(vol)
  guard self.results.additional_results.get("vega") is Some(Real(vega)) else {
    @base.ql_fail("vega not provided")
  }
  Some(vega)
}

///|
/// Exercise the quote-driven pricing and vega used by the instrument's Newton solver.
fn recover_swaption_vol(
  option : @rates_options.Swaption,
  curve : @observe.Handle[&@yield.YieldTermStructure],
  value : Double,
  guess : Double,
  accuracy : Double,
  min_vol : Double,
  price_type : @rates_options.PriceType,
) -> Double raise {
  let quote = @quotes.SimpleQuote::new(Some(-1.0))
  let engine = @swaption_basic.BlackSwaptionEngine::with_quote(
    curve,
    @quotes.quote_handle(quote),
  )
  let core = @rates_options.SwaptionEngine::core(engine)
  option.setupArguments(core.get_arguments())
  let target = if price_type == Forward {
    value * curve.get().discount(option.exercise().date(0))
  } else {
    value
  }
  let objective : ImpliedVolFunction = {
    engine,
    quote,
    results: core.get_results(),
    target,
  }
  let solver = @solvers1d.NewtonSafe::new()
  solver.set_max_evaluations(100)
  solver.solve_with_bracket(objective, accuracy, guess, min_vol, 4.0)
}

///|
fn swaption_price(
  option : @rates_options.Swaption,
  price_type : @rates_options.PriceType,
) -> Double raise {
  match price_type {
    Spot => @valuation.Instrument::npv(option)
    Forward => result_real(option, "forwardPrice")
  }
}

///|
fn implied_volatility_recovery(use_ois : Bool) -> Unit raise {
  let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
  let spreaded = @yield.ZeroSpreadedTermStructure::new(
    fixture.curve,
    @quotes.make_quote_handle(-0.01),
  )
  let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(c => {
      @observe.Observable::node(c)
    },
  )
  forwarding.link_to(Some(spreaded))
  let index = @test_ibor.Eonia::new(forwarding~).as_overnight_index()
  let tolerance = 1.0e-8
  for exercise in exercise_tenors {
    let date = fixture.calendar.advance_period(fixture.today, exercise)
    for tenor in swap_tenors {
      for strike in [0.02, 0.03, 0.04, 0.05, 0.06, 0.07] {
        for kind in [@swapbase.Receiver, Payer] {
          let swap : &@swapbase.FixedVsFloatingSwap = if use_ois {
            let ois = @coupons_swaps.MakeOIS::new(
                tenor,
                index,
                fixed_rate=strike,
              )
              .with_effective_date(fixture.calendar.advance(date, 2, Days))
              .with_payment_frequency(Annual)
              .with_fixed_leg_day_count(fixture.fixed_day_count)
              .with_type(kind)
              .build()
            ois as &@swapbase.FixedVsFloatingSwap
          } else {
            black_swap(fixture, tenor, date, strike, 0.0, kind)
            as &@swapbase.FixedVsFloatingSwap
          }
          for
            (delivery, settlement) in [
              (@rates_options.Physical, @rates_options.PhysicalOTC),
              (Cash, ParYieldCurve),
            ] {
            for price_type in [@rates_options.Spot, Forward] {
              for vol in [0.01, 0.05, 0.10, 0.20, 0.30, 0.70, 0.90] {
                let option = priced_swaption(
                  fixture,
                  swap,
                  date,
                  vol,
                  settlement_type=delivery,
                  settlement_method=settlement,
                  annuity_model=DiscountCurve,
                )
                let value = swaption_price(option, price_type)
                let recovered = recover_swaption_vol(
                  option,
                  fixture.curve,
                  value,
                  0.10,
                  tolerance,
                  1.0e-7,
                  price_type,
                ) catch {
                  err => {
                    option.set_pricing_engine(
                      @swaption_basic.BlackSwaptionEngine::with_constant_vol(
                        fixture.curve,
                        0.0,
                      ),
                    )
                    if (value - swaption_price(option, price_type)).abs() <
                      tolerance {
                      continue
                    }
                    raise err
                  }
                }
                if (recovered - vol).abs() > tolerance {
                  option.set_pricing_engine(
                    @swaption_basic.BlackSwaptionEngine::with_constant_vol(
                      fixture.curve,
                      recovered,
                    ),
                  )
                  @testkit.assert_golden(
                    swaption_price(option, price_type),
                    value,
                    atol=tolerance,
                    rtol=0.0,
                  )
                }
              }
            }
          }
        }
      }
    }
  }
}

///|
test "swaption.cpp::testImpliedVolatility" {
  @observe.with_saved_settings(fn() raise { implied_volatility_recovery(false) })
}

///|
test "swaption.cpp::testImpliedVolatilityOis" {
  @observe.with_saved_settings(fn() raise { implied_volatility_recovery(true) })
}

///|
test "Bachelier scalar and quote constructors bind the model to the smile shift" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2020, 1, 10)
    let fixture = black_swaption_fixture(today)
    let start = fixture.calendar.advance(today, 2, Years)
    let maturity = fixture.calendar.advance(start, 2, Years)
    let annual = @time.Period::new(1, Years)
    let schedule = @schedules.Schedule::new(
      start,
      maturity,
      annual,
      fixture.calendar,
      Following,
      Following,
      Forward,
      false,
    )
    let day_count = fixture.fixed_day_count
    let forwarding : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today,
      0.05,
      day_count,
      compounding=Compounded,
      frequency=Annual,
    )
    fixture.curve.link_to(Some(forwarding))
    let index = @test_ibor.Euribor1Y::new(forwarding=fixture.curve).as_ibor_index()
    let swap = @coupons_swaps.VanillaSwap::new(
      Payer,
      1.0,
      schedule,
      0.05,
      day_count,
      schedule,
      index,
      0.0,
      @indexes.InterestRateIndex::day_counter(index),
    )
    let discount_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today,
      0.03,
      day_count,
      compounding=Compounded,
      frequency=Annual,
    )
    let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    discount.link_to(Some(discount_curve))
    let option = @rates_options.Swaption::new(
      swap,
      @valuation.EuropeanExercise::new(start),
      delivery=Cash,
      settlement_method=ParYieldCurve,
    )
    // Two annual unit coupons discounted first to swap start, then to today.
    let annuity = (1.0 / 1.05 + 1.0 / (1.05 * 1.05)) / (1.03 * 1.03)
    let vol = 0.01
    let quote = @quotes.make_quote_handle(vol)
    let expiry = @daycounters.Actual365Fixed::new()
      .to_day_counter()
      .year_fraction(today, start)
    let expected_price = @formulas.bachelier_black_formula(
      Call,
      0.05,
      0.05,
      vol * expiry.sqrt(),
      discount=annuity,
    )
    for
      (engine, shift) in [
        (
          @swaption_basic.BachelierSwaptionEngine::with_constant_vol(
            discount,
            vol,
            annuity_model=SwapRate,
          ),
          0.0,
        ),
        (
          @swaption_basic.BachelierSwaptionEngine::with_quote(
            discount,
            quote,
            annuity_model=SwapRate,
          ),
          0.0,
        ),
        (
          @swaption_basic.BachelierSwaptionEngine::with_constant_vol(
            discount, vol,
          ),
          1.0,
        ),
        (
          @swaption_basic.BachelierSwaptionEngine::with_quote(discount, quote),
          1.0,
        ),
      ] {
      let smile = engine
        .volatility()
        .get()
        .smile_section_date_tenor(start, @time.Period::new(2, Years))
      assert_eq(smile.shift(), shift)
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected_price,
        atol=1.0e-12,
        rtol=0.0,
      )
      @testkit.assert_golden(
        result_real(option, "annuity"),
        annuity,
        atol=1.0e-12,
        rtol=0.0,
      )
      @testkit.assert_golden(
        result_real(option, "atmForward"),
        0.05,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
suberror MissingCalibration {
  MissingCalibration(String)
}

///|
struct UncalibratedFormula {
  missing : String
}

///|
fn UncalibratedFormula::evaluate(self : Self, name : String) -> Double raise {
  if self.missing == name {
    raise MissingCalibration(name)
  }
  0.0
}

///|
impl @swaption_basic.SwaptionFormula for UncalibratedFormula with fn volatility_type(
  _,
) {
  @volatility.Normal
}

///|
impl @swaption_basic.SwaptionFormula for UncalibratedFormula with fn value(
  self,
  _,
  _,
  _,
  _,
  _,
  _,
) {
  self.evaluate("value")
}

///|
impl @swaption_basic.SwaptionFormula for UncalibratedFormula with fn vega(
  self,
  _,
  _,
  _,
  _,
  _,
  _,
) {
  self.evaluate("vega")
}

///|
impl @swaption_basic.SwaptionFormula for UncalibratedFormula with fn delta(
  self,
  _,
  _,
  _,
  _,
  _,
  _,
) {
  self.evaluate("delta")
}

///|
fn assert_missing_calibration(
  expected : String,
  price : () -> Double raise,
) -> Unit raise {
  try price() catch {
    MissingCalibration(actual) => assert_eq(actual, expected)
    error => raise error
  } noraise {
    _ => fail("expected MissingCalibration from " + expected)
  }
}

///|
test "swaption pricing propagates custom formula errors" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
    let exercise = fixture.calendar.advance(fixture.today, 1, Years)
    let swap = black_swap(
      fixture,
      @time.Period::new(2, Years),
      exercise,
      0.05,
      0.0,
      Payer,
    )
    let option = @rates_options.Swaption::new(
      swap,
      @valuation.EuropeanExercise::new(exercise),
    )
    for missing in ["value", "vega", "delta"] {
      let engine = @swaption_basic.BlackStyleSwaptionEngine::with_constant_vol(
        UncalibratedFormula::{ missing, },
        fixture.curve,
        0.01,
      )
      option.set_pricing_engine(engine)
      assert_missing_calibration(missing, fn() raise {
        @valuation.Instrument::npv(option)
      })
    }
  })
}

///|
struct UncalibratedSwap {
  underlying : @coupons_swaps.VanillaSwap
  missing : String
}

///|
impl @observe.Observable for UncalibratedSwap with fn node(self) {
  @observe.Observable::node(self.underlying)
}

///|
impl @valuation.Instrument for UncalibratedSwap with fn base(self) {
  @valuation.Instrument::base(self.underlying)
}

///|
impl @valuation.Instrument for UncalibratedSwap with fn is_expired(self) {
  @valuation.Instrument::is_expired(self.underlying)
}

///|
impl @valuation.Instrument for UncalibratedSwap with fn valuation_date(self) {
  if self.missing == "valuationDate" {
    raise MissingCalibration(self.missing)
  }
  @valuation.Instrument::valuation_date(self.underlying)
}

///|
impl @swapbase.Swap for UncalibratedSwap with fn swap_base(self) {
  @swapbase.Swap::swap_base(self.underlying)
}

///|
impl @swapbase.Swap for UncalibratedSwap with fn fetch_results(self, results) {
  @swapbase.Swap::fetch_results(self.underlying, results)
}

///|
impl @swapbase.FixedVsFloatingSwap for UncalibratedSwap with fn fixed_vs_floating_base(
  self,
) {
  @swapbase.FixedVsFloatingSwap::fixed_vs_floating_base(self.underlying)
}

///|
impl @swapbase.FixedVsFloatingSwap for UncalibratedSwap with fn setup_floating_arguments(
  self,
  args,
) {
  @swapbase.FixedVsFloatingSwap::setup_floating_arguments(self.underlying, args)
}

///|
impl @swapbase.FixedVsFloatingSwap for UncalibratedSwap with fn fair_rate(self) {
  if self.missing == "fairRate" {
    raise MissingCalibration(self.missing)
  }
  @swapbase.FixedVsFloatingSwap::fair_rate(self.underlying)
}

///|
impl @swapbase.FixedVsFloatingSwap for UncalibratedSwap with fn floating_leg_bps(
  self,
) {
  if self.missing == "floatingLegBPS" {
    raise MissingCalibration(self.missing)
  }
  @swapbase.FixedVsFloatingSwap::floating_leg_bps(self.underlying)
}

///|
impl @swapbase.FixedVsFloatingSwap for UncalibratedSwap with fn fixed_leg_bps(
  self,
) {
  if self.missing == "fixedLegBPS" {
    raise MissingCalibration(self.missing)
  }
  @swapbase.FixedVsFloatingSwap::fixed_leg_bps(self.underlying)
}

///|
test "Black and Bachelier pricing propagate underlying swap errors" {
  @observe.with_saved_settings(fn() raise {
    let fixture = black_swaption_fixture(@time.Date::new(2020, 1, 2))
    let exercise = fixture.calendar.advance(fixture.today, 1, Years)
    let engines : Array[&@rates_options.SwaptionEngine] = [
      @swaption_basic.BlackSwaptionEngine::with_constant_vol(
        fixture.curve,
        0.20,
      ),
      @swaption_basic.BachelierSwaptionEngine::with_constant_vol(
        fixture.curve,
        0.01,
      ),
    ]
    for
      (missing, spread, delivery, settlement_method) in [
        (
          "valuationDate",
          0.0,
          @rates_options.Physical,
          @rates_options.PhysicalOTC,
        ),
        ("fairRate", 0.0, Physical, PhysicalOTC),
        ("floatingLegBPS", 0.001, Physical, PhysicalOTC),
        ("fixedLegBPS", 0.001, Physical, PhysicalOTC),
        ("fixedLegBPS", 0.0, Physical, PhysicalOTC),
        ("fixedLegBPS", 0.0, Cash, CollateralizedCashPrice),
      ] {
      let underlying = black_swap(
        fixture,
        @time.Period::new(2, Years),
        exercise,
        0.05,
        spread,
        Payer,
      )
      let option = @rates_options.Swaption::new(
        UncalibratedSwap::{ underlying, missing, },
        @valuation.EuropeanExercise::new(exercise),
        delivery~,
        settlement_method~,
      )
      for engine in engines {
        option.set_pricing_engine(engine)
        assert_missing_calibration(missing, fn() raise {
          @valuation.Instrument::npv(option)
        })
      }
    }
  })
}
