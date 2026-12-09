///|
priv struct CastTestInflationCurve {
  state : @inflation.InflationTermStructureBase
  last_date : @time.Date
}

///|
impl @observe.Observable for CastTestInflationCurve with fn node(self) {
  self.state.term_structure().node
}

///|
impl @curvebase.TermStructure for CastTestInflationCurve with fn base(self) {
  self.state.term_structure()
}

///|
impl @curvebase.TermStructure for CastTestInflationCurve with fn max_date(self) {
  self.last_date
}

///|
impl @curvebase.TermStructure for CastTestInflationCurve with fn publish_self(
  self,
) {
  @inflation.publish_inflation_term_structure(self)
}

///|
impl @inflation.InflationTermStructure for CastTestInflationCurve with fn inflation_base(
  self,
) {
  self.state
}

///|
priv struct CastTestUnrelatedCurve(@curvebase.TermStructureBase, @time.Date)

///|
impl @observe.Observable for CastTestUnrelatedCurve with fn node(self) {
  self.0.node
}

///|
impl @curvebase.TermStructure for CastTestUnrelatedCurve with fn base(self) {
  self.0
}

///|
impl @curvebase.TermStructure for CastTestUnrelatedCurve with fn max_date(self) {
  self.1
}

///|
test "inflation term structure cast recognizes inflation curves" {
  let date = @time.Date::new(2025, 1, 1)
  let inflation_curve = CastTestInflationCurve::{
    state: @inflation.InflationTermStructureBase::with_reference_date(
      date,
      date,
      @time.Annual,
    ),
    last_date: @time.Date::new(2026, 1, 1),
  }
  let inflation_structure : &@curvebase.TermStructure = inflation_curve
  assert_true(
    @inflation.as_inflation_term_structure(inflation_structure) is Some(_),
  )

  let unrelated_curve = CastTestUnrelatedCurve(
    @curvebase.TermStructureBase::with_reference_date(date),
    @time.Date::new(2026, 1, 1),
  )
  let unrelated_structure : &@curvebase.TermStructure = unrelated_curve
  assert_true(
    @inflation.as_inflation_term_structure(unrelated_structure) is None,
  )
}
