// Ported from QuantLib v1.44 test-suite/amortizingbond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "amortizingbond.cpp::testAmortizingFixedRateBond" {
  @observe.with_saved_settings(() => {
    let ref_date = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(ref_date))
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let frequencies = [@time.Monthly]
    let rates = [
      0.0, 0.01, 0.02, 0.03, 0.04, 0.05, 0.06, 0.07, 0.08, 0.09, 0.10, 0.11, 0.12,
    ]
    let amounts = [
      0.277777778, 0.321639520, 0.369619473, 0.421604034, 0.477415295, 0.536821623,
      0.599550525, 0.665302495, 0.733764574, 0.804622617, 0.877571570, 0.952323396,
      1.028612597,
    ]
    let tolerance = 1.0e-6
    for frequency in frequencies {
      for rate_index, rate in rates {
        let length = @time.Period::new(30, @time.Years)
        let schedule = @bonds.sinkingSchedule(
          ref_date, length, frequency, calendar,
        )
        let notionals = @bonds.sinkingNotionals(length, frequency, rate, 100.0)
        let bond : &@bonds.Bond = @bonds.AmortizingFixedRateBond::new(
          0,
          notionals,
          schedule,
          [rate],
          @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter(),
        )
        let cashflows = bond.cashflows()
        for k in 0..<(cashflows.length() / 2) {
          let coupon = @core.CashFlow::amount(cashflows[2 * k])
          let principal = @core.CashFlow::amount(cashflows[2 * k + 1])
          @testkit.assert_golden(
            coupon + principal,
            amounts[rate_index],
            atol=tolerance,
            rtol=0.0,
          )
          let expected_coupon = notionals[k] *
            rate /
            frequency.to_int().to_double()
          @testkit.assert_golden(
            coupon,
            expected_coupon,
            atol=tolerance,
            rtol=0.0,
          )
        }
      }
    }
  })
}

///|
test "amortizingbond.cpp::testAmortizingFixedRateBondWithDrawDown" {
  @observe.with_saved_settings(() => {
    let issue = @time.Date::new(2012, 5, 19)
    let maturity = @time.Date::new(2017, 5, 25)
    let calendar_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
      market=@calendars.GovernmentBond,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = @schedules.Schedule::new(
      issue,
      maturity,
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Backward,
      false,
    )
    let notionals = [
      100.0, 100.0, 100.5, 100.5, 101.5, 101.5, 90.0, 80.0, 70.0, 60.0,
    ]
    let coupons = @core.FixedRateLeg::new(schedule)
      .with_notionals(notionals)
      .with_coupon_rates(
        [0.042],
        @daycounters.Actual360::new().to_day_counter(),
      )
      .with_payment_adjustment(@time.Unadjusted)
      .with_payment_calendar(calendar)
      .build()
    let bond : &@bonds.Bond = @bonds.BondBase::new(
      3,
      calendar,
      issue_date=issue,
      coupons~,
    )
    let cashflows = bond.cashflows()
    let tolerance = 1.0e-8
    @testkit.assert_golden(
      @core.CashFlow::amount(cashflows[2]),
      notionals[1] - notionals[2],
      atol=tolerance,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(cashflows[5]),
      notionals[3] - notionals[4],
      atol=tolerance,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(cashflows[8]),
      notionals[5] - notionals[6],
      atol=tolerance,
      rtol=0.0,
    )
  })
}

///|
test "amortizingbond.cpp::testBrazilianAmortizingFixedRateBond" {
  @observe.with_saved_settings(() => {
    let issue = @time.Date::new(2020, 3, 2)
    let maturity = @time.Date::new(2025, 3, 2)
    let calendar_impl : &@time.CalendarImpl = @calendars.Brazil::new(
      market=@calendars.Settlement,
    )
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = @schedules.Schedule::new(
      issue,
      maturity,
      @time.Period::new(1, @time.Months),
      calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Backward,
      false,
    )
    let notionals = [
      1000.0, 983.33300000, 966.66648898, 950.00019204, 933.33338867, 916.66685434,
      900.00001759, 883.33291726, 866.66619177, 849.99933423, 833.33254728, 816.66589633,
      799.99937871, 783.33299165, 766.66601558, 749.99946306, 733.33297499, 716.66651646,
      699.99971995, 683.33272661, 666.66624140, 649.99958536, 633.33294599, 616.66615618,
      599.99951997, 583.33273330, 566.66633377, 549.99954356, 533.33290739, 516.66625403,
      499.99963400, 483.33314619, 466.66636930, 449.99984658, 433.33320226, 416.66634063,
      399.99968700, 383.33290004, 366.66635221, 349.99953317, 333.33290539, 316.66626012,
      299.99948151, 283.33271031, 266.66594695, 249.99932526, 233.33262024, 216.66590450,
      199.99931312, 183.33277035, 166.66617153, 149.99955437, 133.33295388, 116.66633464,
      99.99973207, 83.33307672, 66.66646137, 49.99984602, 33.33324734, 16.66662367,
    ]
    let expected_amortizations = [
      16.66700000, 16.66651102, 16.66629694, 16.66680337, 16.66653432, 16.66683675,
      16.66710033, 16.66672548, 16.66685753, 16.66678695, 16.66665095, 16.66651761,
      16.66638706, 16.66697606, 16.66655251, 16.66648807, 16.66645852, 16.66679651,
      16.66699333, 16.66648520, 16.66665604, 16.66663937, 16.66678981, 16.66663620,
      16.66678667, 16.66639952, 16.66679021, 16.66663617, 16.66665336, 16.66662002,
      16.66648780, 16.66677688, 16.66652271, 16.66664432, 16.66686163, 16.66665363,
      16.66678696, 16.66654783, 16.66681904, 16.66662777, 16.66664527, 16.66677860,
      16.66677119, 16.66676335, 16.66662168, 16.66670502, 16.66671573, 16.66659137,
      16.66654276, 16.66659882, 16.66661715, 16.66660049, 16.66661924, 16.66660257,
      16.66665534, 16.66661534, 16.66661534, 16.66659867, 16.66662367, 16.66662367,
    ]
    let expected_coupons = [
      5.97950399, 4.85474255, 5.27619136, 5.18522454, 5.33753111, 5.24221882, 4.91231709,
      4.59116258, 4.73037674, 4.63940686, 4.54843737, 3.81920094, 4.78359948, 3.86733691,
      4.38439657, 4.09359456, 4.00262671, 4.28531030, 3.82068947, 3.55165259, 3.46502778,
      3.71720657, 3.62189368, 2.88388676, 3.58769952, 2.72800044, 3.38838360, 3.00196900,
      2.91100034, 3.08940793, 2.59877059, 2.63809514, 2.42551945, 2.45615766, 2.59111761,
      1.94857222, 2.28751141, 1.79268582, 2.19248291, 1.81913832, 1.90625855, 1.89350716,
      1.48110584, 1.62031828, 1.38600825, 1.23425366, 1.39521333, 1.06968563, 1.03950542,
      1.00065409, 0.90968563, 0.81871706, 0.79726493, 0.63678002, 0.57187676, 0.49829046,
      0.31177086, 0.27290565, 0.19062560, 0.08662552,
    ]
    let coupon_rates = [
      @curvebase.InterestRate::from_rate(
        0.0675,
        @daycounters.Business252::new(calendar~).to_day_counter(),
        @curvebase.Compounded,
        @time.Annual,
      ),
    ]
    let coupons = @core.FixedRateLeg::new(schedule)
      .with_notionals(notionals)
      .with_interest_rates(coupon_rates)
      .with_payment_adjustment(@time.Following)
      .build()
    let bond : &@bonds.Bond = @bonds.BondBase::new(
      0,
      calendar,
      issue_date=issue,
      coupons~,
    )
    let cashflows = bond.cashflows()
    let tolerance = 1.0e-6
    for k in 0..<60 {
      @testkit.assert_golden(
        @core.CashFlow::amount(cashflows[2 * k]),
        expected_coupons[k],
        atol=tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @core.CashFlow::amount(cashflows[2 * k + 1]),
        expected_amortizations[k],
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}
