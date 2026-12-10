///|
priv struct TestCorrelationStructure {
  correlation : @credit.CorrelationTermStructureBase
}

///|
impl @observe.Observable for TestCorrelationStructure with fn node(self) {
  self.correlation.term_structure().node
}

///|
impl @curvebase.TermStructure for TestCorrelationStructure with fn base(self) {
  self.correlation.term_structure()
}

///|
impl @curvebase.TermStructure for TestCorrelationStructure with fn calendar(_) {
  @time.Calendar::new(implementation=Some(@time.NullCalendar::new()))
}

///|
impl @curvebase.TermStructure for TestCorrelationStructure with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @credit.CorrelationTermStructure for TestCorrelationStructure with fn correlation_base(
  self,
) {
  self.correlation
}

///|
impl @credit.CorrelationTermStructure for TestCorrelationStructure with fn correlation_size(
  _,
) {
  2
}

///|
test "Correlation tenor conversion uses the derived term structure calendar" {
  let reference = @time.Date::new(2026, 1, 31)
  let curve : &@credit.CorrelationTermStructure = TestCorrelationStructure::{
    correlation: @credit.CorrelationTermStructureBase::with_reference_date(
      reference,
      @time.Calendar::new(),
      @time.Following,
    ),
  }
  assert_eq(curve.correlation_size(), 2)
  assert_eq(
    curve.date_from_tenor(@time.Period::new(1, @time.Months)),
    @time.Date::new(2026, 2, 28),
  )
}
