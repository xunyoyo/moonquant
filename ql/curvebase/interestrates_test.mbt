// Ported from QuantLib v1.44 test-suite/interestrates.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano

///|
fn[T] error_mentions_not_supported(result : Result[T, @base.QlError]) -> Bool {
  match result {
    Err(error) => error.message().contains("not supported")
    Ok(_) => false
  }
}

///|
test "interestrates.cpp::testConversions" {
  let actual_360 = @daycounters.Actual360::new().to_day_counter()
  let base_date = @time.Date::new(2024, 1, 1)
  let cases = [
    (
      0.0800,
      @curvebase.Compounded,
      @time.Quarterly,
      1.00,
      @curvebase.Continuous,
      @time.Annual,
      0.0792,
      4,
    ),
    (
      0.1200,
      @curvebase.Continuous,
      @time.Annual,
      1.00,
      @curvebase.Compounded,
      @time.Annual,
      0.1275,
      4,
    ),
    (
      0.0800,
      @curvebase.Compounded,
      @time.Quarterly,
      1.00,
      @curvebase.Compounded,
      @time.Annual,
      0.0824,
      4,
    ),
    (
      0.0700,
      @curvebase.Compounded,
      @time.Quarterly,
      1.00,
      @curvebase.Compounded,
      @time.Semiannual,
      0.0706,
      4,
    ),
    (
      0.0100,
      @curvebase.Compounded,
      @time.Annual,
      1.00,
      @curvebase.Simple,
      @time.Annual,
      0.0100,
      4,
    ),
    (
      0.0200,
      @curvebase.Simple,
      @time.Annual,
      1.00,
      @curvebase.Compounded,
      @time.Annual,
      0.0200,
      4,
    ),
    (
      0.0300,
      @curvebase.Compounded,
      @time.Semiannual,
      0.50,
      @curvebase.Simple,
      @time.Annual,
      0.0300,
      4,
    ),
    (
      0.0400,
      @curvebase.Simple,
      @time.Annual,
      0.50,
      @curvebase.Compounded,
      @time.Semiannual,
      0.0400,
      4,
    ),
    (
      0.0500,
      @curvebase.Compounded,
      @time.EveryFourthMonth,
      1.0 / 3.0,
      @curvebase.Simple,
      @time.Annual,
      0.0500,
      4,
    ),
    (
      0.0600,
      @curvebase.Simple,
      @time.Annual,
      1.0 / 3.0,
      @curvebase.Compounded,
      @time.EveryFourthMonth,
      0.0600,
      4,
    ),
    (
      0.0500,
      @curvebase.Compounded,
      @time.Quarterly,
      0.25,
      @curvebase.Simple,
      @time.Annual,
      0.0500,
      4,
    ),
    (
      0.0600,
      @curvebase.Simple,
      @time.Annual,
      0.25,
      @curvebase.Compounded,
      @time.Quarterly,
      0.0600,
      4,
    ),
    (
      0.0700,
      @curvebase.Compounded,
      @time.Bimonthly,
      1.0 / 6.0,
      @curvebase.Simple,
      @time.Annual,
      0.0700,
      4,
    ),
    (
      0.0800,
      @curvebase.Simple,
      @time.Annual,
      1.0 / 6.0,
      @curvebase.Compounded,
      @time.Bimonthly,
      0.0800,
      4,
    ),
    (
      0.0900,
      @curvebase.Compounded,
      @time.Monthly,
      1.0 / 12.0,
      @curvebase.Simple,
      @time.Annual,
      0.0900,
      4,
    ),
    (
      0.1000,
      @curvebase.Simple,
      @time.Annual,
      1.0 / 12.0,
      @curvebase.Compounded,
      @time.Monthly,
      0.1000,
      4,
    ),
  ]
  for
    (rate, comp, frequency, time, comp2, frequency2, expected, precision) in cases {
    let interest_rate = @curvebase.InterestRate::from_rate(
      rate, actual_360, comp, frequency,
    )
    let day_count = @core_math.round(time * 360.0).to_int()
    let end_date = base_date.add_days(day_count)
    let rounding = @math.Rounding::new(precision~, type_=@math.Closest)
    let compound = interest_rate.compound_factor_between(base_date, end_date)
    let discount = interest_rate.discount_factor_between(base_date, end_date)
    assert_true((discount - 1.0 / compound).abs() <= 1.0e-15)

    let equivalent_same = interest_rate.equivalent_rate_between(
      actual_360,
      interest_rate.compounding(),
      interest_rate.frequency(),
      base_date,
      end_date,
    )
    assert_true(
      (interest_rate.rate() - equivalent_same.rate()).abs() <= 1.0e-15,
    )
    assert_true(
      interest_rate.day_counter().equal(equivalent_same.day_counter()),
    )
    assert_true(interest_rate.compounding() == equivalent_same.compounding())
    assert_true(interest_rate.frequency() == equivalent_same.frequency())

    let equivalent_same_rate = interest_rate.equivalent_rate_between(
      actual_360,
      interest_rate.compounding(),
      interest_rate.frequency(),
      base_date,
      end_date,
    )
    assert_true(
      (interest_rate.rate() - equivalent_same_rate.rate()).abs() <= 1.0e-15,
    )

    let equivalent_different = interest_rate.equivalent_rate_between(
      actual_360, comp2, frequency2, base_date, end_date,
    )
    let expected_rate = @curvebase.InterestRate::from_rate(
      expected, actual_360, comp2, frequency2,
    )
    let rounded_equivalent = rounding.round(equivalent_different.rate())
    assert_true((rounded_equivalent - expected_rate.rate()).abs() <= 1.0e-17)
    assert_true(
      equivalent_different.day_counter().equal(expected_rate.day_counter()),
    )
    assert_true(
      equivalent_different.compounding() == expected_rate.compounding(),
    )
    assert_true(equivalent_different.frequency() == expected_rate.frequency())

    let equivalent_rate = interest_rate.equivalent_rate_between(
      actual_360, comp2, frequency2, base_date, end_date,
    )
    let rounded_rate = rounding.round(equivalent_rate.rate())
    assert_true((rounded_rate - expected).abs() <= 1.0e-17)
  }

  let simple_then_compounded = @curvebase.InterestRate::from_rate(
    0.03,
    actual_360,
    @curvebase.SimpleThenCompounded,
    @time.Semiannual,
  )
  let compounded_then_simple = @curvebase.InterestRate::from_rate(
    0.03,
    actual_360,
    @curvebase.CompoundedThenSimple,
    @time.Semiannual,
  )
  for interest_rate in [simple_then_compounded, compounded_then_simple] {
    let discount_error : Result[Double, @base.QlError] = Ok(
      interest_rate.discount_factor(1.0),
    ) catch {
      error => Err(error)
    }
    assert_true(error_mentions_not_supported(discount_error))

    let first_derivative_error : Result[Double, @base.QlError] = Ok(
      interest_rate.discount_factor_first_derivative(1.0),
    ) catch {
      error => Err(error)
    }
    assert_true(error_mentions_not_supported(first_derivative_error))

    let second_derivative_error : Result[Double, @base.QlError] = Ok(
      interest_rate.discount_factor_second_derivative(1.0),
    ) catch {
      error => Err(error)
    }
    assert_true(error_mentions_not_supported(second_derivative_error))

    let equivalent_error : Result[@curvebase.InterestRate, @base.QlError] = Ok(
      interest_rate.equivalent_rate_between(
        actual_360,
        @curvebase.Simple,
        @time.Annual,
        base_date,
        base_date.add_days(360),
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(error_mentions_not_supported(equivalent_error))
  }
}
