// Reference values computed with Boost.Math 1.92 (D0356).

///|
test "noncentral chi-square PDF and CDF against Boost 1.92" {
  for
    (df, lambda, x, pdf, cdf) in [
      (4.0, 3998.0, 3998.0, 0.0031544085026164446, 0.49053637991981525),
      (4.0, 3998.0, 3900.0, 0.0023130862962400232, 0.21080494958227308),
      (4.0, 3998.0, 4100.0, 0.002302273700578211, 0.78169416798548264),
      (4.0, 1.0, 2.0, 0.14187992923572096, 0.18610977933146292),
      (4.0, 10.0, 8.0, 0.053964247481572254, 0.19908966973987377),
      (2.5, 0.5, 1.0, 0.2416421518647956, 0.23266057907830789),
      (0.8, 40.0, 30.0, 0.025760951064834323, 0.20319274226580178),
      (4.0, 400.0, 380.0, 0.0086531608414272682, 0.28014528698890423),
    ] {
    @testkit.assert_close_fraction(
      @distributions.noncentral_chi_square_pdf(df, lambda, x),
      pdf,
      1.0e-10,
    )
    @testkit.assert_close_fraction(
      @distributions.noncentral_chi_square_cdf(df, lambda, x),
      cdf,
      1.0e-10,
    )
  }
}

///|
test "noncentral chi-square quantiles against Boost 1.92" {
  for
    (df, lambda, p, expected) in [
      (4.0, 3998.0, 0.5, 4001.0001250343853),
      (4.0, 3998.0, 0.001, 3619.6859677355351),
      (4.0, 3998.0, 0.999, 4401.4109645309018),
      (4.0, 10.0, 0.3, 9.7546790146768316),
      (0.8, 40.0, 0.9, 57.633064603112537),
    ] {
    @testkit.assert_close_fraction(
      @distributions.noncentral_chi_square_quantile(df, lambda, p),
      expected,
      1.0e-10,
    )
  }
}

///|
test "noncentral chi-square checks its parameters and endpoints" {
  assert_eq(@distributions.noncentral_chi_square_pdf(2.0, 0.0, 0.0), 0.5)
  assert_eq(@distributions.noncentral_chi_square_pdf(2.0, 1.0, 0.0), 0.0)
  assert_eq(@distributions.noncentral_chi_square_cdf(4.0, 3998.0, 0.0), 0.0)
  assert_eq(
    @distributions.noncentral_chi_square_quantile(4.0, 3998.0, 0.0),
    0.0,
  )
  assert_true(
    (Ok(@distributions.noncentral_chi_square_quantile(4.0, 3998.0, 1.0)) catch {
      error => Err(error)
    })
    is Err(@base.QlError::Failure(_)),
  )
  assert_true(
    (Ok(@distributions.noncentral_chi_square_cdf(4.0, 3998.0, -1.0)) catch {
      error => Err(error)
    })
    is Err(@base.QlError::Requirement(_)),
  )
}

///|
test "large chi-square shapes preserve cumulative and quantile accuracy" {
  // P(a,x) lower-series values, including the mean and a 30-sigma tail.
  for
    (df, x, expected) in [
      (2.0e6, 1994000.0, 0.0013381041673135945),
      (2.0e6, 2006000.0, 0.9986382593537807),
      (4.0e8, 4.0e8, 0.5000094031597291),
      (2.0e8, 199400000.0, 1.9908822896464217e-198),
    ] {
    let actual = @distributions.noncentral_chi_square_cdf(df, 0.0, x)
    assert_true((actual / expected - 1.0).abs() < 1.0e-10)
  }
  for
    (lambda, expected) in [(0.0, 1993825.2346396302), (1.0, 1993826.2315522484)] {
    @testkit.assert_close_fraction(
      @distributions.noncentral_chi_square_quantile(2.0e6, lambda, 0.001),
      expected,
      1.0e-12,
    )
  }
}
