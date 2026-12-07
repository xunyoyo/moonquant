///|
struct ConstantHazard {
  core : HazardRateStructureBase
  rate : Double
}

///|
impl @observe.Observable for ConstantHazard with fn node(self) {
  self.core.default_base().term_structure().node
}

///|
impl @curvebase.TermStructure for ConstantHazard with fn base(self) {
  self.core.default_base().term_structure()
}

///|
impl @curvebase.TermStructure for ConstantHazard with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl DefaultProbabilityTermStructure for ConstantHazard with fn default_base(
  self,
) {
  self.core.default_base()
}

///|
impl DefaultProbabilityTermStructure for ConstantHazard with fn hazard_rate_impl(
  self,
  _,
) {
  self.rate
}

///|
impl DefaultProbabilityTermStructure for ConstantHazard with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  HazardRateStructure::integrated_survival_probability(self, time)
}

///|
impl DefaultProbabilityTermStructure for ConstantHazard with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  HazardRateStructure::hazard_default_density(self, time)
}

///|
impl HazardRateStructure for ConstantHazard with fn hazard_rate_base(self) {
  self.core
}

///|
test "hazard adapter dispatches through the parent implementation slots" {
  @observe.with_saved_settings(fn() raise {
    let core = HazardRateStructureBase::with_reference_date(
      @time.Date::new(2025, 1, 2),
    )
    let curve : &HazardRateStructure = ConstantHazard::{ core, rate: 0.02, }
    let survival = DefaultProbabilityTermStructure::survival_probability_time(
      curve,
      1.0,
      extrapolate=true,
    )
    @testkit.assert_close_fraction(survival, 0.9802, 1.0e-5)
    @testkit.assert_close_fraction(
      DefaultProbabilityTermStructure::default_density_time(
        curve,
        1.0,
        extrapolate=true,
      ),
      0.02 * survival,
      1.0e-12,
    )
  })
}
