///|
test "Affine survival applies jumps to unconditional probabilities" {
  let reference = @time.Date::new(2026, 1, 1)
  let jump_date = reference.add_days(365)
  let model = @onefactormodels.Vasicek::new()
  let curve = @credit.OneFactorAffineSurvivalStructure::with_reference_date(
    model,
    reference,
    calendar=@time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    jumps=[@quotes.make_quote_handle(0.8)],
    jump_dates=[jump_date],
  )
  let unconditional_at_jump = @credit_ts.DefaultProbabilityTermStructure::survival_probability_time(
    curve, 1.0,
  )
  let expected_at_jump = @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
    model, 0.0, 1.0, 0.05,
  )
  assert_true((unconditional_at_jump - expected_at_jump).abs() < 1.0e-14)
  let conditional = curve.conditional_survival_probability_time(0.0, 2.0, 0.05)
  let unconditional = @credit_ts.DefaultProbabilityTermStructure::survival_probability_time(
    curve, 2.0,
  )
  assert_true((unconditional - 0.8 * conditional).abs() < 1.0e-14)
  assert_true(@curvebase.TermStructure::calendar(curve).empty())
}

///|
priv struct DerivedAffineTestCurve {
  parent : &@credit.OneFactorAffineSurvival
  max_date : @time.Date
  hazard : Double
  survival_scale : Double
}

///|
impl @observe.Observable for DerivedAffineTestCurve with fn node(self) {
  @observe.Observable::node(self.parent)
}

///|
impl @curvebase.TermStructure for DerivedAffineTestCurve with fn base(self) {
  @curvebase.TermStructure::base(self.parent)
}

///|
impl @curvebase.TermStructure for DerivedAffineTestCurve with fn max_date(self) {
  self.max_date
}

///|
impl @credit_ts.HazardRateStructure for DerivedAffineTestCurve with fn hazard_rate_base(
  self,
) {
  @credit_ts.HazardRateStructure::hazard_rate_base(self.parent)
}

///|
impl @credit_ts.DefaultProbabilityTermStructure for DerivedAffineTestCurve with fn default_base(
  self,
) {
  @credit_ts.DefaultProbabilityTermStructure::default_base(self.parent)
}

///|
impl @credit_ts.DefaultProbabilityTermStructure for DerivedAffineTestCurve with fn hazard_rate_impl(
  self,
  _,
) raise @base.QlError {
  self.hazard
}

///|
impl @credit_ts.DefaultProbabilityTermStructure for DerivedAffineTestCurve with fn hazard_rate_time(
  self,
  time,
  extrapolate?,
) raise @base.QlError {
  @credit.OneFactorAffineSurvival::affine_hazard_rate_time(
    self,
    time,
    extrapolate?,
  )
}

///|
impl @credit_ts.DefaultProbabilityTermStructure for DerivedAffineTestCurve with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  @credit.OneFactorAffineSurvival::affine_survival_probability_impl(self, time) *
  self.survival_scale
}

///|
impl @credit_ts.DefaultProbabilityTermStructure for DerivedAffineTestCurve with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  @credit.OneFactorAffineSurvival::affine_default_density_impl(self, time)
}

///|
impl @credit.OneFactorAffineSurvival for DerivedAffineTestCurve with fn affine_survival_base(
  self,
) {
  @credit.OneFactorAffineSurvival::affine_survival_base(self.parent)
}

///|
test "Affine helpers use derived hazard, survival and time range" {
  let reference = @time.Date::new(2026, 1, 1)
  let one_year = reference.add_days(365)
  let base = @credit.OneFactorAffineSurvivalStructure::with_reference_date(
    @onefactormodels.Vasicek::new(),
    reference,
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let derived = DerivedAffineTestCurve::{
    parent: base,
    max_date: one_year,
    hazard: 0.02,
    survival_scale: 1.0,
  }
  let nested = DerivedAffineTestCurve::{
    parent: derived,
    max_date: one_year,
    hazard: 0.03,
    survival_scale: 0.8,
  }
  let curves : Array[&@credit_ts.DefaultProbabilityTermStructure] = [
    base, derived, nested,
  ]
  for index, curve in curves {
    let hazard = [0.0, 0.02, 0.03][index]
    let density = [0.0, 0.02, 0.024][index]
    assert_eq(curve.hazard_rate_time(1.0), hazard)
    assert_eq(curve.hazard_rate(one_year), hazard)
    assert_true((curve.default_density_time(1.0) - density).abs() < 1.0e-14)
    assert_true((curve.default_density(one_year) - density).abs() < 1.0e-14)
    let beyond_max = Ok(curve.hazard_rate_time(2.0)) catch {
      error => Err(error)
    }
    if index == 0 {
      assert_true(beyond_max is Ok(0.0))
    } else {
      assert_true(beyond_max is Err(@base.QlError::Requirement(_)))
    }
    assert_eq(curve.hazard_rate_time(2.0, extrapolate=true), hazard)
    @curvebase.TermStructure::enable_extrapolation(curve)
    assert_eq(curve.hazard_rate_time(2.0), hazard)
    @curvebase.TermStructure::disable_extrapolation(curve)
    let negative = Ok(curve.hazard_rate_time(-1.0, extrapolate=true)) catch {
      error => Err(error)
    }
    assert_true(negative is Err(@base.QlError::Requirement(_)))
  }
}
