// Ported from QuantLib v1.44 ql/indexes/indexmanager.hpp.
// Ported from QuantLib v1.44 ql/indexes/indexmanager.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006 StatPro Italia srl

///|
struct IndexHistory {
  name : String
  mut values : @fixings.TimeSeries[Double]
}

///|
struct IndexNotifier {
  name : String
  notifier : @observe.Node
}

///|
/// Process-wide repository for index fixing histories.
pub struct IndexManager {
  priv histories_ : Ref[Array[IndexHistory]]
  priv notifiers_ : Ref[Array[IndexNotifier]]
}

///|
let index_manager : IndexManager = { histories_: Ref([]), notifiers_: Ref([]), }

///|
/// Finds a history name without regard to ASCII letter case.
fn IndexManager::find_history(self : IndexManager, name : String) -> Int32? {
  for index, history in self.histories_.val {
    if history.name.equal_ignore_ascii_case(name) {
      return Some(index)
    }
  }
  None
}

///|
fn IndexManager::find_notifier(self : IndexManager, name : String) -> Int32? {
  for index, entry in self.notifiers_.val {
    if entry.name == name {
      return Some(index)
    }
  }
  None
}

///|
/// Returns the process-wide index fixing repository.
pub fn IndexManager::instance() -> IndexManager {
  index_manager
}

///|
/// Returns names of indexes with stored fixing histories.
pub fn IndexManager::histories(self : IndexManager) -> Array[String] {
  let names = self.histories_.val.map(history => history.name)
  names.sort_by((left, right) => compare_history_names(left, right))
  names
}

///|
fn compare_history_names(left : String, right : String) -> Int32 {
  let left_units = left.code_units()
  let right_units = right.code_units()
  let shared_length = left_units.length().min(right_units.length())
  for index in 0..<shared_length {
    let left_unit = uppercase_ascii(left_units[index])
    let right_unit = uppercase_ascii(right_units[index])
    if left_unit < right_unit {
      return -1
    }
    if left_unit > right_unit {
      return 1
    }
  }
  left_units.length().compare(right_units.length())
}

///|
fn uppercase_ascii(unit : UInt16) -> UInt16 {
  if unit >= UInt16('a') && unit <= UInt16('z') {
    unit - UInt16(32)
  } else {
    unit
  }
}

///|
/// Returns the notifier associated with a name, creating it when needed.
pub fn IndexManager::notifier(
  self : IndexManager,
  name : String,
) -> @observe.Node {
  match self.find_notifier(name) {
    Some(index) => self.notifiers_.val[index].notifier
    None => {
      let entry : IndexNotifier = { name, notifier: @observe.Node::new(), }
      self.notifiers_.val.push(entry)
      entry.notifier
    }
  }
}

///|
/// Clears all stored fixing histories and notifies their observers.
pub fn IndexManager::clear_histories(self : IndexManager) -> Unit {
  for history in self.histories_.val {
    self.notifier(history.name).touch()
  }
  self.histories_.val = []
}

///|
/// Returns whether a named index has a stored fixing history.
pub fn IndexManager::has_history(self : IndexManager, name : String) -> Bool {
  self.find_history(name) is Some(_)
}

///|
fn IndexManager::has_fixing(
  self : IndexManager,
  name : String,
  date : @time.Date,
) -> Bool {
  match self.find_history(name) {
    Some(index) => !@base.is_null(self.histories_.val[index].values[date])
    None => false
  }
}

///|
/// Returns a named history, creating an empty one if it does not exist.
pub fn IndexManager::get_history(
  self : IndexManager,
  name : String,
) -> @fixings.TimeSeries[Double] {
  match self.find_history(name) {
    Some(index) => self.histories_.val[index].values
    None => {
      let history : IndexHistory = { name, values: @fixings.TimeSeries::new(), }
      self.histories_.val.push(history)
      history.values
    }
  }
}

///|
/// Replaces a named fixing history and notifies its observers.
pub fn IndexManager::set_history(
  self : IndexManager,
  name : String,
  values : @fixings.TimeSeries[Double],
) -> Unit {
  self.notifier(name).touch()
  let values_copy = @fixings.TimeSeries::from_dates(
    values.dates(),
    values.values(),
  )
  match self.find_history(name) {
    Some(index) => self.histories_.val[index].values = values_copy
    None => self.histories_.val.push({ name, values: values_copy, })
  }
}

///|
fn IndexManager::clear_history(self : IndexManager, name : String) -> Unit {
  self.notifier(name).touch()
  match self.find_history(name) {
    Some(index) => ignore(self.histories_.val.remove(index))
    None => ()
  }
}

///|
fn IndexManager::add_fixings(
  self : IndexManager,
  name : String,
  dates : ArrayView[@time.Date],
  values : ArrayView[Double],
  force_overwrite : Bool,
  is_valid_fixing_date : (@time.Date) -> Bool raise @base.QlError,
) -> Unit raise @base.QlError {
  let history = self.get_history(name)
  let mut has_invalid_fixing = false
  let mut invalid_date : @time.Date = Default::default()
  let mut invalid_value = @base.null()
  let mut has_duplicated_fixing = false
  let mut duplicated_date : @time.Date = Default::default()
  let mut duplicated_value = @base.null()
  for index in 0..<dates.length() {
    let date = dates[index]
    let value = values[index]
    let valid = is_valid_fixing_date(date)
    let current = history[date]
    let missing = force_overwrite || @base.is_null(current)
    if valid {
      if missing {
        history[date] = value
      } else if !@math.close(current, value) {
        has_duplicated_fixing = true
        duplicated_date = date
        duplicated_value = value
      }
    } else {
      has_invalid_fixing = true
      invalid_date = date
      invalid_value = value
    }
  }
  self.notifier(name).touch()
  @base.ql_require(
    !has_invalid_fixing,
    "At least one invalid fixing provided: " +
    Show::to_string(invalid_date.weekday()) +
    " " +
    Show::to_string(invalid_date) +
    ", " +
    Show::to_string(invalid_value),
  )
  @base.ql_require(
    !has_duplicated_fixing,
    "At least one duplicated fixing provided: " +
    Show::to_string(duplicated_date) +
    ", " +
    Show::to_string(duplicated_value) +
    " while " +
    Show::to_string(history[duplicated_date]) +
    " value is already present",
  )
}

///|
/// Adds a fixing and notifies observers. Conflicting existing values raise.
pub fn IndexManager::add_fixing(
  self : IndexManager,
  name : String,
  date : @time.Date,
  value : Double,
  force_overwrite~ : Bool = false,
) -> Unit raise @base.QlError {
  self.add_fixings(name, [date][:], [value][:], force_overwrite, _ => true)
}
