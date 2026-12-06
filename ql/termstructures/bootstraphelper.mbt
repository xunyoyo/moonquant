// Ported from QuantLib v1.44 ql/termstructures/bootstraphelper.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2007, 2009, 2015 Ferdinando Ametrano
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// Pillar date choices used by bootstrap helpers.
pub(all) enum Choice {
  MaturityDate
  LastRelevantDate
  CustomDate
}

///|
/// Namespace corresponding to QuantLib's Pillar struct.
pub struct Pillar(Unit)

///|
/// Shared helper state. Date setters represent protected C++ members, made
/// public so derived helpers in other packages can initialize them. See K0016.
pub struct BootstrapHelperBase {
  node : @observe.Node
  priv quote_ : @observe.Handle[&@quotes.Quote]
  mut term_structure_ : &@curvebase.TermStructure?
  priv mut relative_date_state_ : RelativeDateBootstrapHelperBase?
  mut earliest_date_ : @time.Date
  mut latest_date_ : @time.Date
  mut maturity_date_ : @time.Date
  mut latest_relevant_date_ : @time.Date
  mut pillar_date_ : @time.Date
}

///|
/// Constructs the shared helper state and registers it with its quote.
pub fn BootstrapHelperBase::new(
  quote : @quotes.QuoteHandleInput,
) -> BootstrapHelperBase raise @base.QlError {
  let quote = @quotes.handle_from_variant(quote)
  let base = {
    node: @observe.Node::new(),
    quote_: quote,
    term_structure_: None,
    relative_date_state_: None,
    earliest_date_: @base.null(),
    latest_date_: @base.null(),
    maturity_date_: @base.null(),
    latest_relevant_date_: @base.null(),
    pillar_date_: @base.null(),
  }
  base.node.register_with(@observe.Observable::node(quote))
  base
}

///|
/// Abstract bootstrap helper. Implementations provide their shared state and
/// the instrument-specific implied quote calculation.
pub(open) trait BootstrapHelper: @observe.Observable {
  fn base(Self) -> BootstrapHelperBase
  fn implied_quote(Self) -> Double raise @base.QlError
  fn quote(Self) -> @observe.Handle[&@quotes.Quote] raise @base.QlError = _
  fn quote_error(Self) -> Double raise @base.QlError = _
  // C++ BootstrapHelper<TS>::setTermStructure(TS*) maps to this polymorphic entry point. Each concrete helper enforces TS in its typed set_curve method.
  fn set_term_structure(Self, &@curvebase.TermStructure?) -> Unit raise @base.QlError = _
  fn earliest_date(Self) -> @time.Date raise @base.QlError = _
  fn latest_date(Self) -> @time.Date raise @base.QlError = _
  fn latest_relevant_date(Self) -> @time.Date raise @base.QlError = _
  fn maturity_date(Self) -> @time.Date raise @base.QlError = _
  fn pillar_date(Self) -> @time.Date raise @base.QlError = _
  fn accept(Self, @observe.Visitor[&BootstrapHelper]) -> Unit raise = _
  fn update(Self) -> Unit raise @base.QlError = _
}

///|
/// Returns an independent quote handle snapshot. C++ returns a const handle
/// reference; K0033 permits a value copy, so callers cannot relink helper state.
impl BootstrapHelper with fn quote(self) raise {
  let source = self.base().quote_
  let handle = @observe.Handle::new(@observe.Observable::node)
  if !source.empty() {
    handle.link_to(Some(source.get()), register_as_observer=false)
  }
  handle
}

///|
impl BootstrapHelper with fn quote_error(self) raise {
  self.quote().get().value() - self.implied_quote()
}

///|
impl BootstrapHelper with fn set_term_structure(self, term_structure) raise {
  @base.ql_require(term_structure is Some(_), "null term structure given")
  self.base().term_structure_ = term_structure
}

///|
impl BootstrapHelper with fn earliest_date(self) raise {
  self.base().synchronize_relative_dates()
  self.base().earliest_date_
}

///|
impl BootstrapHelper with fn latest_date(self) raise {
  let base = self.base()
  base.synchronize_relative_dates()
  if @base.is_null(base.latest_date_) {
    base.pillar_date_
  } else {
    base.latest_date_
  }
}

///|
impl BootstrapHelper with fn latest_relevant_date(self) raise {
  let base = self.base()
  base.synchronize_relative_dates()
  let date = base.latest_relevant_date_
  if @base.is_null(date) {
    self.latest_date()
  } else {
    date
  }
}

///|
impl BootstrapHelper with fn maturity_date(self) raise {
  let base = self.base()
  base.synchronize_relative_dates()
  let date = base.maturity_date_
  if @base.is_null(date) {
    self.latest_relevant_date()
  } else {
    date
  }
}

///|
impl BootstrapHelper with fn pillar_date(self) raise {
  let base = self.base()
  base.synchronize_relative_dates()
  if @base.is_null(base.pillar_date_) {
    self.latest_date()
  } else {
    base.pillar_date_
  }
}

///|
/// The C++ dynamic cross-cast from AcyclicVisitor to Visitor is represented
/// by accepting the concrete typed visitor directly. See K0001.
impl BootstrapHelper with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
impl BootstrapHelper with fn update(self) raise {
  self.base().synchronize_relative_dates(published_only=false)
  @observe.Observable::node(self).touch()
}

///|
/// Sets the earliest relevant date. Protected in C++; see K0016.
pub fn BootstrapHelperBase::set_earliest_date(
  self : BootstrapHelperBase,
  date : @time.Date,
) -> Unit {
  self.earliest_date_ = date
}

///|
/// Sets the latest date. Protected in C++; see K0016.
pub fn BootstrapHelperBase::set_latest_date(
  self : BootstrapHelperBase,
  date : @time.Date,
) -> Unit {
  self.latest_date_ = date
}

///|
/// Sets the instrument maturity date. Protected in C++; see K0016.
pub fn BootstrapHelperBase::set_maturity_date(
  self : BootstrapHelperBase,
  date : @time.Date,
) -> Unit {
  self.maturity_date_ = date
}

///|
/// Sets the last relevant date. Protected in C++; see K0016.
pub fn BootstrapHelperBase::set_latest_relevant_date(
  self : BootstrapHelperBase,
  date : @time.Date,
) -> Unit {
  self.latest_relevant_date_ = date
}

///|
/// Sets the pillar date. Protected in C++; see K0016.
pub fn BootstrapHelperBase::set_pillar_date(
  self : BootstrapHelperBase,
  date : @time.Date,
) -> Unit {
  self.pillar_date_ = date
}

///|
/// Synchronizes relative dates before a date accessor reads shared state.
fn BootstrapHelperBase::synchronize_relative_dates(
  self : BootstrapHelperBase,
  published_only~ : Bool = true,
) -> Unit raise @base.QlError {
  match self.relative_date_state_ {
    Some(state) => state.synchronize(published_only~)
    None => ()
  }
}

///|
/// Evaluation-date state and date-rebuilding callback for relative helpers.
pub struct RelativeDateBootstrapHelperBase {
  node : @observe.Node
  mut evaluation_date_ : @time.Date?
  priv mut settings_revision_ : UInt64
  update_dates_ : Bool
  initialize_dates_ : () -> Unit raise @base.QlError
}

///|
pub fn RelativeDateBootstrapHelperBase::new(
  helper : BootstrapHelperBase,
  initialize_dates : () -> Unit raise @base.QlError,
  update_dates~ : Bool = true,
) -> RelativeDateBootstrapHelperBase raise @base.QlError {
  let evaluation_date = if update_dates {
    @observe.Settings::current().evaluation_date()
  } else {
    None
  }
  if update_dates {
    helper.node.register_with(@observe.Settings::node())
  }
  let state = {
    node: helper.node,
    evaluation_date_: evaluation_date,
    settings_revision_: @observe.Settings::node().changed_at(),
    update_dates_: update_dates,
    initialize_dates_: initialize_dates,
  }
  helper.relative_date_state_ = Some(state)
  state
}

///|
/// Rebuilds date-dependent state when the global evaluation date has changed.
fn RelativeDateBootstrapHelperBase::synchronize(
  self : RelativeDateBootstrapHelperBase,
  published_only~ : Bool,
) -> Unit raise @base.QlError {
  if !self.update_dates_ {
    return
  }
  let revision = @observe.Settings::node().changed_at()
  if published_only && revision == self.settings_revision_ {
    return
  }
  let current = @observe.Settings::current().evaluation_date()
  if current != self.evaluation_date_ {
    self.evaluation_date_ = current
    (self.initialize_dates_)()
  }
  self.settings_revision_ = revision
}

///|
/// Abstract helper whose date state is rebuilt when the evaluation date moves.
/// The date base stores the concrete helper's initialization callback.
pub(open) trait RelativeDateBootstrapHelper: BootstrapHelper {
  fn relative_date_base(Self) -> RelativeDateBootstrapHelperBase
  fn synchronize_dates(Self) -> Unit raise @base.QlError = _
  fn update(Self) -> Unit raise @base.QlError = _
}

///|
/// Rebuilds date-dependent state when the current evaluation date has changed.
impl RelativeDateBootstrapHelper with fn synchronize_dates(self) raise {
  self.relative_date_base().synchronize(published_only=false)
}

///|
/// Rebuilds dates after a global evaluation date change and forwards the
/// resulting notification to observers.
impl RelativeDateBootstrapHelper with fn update(self) raise {
  BootstrapHelper::update(self)
}

///|
/// Comparator used by QuantLib's detail::BootstrapHelperSorter.
pub struct BootstrapHelperSorter(Unit)

///|
pub fn BootstrapHelperSorter::new() -> BootstrapHelperSorter {
  BootstrapHelperSorter(())
}

///|
pub fn[H : BootstrapHelper] BootstrapHelperSorter::less(
  _self : BootstrapHelperSorter,
  left : H,
  right : H,
) -> Bool raise @base.QlError {
  left.pillar_date() < right.pillar_date()
}

///|
/// Callable form corresponding to the C++ sorter operator().
pub fn[H : BootstrapHelper] BootstrapHelperSorter::call(
  self : BootstrapHelperSorter,
  left : H,
  right : H,
) -> Bool raise @base.QlError {
  self.less(left, right)
}

///|
impl Show for Choice with fn output(self, logger) {
  let text = match self {
    MaturityDate => "MaturityPillarDate"
    LastRelevantDate => "LastRelevantPillarDate"
    CustomDate => "CustomPillarDate"
  }
  logger.write_string(text)
}
