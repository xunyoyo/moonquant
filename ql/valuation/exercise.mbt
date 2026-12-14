// Ported from QuantLib v1.44 ql/exercise.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2006 StatPro Italia srl
//
// Ported from QuantLib v1.44 ql/exercise.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003 Ferdinando Ametrano

///|
/// Exercise kind. The C++ nested `Exercise::Type` is named `ExerciseType`
/// here because this package already exports `Type` as an alias for Position.
#derive(Eq)
pub(all) enum ExerciseType {
  American
  Bermudan
  European
}

///|
/// Shared exercise state. The dates correspond to C++'s protected `dates_`.
/// State is initialized in one operation and exposes only read access so
/// callers cannot invalidate a constructed exercise.
pub struct ExerciseBase {
  priv dates : Array[@time.Date]
  priv exercise_type : ExerciseType
}

///|
pub fn ExerciseBase::new(
  exercise_type : ExerciseType,
  dates : ArrayView[@time.Date],
) -> ExerciseBase {
  { dates: dates.to_owned(), exercise_type, }
}

///|
pub fn ExerciseBase::empty(exercise_type : ExerciseType) -> ExerciseBase {
  ExerciseBase::new(exercise_type, [])
}

///|
pub fn ExerciseBase::type_(self : ExerciseBase) -> ExerciseType {
  self.exercise_type
}

///|
pub fn ExerciseBase::date(self : ExerciseBase, index : Int32) -> @time.Date {
  self.dates[index]
}

///|
pub fn ExerciseBase::date_at(
  self : ExerciseBase,
  index : Int32,
) -> @time.Date raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.dates.length(),
    "exercise date index out of range",
  )
  self.dates[index]
}

///|
pub fn ExerciseBase::dates(self : ExerciseBase) -> ArrayView[@time.Date] {
  self.dates[:]
}

///|
pub fn ExerciseBase::last_date(
  self : ExerciseBase,
) -> @time.Date raise @base.QlError {
  @base.ql_require(self.dates.length() > 0, "no exercise date given")
  self.dates[self.dates.length() - 1]
}

///|
/// Common exercise interface. Concrete exercise values can be passed directly
/// as `&Exercise` to shared valuation entry points.
pub(open) trait Exercise {
  fn base(Self) -> ExerciseBase
  fn as_american_exercise(Self) -> AmericanExercise? = _
  // QuantLib dynamic casts to EarlyExercise and EuropeanExercise (D0246, K0053).
  fn as_early_exercise(Self) -> &EarlyExercise? = _
  fn as_european_exercise(Self) -> EuropeanExercise? = _
  fn as_rebated_exercise(Self) -> RebatedExercise? = _
  fn type_(Self) -> ExerciseType = _
  fn date(Self, Int32) -> @time.Date = _
  fn date_at(Self, Int32) -> @time.Date raise @base.QlError = _
  fn dates(Self) -> ArrayView[@time.Date] = _
  fn last_date(Self) -> @time.Date raise @base.QlError = _
  fn publish_self(Self) -> Unit = _
}

///|
impl Exercise with fn publish_self(_) {
  ()
}

///|
impl Exercise with fn as_american_exercise(_) {
  None
}

///|
impl Exercise with fn as_early_exercise(_) {
  None
}

///|
impl Exercise with fn as_european_exercise(_) {
  None
}

///|
impl Exercise with fn type_(self) {
  self.base().type_()
}

///|
impl Exercise with fn date(self, index) {
  self.base().date(index)
}

///|
impl Exercise with fn date_at(self, index) {
  self.base().date_at(index)
}

///|
impl Exercise with fn dates(self) {
  self.base().dates()
}

///|
impl Exercise with fn last_date(self) {
  self.base().last_date()
}

///|
/// Concrete instance of the C++ `Exercise(Type)` base constructor.
pub struct ExerciseInstance {
  priv base : ExerciseBase
}

///|
pub fn ExerciseInstance::new(exercise_type : ExerciseType) -> ExerciseInstance {
  { base: ExerciseBase::empty(exercise_type), }
}

///|
pub impl Exercise for ExerciseInstance with fn base(self) {
  self.base
}

///|
/// Interface for exercise types accepted by early-exercise valuation routines.
/// EuropeanExercise does not implement this trait.
pub(open) trait EarlyExercise: Exercise {
  fn payoff_at_expiry(Self) -> Bool
}

///|
/// Early-exercise state with the payoff-at-expiry flag.
pub struct EarlyExerciseBase {
  priv base : ExerciseBase
  priv payoff_at_expiry : Bool
}

///|
pub fn EarlyExerciseBase::new(
  exercise_type : ExerciseType,
  dates : ArrayView[@time.Date],
  payoff_at_expiry~ : Bool = false,
) -> EarlyExerciseBase {
  { base: ExerciseBase::new(exercise_type, dates), payoff_at_expiry, }
}

///|
/// Concrete instance of the C++ `EarlyExercise(Type, payoffAtExpiry)` base.
pub struct EarlyExerciseInstance {
  priv early_exercise : EarlyExerciseBase
}

///|
pub fn EarlyExerciseInstance::new(
  exercise_type : ExerciseType,
  dates : ArrayView[@time.Date],
  payoff_at_expiry~ : Bool = false,
) -> EarlyExerciseInstance {
  {
    early_exercise: EarlyExerciseBase::new(
      exercise_type,
      dates,
      payoff_at_expiry~,
    ),
  }
}

///|
pub impl Exercise for EarlyExerciseInstance with fn base(self) {
  self.early_exercise.base
}

///|
pub impl Exercise for EarlyExerciseInstance with fn as_early_exercise(self) {
  Some(self)
}

///|
pub impl EarlyExercise for EarlyExerciseInstance with fn payoff_at_expiry(self) {
  self.early_exercise.payoff_at_expiry
}

///|
/// American exercise over an inclusive earliest-to-latest interval.
pub struct AmericanExercise {
  priv early_exercise : EarlyExerciseBase
}

///|
pub impl Exercise for AmericanExercise with fn as_american_exercise(self) {
  Some(self)
}

///|
pub impl Exercise for AmericanExercise with fn as_early_exercise(self) {
  Some(self)
}

///|
pub fn AmericanExercise::new(
  earliest : @time.Date,
  latest : @time.Date,
  payoff_at_expiry~ : Bool = false,
) -> AmericanExercise raise @base.QlError {
  @base.ql_require(earliest <= latest, "earliest > latest exercise date")
  let early_exercise = EarlyExerciseBase::new(
    ExerciseType::American,
    [earliest, latest],
    payoff_at_expiry~,
  )
  { early_exercise, }
}

///|
/// American exercise beginning at the minimum representable date.
pub fn AmericanExercise::from_latest(
  latest : @time.Date,
  payoff_at_expiry~ : Bool = false,
) -> AmericanExercise {
  let early_exercise = EarlyExerciseBase::new(
    ExerciseType::American,
    [@time.Date::min_date(), latest],
    payoff_at_expiry~,
  )
  { early_exercise, }
}

///|
pub impl Exercise for AmericanExercise with fn base(self) {
  self.early_exercise.base
}

///|
pub impl EarlyExercise for AmericanExercise with fn payoff_at_expiry(self) {
  self.early_exercise.payoff_at_expiry
}

///|
/// Bermudan exercise on a non-empty set of dates, sorted in ascending order.
pub struct BermudanExercise {
  priv early_exercise : EarlyExerciseBase
}

///|
pub fn BermudanExercise::new(
  dates : ArrayView[@time.Date],
  payoff_at_expiry~ : Bool = false,
) -> BermudanExercise raise @base.QlError {
  @base.ql_require(dates.length() > 0, "no exercise date given")
  let sorted_dates = dates.to_owned()
  for i = 1; i < sorted_dates.length(); i = i + 1 {
    let value = sorted_dates[i]
    let mut j = i
    while j > 0 && value < sorted_dates[j - 1] {
      sorted_dates[j] = sorted_dates[j - 1]
      j = j - 1
    }
    sorted_dates[j] = value
  }
  let early_exercise = EarlyExerciseBase::new(
    ExerciseType::Bermudan,
    sorted_dates,
    payoff_at_expiry~,
  )
  { early_exercise, }
}

///|
pub impl Exercise for BermudanExercise with fn base(self) {
  self.early_exercise.base
}

///|
pub impl Exercise for BermudanExercise with fn as_early_exercise(self) {
  Some(self)
}

///|
pub impl EarlyExercise for BermudanExercise with fn payoff_at_expiry(self) {
  self.early_exercise.payoff_at_expiry
}

///|
/// European exercise on a single expiry date.
pub struct EuropeanExercise {
  priv base : ExerciseBase
}

///|
pub fn EuropeanExercise::new(date : @time.Date) -> EuropeanExercise {
  { base: ExerciseBase::new(ExerciseType::European, [date]), }
}

///|
pub impl Exercise for EuropeanExercise with fn base(self) {
  self.base
}

///|
pub impl Exercise for EuropeanExercise with fn as_european_exercise(self) {
  Some(self)
}
