// Ported from QuantLib v1.44 ql/settings.hpp.
// Ported from QuantLib v1.44 ql/settings.cpp.
// Ported from QuantLib v1.44 test-suite/settings.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2011 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2004, 2005, 2007, 2009 StatPro Italia srl

///|
test "settings.cpp::testEvaluationDateHandling" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::reset_evaluation_date()
    // The port exposes the stored null date as None. C++ converts that proxy
    // to today's date when read, so preserve the null-date state explicitly.
    assert_true(@observe.Settings::current().evaluation_date() is None)

    let today = @time.Date::todays_date()
    @observe.Settings::anchor_evaluation_date()
    assert_true(@observe.Settings::current().evaluation_date() == Some(today))

    let explicit_date = @time.Date::new(2026, 7, 18)
    @observe.Settings::set(evaluation_date=Some(explicit_date))
    assert_true(
      @observe.Settings::current().evaluation_date() == Some(explicit_date),
    )
  })
}

///|
test "settings.cpp::testNotificationsOnDateChange" {
  @observe.with_saved_settings(fn() raise {
    let d1 = @time.Date::new(2021, 2, 11)
    let d2 = @time.Date::new(2021, 2, 12)
    @observe.Settings::set(evaluation_date=Some(d1))

    let observer = @observe.Node::new()
    observer.register_with(@observe.Settings::node())
    let initial_revision = observer.verify()

    // Assignment of the same date must not notify observers.
    @observe.Settings::set(evaluation_date=Some(d1))
    assert_eq(observer.verify(), initial_revision)

    // A different date must notify observers.
    @observe.Settings::set(evaluation_date=Some(d2))
    assert_true(observer.verify() > initial_revision)
  })
}
