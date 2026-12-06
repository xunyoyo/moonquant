// Ported from QuantLib v1.44 test-suite/calendars.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2008 StatPro Italia srl
// Copyright (C) 2005 Ferdinando Ametrano
// Copyright (C) 2006 Piter Dias
// Copyright (C) 2008 Charles Chongseok Hyun
// Copyright (C) 2015 Dmitri Nesteruk
// Copyright (C) 2020 Piotr Siejda
// Copyright (C) 2020 Leonardo Arcari
// Copyright (C) 2020 Kline s.r.l.
// Copyright (C) 2022, 2024 Skandinaviska Enskilda Banken AB (publ)
// Copyright (C) 2023 Jonghee Lee
// Copyright (C) 2026 Lawrenz Law

///|
test "calendars.cpp::testThailandCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Thailand::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2019, 4, 15))) // Songkran
  assert_true(calendar.is_business_day(@time.Date::new(2020, 4, 15))) // cancelled
  assert_true(calendar.is_holiday(@time.Date::new(2020, 5, 4)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 6, 3)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 7, 29))) // substitution
  assert_true(calendar.is_holiday(@time.Date::new(2024, 10, 14))) // substitution
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 2)))
  let historical = [
    (2001, 5, 5),
    (2005, 2, 23),
    (2005, 5, 23),
    (2005, 7, 22),
    (2006, 2, 13),
    (2006, 6, 12),
    (2006, 7, 11),
    (2007, 3, 5),
    (2007, 5, 31),
    (2007, 12, 24),
    (2008, 2, 21),
    (2008, 5, 19),
    (2008, 7, 17),
    (2009, 2, 9),
    (2010, 3, 1),
    (2011, 2, 18),
    (2012, 1, 2),
    (2012, 5, 7),
    (2012, 6, 4),
    (2013, 5, 6),
    (2013, 10, 23),
    (2014, 2, 14),
    (2015, 3, 4),
    (2016, 2, 22),
    (2017, 2, 13),
    (2018, 3, 1),
    (2019, 5, 4),
    (2019, 6, 3),
    (2021, 2, 12),
    (2022, 2, 16),
    (2023, 3, 6),
  ]
  for (year, month, day) in historical {
    let date = @time.Date::new(year, month, day)
    assert_true(calendar.is_holiday(date), msg="Expected holiday on \{date}")
  }
}
