// Ported from QuantLib v1.44 test-suite/daycounters.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2006 Piter Dias
// Copyright (C) 2012 Simon Shakeshaft
// Copyright (c) 2015 Klaus Spanderen

///|
test "daycounters.cpp::testYearFraction2DateRounding" {
  let day_counters = [
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::USA).to_day_counter(),
    @daycounters.Actual360::new(include_last_day=true).to_day_counter(),
  ]
  let first = @time.Date::new(2023, 2, 1)
  let second = @time.Date::new(2124, 2, 17)
  for day_counter in day_counters {
    let t = day_counter.year_fraction(first, second)
    let mut offset = 0.0
    while offset < 1.0 + 0.0000000001 {
      let inverse = @daycounters.year_fraction_to_date(
        day_counter,
        first,
        t + offset / 360.0,
      )
      if offset < 0.4999 {
        assert_eq(inverse, second)
      } else {
        assert_eq(inverse, second.add_days(1))
      }
      offset += 0.05
    }
  }
}

///|
test "daycounters.cpp::testYearFraction2DateBulk" {
  let day_counters = [
    @daycounters.Actual365Fixed::new().to_day_counter(),
    @daycounters.Actual365Fixed::new(
      convention=@daycounters.Actual365FixedConvention::NoLeap,
    ).to_day_counter(),
    @daycounters.Actual360::new().to_day_counter(),
    @daycounters.Actual360::new(include_last_day=true).to_day_counter(),
    @daycounters.Actual36525::new().to_day_counter(),
    @daycounters.Actual36525::new(include_last_day=true).to_day_counter(),
    @daycounters.Actual364::new().to_day_counter(),
    @daycounters.Actual366::new().to_day_counter(),
    @daycounters.Actual366::new(include_last_day=true).to_day_counter(),
    @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISDA).to_day_counter(),
    @daycounters.ActualActual::new(@daycounters.ActualActualConvention::ISMA).to_day_counter(),
    @daycounters.ActualActual::new(@daycounters.ActualActualConvention::Bond).to_day_counter(),
    @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::Historical,
    ).to_day_counter(),
    @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::Actual365,
    ).to_day_counter(),
    @daycounters.ActualActual::new(@daycounters.ActualActualConvention::AFB).to_day_counter(),
    @daycounters.ActualActual::new(@daycounters.ActualActualConvention::Euro).to_day_counter(),
    @daycounters.Business252::new().to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::USA).to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::BondBasis).to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::European).to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::EurobondBasis).to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::Italian).to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::German).to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::ISMA).to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::ISDA).to_day_counter(),
    @daycounters.Thirty360::new(@daycounters.Thirty360Convention::NASD).to_day_counter(),
    @daycounters.Thirty365::new().to_day_counter(),
    @daycounters.SimpleDayCounter::new().to_day_counter(),
  ]
  for day_counter in day_counters {
    let mut i = -360
    while i < 730 {
      let today = @time.Date::new(2020, 1, 1).add_days(i)
      let target = today.add_days(i)
      let t = day_counter.year_fraction(today, target)
      let inverse = @daycounters.year_fraction_to_date(day_counter, today, t)
      let t_new = day_counter.year_fraction(today, inverse)
      assert_true(@ql_math.close_enough(t, t_new))
      i += 1
    }
  }
}

///|
test "daycounters::yearFractionToDate::roundToDayStart" {
  let date = @time.Date::new(2024, 5, 10)
  assert_eq(@daycounters.round_to_day_start(date), date)
}
