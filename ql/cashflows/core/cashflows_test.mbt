///|
struct TestCashFlowYieldSolver {
  solver : @solvers1d.Brent
  mut inputs : (Double, Double, Double)?
}

///|
impl @core.CashFlowYieldSolver for TestCashFlowYieldSolver with fn solve(
  self,
  function,
  accuracy,
  guess,
  step,
) raise @base.QlError {
  self.inputs = Some((accuracy, guess, step))
  @base.ql_wrap(fn() raise {
    self.solver.solve_with_step(function, accuracy, guess, step)
  })
}

///|
test "CashFlows yield dispatches to the caller's solver" {
  let settlement = @time.Date::new(2025, 1, 1)
  let payment = @time.Date::new(2026, 1, 1)
  let cashflow = @core.SimpleCashFlow::new(100.0, payment)
  let leg : @core.Leg = [cashflow]
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let solver = TestCashFlowYieldSolver::{
    solver: @solvers1d.Brent::new(),
    inputs: None,
  }
  let guess = 0.03
  let accuracy = 1.0e-9
  let result = @core.CashFlows::yield_with_solver(
    solver,
    leg,
    100.0 / 1.05,
    day_counter,
    Compounded,
    Annual,
    settlement_date=settlement,
    accuracy~,
    guess~,
  )
  assert_eq(solver.inputs, Some((accuracy, guess, guess / 10.0)))
  assert_true(result > 0.0)
  assert_true((result - 0.05).abs() < 1.0e-8)
  let unfixed_coupon = UnfixedCoupon::{
    terms: @core.CouponBase::new(payment, 100.0, settlement, payment),
    dc: day_counter,
  }
  assert_missing_fixing(fn() {
    @core.CashFlows::yield_with_solver(
      solver,
      [unfixed_coupon],
      100.0,
      day_counter,
      Compounded,
      Annual,
      settlement_date=settlement,
    )
  })
}

///|
test "CashFlow publish_self has a no-op default" {
  let payment_date = @time.Date::new(2026, 1, 1)
  let cashflow = @core.SimpleCashFlow::new(100.0, payment_date)
  let cashflow_view : &@core.CashFlow = cashflow
  @core.CashFlow::publish_self(cashflow_view)
}

///|
struct UnfixedCoupon {
  terms : @core.CouponBase
  dc : @time.DayCounter
}

///|
impl @observe.Observable for UnfixedCoupon with fn node(self) {
  self.terms.cashflow.lazy_base.node()
}

///|
impl @observe.Event for UnfixedCoupon with fn date(self) {
  self.terms.payment_date
}

///|
impl @observe.LazyObjectBehavior for UnfixedCoupon with fn base(self) {
  self.terms.cashflow.lazy_base
}

///|
impl @observe.LazyObjectBehavior for UnfixedCoupon with fn perform_calculations(
  _,
) {

}

///|
impl @core.CashFlow for UnfixedCoupon with fn cashflow_base(self) {
  self.terms.cashflow
}

///|
impl @core.CashFlow for UnfixedCoupon with fn as_coupon(self) {
  Some(self)
}

///|
impl @core.CashFlow for UnfixedCoupon with fn amount(self) raise @base.QlError {
  @core.Coupon::rate(self) *
  self.terms.nominal *
  @core.Coupon::accrual_period(self)
}

///|
impl @core.Coupon for UnfixedCoupon with fn coupon_base(self) {
  self.terms
}

///|
impl @core.Coupon for UnfixedCoupon with fn day_counter(self) {
  self.dc
}

///|
impl @core.Coupon for UnfixedCoupon with fn rate(_) raise @base.QlError {
  @base.ql_fail("missing historical fixing")
}

///|
impl @core.Coupon for UnfixedCoupon with fn accrued_amount(self, date) raise @base.QlError {
  @core.Coupon::rate(self) *
  self.terms.nominal *
  @core.Coupon::accrued_period(self, date)
}

///|
#callsite(autofill(loc))
fn[T] assert_missing_fixing(
  f : () -> T raise @base.QlError,
  loc~ : SourceLoc,
) -> Unit raise {
  let result = Ok(f()) catch { err => Err(err) }
  assert_true(
    result is Err(@base.QlError::Failure("missing historical fixing")),
    loc~,
  )
}

///|
struct DerivativeSolver {
  mut called : Bool
}

///|
impl @core.CashFlowYieldSolver for DerivativeSolver with fn solve(
  self,
  f,
  _,
  guess,
  _,
) raise @base.QlError {
  self.called = true
  @base.ql_wrap(fn() { f.derivative(guess).unwrap() })
}

///|
test "Curve BPS and fixed-yield prices observe different ex-coupon amount rules" {
  let start = @time.Date::new(2025, 1, 1)
  let payment = @time.Date::new(2026, 1, 1)
  let ex_date = payment.sub_days(7)
  let settlement_date = ex_date.add_days(1)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let coupon = UnfixedCoupon::{
    terms: @core.CouponBase::new(
      payment,
      100.0,
      start,
      payment,
      ex_coupon_date=ex_date,
    ),
    dc,
  }
  let redemption = @core.Redemption::new(100.0, payment.add_days(1))
  let leg : @core.Leg = [coupon, redemption]
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    start,
    0.05,
    dc,
    compounding=Compounded,
    frequency=Annual,
  )
  let before_ex = ex_date.sub_days(1)
  let bps = @core.CashFlows::bps(
    leg,
    curve,
    settlement_date=before_ex,
    npv_date=start,
  )
  assert_true((bps - 0.01 / 1.05).abs() < 1.0e-12)
  assert_missing_fixing(fn() {
    @core.CashFlows::npv(leg, curve, settlement_date=before_ex)
  })
  assert_missing_fixing(fn() {
    @core.CashFlows::npvbps(leg, curve, settlement_date=before_ex)
  })
  assert_eq(@core.CashFlows::bps(leg, curve, settlement_date~), 0.0)
  assert_eq(
    @core.CashFlows::npv(leg, curve, settlement_date~),
    @core.CashFlows::npv([redemption], curve, settlement_date~),
  )

  let rate = @curvebase.InterestRate::from_rate(0.05, dc, Compounded, Annual)
  assert_missing_fixing(fn() {
    @core.CashFlows::npv_at_yield(leg, rate, settlement_date~)
  })
  assert_missing_fixing(fn() {
    @core.CashFlows::npv_with_rate(
      leg,
      0.05,
      dc,
      Compounded,
      Annual,
      settlement_date~,
    )
  })
  for kind in [@core.DurationType::Simple, Modified, Macaulay] {
    assert_missing_fixing(fn() {
      @core.CashFlows::duration(leg, rate, kind, settlement_date~)
    })
    assert_missing_fixing(fn() {
      @core.CashFlows::duration_with_rate(
        leg,
        0.05,
        dc,
        Compounded,
        Annual,
        kind,
        settlement_date~,
      )
    })
  }
  assert_missing_fixing(fn() {
    @core.CashFlows::convexity(leg, rate, settlement_date~)
  })
  assert_missing_fixing(fn() {
    @core.CashFlows::convexity_with_rate(
      leg,
      0.05,
      dc,
      Compounded,
      Annual,
      settlement_date~,
    )
  })
  assert_missing_fixing(fn() {
    @core.CashFlows::basisPointValue(leg, rate, settlement_date~)
  })
  assert_missing_fixing(fn() {
    @core.CashFlows::basisPointValue_with_rate(
      leg,
      0.05,
      dc,
      Compounded,
      Annual,
      settlement_date~,
    )
  })
  assert_missing_fixing(fn() {
    @core.CashFlows::yieldValueBasisPoint(leg, rate, settlement_date~)
  })
  assert_missing_fixing(fn() {
    @core.CashFlows::yieldValueBasisPoint_with_rate(
      leg,
      0.05,
      dc,
      Compounded,
      Annual,
      settlement_date~,
    )
  })
  let derivative_solver = DerivativeSolver::{ called: false, }
  assert_missing_fixing(fn() {
    @core.CashFlows::yield_with_solver(
      derivative_solver,
      leg,
      99.0,
      dc,
      Compounded,
      Annual,
      settlement_date~,
    )
  })
  assert_true(derivative_solver.called)
  assert_missing_fixing(fn() {
    @core.CashFlows::yield_rate(
      leg,
      99.0,
      dc,
      Compounded,
      Annual,
      settlement_date~,
    )
  })
  assert_eq(
    @core.CashFlows::npv_at_yield(
      leg,
      rate,
      settlement_date=payment,
      include_settlement_date_flows=Some(false),
    ),
    @core.CashFlows::npv_at_yield([redemption], rate, settlement_date=payment),
  )
}

///|
test "Empty legs return zero before taking a reciprocal or checking Macaulay compounding" {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let settlement_date = @time.Date::new(2025, 1, 1)
  let compounded = @curvebase.InterestRate::from_rate(
    0.05,
    dc,
    Compounded,
    Annual,
  )
  let simple = @curvebase.InterestRate::from_rate(0.05, dc, Simple, NoFrequency)
  assert_eq(
    @core.CashFlows::yieldValueBasisPoint([], compounded, settlement_date~),
    0.0,
  )
  assert_eq(
    @core.CashFlows::yieldValueBasisPoint_with_rate(
      [],
      0.05,
      dc,
      Compounded,
      Annual,
      settlement_date~,
    ),
    0.0,
  )
  assert_eq(
    @core.CashFlows::duration([], simple, Macaulay, settlement_date~),
    0.0,
  )
  assert_eq(
    @core.CashFlows::duration_with_rate(
      [],
      0.05,
      dc,
      Simple,
      NoFrequency,
      Macaulay,
      settlement_date~,
    ),
    0.0,
  )
}

///|
test "Amount and coupon rate only aggregate adjacent payments in the search direction" {
  let d = @time.Date::new(2025, 7, 1)
  let middle = d.add_days(1)
  let before = d.sub_days(1)
  let after = middle.add_days(1)
  let leg : @core.Leg = [
    @core.SimpleCashFlow::new(10.0, d),
    @core.SimpleCashFlow::new(20.0, middle),
    @core.SimpleCashFlow::new(30.0, d),
  ]
  assert_eq(
    @core.CashFlows::previousCashFlowAmount(leg, settlement_date=after),
    30.0,
  )
  assert_eq(
    @core.CashFlows::nextCashFlowAmount(leg, settlement_date=before),
    10.0,
  )
  let start = @time.Date::new(2025, 1, 1)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let first = @core.FixedRateCoupon::new(d, 100.0, 0.02, dc, start, d)
  let last = @core.FixedRateCoupon::new(d, 100.0, 0.03, dc, start, d)
  let coupons : @core.Leg = [
    first,
    @core.FixedRateCoupon::new(middle, 100.0, 0.04, dc, start, d),
    last,
  ]
  assert_eq(
    @core.CashFlows::previousCouponRate(coupons, settlement_date=after),
    0.03,
  )
  assert_eq(
    @core.CashFlows::nextCouponRate(coupons, settlement_date=before),
    0.02,
  )
  let adjacent : @core.Leg = [first, leg[0], last]
  assert_eq(
    @core.CashFlows::previousCouponRate(adjacent, settlement_date=after),
    0.02 + 0.03,
  )
  assert_eq(
    @core.CashFlows::nextCouponRate(adjacent, settlement_date=before),
    0.02 + 0.03,
  )
}

///|
test "Cash-flow cursors expose the leg position and traverse to the corresponding end" {
  let d = @time.Date::new(2025, 7, 1)
  let leg : @core.Leg = [
    @core.SimpleCashFlow::new(10.0, d),
    @core.SimpleCashFlow::new(20.0, d.add_days(2)),
    @core.SimpleCashFlow::new(30.0, d.add_days(4)),
  ]
  let next = @core.CashFlows::nextCashFlow(leg, settlement_date=d.add_days(1)).unwrap()
  assert_eq(next.index(), 1)
  assert_true(physical_equal(next.cashflow(), leg[next.index()]))
  let forward = next.iter()
  assert_eq(forward.next().unwrap().amount(), 20.0)
  assert_eq(forward.next().unwrap().amount(), 30.0)
  assert_true(forward.next() is None)
  let previous = @core.CashFlows::previousCashFlow(
    leg,
    settlement_date=d.add_days(3),
  ).unwrap()
  assert_eq(previous.index(), 1)
  assert_true(physical_equal(previous.cashflow(), leg[previous.index()]))
  let reverse = previous.iter()
  assert_eq(reverse.next().unwrap().amount(), 20.0)
  assert_eq(reverse.next().unwrap().amount(), 10.0)
  assert_true(reverse.next() is None)
  assert_true(
    @core.CashFlows::previousCashFlow(leg, settlement_date=d.sub_days(1))
    is None,
  )
  assert_true(
    @core.CashFlows::nextCashFlow(leg, settlement_date=d.add_days(5)) is None,
  )
}

///|
#warnings("-deprecated")
test "Deprecated z-spread overloads use the curve day counter" {
  let npv_date = @time.Date::new(2025, 1, 1)
  let settlement_date = npv_date.add_days(1)
  let payment_date = @time.Date::new(2026, 1, 1)
  let curve_dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let legacy_dc = @daycounters.Actual360::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    npv_date,
    0.05,
    curve_dc,
    compounding=Compounded,
    frequency=Annual,
  )
  let leg : @core.Leg = [
    @core.SimpleCashFlow::new(10.0, settlement_date),
    @core.SimpleCashFlow::new(100.0, payment_date),
  ]
  let include_settlement_date_flows = Some(true)
  let price = @core.CashFlows::npv_z_spread(
    leg,
    curve,
    0.02,
    Compounded,
    Annual,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
  )
  assert_eq(
    @core.CashFlows::npv_z_spread_with_day_counter(
      leg,
      curve,
      0.02,
      legacy_dc,
      Compounded,
      Annual,
      include_settlement_date_flows~,
      settlement_date~,
      npv_date~,
    ),
    price,
  )
  let spread = @core.CashFlows::zSpread_with_day_counter(
    leg,
    price,
    curve,
    legacy_dc,
    Compounded,
    Annual,
    include_settlement_date_flows~,
    settlement_date~,
    npv_date~,
    accuracy=1.0e-11,
    max_iterations=50,
    guess=0.01,
  )
  assert_true((spread - 0.02).abs() < 1.0e-10)
}
