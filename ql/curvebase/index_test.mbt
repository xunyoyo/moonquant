///|
struct IndexTestImplementation {
  node_ : @observe.Node
  index_name : String
  calendar_ : @time.Calendar
}

///|
impl @observe.Observable for IndexTestImplementation with fn node(self) {
  self.node_
}

///|
impl @curvebase.Index for IndexTestImplementation with fn name(self) {
  self.index_name
}

///|
impl @curvebase.Index for IndexTestImplementation with fn fixing_calendar(self) {
  self.calendar_
}

///|
impl @curvebase.Index for IndexTestImplementation with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  @curvebase.Index::fixing_calendar(self).is_business_day(date)
}

///|
impl @curvebase.Index for IndexTestImplementation with fn fixing(
  _,
  _,
  forecast_todays_fixing?,
) {
  ignore(forecast_todays_fixing)
  0.0
}

///|
test "index time series is an independent snapshot" {
  let manager = @curvebase.IndexManager::instance()
  manager.clear_histories()
  let null_calendar : &@time.CalendarImpl = @time.NullCalendar::new()
  let index = IndexTestImplementation::{
    node_: @observe.Node::new(),
    index_name: "TEST-SNAPSHOT",
    calendar_: @time.Calendar::new(implementation=Some(null_calendar)),
  }
  let date = @time.Date::new(2024, 6, 17)
  @curvebase.Index::add_fixing(index, date, 0.03)
  let history_notifier = manager.notifier(index.index_name)
  let revision = history_notifier.changed_at()

  let snapshot = @curvebase.Index::time_series(index)
  snapshot.set(date, 0.04)

  assert_eq(@curvebase.Index::past_fixing(index, date), 0.03)
  assert_eq(history_notifier.changed_at(), revision)
  manager.clear_histories()
}

///|
test "index batch fixings preserve input order and duplicate dates" {
  let manager = @curvebase.IndexManager::instance()
  manager.clear_histories()
  let null_calendar : &@time.CalendarImpl = @time.NullCalendar::new()
  let index = IndexTestImplementation::{
    node_: @observe.Node::new(),
    index_name: "TEST-BATCH-DUPLICATE",
    calendar_: @time.Calendar::new(implementation=Some(null_calendar)),
  }
  let date = @time.Date::new(2024, 6, 17)
  let result : Result[Unit, @base.QlError] = Ok(
    @curvebase.Index::add_fixings_from_arrays(index, [date, date], [0.03, 0.04]),
  ) catch {
    error => Err(error)
  }

  assert_true(result is Err(@base.QlError::Requirement(_)))
  assert_eq(@curvebase.Index::past_fixing(index, date), 0.03)
  manager.clear_histories()
}

///|
test "index fixing date validation propagates calendar errors" {
  let manager = @curvebase.IndexManager::instance()
  manager.clear_histories()
  let index = IndexTestImplementation::{
    node_: @observe.Node::new(),
    index_name: "TEST-EMPTY-CALENDAR",
    calendar_: @time.Calendar::new(),
  }
  let date = @time.Date::new(2024, 6, 17)
  let result : Result[Bool, @base.QlError] = Ok(
    @curvebase.Index::is_valid_fixing_date(index, date),
  ) catch {
    error => Err(error)
  }
  assert_true(
    result is Err(@base.QlError::Failure("no calendar implementation provided")),
  )

  let batch_result : Result[Unit, @base.QlError] = Ok(
    @curvebase.Index::add_fixings_from_arrays(index, [date], [0.05]),
  ) catch {
    error => Err(error)
  }
  manager.clear_histories()
  assert_true(
    batch_result
    is Err(@base.QlError::Failure("no calendar implementation provided")),
  )
}
