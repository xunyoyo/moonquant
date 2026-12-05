// Ported from QuantLib v1.44 ql/time/date.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 Toyin Akin
// Copyright (C) 2015 Klaus Spanderen
// Copyright (C) 2020 Leonardo Arcari
// Copyright (C) 2020 Kline s.r.l.

///|
test "Unix milliseconds are converted at UTC day boundaries" {
  assert_eq(date_from_unix_millis(-86400001L).year_month_day(), (1969, 12, 30))
  assert_eq(date_from_unix_millis(-86400000L).year_month_day(), (1969, 12, 31))
  assert_eq(date_from_unix_millis(-1L).year_month_day(), (1969, 12, 31))
  assert_eq(date_from_unix_millis(0L).year_month_day(), (1970, 1, 1))
  assert_eq(date_from_unix_millis(86399999L).year_month_day(), (1970, 1, 1))
  assert_eq(date_from_unix_millis(86400000L).year_month_day(), (1970, 1, 2))
}
