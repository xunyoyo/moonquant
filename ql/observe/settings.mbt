// Ported from QuantLib v1.44 `ql/settings.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2011 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2004, 2005, 2007, 2009 StatPro Italia srl

///|
#derive(Eq)
struct Settings {
  evaluation_date : @time.Date?
  include_reference_date_events : Bool
  include_todays_cash_flows : Bool?
  enforces_todays_historic_fixings : Bool
}

///|
let settings : Ref[Settings] = Ref({
  evaluation_date: None,
  include_reference_date_events: false,
  include_todays_cash_flows: None,
  enforces_todays_historic_fixings: false,
})

///|
let settings_node : Node = Node::new()

///|
pub fn Settings::node() -> Node {
  settings_node
}

///|
pub fn Settings::current() -> Settings {
  settings.val
}

///|
pub fn Settings::set(
  evaluation_date~ : @time.Date? = settings.val.evaluation_date,
  include_reference_date_events~ : Bool = settings.val.include_reference_date_events,
  include_todays_cash_flows~ : Bool? = settings.val.include_todays_cash_flows,
  enforces_todays_historic_fixings~ : Bool = settings.val.enforces_todays_historic_fixings,
) -> Unit {
  Settings::restore({
    evaluation_date,
    include_reference_date_events,
    include_todays_cash_flows,
    enforces_todays_historic_fixings,
  })
}

///|
fn Settings::restore(snapshot : Settings) -> Unit {
  if settings.val != snapshot {
    settings.val = snapshot
    settings_node.touch()
  }
}

///|
pub fn Settings::evaluation_date(self : Settings) -> @time.Date? {
  self.evaluation_date
}

///|
pub fn Settings::include_reference_date_events(self : Settings) -> Bool {
  self.include_reference_date_events
}

///|
pub fn Settings::include_todays_cash_flows(self : Settings) -> Bool? {
  self.include_todays_cash_flows
}

///|
pub fn Settings::enforces_todays_historic_fixings(self : Settings) -> Bool {
  self.enforces_todays_historic_fixings
}

///|
pub fn[T] with_saved_settings(action : () -> T raise?) -> T raise? {
  let saved = Settings::current()
  defer Settings::restore(saved)
  action()
}
