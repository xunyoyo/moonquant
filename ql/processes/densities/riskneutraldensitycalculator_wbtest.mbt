///|
struct LinearRiskNeutralDensity {}

///|
impl RiskNeutralDensityCalculator for LinearRiskNeutralDensity with fn pdf(
  _self,
  _x,
  _t,
) {
  1.0
}

///|
impl RiskNeutralDensityCalculator for LinearRiskNeutralDensity with fn cdf(
  _self,
  x,
  t,
) {
  x - t
}

///|
impl RiskNeutralDensityCalculator for LinearRiskNeutralDensity with fn invcdf(
  _self,
  p,
  t,
) {
  p + t
}

///|
test "risk-neutral density inverse CDF uses Brent with configured settings" {
  let calculator : &RiskNeutralDensityCalculator = LinearRiskNeutralDensity::{ }
  let helper = InvCDFHelper::new(calculator, 0.4, 1.0e-10, 100)
  assert_true((helper.inverse_cdf(0.5, 2.0) - 2.5).abs() < 1.0e-10)
}
