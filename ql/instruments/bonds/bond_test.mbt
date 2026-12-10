///|
test "amortizing bond changes notional on payment dates and orders redemptions last" {
  @observe.with_saved_settings(() => {
    let issue = @time.Date::new(2025, 1, 1)
    let first_payment = @time.Date::new(2025, 7, 1)
    let maturity = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(
      evaluation_date=Some(issue),
      include_todays_cash_flows=None,
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let first = @core.FixedRateCoupon::new(
      first_payment, 250.0, 0.04, dc, issue, first_payment,
    )
    let second = @core.FixedRateCoupon::new(
      maturity, 150.0, 0.04, dc, first_payment, maturity,
    )
    let bond : &@bonds.Bond = @bonds.BondBase::new(
      2,
      calendar,
      issue_date=issue,
      coupons=[first, second],
    )
    assert_eq(bond.settlement_date(date=issue.sub_days(5)), issue)
    assert_eq(bond.settlement_date(), issue.add_days(2))
    assert_eq(bond.notionals(), [250.0, 150.0, 0.0])
    assert_eq(bond.notional(date=first_payment.sub_days(1)), 250.0)
    assert_eq(bond.notional(date=first_payment), 150.0)
    assert_eq(bond.notional(date=maturity), 0.0)
    let flows = bond.cashflows()
    assert_true(flows[0].as_coupon() is Some(_))
    assert_eq(flows[1].amount(), 100.0)
    assert_true(flows[2].as_coupon() is Some(_))
    assert_eq(flows[3].amount(), 150.0)
    flows.clear()
    assert_eq(bond.cashflows().length(), 4)
    let previous = @bonds.BondFunctions::previousCashFlow(
      bond,
      settlement_date=first_payment,
    )
    guard previous is Some(cursor) else { fail("missing previous cash flow") }
    assert_eq(cursor.index(), 1)
    assert_eq(cursor.cashflow().amount(), 100.0)
    assert_eq(cursor.iter().count(), 2)
    assert_eq(
      bond.dirty_price_with_rate(
        0.04,
        dc,
        Compounded,
        Annual,
        settlement_date=maturity,
      ),
      0.0,
    )
    assert_eq(
      @bonds.BondFunctions::accruedAmount(bond, settlement_date=maturity),
      0.0,
    )
    let result = Ok(
      @bonds.BondFunctions::dirtyPrice_with_rate(
        bond,
        0.04,
        dc,
        Compounded,
        Annual,
        settlement_date=maturity,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.Requirement(_)))
    assert_eq(bond.previous_cash_flow_date(date=maturity), maturity)
  })
}

///|
struct BondTestEngine {
  core : @valuation.GenericEngine[@bonds.BondArguments, @bonds.BondResults]
  mut calls : Int32
  mut provide_settlement_value : Bool
}

///|
impl @observe.Observable for BondTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for BondTestEngine with fn reset(self) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for BondTestEngine with fn calculate(self) {
  self.calls += 1
  let date = self.core.get_arguments().settlement_date
  let results = self.core.get_results()
  results.instrument_results.set_values(value=240.0, valuation_date=date)
  if self.provide_settlement_value {
    results.settlement_value = Some(245.0)
  }
}

///|
impl @bonds.BondEngine for BondTestEngine with fn core(self) {
  self.core
}

///|
test "bond pricing engine returns settlement value and invalidates on cash flow updates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    let maturity = @time.Date::new(2026, 1, 1)
    let redemption = @core.Redemption::new(250.0, maturity)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
      include_todays_cash_flows=None,
    )
    let bond : &@bonds.Bond = @bonds.BondBase::with_cashflows(
      0,
      calendar,
      250.0,
      maturity,
      cashflows=[redemption],
    )
    let engine : BondTestEngine = {
      core: @valuation.GenericEngine::new(
        @bonds.BondArguments::new(),
        @bonds.BondResults::new(),
      ),
      calls: 0,
      provide_settlement_value: true,
    }
    @bonds.set_bond_pricing_engine(bond, engine)
    assert_eq(bond.settlement_value(), 245.0)
    assert_eq(bond.clean_price(), 98.0)
    assert_eq(@valuation.Instrument::npv(bond), 240.0)
    let derived = CouponViewBond::{ underlying: bond, }
    let nested = CouponViewBond::{ underlying: derived, }
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let market_price = @bonds.BondPrice::new(98.0, Dirty)
    let expected_yield = 1.0 / 0.98 - 1.0
    let views : Array[&@bonds.Bond] = [bond, derived, nested]
    for view in views {
      assert_eq(view.settlement_value(), 245.0)
      assert_eq(view.settlement_value_from_clean_price(98.0), 245.0)
      assert_eq(view.dirty_price(), 98.0)
      assert_eq(view.clean_price(), 98.0)
      for price_type in [@bonds.BondPriceType::Clean, Dirty] {
        @testkit.assert_close_fraction(
          view.yield_rate(dc, Compounded, Annual, price_type~),
          expected_yield,
          1.0e-8,
        )
      }
      @testkit.assert_close_fraction(
        view.yield_from_price(market_price, dc, Compounded, Annual),
        expected_yield,
        1.0e-8,
      )
      @testkit.assert_close_fraction(
        view.clean_price_with_rate(expected_yield, dc, Compounded, Annual),
        98.0,
        1.0e-12,
      )
      @testkit.assert_close_fraction(
        view.dirty_price_with_rate(expected_yield, dc, Compounded, Annual),
        98.0,
        1.0e-12,
      )
    }
    assert_eq(engine.calls, 1)
    @observe.Observable::node(redemption).touch()
    assert_eq(bond.settlement_value(), 245.0)
    assert_eq(engine.calls, 2)
    engine.provide_settlement_value = false
    engine.core.update()
    let result = Ok(bond.settlement_value()) catch { error => Err(error) }
    assert_true(
      result is Err(@base.Requirement("settlement value not provided")),
    )
    assert_eq(@valuation.Instrument::npv(bond), 240.0)
    assert_eq(engine.calls, 3)
    @observe.Settings::set(evaluation_date=Some(maturity))
    assert_eq(bond.settlement_value(), 0.0)
    assert_eq(@valuation.Instrument::npv(bond), 0.0)
    assert_eq(engine.calls, 3)
  })
}

///|
struct CouponViewBond {
  underlying : &@bonds.Bond
}

///|
impl @bonds.Bond for CouponViewBond with fn bond_base(self) {
  self.underlying.bond_base()
}

///|
impl @observe.Observable for CouponViewBond with fn node(self) {
  self.underlying.bond_base().instrument().node()
}

///|
impl @valuation.Instrument for CouponViewBond with fn base(self) {
  self.underlying.bond_base().instrument()
}

///|
impl @valuation.Instrument for CouponViewBond with fn is_expired(self) raise {
  @bonds.Bond::bond_is_expired(self)
}

///|
fn CouponViewBond::cashflows(self : CouponViewBond) -> @core.Leg {
  self.underlying.cashflows().filter(flow => flow.as_coupon() is Some(_))
}

///|
fn CouponViewBond::settlement_date(
  self : CouponViewBond,
) -> @time.Date raise @base.QlError {
  self.underlying.maturity_date()
}

///|
fn CouponViewBond::maturity_date(
  self : CouponViewBond,
) -> @time.Date raise @base.QlError {
  self.settlement_date().add_days(1)
}

///|
impl @bonds.Bond for CouponViewBond with fn next_coupon_rate(
  _self,
  date~ = @base.null(),
) {
  ignore(date)
  0.07
}

///|
fn assert_settlement_conventions(
  bonds : ArrayView[&@bonds.Bond],
  trade_date : @time.Date,
  settlement : @time.Date,
  days : Int32,
  calendar : @time.Calendar,
) -> Unit raise {
  for bond in bonds {
    assert_eq(bond.settlement_days(), days)
    assert_true(bond.calendar().equal(calendar))
    assert_eq(bond.settlement_date(date=trade_date), settlement)
    assert_eq(bond.settlement_date(), settlement)
    let arguments = @bonds.BondArguments::new()
    bond.setup_arguments(arguments)
    assert_eq(arguments.settlement_date, settlement)
    assert_true(arguments.calendar.equal(calendar))
  }
}

///|
test "derived bonds can change both settlement conventions on the shared base" {
  @observe.with_saved_settings(() => {
    let monday = @time.Date::new(2025, 6, 2)
    let tuesday = monday.add_days(1)
    let wednesday = monday.add_days(2)
    @observe.Settings::set(evaluation_date=Some(monday))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let holiday_calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.BespokeCalendar::new(name="Test settlement"),
      ),
    )
    holiday_calendar.add_holiday(tuesday)

    let maturity = @time.Date::new(2025, 12, 1)
    let redemption = @core.Redemption::new(100.0, maturity)
    let base = @bonds.BondBase::with_cashflows(2, calendar, 100.0, maturity, cashflows=[
      redemption,
    ])
    let derived : &@bonds.Bond = CouponViewBond::{ underlying: base, }
    let nested : &@bonds.Bond = CouponViewBond::{ underlying: derived, }
    let views : Array[&@bonds.Bond] = [base, derived, nested]
    assert_settlement_conventions(views, monday, wednesday, 2, calendar)

    derived.bond_base().settlement_days_ = 1
    assert_settlement_conventions(views, monday, tuesday, 1, calendar)

    nested.bond_base().calendar_ = holiday_calendar
    assert_settlement_conventions(views, monday, wednesday, 1, holiday_calendar)
  })
}

///|
test "cash flow cursors and inspectors use the complete base leg through derived views" {
  @observe.with_saved_settings(() => {
    let issue = @time.Date::new(2025, 1, 1)
    let coupon_date = @time.Date::new(2025, 6, 2)
    let between_payments = @time.Date::new(2025, 7, 1)
    let maturity = @time.Date::new(2025, 12, 1)
    @observe.Settings::set(
      evaluation_date=Some(between_payments),
      include_todays_cash_flows=None,
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let coupon = @core.FixedRateCoupon::new(
      coupon_date, 100.0, 0.04, dc, issue, coupon_date,
    )
    let redemption = @core.Redemption::new(100.0, maturity)
    let base = @bonds.BondBase::with_cashflows(
      0,
      calendar,
      100.0,
      maturity,
      issue_date=issue,
      cashflows=[coupon, redemption],
    )
    let derived = CouponViewBond::{ underlying: base, }
    let nested = CouponViewBond::{ underlying: derived, }
    assert_eq(derived.cashflows().length(), 1)
    assert_eq(nested.cashflows().length(), 1)
    assert_eq(derived.settlement_date(), maturity)
    assert_eq(derived.maturity_date(), maturity.add_days(1))
    assert_eq(@bonds.Bond::next_coupon_rate(derived), 0.07)
    assert_eq(@bonds.Bond::next_coupon_rate(nested), 0.07)

    let views : Array[&@bonds.Bond] = [base, derived, nested]
    for bond in views {
      assert_eq(bond.cashflows().length(), 2)
      assert_eq(bond.notionals(), [100.0, 0.0])
      assert_eq(bond.redemptions().length(), 1)
      assert_eq(bond.redemption().amount(), 100.0)
      assert_eq(bond.start_date(), issue)
      assert_eq(bond.issue_date(), issue)
      assert_eq(bond.maturity_date(), maturity)
      assert_eq(bond.settlement_date(), between_payments)
      assert_eq(bond.next_cash_flow_date(), maturity)
      assert_eq(bond.previous_cash_flow_date(), coupon_date)
      assert_eq(bond.previous_coupon_rate(), 0.04)
      assert_true(bond.is_tradable())
      assert_true(@bonds.BondFunctions::isTradable(bond))
      let arguments = @bonds.BondArguments::new()
      bond.setup_arguments(arguments)
      assert_eq(arguments.settlement_date, between_payments)
      assert_eq(arguments.cashflows.length(), 2)
      let curve = @yield.FlatForward::with_rate(between_payments, 0.03, dc)
      let price = @bonds.BondFunctions::dirtyPrice(bond, curve)
      assert_eq(
        price,
        @bonds.BondFunctions::dirtyPrice(
          bond,
          curve,
          settlement_date=between_payments,
        ),
      )
      let rejected = Ok(
        @bonds.BondFunctions::dirtyPrice(bond, curve, settlement_date=maturity),
      ) catch {
        error => Err(error)
      }
      assert_true(
        rejected is Err(@base.Requirement(message)) &&
        message.has_suffix("(maturity being \{maturity})"),
      )
      let next = @bonds.BondFunctions::nextCashFlow(bond)
      guard next is Some(next_cursor) else { fail("missing next redemption") }
      assert_eq(next_cursor.index(), 1)
      assert_eq(@observe.Event::date(next_cursor.cashflow()), maturity)
      assert_eq(next_cursor.cashflow().amount(), 100.0)
      assert_eq(@bonds.BondFunctions::nextCashFlowDate(bond), maturity)
      assert_eq(@bonds.BondFunctions::nextCashFlowAmount(bond), 100.0)

      let previous = @bonds.BondFunctions::previousCashFlow(
        bond,
        settlement_date=maturity,
      )
      guard previous is Some(previous_cursor) else {
        fail("missing previous redemption")
      }
      assert_eq(previous_cursor.index(), 1)
      assert_eq(@observe.Event::date(previous_cursor.cashflow()), maturity)
      assert_eq(previous_cursor.cashflow().amount(), 100.0)
      assert_eq(previous_cursor.iter().count(), 2)
      assert_eq(
        @bonds.BondFunctions::previousCashFlowDate(
          bond,
          settlement_date=maturity,
        ),
        maturity,
      )
      assert_eq(
        @bonds.BondFunctions::previousCashFlowAmount(
          bond,
          settlement_date=maturity,
        ),
        100.0,
      )
    }
  })
}
