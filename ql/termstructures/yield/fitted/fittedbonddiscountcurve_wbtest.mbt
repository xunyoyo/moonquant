///|
struct LifetimeTestFitting {
  state : FittingMethodBase
}

///|
impl FittingMethod for LifetimeTestFitting with fn base(self) {
  self.state
}

///|
impl FittingMethod for LifetimeTestFitting with fn size(_) {
  1
}

///|
impl FittingMethod for LifetimeTestFitting with fn clone(self) {
  LifetimeTestFitting::{ state: self.state.copy(), }
}

///|
impl FittingMethod for LifetimeTestFitting with fn discount_function(_, x, t) {
  @math.exp(-x[0] * t)
}

///|
test "helper evaluator releases the live fitting method on success and failure" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    let maturity = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let helper = @helpers.BondHelper::new(
      @quotes.make_quote_handle(96.0),
      @bonds.ZeroCouponBond::new(0, calendar, 100.0, maturity),
    )
    let fitting = LifetimeTestFitting::{ state: FittingMethodBase::new(), }
    let parameters = @linear_algebra.QlArray::from_buffer([0.03])
    let parametric = FittedBondDiscountCurve::with_parameters(
      reference, fitting, parameters, maturity, day_counter,
    )
    assert_true(parametric.discount_proxy.active_model is None)
    let calibrated = FittedBondDiscountCurve::new(
      reference,
      [helper],
      day_counter,
      fitting,
    )
    ignore(calibrated.fitResults())
    assert_true(calibrated.discount_proxy.active_model is None)
    assert_true((helper.impliedQuote() - 96.0).abs() < 1.0e-7)
    let mismatch = LifetimeTestFitting::{
      state: FittingMethodBase::new(
        weights=@linear_algebra.QlArray::from_buffer([1.0, 1.0]),
      ),
    }
    let failed = FittedBondDiscountCurve::new(
      reference,
      [helper],
      day_counter,
      mismatch,
    )
    let result = Ok(failed.fitResults()) catch { error => Err(error) }
    assert_true(result is Err(@base.QlError::Requirement(_)))
    assert_true(failed.discount_proxy.active_model is None)
  })
}
