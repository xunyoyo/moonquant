// Ported from QuantLib v1.44 test-suite/libormarketmodelprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
test "libormarketmodelprocess.cpp::testInitialisation" {
  @observe.with_saved_settings(() => {
    let base_date = @time.Date::todays_date()
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let initial_curve = @yield_curve.FlatForward::with_rate(
      base_date, 0.04, day_counter,
    )
    let forwarding : @observe.Handle[&@yield_curve.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    forwarding.link_to(Some(initial_curve))
    let index = @ibor.Euribor6M::new(forwarding~).as_ibor_index()
    let _caplet_vol = @optionlet.ConstantOptionletVolatility::with_reference_date(
      base_date,
      @curvebase.TermStructure::calendar(initial_curve),
      @time.Following,
      0.2,
      day_counter,
    )
    let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
    for days_offset in 0..<1825 {
      if days_offset % 8 == 0 {
        let today = calendar.adjust(
          @time.Date::add_days(base_date, days_offset),
        )
        @observe.Settings::set(evaluation_date=Some(today))
        let settlement_date = calendar.advance(
          today,
          @indexes.InterestRateIndex::fixing_days(index),
          @time.Days,
        )
        let replacement_curve = @yield_curve.FlatForward::with_rate(
          settlement_date, 0.04, day_counter,
        )
        forwarding.link_to(Some(replacement_curve))
        let process = @libormarketmodels.LiborForwardModelProcess::new(
          60, index,
        )
        let fixing_times = process.fixingTimes()
        for i in 1..<(fixing_times.length() - 1) {
          let left = process.nextIndexReset(fixing_times[i] - 0.000001)
          let right = process.nextIndexReset(fixing_times[i] + 0.000001)
          let at = process.nextIndexReset(fixing_times[i])
          assert_eq(left, i)
          assert_eq(right, i + 1)
          assert_eq(at, i + 1)
        }
      }
    }
  })
}

///|
fn hull_white_test_process(
  correlation~ : @linear_algebra.Matrix = @linear_algebra.Matrix::new(0, 0),
  factors~ : Int32 = 1,
) -> @libormarketmodels.LiborForwardModelProcess raise @base.QlError {
  let starting_date = @time.Date::new(2005, 9, 4)
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let initial_curve = @yield_curve.InterpolatedZeroCurve::new(
    [starting_date, @time.Date::new(2018, 9, 4)],
    [0.01, 0.08],
    day_counter,
  )
  let forwarding : @observe.Handle[&@yield_curve.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  forwarding.link_to(Some(initial_curve))
  let index = @ibor.Euribor1Y::new(forwarding~).as_ibor_index()
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let today = calendar.adjust(starting_date)
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement_date = calendar.advance(
    today,
    @indexes.InterestRateIndex::fixing_days(index),
    @time.Days,
  )
  let replacement_curve = @yield_curve.InterpolatedZeroCurve::new(
    [settlement_date, @time.Date::new(2018, 9, 4)],
    [0.01, 0.08],
    day_counter,
    calendar~,
  )
  forwarding.link_to(Some(replacement_curve))
  let process = @libormarketmodels.LiborForwardModelProcess::new(10, index)
  let volatility_process = @libormarketmodels.LiborForwardModelProcess::new(
    11, index,
  )
  let fixing_dates = volatility_process.fixingDates()
  let volatility_dates = Array::make(10, Default::default())
  let caplet_volatilities = [
    14.40, 17.15, 16.81, 16.64, 16.17, 15.78, 15.40, 15.21, 14.86, 14.54,
  ].map(value => value / 100.0)
  for i in 0..<10 {
    volatility_dates[i] = fixing_dates[i + 1]
  }
  let caplet_volatility = @optionlet.CapletVarianceCurve::new(
    today,
    volatility_dates,
    caplet_volatilities,
    @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter(),
  )
  process.setCovarParam(
    Some(
      @libormarketmodels.LfmHullWhiteParameterization::new(
        process,
        caplet_volatility,
        correlation~,
        factors~,
      ),
    ),
  )
  process
}

///|
/// Delegate diffusion so the inherited numerical integral calls the same model.
priv struct NumericalCovariance {
  parameter : &@libormarketmodels.LfmCovarianceParameterization
}

///|
impl @libormarketmodels.LfmCovarianceParameterization for NumericalCovariance with fn base(
  self,
) {
  self.parameter.base()
}

///|
impl @libormarketmodels.LfmCovarianceParameterization for NumericalCovariance with fn diffusion(
  self,
  t,
  x,
) {
  self.parameter.diffusion(t, x)
}

///|
test "libormarketmodelprocess.cpp::testLambdaBootstrapping" {
  @observe.with_saved_settings(() => {
    let process = hull_white_test_process()
    let state = @linear_algebra.QlArray::new(0)
    let covariance = @processes.StochasticProcess::covariance(
      process, 0.0, state, 1.0,
    )
    let expected_lambda = [
      14.3010297550, 19.3821411939, 15.9816590141, 15.9953118303, 14.0570815635,
      13.5687599894, 12.7477197786, 13.7056638165, 11.6191989567,
    ]
    for i in 0..<9 {
      let calculated = covariance[(i + 1, i + 1)].sqrt()
      @testkit.assert_golden(
        calculated,
        expected_lambda[i] / 100.0,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
    let parameter = process.covarParam().unwrap()
    let numerical : &@libormarketmodels.LfmCovarianceParameterization = NumericalCovariance::{
      parameter,
    }
    let grid = @lattice.TimeGrid::from_iter_with_steps(
      process.fixingTimes().iter(),
      14,
    )
    for t in grid.iter() {
      let actual = parameter.integratedCovariance(t, state)
      let expected = numerical.integratedCovariance(t, state)
      for i in 0..<actual.rows() {
        for j in 0..<actual.columns() {
          @testkit.assert_golden(
            actual[(i, j)],
            expected[(i, j)],
            atol=1.0e-10,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
fn check_lfm_npv(
  stat : @statistics.GeneralStatistics,
  expected : Double,
  reference_error~ : Double = 0.0,
) -> Unit raise {
  @testkit.assert_golden(
    stat.mean(),
    expected,
    atol=stat.error_estimate() + reference_error,
    rtol=0.0,
  )
}

///|
test "libormarketmodelprocess.cpp::testMonteCarloCapletPricing" {
  @observe.with_saved_settings(() => {
    let components = @linear_algebra.Matrix::from_rows([
      [0.85549771, 0.46707264, 0.22353259],
      [0.91915359, 0.37716089, 0.11360610],
      [0.96438280, 0.26413316, -0.01412414],
      [0.97939148, 0.13492952, -0.15028753],
      [0.95970595, -0.00000000, -0.28100621],
      [0.97939148, -0.13492952, -0.15028753],
      [0.96438280, -0.26413316, -0.01412414],
      [0.91915359, -0.37716089, 0.11360610],
      [0.85549771, -0.46707264, 0.22353259],
    ])
    let process1 = hull_white_test_process()
    let process2 = hull_white_test_process(
      correlation=components.mul_checked(@linear_algebra.transpose(components)),
      factors=3,
    )
    let fixings = process1.fixingTimes()
    let grid = @lattice.TimeGrid::from_iter_with_steps(fixings.iter(), 12)
    let location = fixings.map(t => grid.index(t))
    let source = @randomnumbers.low_discrepancy()
    let generator1 = @montecarlo.MultiPathGenerator::new(
      process1,
      grid,
      source.make_sequence_generator(
        @processes.StochasticProcess::factors(process1) * (grid.size() - 1),
        seed=42UL,
      ),
    )
    let generator2 = @montecarlo.MultiPathGenerator::new(
      process2,
      grid,
      source.make_sequence_generator(
        @processes.StochasticProcess::factors(process2) * (grid.size() - 1),
        seed=42UL,
      ),
    )
    let count = fixings.length()
    let stat1 = Array::makei(count, _ => @statistics.GeneralStatistics::new())
    let stat2 = Array::makei(count, _ => @statistics.GeneralStatistics::new())
    let stat3 = Array::makei(count - 1, _ => {
      @statistics.GeneralStatistics::new()
    })
    let start = process1.accrualStartTimes()
    let end = process1.accrualEndTimes()
    for _ in 0..<250000 {
      let path1 = generator1.next().value
      let path2 = generator2.next().value
      let rates1 = Array::makei(count, k => path1[k][location[k]])
      let rates2 = Array::makei(count, k => path2[k][location[k]])
      let dis1 = process1.discountBond(rates1)
      let dis2 = process2.discountBond(rates2)
      for k in 0..<count {
        let accrual = end[k] - start[k]
        stat1[k].add(dis1[k] * ((rates1[k] - 0.04).max(0.0) * accrual))
        stat2[k].add(dis2[k] * ((rates2[k] - 0.04).max(0.0) * accrual))
        if k != 0 {
          stat3[k - 1].add(
            dis2[k] *
            ((rates2[k] - (rates2[k - 1] + 0.0025)).max(0.0) * accrual),
          )
        }
      }
    }
    let caplets = [
      0.000000000000, 0.000002841629, 0.002533279333, 0.009577143571, 0.017746502618,
      0.025216116835, 0.031608230268, 0.036645683881, 0.039792254012, 0.041829864365,
    ]
    let ratchets = [
      0.0082644895, 0.0082754754, 0.0082159966, 0.0082982822, 0.0083803357, 0.0084366961,
      0.0084173270, 0.0081803406, 0.0079533814,
    ]
    for k in 0..<count {
      check_lfm_npv(stat1[k], caplets[k])
      check_lfm_npv(stat2[k], caplets[k])
      if k != 0 {
        check_lfm_npv(stat3[k - 1], ratchets[k - 1], reference_error=1.0e-5)
      }
    }
  })
}
