// Ported from QuantLib v1.44 ql/event.hpp.
// Ported from QuantLib v1.44 ql/event.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2005 Joseph Wang

///|
test "event.cpp::hasOccurredDoesNotAnchorToday" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::reset_evaluation_date()
    let today = @time.Date::todays_date()
    let event = @observe.SimpleEvent::new(today)

    assert_true(Event::has_occurred(event, include_ref_date=Some(false)))
    assert_false(Event::has_occurred(event, include_ref_date=Some(true)))
    assert_true(@observe.Settings::current().evaluation_date() is None)
  })
}
