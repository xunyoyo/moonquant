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
test "calendars.cpp::testHongKong" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.HongKong::new(market=@calendars.HongKongMarket::HKEx),
    ),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 6)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 7)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 4, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 7, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 10, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 25)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 26)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 2)))
  assert_true(calendar.is_holiday(@time.Date::new(2004, 1, 22)))
  assert_true(calendar.is_holiday(@time.Date::new(2004, 4, 5)))
  assert_true(calendar.is_holiday(@time.Date::new(2006, 1, 2)))

  for
    date in [
      @time.Date::new(2004, 1, 23),
      @time.Date::new(2004, 5, 26),
      @time.Date::new(2005, 2, 9),
      @time.Date::new(2006, 5, 5),
      @time.Date::new(2007, 2, 17),
      @time.Date::new(2008, 5, 12),
      @time.Date::new(2009, 4, 4),
      @time.Date::new(2010, 5, 21),
      @time.Date::new(2011, 2, 3),
      @time.Date::new(2012, 5, 10),
      @time.Date::new(2013, 5, 17),
      @time.Date::new(2014, 1, 31),
      @time.Date::new(2015, 2, 19),
      @time.Date::new(2016, 2, 8),
      @time.Date::new(2017, 5, 3),
      @time.Date::new(2018, 2, 16),
      @time.Date::new(2019, 2, 5),
      @time.Date::new(2020, 4, 30),
      @time.Date::new(2021, 2, 12),
      @time.Date::new(2022, 2, 1),
      @time.Date::new(2023, 4, 5),
      @time.Date::new(2024, 5, 15),
      @time.Date::new(2025, 5, 5),
    ] {
    assert_true(calendar.is_holiday(date))
  }
}

///|
test "calendars.cpp::testArgentinaCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Argentina::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 3, 28)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 6, 17)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 8, 19)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 24)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 2)))
}

///|
test "calendars.cpp::testIndonesiaCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Indonesia::new(market=@calendars.IndonesiaMarket::IDX),
    ),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 6, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 8, 17)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 25)))
  assert_true(calendar.is_holiday(@time.Date::new(2005, 1, 21)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 2)))

  for
    date in [
      @time.Date::new(2005, 2, 9),
      @time.Date::new(2005, 3, 11),
      @time.Date::new(2005, 5, 24),
      @time.Date::new(2006, 1, 10),
      @time.Date::new(2006, 3, 30),
      @time.Date::new(2006, 10, 24),
      @time.Date::new(2007, 3, 19),
      @time.Date::new(2007, 12, 20),
      @time.Date::new(2008, 2, 7),
      @time.Date::new(2008, 9, 30),
      @time.Date::new(2009, 1, 26),
      @time.Date::new(2009, 9, 18),
      @time.Date::new(2011, 2, 3),
      @time.Date::new(2012, 1, 23),
      @time.Date::new(2013, 1, 24),
      @time.Date::new(2014, 1, 14),
      @time.Date::new(2015, 2, 19),
      @time.Date::new(2016, 2, 8),
      @time.Date::new(2017, 1, 2),
      @time.Date::new(2018, 2, 16),
      @time.Date::new(2019, 2, 5),
      @time.Date::new(2020, 3, 25),
      @time.Date::new(2021, 2, 12),
      @time.Date::new(2022, 2, 1),
      @time.Date::new(2023, 1, 23),
      @time.Date::new(2024, 2, 8),
      @time.Date::new(2025, 1, 27),
      @time.Date::new(2026, 1, 16),
    ] {
    assert_true(calendar.is_holiday(date))
  }
}

///|
test "calendars.cpp::testTaiwanCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Taiwan::new(market=@calendars.TaiwanMarket::TSEC),
    ),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 2, 28)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 10, 10)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 2, 9)))
  assert_true(calendar.is_holiday(@time.Date::new(2002, 2, 9)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 2)))

  for
    date in [
      @time.Date::new(2003, 6, 4),
      @time.Date::new(2004, 1, 21),
      @time.Date::new(2005, 2, 9),
      @time.Date::new(2006, 4, 5),
      @time.Date::new(2007, 2, 19),
      @time.Date::new(2008, 2, 7),
      @time.Date::new(2009, 1, 26),
      @time.Date::new(2010, 1, 13),
      @time.Date::new(2011, 2, 2),
      @time.Date::new(2012, 1, 23),
      @time.Date::new(2013, 2, 11),
      @time.Date::new(2014, 1, 31),
      @time.Date::new(2015, 2, 18),
      @time.Date::new(2016, 2, 8),
      @time.Date::new(2017, 1, 27),
      @time.Date::new(2018, 2, 16),
      @time.Date::new(2019, 2, 5),
      @time.Date::new(2020, 1, 27),
      @time.Date::new(2021, 2, 12),
      @time.Date::new(2022, 2, 1),
      @time.Date::new(2023, 1, 23),
      @time.Date::new(2025, 1, 27),
      @time.Date::new(2026, 2, 16),
    ] {
    assert_true(calendar.is_holiday(date))
  }
}

///|
test "calendars.cpp::testTurkeyCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Turkey::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 4, 23)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 19)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 7, 15)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 8, 30)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 10, 29)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 2)))

  for
    date in [
      @time.Date::new(2004, 2, 1),
      @time.Date::new(2005, 1, 19),
      @time.Date::new(2006, 1, 10),
      @time.Date::new(2007, 1, 2),
      @time.Date::new(2008, 9, 30),
      @time.Date::new(2009, 9, 20),
      @time.Date::new(2010, 9, 9),
      @time.Date::new(2011, 11, 9),
      @time.Date::new(2012, 8, 18),
      @time.Date::new(2013, 8, 7),
      @time.Date::new(2014, 7, 27),
      @time.Date::new(2015, 7, 17),
      @time.Date::new(2016, 7, 5),
      @time.Date::new(2017, 6, 25),
      @time.Date::new(2018, 6, 15),
      @time.Date::new(2019, 6, 4),
      @time.Date::new(2020, 5, 24),
      @time.Date::new(2021, 5, 13),
      @time.Date::new(2022, 5, 2),
      @time.Date::new(2023, 4, 21),
      @time.Date::new(2024, 4, 10),
      @time.Date::new(2025, 3, 31),
      @time.Date::new(2026, 3, 20),
    ] {
    assert_true(calendar.is_holiday(date))
  }
}

///|
test "calendars.cpp::testBotswanaCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Botswana::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 5, 2)))
}

///|
test "calendars.cpp::testCzechRepublicCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.CzechRepublic::new(market=@calendars.CzechRepublicMarket::PSE),
    ),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 10, 28)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 10, 29)))
}

///|
test "calendars.cpp::testFinlandCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Finland::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 6)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 12, 5)))
}

///|
test "calendars.cpp::testHungaryCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Hungary::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 3, 15)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 3, 14)))
}

///|
test "calendars.cpp::testIcelandCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Iceland::new(market=@calendars.IcelandMarket::ICEX),
    ),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 6, 17)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 6, 18)))
}

///|
test "calendars.cpp::testNorwayCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Norway::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 17)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 5, 16)))
}

///|
test "calendars.cpp::testPolandCalendars" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.Poland::new(market=@calendars.PolandMarket::Settlement),
    ),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.Poland::new(market=@calendars.PolandMarket::WSE),
    ),
  )
  let holiday = @time.Date::new(2025, 1, 6)
  assert_true(settlement.is_holiday(holiday))
  assert_true(exchange.is_holiday(holiday))
  assert_true(settlement.is_business_day(@time.Date::new(2025, 1, 7)))
  assert_true(exchange.is_business_day(@time.Date::new(2025, 1, 7)))
}

///|
test "calendars.cpp::testSlovakiaCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Slovakia::new(market=@calendars.SlovakiaMarket::BSSE),
    ),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2025, 9, 1)))
  assert_true(calendar.is_business_day(@time.Date::new(2025, 9, 2)))
}

///|
test "calendars.cpp::testSouthAfricaCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.SouthAfrica::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 16)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 12, 17)))
}

///|
test "calendars.cpp::testSwedenCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Sweden::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 6, 6)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 6, 7)))
}

///|
test "calendars.cpp::testUkraineCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Ukraine::new(market=@calendars.UkraineMarket::USE),
    ),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 10, 14)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 10, 15)))
}

///|
test "calendars.cpp::testSingaporeCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Singapore::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 8, 9)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 25)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 2)))
}

///|
test "calendars.cpp::testAustriaCalendars" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.Austria::new(market=@calendars.AustriaMarket::Settlement),
    ),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.Austria::new(market=@calendars.AustriaMarket::Exchange),
    ),
  )
  assert_true(settlement.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(settlement.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(settlement.is_holiday(@time.Date::new(2024, 10, 26)))
  assert_true(exchange.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(exchange.is_holiday(@time.Date::new(2024, 12, 24)))
  assert_true(exchange.is_business_day(@time.Date::new(2024, 1, 2)))
}

///|
test "calendars.cpp::testFranceCalendars" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.France::new(market=@calendars.FranceMarket::Settlement),
    ),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.France::new(market=@calendars.FranceMarket::Exchange),
    ),
  )
  assert_true(settlement.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(settlement.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(settlement.is_holiday(@time.Date::new(2024, 7, 14)))
  assert_true(exchange.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(exchange.is_holiday(@time.Date::new(2024, 12, 24)))
  assert_true(exchange.is_business_day(@time.Date::new(2024, 1, 2)))
}

///|
test "calendars.cpp::testRomaniaCalendars" {
  let publicCalendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Romania::new(market=@calendars.RomaniaMarket::Public),
    ),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.Romania::new(market=@calendars.RomaniaMarket::BVB),
    ),
  )
  assert_true(publicCalendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(publicCalendar.is_holiday(@time.Date::new(2024, 1, 24)))
  assert_true(publicCalendar.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(publicCalendar.is_holiday(@time.Date::new(2024, 6, 1)))
  assert_true(exchange.is_holiday(@time.Date::new(2014, 1, 1)))
  assert_true(exchange.is_business_day(@time.Date::new(2024, 1, 3)))
}

///|
test "calendars.cpp::testAustraliaCalendars" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.Australia::new(market=@calendars.AustraliaMarket::Settlement),
    ),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.Australia::new(market=@calendars.AustraliaMarket::ASX),
    ),
  )
  assert_true(settlement.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(settlement.is_holiday(@time.Date::new(2024, 1, 26)))
  assert_true(settlement.is_holiday(@time.Date::new(2024, 4, 25)))
  assert_true(exchange.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(exchange.is_holiday(@time.Date::new(2024, 6, 10)))
  assert_true(exchange.is_business_day(@time.Date::new(2024, 1, 2)))
}

///|
test "calendars.cpp::testCanadaCalendars" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.Canada::new(market=@calendars.CanadaMarket::Settlement),
    ),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.Canada::new(market=@calendars.CanadaMarket::TSX),
    ),
  )
  assert_true(settlement.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(settlement.is_holiday(@time.Date::new(2024, 2, 19)))
  assert_true(settlement.is_holiday(@time.Date::new(2024, 7, 1)))
  assert_true(exchange.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_false(exchange.is_holiday(@time.Date::new(2024, 11, 11)))
  assert_true(exchange.is_business_day(@time.Date::new(2024, 1, 2)))
}

///|
test "calendars.cpp::testChileCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Chile::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 21)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 9, 18)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 9, 19)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 2)))
}

///|
test "calendars.cpp::testSwitzerlandCalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Switzerland::new()),
  )
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 1, 2)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 3, 29)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 5, 1)))
  assert_true(calendar.is_holiday(@time.Date::new(2024, 8, 1)))
  assert_true(calendar.is_business_day(@time.Date::new(2024, 1, 3)))
}

///|
test "calendars.cpp::testNorthMacedoniaRamazanBajram" {
  let c = @time.Calendar::new(
    implementation=Some(@calendars.NorthMacedonia::new()),
  )
  assert_true(c.is_holiday(@time.Date::new(2026, 3, 20)))
  assert_true(c.is_holiday(@time.Date::new(2027, 3, 10)))
  assert_true(c.is_holiday(@time.Date::new(2028, 2, 27)))
  assert_true(c.is_holiday(@time.Date::new(2029, 2, 15)))
  assert_true(c.is_holiday(@time.Date::new(2030, 2, 5)))
  assert_true(c.is_holiday(@time.Date::new(2031, 1, 25)))
  assert_true(c.is_holiday(@time.Date::new(2032, 1, 14)))
  assert_true(c.is_holiday(@time.Date::new(2033, 1, 2)))
  assert_true(c.is_holiday(@time.Date::new(2033, 12, 23)))
  assert_true(c.is_holiday(@time.Date::new(2034, 12, 12)))
  assert_true(c.is_holiday(@time.Date::new(2035, 12, 1)))
  assert_true(c.is_holiday(@time.Date::new(2036, 11, 19)))
}

///|
test "calendars.cpp::testNorthMacedoniaKurbanBajram" {
  let c = @time.Calendar::new(
    implementation=Some(@calendars.NorthMacedonia::new()),
  )
  assert_true(c.is_holiday(@time.Date::new(2026, 5, 27)))
  assert_true(c.is_holiday(@time.Date::new(2027, 5, 17)))
  assert_true(c.is_holiday(@time.Date::new(2028, 5, 5)))
  assert_true(c.is_holiday(@time.Date::new(2029, 4, 24)))
  assert_true(c.is_holiday(@time.Date::new(2030, 4, 13)))
  assert_true(c.is_holiday(@time.Date::new(2031, 4, 3)))
  assert_true(c.is_holiday(@time.Date::new(2032, 3, 22)))
  assert_true(c.is_holiday(@time.Date::new(2033, 3, 11)))
  assert_true(c.is_holiday(@time.Date::new(2034, 2, 28)))
  assert_true(c.is_holiday(@time.Date::new(2035, 2, 18)))
  assert_true(c.is_holiday(@time.Date::new(2036, 2, 7)))
  assert_true(c.is_holiday(@time.Date::new(2037, 1, 27)))
  assert_true(c.is_holiday(@time.Date::new(2038, 1, 16)))
  assert_true(c.is_holiday(@time.Date::new(2039, 1, 5)))
  assert_true(c.is_holiday(@time.Date::new(2039, 12, 26)))
  assert_true(c.is_holiday(@time.Date::new(2040, 12, 15)))
}

///|
test "calendars.cpp::testSaudiArabiaFoundingDayAndEidHolidays" {
  let saudi = @time.Calendar::new(
    implementation=Some(@calendars.SaudiArabia::new()),
  )
  assert_true(saudi.is_holiday(@time.Date::new(2025, 2, 23)))
  assert_true(saudi.is_holiday(@time.Date::new(2026, 2, 22)))
  assert_true(saudi.is_business_day(@time.Date::new(2026, 2, 19)))
  assert_true(saudi.is_holiday(@time.Date::new(2015, 7, 21)))
  assert_true(saudi.is_business_day(@time.Date::new(2015, 7, 16)))
  assert_true(saudi.is_business_day(@time.Date::new(2015, 7, 22)))
  assert_true(saudi.is_holiday(@time.Date::new(2015, 9, 22)))
  assert_true(saudi.is_business_day(@time.Date::new(2015, 9, 21)))
  assert_true(saudi.is_business_day(@time.Date::new(2015, 9, 28)))
  assert_true(saudi.is_holiday(@time.Date::new(2025, 6, 5)))
  assert_true(saudi.is_holiday(@time.Date::new(2025, 6, 10)))
  assert_true(saudi.is_business_day(@time.Date::new(2025, 6, 4)))
  assert_true(saudi.is_business_day(@time.Date::new(2025, 6, 11)))
  assert_true(saudi.is_holiday(@time.Date::new(2026, 3, 20)))
  assert_true(saudi.is_business_day(@time.Date::new(2026, 3, 16)))
  assert_true(saudi.is_business_day(@time.Date::new(2026, 3, 24)))
  assert_true(saudi.is_holiday(@time.Date::new(2026, 5, 25)))
  assert_true(saudi.is_business_day(@time.Date::new(2026, 5, 21)))
  assert_true(saudi.is_business_day(@time.Date::new(2026, 5, 31)))
}

///|
test "calendars.cpp::testMalaysiaVariableHolidays" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Malaysia::new()))
  assert_true(c.is_holiday(@time.Date::new(2015, 2, 3)))
  assert_true(c.is_holiday(@time.Date::new(2016, 1, 24)))
  assert_true(c.is_holiday(@time.Date::new(2017, 2, 9)))
  assert_true(c.is_holiday(@time.Date::new(2018, 1, 31)))
  assert_true(c.is_holiday(@time.Date::new(2019, 1, 21)))
  assert_true(c.is_holiday(@time.Date::new(2020, 2, 9)))
  assert_true(c.is_holiday(@time.Date::new(2021, 1, 28)))
  assert_true(c.is_holiday(@time.Date::new(2022, 1, 18)))
  assert_true(c.is_holiday(@time.Date::new(2023, 2, 5)))
  assert_true(c.is_holiday(@time.Date::new(2024, 1, 25)))
  assert_true(c.is_holiday(@time.Date::new(2025, 2, 11)))
  assert_true(c.is_holiday(@time.Date::new(2027, 1, 22)))
  assert_true(c.is_holiday(@time.Date::new(2015, 2, 19)))
  assert_true(c.is_holiday(@time.Date::new(2016, 2, 8)))
  assert_true(c.is_holiday(@time.Date::new(2017, 1, 28)))
  assert_true(c.is_holiday(@time.Date::new(2018, 2, 16)))
  assert_true(c.is_holiday(@time.Date::new(2019, 2, 5)))
  assert_true(c.is_holiday(@time.Date::new(2020, 1, 25)))
  assert_true(c.is_holiday(@time.Date::new(2021, 2, 12)))
  assert_true(c.is_holiday(@time.Date::new(2022, 2, 1)))
  assert_true(c.is_holiday(@time.Date::new(2023, 1, 22)))
  assert_true(c.is_holiday(@time.Date::new(2024, 2, 10)))
  assert_true(c.is_holiday(@time.Date::new(2025, 1, 29)))
  assert_true(c.is_holiday(@time.Date::new(2026, 2, 17)))
  assert_true(c.is_holiday(@time.Date::new(2027, 2, 6)))
}

///|
test "calendars.cpp::testMalaysiaFixedHolidaysOutsideTabulatedRange" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Malaysia::new()))
  assert_true(c.is_holiday(@time.Date::new(2035, 1, 1)))
  assert_true(c.is_holiday(@time.Date::new(2035, 2, 1)))
  assert_true(c.is_holiday(@time.Date::new(2035, 5, 1)))
  assert_true(c.is_holiday(@time.Date::new(2035, 8, 31)))
  assert_true(c.is_holiday(@time.Date::new(2035, 12, 25)))
  assert_true(c.is_holiday(@time.Date::new(2035, 9, 16)))
  assert_true(c.is_business_day(@time.Date::new(2009, 9, 16)))
}

///|
test "calendars.cpp::testPhilippinesTransferredHolidays" {
  let c = @time.Calendar::new(
    implementation=Some(@calendars.Philippines::new()),
  )
  assert_true(c.is_holiday(@time.Date::new(2023, 4, 10)))
  assert_true(c.is_business_day(@time.Date::new(2023, 11, 30)))
  assert_true(c.is_holiday(@time.Date::new(2023, 11, 27)))
  assert_true(c.is_business_day(@time.Date::new(2024, 8, 21)))
  assert_true(c.is_holiday(@time.Date::new(2024, 8, 23)))
  assert_true(c.is_business_day(@time.Date::new(2021, 12, 31)))
  assert_true(c.is_holiday(@time.Date::new(2020, 12, 31)))
  assert_true(c.is_holiday(@time.Date::new(2022, 2, 25)))
  assert_true(c.is_holiday(@time.Date::new(2023, 2, 24)))
  assert_true(c.is_business_day(@time.Date::new(2025, 2, 25)))
  assert_true(c.is_holiday(@time.Date::new(2020, 3, 17)))
  assert_true(c.is_holiday(@time.Date::new(2020, 3, 18)))
  assert_true(c.is_business_day(@time.Date::new(2020, 3, 19)))
}

///|
test "calendars.cpp::testPhilippinesFixedHolidaysOutsideTabulatedRange" {
  let c = @time.Calendar::new(
    implementation=Some(@calendars.Philippines::new()),
  )
  assert_true(c.is_holiday(@time.Date::new(2035, 1, 1)))
  assert_true(c.is_holiday(@time.Date::new(2035, 4, 9)))
  assert_true(c.is_holiday(@time.Date::new(2035, 5, 1)))
  assert_true(c.is_holiday(@time.Date::new(2035, 6, 12)))
  assert_true(c.is_holiday(@time.Date::new(2035, 8, 21)))
  assert_true(c.is_holiday(@time.Date::new(2035, 8, 27)))
  assert_true(c.is_holiday(@time.Date::new(2035, 11, 1)))
  assert_true(c.is_holiday(@time.Date::new(2035, 11, 30)))
  assert_true(c.is_holiday(@time.Date::new(2035, 12, 25)))
  assert_true(c.is_holiday(@time.Date::new(2035, 12, 31)))
  assert_true(c.is_business_day(@time.Date::new(2035, 8, 20)))
  assert_true(c.is_business_day(@time.Date::new(2003, 8, 21)))
  assert_true(c.is_business_day(@time.Date::new(2015, 12, 8)))
}

///|
test "calendars.cpp::testUzbekistanRamazonHayit" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Uzbekistan::new()))
  assert_true(c.is_holiday(@time.Date::new(2026, 3, 20)))
  assert_true(c.is_holiday(@time.Date::new(2027, 3, 10)))
  assert_true(c.is_holiday(@time.Date::new(2028, 2, 27)))
  assert_true(c.is_holiday(@time.Date::new(2029, 2, 15)))
  assert_true(c.is_holiday(@time.Date::new(2030, 2, 5)))
  assert_true(c.is_holiday(@time.Date::new(2031, 1, 25)))
  assert_true(c.is_holiday(@time.Date::new(2032, 1, 14)))
  assert_true(c.is_holiday(@time.Date::new(2033, 1, 2)))
  assert_true(c.is_holiday(@time.Date::new(2033, 12, 23)))
  assert_true(c.is_holiday(@time.Date::new(2034, 12, 12)))
  assert_true(c.is_holiday(@time.Date::new(2035, 12, 1)))
  assert_true(c.is_holiday(@time.Date::new(2036, 11, 19)))
}

///|
test "calendars.cpp::testUzbekistanQurbonHayit" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Uzbekistan::new()))
  assert_true(c.is_holiday(@time.Date::new(2026, 5, 27)))
  assert_true(c.is_holiday(@time.Date::new(2027, 5, 17)))
  assert_true(c.is_holiday(@time.Date::new(2028, 5, 5)))
  assert_true(c.is_holiday(@time.Date::new(2029, 4, 24)))
  assert_true(c.is_holiday(@time.Date::new(2030, 4, 13)))
  assert_true(c.is_holiday(@time.Date::new(2031, 4, 3)))
  assert_true(c.is_holiday(@time.Date::new(2032, 3, 22)))
  assert_true(c.is_holiday(@time.Date::new(2033, 3, 11)))
  assert_true(c.is_holiday(@time.Date::new(2034, 2, 28)))
  assert_true(c.is_holiday(@time.Date::new(2035, 2, 18)))
  assert_true(c.is_holiday(@time.Date::new(2036, 2, 7)))
  assert_true(c.is_holiday(@time.Date::new(2037, 1, 27)))
  assert_true(c.is_holiday(@time.Date::new(2038, 1, 16)))
  assert_true(c.is_holiday(@time.Date::new(2039, 1, 5)))
  assert_true(c.is_holiday(@time.Date::new(2039, 12, 26)))
  assert_true(c.is_holiday(@time.Date::new(2040, 12, 15)))
}

///|
test "calendars.cpp::testModifiedCalendars" {
  let c1 = @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
  let c2 = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(market=@calendars.UnitedStatesMarket::NYSE),
    ),
  )
  let d1 = @time.Date::new(2004, 5, 1)
  let d2 = @time.Date::new(2004, 4, 26)
  assert_true(c1.is_holiday(d1))
  assert_true(c1.is_business_day(d2))
  assert_true(c2.is_holiday(d1))
  assert_true(c2.is_business_day(d2))
  c1.remove_holiday(d1)
  c1.add_holiday(d2)
  assert_true(c1.added_holidays().contains(d2))
  assert_true(c1.removed_holidays().contains(d1))
  assert_false(c1.added_holidays().contains(d1))
  assert_false(c1.removed_holidays().contains(d2))
  assert_false(c1.is_holiday(d1))
  assert_false(c1.is_business_day(d2))
  let c3 = @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
  assert_false(c3.is_holiday(d1))
  assert_false(c3.is_business_day(d2))
  assert_false(c2.is_business_day(d1))
  assert_false(c2.is_holiday(d2))
  c3.add_holiday(d1)
  c3.remove_holiday(d2)
  assert_false(c1.is_business_day(d1))
  assert_false(c1.is_holiday(d2))
  c1.reset_added_and_removed_holidays()
}

///|
test "calendars.cpp::testJointCalendars" {
  let first = @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
  let second = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedKingdom::new(market=@calendars.Market::Settlement),
    ),
  )
  let third = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(market=@calendars.UnitedStatesMarket::NYSE),
    ),
  )
  let fourth = @time.Calendar::new(implementation=Some(@calendars.Japan::new()))
  let fifth = @time.Calendar::new(
    implementation=Some(@calendars.Germany::new()),
  )
  let joint_two_holidays = @calendars.JointCalendar::from_two(
    first,
    second,
    rule=@calendars.JointCalendarRule::JoinHolidays,
  )
  let joint_two_business = @calendars.JointCalendar::from_two(
    first,
    second,
    rule=@calendars.JointCalendarRule::JoinBusinessDays,
  )
  let joint_three_holidays = @calendars.JointCalendar::from_three(
    first,
    second,
    third,
    rule=@calendars.JointCalendarRule::JoinHolidays,
  )
  let joint_three_business = @calendars.JointCalendar::from_three(
    first,
    second,
    third,
    rule=@calendars.JointCalendarRule::JoinBusinessDays,
  )
  let joint_four_holidays = @calendars.JointCalendar::from_four(
    first,
    second,
    third,
    fourth,
    rule=@calendars.JointCalendarRule::JoinHolidays,
  )
  let joint_four_business = @calendars.JointCalendar::from_four(
    first,
    second,
    third,
    fourth,
    rule=@calendars.JointCalendarRule::JoinBusinessDays,
  )
  let joint_all = @calendars.JointCalendar::new(
    [first, second, third, fourth, fifth],
    rule=@calendars.JointCalendarRule::JoinHolidays,
  )
  for day = 1; day <= 366; day = day + 1 {
    let date = @time.Date::new(2024, 1, 1).add_days(day - 1)
    let b1 = first.is_business_day(date)
    let b2 = second.is_business_day(date)
    let b3 = third.is_business_day(date)
    let b4 = fourth.is_business_day(date)
    let b5 = fifth.is_business_day(date)
    assert_eq(joint_two_holidays.is_business_day(date), b1 && b2)
    assert_eq(joint_two_business.is_business_day(date), b1 || b2)
    assert_eq(joint_three_holidays.is_business_day(date), b1 && b2 && b3)
    assert_eq(joint_three_business.is_business_day(date), b1 || b2 || b3)
    assert_eq(joint_four_holidays.is_business_day(date), b1 && b2 && b3 && b4)
    assert_eq(joint_four_business.is_business_day(date), b1 || b2 || b3 || b4)
    assert_eq(joint_all.is_business_day(date), b1 && b2 && b3 && b4 && b5)
  }
}

///|
test "calendars.cpp::testBusinessDaysBetween" {
  let dates = [
    @time.Date::new(2002, 2, 1),
    @time.Date::new(2002, 2, 4),
    @time.Date::new(2003, 5, 16),
    @time.Date::new(2003, 12, 17),
    @time.Date::new(2004, 12, 17),
    @time.Date::new(2005, 12, 19),
    @time.Date::new(2006, 1, 2),
    @time.Date::new(2006, 3, 13),
    @time.Date::new(2006, 5, 15),
    @time.Date::new(2006, 3, 17),
    @time.Date::new(2006, 5, 15),
    @time.Date::new(2006, 7, 26),
    @time.Date::new(2006, 7, 26),
    @time.Date::new(2006, 7, 27),
    @time.Date::new(2006, 7, 29),
    @time.Date::new(2006, 7, 29),
  ]
  let expected = [1, 321, 152, 251, 252, 10, 48, 42, -38, 38, 51, 0, 1, 2, 0]
  let expected_to = [1, 321, 152, 251, 252, 10, 48, 42, -38, 38, 51, 0, 1, 1, 0]
  let expected_all = [
    2, 322, 153, 252, 253, 11, 49, 43, -39, 39, 52, 1, 2, 2, 0,
  ]
  let expected_none = [
    0, 320, 151, 250, 251, 9, 47, 41, -37, 37, 50, 0, 0, 1, 0,
  ]
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Brazil::new()),
  )
  for i = 1; i < dates.length(); i = i + 1 {
    let first = dates[i - 1]
    let last = dates[i]
    assert_eq(
      calendar.business_days_between(
        first,
        last,
        include_first=true,
        include_last=false,
      ),
      expected[i - 1],
    )
    assert_eq(
      calendar.business_days_between(
        first,
        last,
        include_first=false,
        include_last=true,
      ),
      expected_to[i - 1],
    )
    assert_eq(
      calendar.business_days_between(
        first,
        last,
        include_first=true,
        include_last=true,
      ),
      expected_all[i - 1],
    )
    assert_eq(
      calendar.business_days_between(
        first,
        last,
        include_first=false,
        include_last=false,
      ),
      expected_none[i - 1],
    )
  }
}

///|
test "calendars.cpp::testDayLists" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Germany::new()),
  )
  let first = @time.Date::new(2024, 1, 1)
  let last = @time.Date::new(2025, 1, 1)
  assert_eq(
    calendar.holiday_list(last, first, include_week_ends=true).length(),
    0,
  )
  assert_eq(calendar.business_day_list(last, first).length(), 0)
  assert_eq(
    calendar.holiday_list(first, first, include_week_ends=true).length(),
    if calendar.is_holiday(first) {
      1
    } else {
      0
    },
  )
  assert_eq(
    calendar.business_day_list(first, first).length(),
    if calendar.is_business_day(first) {
      1
    } else {
      0
    },
  )
  let holidays = calendar.holiday_list(first, last, include_week_ends=true)
  let business_days = calendar.business_day_list(first, last)
  for day = 0; day <= 366; day = day + 1 {
    let date = first.add_days(day)
    let is_holiday = holidays.contains(date)
    let is_business_day = business_days.contains(date)
    assert_true(is_holiday != is_business_day)
  }
}

///|
test "calendars.cpp::testStartOfMonth" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let first = @time.Date::min_date().add_period(
    @time.Period::new(2, @time.Months),
  )
  let last = @time.Date::max_date()
  for date = first; date < last; date = date.add_days(1) {
    let start = calendar.start_of_month(date)
    assert_true(calendar.is_start_of_month(start))
    assert_eq(start.month(), date.month())
    assert_true(
      calendar
      .advance(start, -1, @time.Days, convention=@time.Unadjusted)
      .month() !=
      start.month(),
    )
  }
}

///|
test "calendars.cpp::testEndOfMonth" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let first = @time.Date::min_date()
  let last = @time.Date::max_date().sub_period(
    @time.Period::new(2, @time.Months),
  )
  for date = first; date <= last; date = date.add_days(1) {
    let end = calendar.end_of_month(date)
    assert_true(calendar.is_end_of_month(end))
    assert_eq(end.month(), date.month())
    assert_true(
      calendar.advance(end, 1, @time.Days, convention=@time.Unadjusted).month() !=
      end.month(),
    )
  }
}

///|
test "calendars.cpp::testBespokeCalendars" {
  let first = @calendars.BespokeCalendar::new()
  let second = @calendars.BespokeCalendar::new()
  let first_calendar = @time.Calendar::new(implementation=Some(first))
  let second_calendar = @time.Calendar::new(implementation=Some(second))
  let saturday = @time.Date::new(2008, 10, 4)
  let sunday = @time.Date::new(2008, 10, 5)
  let monday = @time.Date::new(2008, 10, 6)
  let tuesday = @time.Date::new(2008, 10, 7)
  assert_true(first_calendar.is_business_day(saturday))
  assert_true(first_calendar.is_business_day(sunday))
  first.add_weekend(@time.Sunday)
  assert_false(first_calendar.is_business_day(sunday))
  assert_true(second_calendar.is_business_day(sunday))
  first_calendar.add_holiday(monday)
  assert_true(first_calendar.is_holiday(monday))
  assert_true(second_calendar.is_business_day(monday))
  let linked = @time.Calendar::new(implementation=Some(first))
  first.add_weekend(@time.Saturday)
  assert_false(linked.is_business_day(saturday))
  assert_false(first_calendar.is_business_day(sunday))
  assert_true(first_calendar.is_business_day(tuesday))
  linked.add_holiday(tuesday)
  assert_true(first_calendar.is_holiday(tuesday))
}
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
test "calendars.cpp::testUSSettlement" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::Settlement,
      ),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2004, 1, 1), @time.Date::new(2005, 12, 31)),
    [
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 1, 19),
      @time.Date::new(2004, 2, 16),
      @time.Date::new(2004, 5, 31),
      @time.Date::new(2004, 7, 5),
      @time.Date::new(2004, 9, 6),
      @time.Date::new(2004, 10, 11),
      @time.Date::new(2004, 11, 11),
      @time.Date::new(2004, 11, 25),
      @time.Date::new(2004, 12, 24),
      @time.Date::new(2004, 12, 31),
      @time.Date::new(2005, 1, 17),
      @time.Date::new(2005, 2, 21),
      @time.Date::new(2005, 5, 30),
      @time.Date::new(2005, 7, 4),
      @time.Date::new(2005, 9, 5),
      @time.Date::new(2005, 10, 10),
      @time.Date::new(2005, 11, 11),
      @time.Date::new(2005, 11, 24),
      @time.Date::new(2005, 12, 26),
    ],
  )
  assert_eq(
    c.holiday_list(@time.Date::new(1961, 1, 1), @time.Date::new(1961, 12, 31)),
    [
      @time.Date::new(1961, 1, 2),
      @time.Date::new(1961, 2, 22),
      @time.Date::new(1961, 5, 30),
      @time.Date::new(1961, 7, 4),
      @time.Date::new(1961, 9, 4),
      @time.Date::new(1961, 11, 10),
      @time.Date::new(1961, 11, 23),
      @time.Date::new(1961, 12, 25),
    ],
  )
}

///|
test "calendars.cpp::testUSGovernmentBondMarket" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::GovernmentBond,
      ),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2004, 1, 1), @time.Date::new(2004, 12, 31)),
    [
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 1, 19),
      @time.Date::new(2004, 2, 16),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 5, 31),
      @time.Date::new(2004, 6, 11),
      @time.Date::new(2004, 7, 5),
      @time.Date::new(2004, 9, 6),
      @time.Date::new(2004, 10, 11),
      @time.Date::new(2004, 11, 11),
      @time.Date::new(2004, 11, 25),
      @time.Date::new(2004, 12, 24),
    ],
  )
}

///|
test "calendars.cpp::testUSNewYorkStockExchange" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(market=@calendars.UnitedStatesMarket::NYSE),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2004, 1, 1), @time.Date::new(2006, 12, 31)),
    [
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 1, 19),
      @time.Date::new(2004, 2, 16),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 5, 31),
      @time.Date::new(2004, 6, 11),
      @time.Date::new(2004, 7, 5),
      @time.Date::new(2004, 9, 6),
      @time.Date::new(2004, 11, 25),
      @time.Date::new(2004, 12, 24),
      @time.Date::new(2005, 1, 17),
      @time.Date::new(2005, 2, 21),
      @time.Date::new(2005, 3, 25),
      @time.Date::new(2005, 5, 30),
      @time.Date::new(2005, 7, 4),
      @time.Date::new(2005, 9, 5),
      @time.Date::new(2005, 11, 24),
      @time.Date::new(2005, 12, 26),
      @time.Date::new(2006, 1, 2),
      @time.Date::new(2006, 1, 16),
      @time.Date::new(2006, 2, 20),
      @time.Date::new(2006, 4, 14),
      @time.Date::new(2006, 5, 29),
      @time.Date::new(2006, 7, 4),
      @time.Date::new(2006, 9, 4),
      @time.Date::new(2006, 11, 23),
      @time.Date::new(2006, 12, 25),
    ],
  )

  for date in [] {
    assert_true(c.is_holiday(date))
  }

  assert_eq(c.name(), "New York stock exchange")
  for
    date in [
      @time.Date::new(2012, 10, 30),
      @time.Date::new(2012, 10, 29),
      @time.Date::new(2004, 6, 11),
      @time.Date::new(2001, 9, 14),
      @time.Date::new(2001, 9, 13),
      @time.Date::new(2001, 9, 12),
      @time.Date::new(2001, 9, 11),
      @time.Date::new(1994, 4, 27),
      @time.Date::new(1985, 9, 27),
      @time.Date::new(1977, 7, 14),
      @time.Date::new(1973, 1, 25),
      @time.Date::new(1972, 12, 28),
      @time.Date::new(1969, 7, 21),
      @time.Date::new(1969, 3, 31),
      @time.Date::new(1969, 2, 10),
      @time.Date::new(1968, 7, 5),
      @time.Date::new(1968, 4, 9),
      @time.Date::new(1965, 12, 24),
      @time.Date::new(1963, 11, 25),
      @time.Date::new(1961, 5, 29),
      @time.Date::new(1958, 12, 26),
      @time.Date::new(1956, 12, 24),
      @time.Date::new(1954, 12, 24),
      @time.Date::new(1968, 6, 12),
      @time.Date::new(1968, 6, 19),
      @time.Date::new(1968, 6, 26),
      @time.Date::new(1968, 7, 3),
      @time.Date::new(1968, 7, 10),
      @time.Date::new(1968, 7, 17),
      @time.Date::new(1968, 11, 20),
      @time.Date::new(1968, 11, 27),
      @time.Date::new(1968, 12, 4),
      @time.Date::new(1968, 12, 11),
      @time.Date::new(1968, 12, 18),
      @time.Date::new(1980, 11, 4),
      @time.Date::new(1976, 11, 2),
      @time.Date::new(1972, 11, 7),
      @time.Date::new(1968, 11, 5),
      @time.Date::new(1964, 11, 3),
    ] {
    assert_true(c.is_holiday(date))
  }
}

///|
test "calendars.cpp::testTARGET" {
  let c = @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(1999, 1, 1), @time.Date::new(2006, 12, 31)),
    [
      @time.Date::new(1999, 1, 1),
      @time.Date::new(1999, 12, 31),
      @time.Date::new(2000, 4, 21),
      @time.Date::new(2000, 4, 24),
      @time.Date::new(2000, 5, 1),
      @time.Date::new(2000, 12, 25),
      @time.Date::new(2000, 12, 26),
      @time.Date::new(2001, 1, 1),
      @time.Date::new(2001, 4, 13),
      @time.Date::new(2001, 4, 16),
      @time.Date::new(2001, 5, 1),
      @time.Date::new(2001, 12, 25),
      @time.Date::new(2001, 12, 26),
      @time.Date::new(2001, 12, 31),
      @time.Date::new(2002, 1, 1),
      @time.Date::new(2002, 3, 29),
      @time.Date::new(2002, 4, 1),
      @time.Date::new(2002, 5, 1),
      @time.Date::new(2002, 12, 25),
      @time.Date::new(2002, 12, 26),
      @time.Date::new(2003, 1, 1),
      @time.Date::new(2003, 4, 18),
      @time.Date::new(2003, 4, 21),
      @time.Date::new(2003, 5, 1),
      @time.Date::new(2003, 12, 25),
      @time.Date::new(2003, 12, 26),
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 4, 12),
      @time.Date::new(2005, 3, 25),
      @time.Date::new(2005, 3, 28),
      @time.Date::new(2005, 12, 26),
      @time.Date::new(2006, 4, 14),
      @time.Date::new(2006, 4, 17),
      @time.Date::new(2006, 5, 1),
      @time.Date::new(2006, 12, 25),
      @time.Date::new(2006, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testGermanyFrankfurt" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.Germany::new(
        market=@calendars.GermanyMarket::FrankfurtStockExchange,
      ),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2003, 1, 1), @time.Date::new(2004, 12, 31)),
    [
      @time.Date::new(2003, 1, 1),
      @time.Date::new(2003, 4, 18),
      @time.Date::new(2003, 4, 21),
      @time.Date::new(2003, 5, 1),
      @time.Date::new(2003, 12, 24),
      @time.Date::new(2003, 12, 25),
      @time.Date::new(2003, 12, 26),
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 4, 12),
      @time.Date::new(2004, 12, 24),
    ],
  )
}

///|
test "calendars.cpp::testGermanyEurex" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.Germany::new(market=@calendars.GermanyMarket::Eurex),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2003, 1, 1), @time.Date::new(2004, 12, 31)),
    [
      @time.Date::new(2003, 1, 1),
      @time.Date::new(2003, 4, 18),
      @time.Date::new(2003, 4, 21),
      @time.Date::new(2003, 5, 1),
      @time.Date::new(2003, 12, 24),
      @time.Date::new(2003, 12, 25),
      @time.Date::new(2003, 12, 26),
      @time.Date::new(2003, 12, 31),
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 4, 12),
      @time.Date::new(2004, 12, 24),
      @time.Date::new(2004, 12, 31),
    ],
  )
}

///|
test "calendars.cpp::testGermanyXetra" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.Germany::new(market=@calendars.GermanyMarket::Xetra),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2003, 1, 1), @time.Date::new(2004, 12, 31)),
    [
      @time.Date::new(2003, 1, 1),
      @time.Date::new(2003, 4, 18),
      @time.Date::new(2003, 4, 21),
      @time.Date::new(2003, 5, 1),
      @time.Date::new(2003, 12, 24),
      @time.Date::new(2003, 12, 25),
      @time.Date::new(2003, 12, 26),
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 4, 12),
      @time.Date::new(2004, 12, 24),
    ],
  )
}

///|
test "calendars.cpp::testUKSettlement" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedKingdom::new(market=@calendars.Market::Settlement),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2004, 1, 1), @time.Date::new(2007, 12, 31)),
    [
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 4, 12),
      @time.Date::new(2004, 5, 3),
      @time.Date::new(2004, 5, 31),
      @time.Date::new(2004, 8, 30),
      @time.Date::new(2004, 12, 27),
      @time.Date::new(2004, 12, 28),
      @time.Date::new(2005, 1, 3),
      @time.Date::new(2005, 3, 25),
      @time.Date::new(2005, 3, 28),
      @time.Date::new(2005, 5, 2),
      @time.Date::new(2005, 5, 30),
      @time.Date::new(2005, 8, 29),
      @time.Date::new(2005, 12, 26),
      @time.Date::new(2005, 12, 27),
      @time.Date::new(2006, 1, 2),
      @time.Date::new(2006, 4, 14),
      @time.Date::new(2006, 4, 17),
      @time.Date::new(2006, 5, 1),
      @time.Date::new(2006, 5, 29),
      @time.Date::new(2006, 8, 28),
      @time.Date::new(2006, 12, 25),
      @time.Date::new(2006, 12, 26),
      @time.Date::new(2007, 1, 1),
      @time.Date::new(2007, 4, 6),
      @time.Date::new(2007, 4, 9),
      @time.Date::new(2007, 5, 7),
      @time.Date::new(2007, 5, 28),
      @time.Date::new(2007, 8, 27),
      @time.Date::new(2007, 12, 25),
      @time.Date::new(2007, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testUKExchange" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedKingdom::new(market=@calendars.Market::Exchange),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2004, 1, 1), @time.Date::new(2007, 12, 31)),
    [
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 4, 12),
      @time.Date::new(2004, 5, 3),
      @time.Date::new(2004, 5, 31),
      @time.Date::new(2004, 8, 30),
      @time.Date::new(2004, 12, 27),
      @time.Date::new(2004, 12, 28),
      @time.Date::new(2005, 1, 3),
      @time.Date::new(2005, 3, 25),
      @time.Date::new(2005, 3, 28),
      @time.Date::new(2005, 5, 2),
      @time.Date::new(2005, 5, 30),
      @time.Date::new(2005, 8, 29),
      @time.Date::new(2005, 12, 26),
      @time.Date::new(2005, 12, 27),
      @time.Date::new(2006, 1, 2),
      @time.Date::new(2006, 4, 14),
      @time.Date::new(2006, 4, 17),
      @time.Date::new(2006, 5, 1),
      @time.Date::new(2006, 5, 29),
      @time.Date::new(2006, 8, 28),
      @time.Date::new(2006, 12, 25),
      @time.Date::new(2006, 12, 26),
      @time.Date::new(2007, 1, 1),
      @time.Date::new(2007, 4, 6),
      @time.Date::new(2007, 4, 9),
      @time.Date::new(2007, 5, 7),
      @time.Date::new(2007, 5, 28),
      @time.Date::new(2007, 8, 27),
      @time.Date::new(2007, 12, 25),
      @time.Date::new(2007, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testUKMetals" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedKingdom::new(market=@calendars.Market::Metals),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2004, 1, 1), @time.Date::new(2007, 12, 31)),
    [
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 4, 9),
      @time.Date::new(2004, 4, 12),
      @time.Date::new(2004, 5, 3),
      @time.Date::new(2004, 5, 31),
      @time.Date::new(2004, 8, 30),
      @time.Date::new(2004, 12, 27),
      @time.Date::new(2004, 12, 28),
      @time.Date::new(2005, 1, 3),
      @time.Date::new(2005, 3, 25),
      @time.Date::new(2005, 3, 28),
      @time.Date::new(2005, 5, 2),
      @time.Date::new(2005, 5, 30),
      @time.Date::new(2005, 8, 29),
      @time.Date::new(2005, 12, 26),
      @time.Date::new(2005, 12, 27),
      @time.Date::new(2006, 1, 2),
      @time.Date::new(2006, 4, 14),
      @time.Date::new(2006, 4, 17),
      @time.Date::new(2006, 5, 1),
      @time.Date::new(2006, 5, 29),
      @time.Date::new(2006, 8, 28),
      @time.Date::new(2006, 12, 25),
      @time.Date::new(2006, 12, 26),
      @time.Date::new(2007, 1, 1),
      @time.Date::new(2007, 4, 6),
      @time.Date::new(2007, 4, 9),
      @time.Date::new(2007, 5, 7),
      @time.Date::new(2007, 5, 28),
      @time.Date::new(2007, 8, 27),
      @time.Date::new(2007, 12, 25),
      @time.Date::new(2007, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testItaly" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.Italy::new(market=@calendars.ItalyMarket::Settlement),
    ),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.Italy::new(market=@calendars.ItalyMarket::Exchange),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2002, 1, 1), @time.Date::new(2004, 12, 31)),
    [
      @time.Date::new(2002, 1, 1),
      @time.Date::new(2002, 4, 1),
      @time.Date::new(2002, 4, 25),
      @time.Date::new(2002, 5, 1),
      @time.Date::new(2002, 8, 15),
      @time.Date::new(2002, 11, 1),
      @time.Date::new(2002, 12, 25),
      @time.Date::new(2002, 12, 26),
      @time.Date::new(2003, 1, 1),
      @time.Date::new(2003, 1, 6),
      @time.Date::new(2003, 4, 21),
      @time.Date::new(2003, 4, 25),
      @time.Date::new(2003, 5, 1),
      @time.Date::new(2003, 6, 2),
      @time.Date::new(2003, 8, 15),
      @time.Date::new(2003, 12, 8),
      @time.Date::new(2003, 12, 25),
      @time.Date::new(2003, 12, 26),
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 1, 6),
      @time.Date::new(2004, 4, 12),
      @time.Date::new(2004, 6, 2),
      @time.Date::new(2004, 11, 1),
      @time.Date::new(2004, 12, 8),
    ],
  )
  assert_eq(
    c.holiday_list(@time.Date::new(1999, 1, 1), @time.Date::new(1999, 12, 31)),
    [
      @time.Date::new(1999, 1, 1),
      @time.Date::new(1999, 1, 6),
      @time.Date::new(1999, 4, 5),
      @time.Date::new(1999, 11, 1),
      @time.Date::new(1999, 12, 8),
      @time.Date::new(1999, 12, 31),
    ],
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2028, 1, 1), @time.Date::new(2028, 12, 31)),
    [
      @time.Date::new(2028, 1, 6),
      @time.Date::new(2028, 4, 17),
      @time.Date::new(2028, 4, 25),
      @time.Date::new(2028, 5, 1),
      @time.Date::new(2028, 6, 2),
      @time.Date::new(2028, 8, 15),
      @time.Date::new(2028, 10, 4),
      @time.Date::new(2028, 11, 1),
      @time.Date::new(2028, 12, 8),
      @time.Date::new(2028, 12, 25),
      @time.Date::new(2028, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testRussia" {
  let moex = @time.Calendar::new(
    implementation=Some(
      @calendars.Russia::new(market=@calendars.RussiaMarket::MOEX),
    ),
  )
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.Russia::new(market=@calendars.RussiaMarket::Settlement),
    ),
  )
  assert_eq(
    moex.holiday_list(
      @time.Date::new(2012, 1, 1),
      @time.Date::new(2016, 12, 31),
      include_week_ends=true,
    ),
    [
      @time.Date::new(2012, 1, 1),
      @time.Date::new(2012, 1, 2),
      @time.Date::new(2012, 1, 7),
      @time.Date::new(2012, 1, 8),
      @time.Date::new(2012, 1, 14),
      @time.Date::new(2012, 1, 15),
      @time.Date::new(2012, 1, 21),
      @time.Date::new(2012, 1, 22),
      @time.Date::new(2012, 1, 28),
      @time.Date::new(2012, 1, 29),
      @time.Date::new(2012, 2, 4),
      @time.Date::new(2012, 2, 5),
      @time.Date::new(2012, 2, 11),
      @time.Date::new(2012, 2, 12),
      @time.Date::new(2012, 2, 18),
      @time.Date::new(2012, 2, 19),
      @time.Date::new(2012, 2, 23),
      @time.Date::new(2012, 2, 25),
      @time.Date::new(2012, 2, 26),
      @time.Date::new(2012, 3, 3),
      @time.Date::new(2012, 3, 4),
      @time.Date::new(2012, 3, 8),
      @time.Date::new(2012, 3, 9),
      @time.Date::new(2012, 3, 10),
      @time.Date::new(2012, 3, 17),
      @time.Date::new(2012, 3, 18),
      @time.Date::new(2012, 3, 24),
      @time.Date::new(2012, 3, 25),
      @time.Date::new(2012, 3, 31),
      @time.Date::new(2012, 4, 1),
      @time.Date::new(2012, 4, 7),
      @time.Date::new(2012, 4, 8),
      @time.Date::new(2012, 4, 14),
      @time.Date::new(2012, 4, 15),
      @time.Date::new(2012, 4, 21),
      @time.Date::new(2012, 4, 22),
      @time.Date::new(2012, 4, 29),
      @time.Date::new(2012, 4, 30),
      @time.Date::new(2012, 5, 1),
      @time.Date::new(2012, 5, 6),
      @time.Date::new(2012, 5, 9),
      @time.Date::new(2012, 5, 13),
      @time.Date::new(2012, 5, 19),
      @time.Date::new(2012, 5, 20),
      @time.Date::new(2012, 5, 26),
      @time.Date::new(2012, 5, 27),
      @time.Date::new(2012, 6, 2),
      @time.Date::new(2012, 6, 3),
      @time.Date::new(2012, 6, 10),
      @time.Date::new(2012, 6, 11),
      @time.Date::new(2012, 6, 12),
      @time.Date::new(2012, 6, 16),
      @time.Date::new(2012, 6, 17),
      @time.Date::new(2012, 6, 23),
      @time.Date::new(2012, 6, 24),
      @time.Date::new(2012, 6, 30),
      @time.Date::new(2012, 7, 1),
      @time.Date::new(2012, 7, 7),
      @time.Date::new(2012, 7, 8),
      @time.Date::new(2012, 7, 14),
      @time.Date::new(2012, 7, 15),
      @time.Date::new(2012, 7, 21),
      @time.Date::new(2012, 7, 22),
      @time.Date::new(2012, 7, 28),
      @time.Date::new(2012, 7, 29),
      @time.Date::new(2012, 8, 4),
      @time.Date::new(2012, 8, 5),
      @time.Date::new(2012, 8, 11),
      @time.Date::new(2012, 8, 12),
      @time.Date::new(2012, 8, 18),
      @time.Date::new(2012, 8, 19),
      @time.Date::new(2012, 8, 25),
      @time.Date::new(2012, 8, 26),
      @time.Date::new(2012, 9, 1),
      @time.Date::new(2012, 9, 2),
      @time.Date::new(2012, 9, 8),
      @time.Date::new(2012, 9, 9),
      @time.Date::new(2012, 9, 15),
      @time.Date::new(2012, 9, 16),
      @time.Date::new(2012, 9, 22),
      @time.Date::new(2012, 9, 23),
      @time.Date::new(2012, 9, 29),
      @time.Date::new(2012, 9, 30),
      @time.Date::new(2012, 10, 6),
      @time.Date::new(2012, 10, 7),
      @time.Date::new(2012, 10, 13),
      @time.Date::new(2012, 10, 14),
      @time.Date::new(2012, 10, 20),
      @time.Date::new(2012, 10, 21),
      @time.Date::new(2012, 10, 27),
      @time.Date::new(2012, 10, 28),
      @time.Date::new(2012, 11, 3),
      @time.Date::new(2012, 11, 4),
      @time.Date::new(2012, 11, 5),
      @time.Date::new(2012, 11, 10),
      @time.Date::new(2012, 11, 11),
      @time.Date::new(2012, 11, 17),
      @time.Date::new(2012, 11, 18),
      @time.Date::new(2012, 11, 24),
      @time.Date::new(2012, 11, 25),
      @time.Date::new(2012, 12, 1),
      @time.Date::new(2012, 12, 2),
      @time.Date::new(2012, 12, 8),
      @time.Date::new(2012, 12, 9),
      @time.Date::new(2012, 12, 15),
      @time.Date::new(2012, 12, 16),
      @time.Date::new(2012, 12, 22),
      @time.Date::new(2012, 12, 23),
      @time.Date::new(2012, 12, 29),
      @time.Date::new(2012, 12, 30),
      @time.Date::new(2012, 12, 31),
      @time.Date::new(2013, 1, 1),
      @time.Date::new(2013, 1, 2),
      @time.Date::new(2013, 1, 3),
      @time.Date::new(2013, 1, 4),
      @time.Date::new(2013, 1, 5),
      @time.Date::new(2013, 1, 6),
      @time.Date::new(2013, 1, 7),
      @time.Date::new(2013, 1, 12),
      @time.Date::new(2013, 1, 13),
      @time.Date::new(2013, 1, 19),
      @time.Date::new(2013, 1, 20),
      @time.Date::new(2013, 1, 26),
      @time.Date::new(2013, 1, 27),
      @time.Date::new(2013, 2, 2),
      @time.Date::new(2013, 2, 3),
      @time.Date::new(2013, 2, 9),
      @time.Date::new(2013, 2, 10),
      @time.Date::new(2013, 2, 16),
      @time.Date::new(2013, 2, 17),
      @time.Date::new(2013, 2, 23),
      @time.Date::new(2013, 2, 24),
      @time.Date::new(2013, 3, 2),
      @time.Date::new(2013, 3, 3),
      @time.Date::new(2013, 3, 8),
      @time.Date::new(2013, 3, 9),
      @time.Date::new(2013, 3, 10),
      @time.Date::new(2013, 3, 16),
      @time.Date::new(2013, 3, 17),
      @time.Date::new(2013, 3, 23),
      @time.Date::new(2013, 3, 24),
      @time.Date::new(2013, 3, 30),
      @time.Date::new(2013, 3, 31),
      @time.Date::new(2013, 4, 6),
      @time.Date::new(2013, 4, 7),
      @time.Date::new(2013, 4, 13),
      @time.Date::new(2013, 4, 14),
      @time.Date::new(2013, 4, 20),
      @time.Date::new(2013, 4, 21),
      @time.Date::new(2013, 4, 27),
      @time.Date::new(2013, 4, 28),
      @time.Date::new(2013, 5, 1),
      @time.Date::new(2013, 5, 4),
      @time.Date::new(2013, 5, 5),
      @time.Date::new(2013, 5, 9),
      @time.Date::new(2013, 5, 11),
      @time.Date::new(2013, 5, 12),
      @time.Date::new(2013, 5, 18),
      @time.Date::new(2013, 5, 19),
      @time.Date::new(2013, 5, 25),
      @time.Date::new(2013, 5, 26),
      @time.Date::new(2013, 6, 1),
      @time.Date::new(2013, 6, 2),
      @time.Date::new(2013, 6, 8),
      @time.Date::new(2013, 6, 9),
      @time.Date::new(2013, 6, 12),
      @time.Date::new(2013, 6, 15),
      @time.Date::new(2013, 6, 16),
      @time.Date::new(2013, 6, 22),
      @time.Date::new(2013, 6, 23),
      @time.Date::new(2013, 6, 29),
      @time.Date::new(2013, 6, 30),
      @time.Date::new(2013, 7, 6),
      @time.Date::new(2013, 7, 7),
      @time.Date::new(2013, 7, 13),
      @time.Date::new(2013, 7, 14),
      @time.Date::new(2013, 7, 20),
      @time.Date::new(2013, 7, 21),
      @time.Date::new(2013, 7, 27),
      @time.Date::new(2013, 7, 28),
      @time.Date::new(2013, 8, 3),
      @time.Date::new(2013, 8, 4),
      @time.Date::new(2013, 8, 10),
      @time.Date::new(2013, 8, 11),
      @time.Date::new(2013, 8, 17),
      @time.Date::new(2013, 8, 18),
      @time.Date::new(2013, 8, 24),
      @time.Date::new(2013, 8, 25),
      @time.Date::new(2013, 8, 31),
      @time.Date::new(2013, 9, 1),
      @time.Date::new(2013, 9, 7),
      @time.Date::new(2013, 9, 8),
      @time.Date::new(2013, 9, 14),
      @time.Date::new(2013, 9, 15),
      @time.Date::new(2013, 9, 21),
      @time.Date::new(2013, 9, 22),
      @time.Date::new(2013, 9, 28),
      @time.Date::new(2013, 9, 29),
      @time.Date::new(2013, 10, 5),
      @time.Date::new(2013, 10, 6),
      @time.Date::new(2013, 10, 12),
      @time.Date::new(2013, 10, 13),
      @time.Date::new(2013, 10, 19),
      @time.Date::new(2013, 10, 20),
      @time.Date::new(2013, 10, 26),
      @time.Date::new(2013, 10, 27),
      @time.Date::new(2013, 11, 2),
      @time.Date::new(2013, 11, 3),
      @time.Date::new(2013, 11, 4),
      @time.Date::new(2013, 11, 9),
      @time.Date::new(2013, 11, 10),
      @time.Date::new(2013, 11, 16),
      @time.Date::new(2013, 11, 17),
      @time.Date::new(2013, 11, 23),
      @time.Date::new(2013, 11, 24),
      @time.Date::new(2013, 11, 30),
      @time.Date::new(2013, 12, 1),
      @time.Date::new(2013, 12, 7),
      @time.Date::new(2013, 12, 8),
      @time.Date::new(2013, 12, 14),
      @time.Date::new(2013, 12, 15),
      @time.Date::new(2013, 12, 21),
      @time.Date::new(2013, 12, 22),
      @time.Date::new(2013, 12, 28),
      @time.Date::new(2013, 12, 29),
      @time.Date::new(2013, 12, 31),
      @time.Date::new(2014, 1, 1),
      @time.Date::new(2014, 1, 2),
      @time.Date::new(2014, 1, 3),
      @time.Date::new(2014, 1, 4),
      @time.Date::new(2014, 1, 5),
      @time.Date::new(2014, 1, 7),
      @time.Date::new(2014, 1, 11),
      @time.Date::new(2014, 1, 12),
      @time.Date::new(2014, 1, 18),
      @time.Date::new(2014, 1, 19),
      @time.Date::new(2014, 1, 25),
      @time.Date::new(2014, 1, 26),
      @time.Date::new(2014, 2, 1),
      @time.Date::new(2014, 2, 2),
      @time.Date::new(2014, 2, 8),
      @time.Date::new(2014, 2, 9),
      @time.Date::new(2014, 2, 15),
      @time.Date::new(2014, 2, 16),
      @time.Date::new(2014, 2, 22),
      @time.Date::new(2014, 2, 23),
      @time.Date::new(2014, 3, 1),
      @time.Date::new(2014, 3, 2),
      @time.Date::new(2014, 3, 8),
      @time.Date::new(2014, 3, 9),
      @time.Date::new(2014, 3, 10),
      @time.Date::new(2014, 3, 15),
      @time.Date::new(2014, 3, 16),
      @time.Date::new(2014, 3, 22),
      @time.Date::new(2014, 3, 23),
      @time.Date::new(2014, 3, 29),
      @time.Date::new(2014, 3, 30),
      @time.Date::new(2014, 4, 5),
      @time.Date::new(2014, 4, 6),
      @time.Date::new(2014, 4, 12),
      @time.Date::new(2014, 4, 13),
      @time.Date::new(2014, 4, 19),
      @time.Date::new(2014, 4, 20),
      @time.Date::new(2014, 4, 26),
      @time.Date::new(2014, 4, 27),
      @time.Date::new(2014, 5, 1),
      @time.Date::new(2014, 5, 3),
      @time.Date::new(2014, 5, 4),
      @time.Date::new(2014, 5, 9),
      @time.Date::new(2014, 5, 10),
      @time.Date::new(2014, 5, 11),
      @time.Date::new(2014, 5, 17),
      @time.Date::new(2014, 5, 18),
      @time.Date::new(2014, 5, 24),
      @time.Date::new(2014, 5, 25),
      @time.Date::new(2014, 5, 31),
      @time.Date::new(2014, 6, 1),
      @time.Date::new(2014, 6, 7),
      @time.Date::new(2014, 6, 8),
      @time.Date::new(2014, 6, 12),
      @time.Date::new(2014, 6, 14),
      @time.Date::new(2014, 6, 15),
      @time.Date::new(2014, 6, 21),
      @time.Date::new(2014, 6, 22),
      @time.Date::new(2014, 6, 28),
      @time.Date::new(2014, 6, 29),
      @time.Date::new(2014, 7, 5),
      @time.Date::new(2014, 7, 6),
      @time.Date::new(2014, 7, 12),
      @time.Date::new(2014, 7, 13),
      @time.Date::new(2014, 7, 19),
      @time.Date::new(2014, 7, 20),
      @time.Date::new(2014, 7, 26),
      @time.Date::new(2014, 7, 27),
      @time.Date::new(2014, 8, 2),
      @time.Date::new(2014, 8, 3),
      @time.Date::new(2014, 8, 9),
      @time.Date::new(2014, 8, 10),
      @time.Date::new(2014, 8, 16),
      @time.Date::new(2014, 8, 17),
      @time.Date::new(2014, 8, 23),
      @time.Date::new(2014, 8, 24),
      @time.Date::new(2014, 8, 30),
      @time.Date::new(2014, 8, 31),
      @time.Date::new(2014, 9, 6),
      @time.Date::new(2014, 9, 7),
      @time.Date::new(2014, 9, 13),
      @time.Date::new(2014, 9, 14),
      @time.Date::new(2014, 9, 20),
      @time.Date::new(2014, 9, 21),
      @time.Date::new(2014, 9, 27),
      @time.Date::new(2014, 9, 28),
      @time.Date::new(2014, 10, 4),
      @time.Date::new(2014, 10, 5),
      @time.Date::new(2014, 10, 11),
      @time.Date::new(2014, 10, 12),
      @time.Date::new(2014, 10, 18),
      @time.Date::new(2014, 10, 19),
      @time.Date::new(2014, 10, 25),
      @time.Date::new(2014, 10, 26),
      @time.Date::new(2014, 11, 1),
      @time.Date::new(2014, 11, 2),
      @time.Date::new(2014, 11, 4),
      @time.Date::new(2014, 11, 8),
      @time.Date::new(2014, 11, 9),
      @time.Date::new(2014, 11, 15),
      @time.Date::new(2014, 11, 16),
      @time.Date::new(2014, 11, 22),
      @time.Date::new(2014, 11, 23),
      @time.Date::new(2014, 11, 29),
      @time.Date::new(2014, 11, 30),
      @time.Date::new(2014, 12, 6),
      @time.Date::new(2014, 12, 7),
      @time.Date::new(2014, 12, 13),
      @time.Date::new(2014, 12, 14),
      @time.Date::new(2014, 12, 20),
      @time.Date::new(2014, 12, 21),
      @time.Date::new(2014, 12, 27),
      @time.Date::new(2014, 12, 28),
      @time.Date::new(2014, 12, 31),
      @time.Date::new(2015, 1, 1),
      @time.Date::new(2015, 1, 2),
      @time.Date::new(2015, 1, 3),
      @time.Date::new(2015, 1, 4),
      @time.Date::new(2015, 1, 7),
      @time.Date::new(2015, 1, 10),
      @time.Date::new(2015, 1, 11),
      @time.Date::new(2015, 1, 17),
      @time.Date::new(2015, 1, 18),
      @time.Date::new(2015, 1, 24),
      @time.Date::new(2015, 1, 25),
      @time.Date::new(2015, 1, 31),
      @time.Date::new(2015, 2, 1),
      @time.Date::new(2015, 2, 7),
      @time.Date::new(2015, 2, 8),
      @time.Date::new(2015, 2, 14),
      @time.Date::new(2015, 2, 15),
      @time.Date::new(2015, 2, 21),
      @time.Date::new(2015, 2, 22),
      @time.Date::new(2015, 2, 23),
      @time.Date::new(2015, 2, 28),
      @time.Date::new(2015, 3, 1),
      @time.Date::new(2015, 3, 7),
      @time.Date::new(2015, 3, 8),
      @time.Date::new(2015, 3, 9),
      @time.Date::new(2015, 3, 14),
      @time.Date::new(2015, 3, 15),
      @time.Date::new(2015, 3, 21),
      @time.Date::new(2015, 3, 22),
      @time.Date::new(2015, 3, 28),
      @time.Date::new(2015, 3, 29),
      @time.Date::new(2015, 4, 4),
      @time.Date::new(2015, 4, 5),
      @time.Date::new(2015, 4, 11),
      @time.Date::new(2015, 4, 12),
      @time.Date::new(2015, 4, 18),
      @time.Date::new(2015, 4, 19),
      @time.Date::new(2015, 4, 25),
      @time.Date::new(2015, 4, 26),
      @time.Date::new(2015, 5, 1),
      @time.Date::new(2015, 5, 2),
      @time.Date::new(2015, 5, 3),
      @time.Date::new(2015, 5, 9),
      @time.Date::new(2015, 5, 10),
      @time.Date::new(2015, 5, 11),
      @time.Date::new(2015, 5, 16),
      @time.Date::new(2015, 5, 17),
      @time.Date::new(2015, 5, 23),
      @time.Date::new(2015, 5, 24),
      @time.Date::new(2015, 5, 30),
      @time.Date::new(2015, 5, 31),
      @time.Date::new(2015, 6, 6),
      @time.Date::new(2015, 6, 7),
      @time.Date::new(2015, 6, 12),
      @time.Date::new(2015, 6, 13),
      @time.Date::new(2015, 6, 14),
      @time.Date::new(2015, 6, 20),
      @time.Date::new(2015, 6, 21),
      @time.Date::new(2015, 6, 27),
      @time.Date::new(2015, 6, 28),
      @time.Date::new(2015, 7, 4),
      @time.Date::new(2015, 7, 5),
      @time.Date::new(2015, 7, 11),
      @time.Date::new(2015, 7, 12),
      @time.Date::new(2015, 7, 18),
      @time.Date::new(2015, 7, 19),
      @time.Date::new(2015, 7, 25),
      @time.Date::new(2015, 7, 26),
      @time.Date::new(2015, 8, 1),
      @time.Date::new(2015, 8, 2),
      @time.Date::new(2015, 8, 8),
      @time.Date::new(2015, 8, 9),
      @time.Date::new(2015, 8, 15),
      @time.Date::new(2015, 8, 16),
      @time.Date::new(2015, 8, 22),
      @time.Date::new(2015, 8, 23),
      @time.Date::new(2015, 8, 29),
      @time.Date::new(2015, 8, 30),
      @time.Date::new(2015, 9, 5),
      @time.Date::new(2015, 9, 6),
      @time.Date::new(2015, 9, 12),
      @time.Date::new(2015, 9, 13),
      @time.Date::new(2015, 9, 19),
      @time.Date::new(2015, 9, 20),
      @time.Date::new(2015, 9, 26),
      @time.Date::new(2015, 9, 27),
      @time.Date::new(2015, 10, 3),
      @time.Date::new(2015, 10, 4),
      @time.Date::new(2015, 10, 10),
      @time.Date::new(2015, 10, 11),
      @time.Date::new(2015, 10, 17),
      @time.Date::new(2015, 10, 18),
      @time.Date::new(2015, 10, 24),
      @time.Date::new(2015, 10, 25),
      @time.Date::new(2015, 10, 31),
      @time.Date::new(2015, 11, 1),
      @time.Date::new(2015, 11, 4),
      @time.Date::new(2015, 11, 7),
      @time.Date::new(2015, 11, 8),
      @time.Date::new(2015, 11, 14),
      @time.Date::new(2015, 11, 15),
      @time.Date::new(2015, 11, 21),
      @time.Date::new(2015, 11, 22),
      @time.Date::new(2015, 11, 28),
      @time.Date::new(2015, 11, 29),
      @time.Date::new(2015, 12, 5),
      @time.Date::new(2015, 12, 6),
      @time.Date::new(2015, 12, 12),
      @time.Date::new(2015, 12, 13),
      @time.Date::new(2015, 12, 19),
      @time.Date::new(2015, 12, 20),
      @time.Date::new(2015, 12, 26),
      @time.Date::new(2015, 12, 27),
      @time.Date::new(2015, 12, 31),
      @time.Date::new(2016, 1, 1),
      @time.Date::new(2016, 1, 2),
      @time.Date::new(2016, 1, 3),
      @time.Date::new(2016, 1, 7),
      @time.Date::new(2016, 1, 8),
      @time.Date::new(2016, 1, 9),
      @time.Date::new(2016, 1, 10),
      @time.Date::new(2016, 1, 16),
      @time.Date::new(2016, 1, 17),
      @time.Date::new(2016, 1, 23),
      @time.Date::new(2016, 1, 24),
      @time.Date::new(2016, 1, 30),
      @time.Date::new(2016, 1, 31),
      @time.Date::new(2016, 2, 6),
      @time.Date::new(2016, 2, 7),
      @time.Date::new(2016, 2, 13),
      @time.Date::new(2016, 2, 14),
      @time.Date::new(2016, 2, 21),
      @time.Date::new(2016, 2, 23),
      @time.Date::new(2016, 2, 27),
      @time.Date::new(2016, 2, 28),
      @time.Date::new(2016, 3, 5),
      @time.Date::new(2016, 3, 6),
      @time.Date::new(2016, 3, 8),
      @time.Date::new(2016, 3, 12),
      @time.Date::new(2016, 3, 13),
      @time.Date::new(2016, 3, 19),
      @time.Date::new(2016, 3, 20),
      @time.Date::new(2016, 3, 26),
      @time.Date::new(2016, 3, 27),
      @time.Date::new(2016, 4, 2),
      @time.Date::new(2016, 4, 3),
      @time.Date::new(2016, 4, 9),
      @time.Date::new(2016, 4, 10),
      @time.Date::new(2016, 4, 16),
      @time.Date::new(2016, 4, 17),
      @time.Date::new(2016, 4, 23),
      @time.Date::new(2016, 4, 24),
      @time.Date::new(2016, 4, 30),
      @time.Date::new(2016, 5, 1),
      @time.Date::new(2016, 5, 2),
      @time.Date::new(2016, 5, 3),
      @time.Date::new(2016, 5, 7),
      @time.Date::new(2016, 5, 8),
      @time.Date::new(2016, 5, 9),
      @time.Date::new(2016, 5, 14),
      @time.Date::new(2016, 5, 15),
      @time.Date::new(2016, 5, 21),
      @time.Date::new(2016, 5, 22),
      @time.Date::new(2016, 5, 28),
      @time.Date::new(2016, 5, 29),
      @time.Date::new(2016, 6, 4),
      @time.Date::new(2016, 6, 5),
      @time.Date::new(2016, 6, 11),
      @time.Date::new(2016, 6, 12),
      @time.Date::new(2016, 6, 13),
      @time.Date::new(2016, 6, 18),
      @time.Date::new(2016, 6, 19),
      @time.Date::new(2016, 6, 25),
      @time.Date::new(2016, 6, 26),
      @time.Date::new(2016, 7, 2),
      @time.Date::new(2016, 7, 3),
      @time.Date::new(2016, 7, 9),
      @time.Date::new(2016, 7, 10),
      @time.Date::new(2016, 7, 16),
      @time.Date::new(2016, 7, 17),
      @time.Date::new(2016, 7, 23),
      @time.Date::new(2016, 7, 24),
      @time.Date::new(2016, 7, 30),
      @time.Date::new(2016, 7, 31),
      @time.Date::new(2016, 8, 6),
      @time.Date::new(2016, 8, 7),
      @time.Date::new(2016, 8, 13),
      @time.Date::new(2016, 8, 14),
      @time.Date::new(2016, 8, 20),
      @time.Date::new(2016, 8, 21),
      @time.Date::new(2016, 8, 27),
      @time.Date::new(2016, 8, 28),
      @time.Date::new(2016, 9, 3),
      @time.Date::new(2016, 9, 4),
      @time.Date::new(2016, 9, 10),
      @time.Date::new(2016, 9, 11),
      @time.Date::new(2016, 9, 17),
      @time.Date::new(2016, 9, 18),
      @time.Date::new(2016, 9, 24),
      @time.Date::new(2016, 9, 25),
      @time.Date::new(2016, 10, 1),
      @time.Date::new(2016, 10, 2),
      @time.Date::new(2016, 10, 8),
      @time.Date::new(2016, 10, 9),
      @time.Date::new(2016, 10, 15),
      @time.Date::new(2016, 10, 16),
      @time.Date::new(2016, 10, 22),
      @time.Date::new(2016, 10, 23),
      @time.Date::new(2016, 10, 29),
      @time.Date::new(2016, 10, 30),
      @time.Date::new(2016, 11, 4),
      @time.Date::new(2016, 11, 5),
      @time.Date::new(2016, 11, 6),
      @time.Date::new(2016, 11, 12),
      @time.Date::new(2016, 11, 13),
      @time.Date::new(2016, 11, 19),
      @time.Date::new(2016, 11, 20),
      @time.Date::new(2016, 11, 26),
      @time.Date::new(2016, 11, 27),
      @time.Date::new(2016, 12, 3),
      @time.Date::new(2016, 12, 4),
      @time.Date::new(2016, 12, 10),
      @time.Date::new(2016, 12, 11),
      @time.Date::new(2016, 12, 17),
      @time.Date::new(2016, 12, 18),
      @time.Date::new(2016, 12, 24),
      @time.Date::new(2016, 12, 25),
      @time.Date::new(2016, 12, 30),
      @time.Date::new(2016, 12, 31),
    ],
  )
}

///|
test "calendars.cpp::testBrazil" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.Brazil::new(market=@calendars.BrazilMarket::Settlement),
    ),
  )
  let exchange = @time.Calendar::new(
    implementation=Some(
      @calendars.Brazil::new(market=@calendars.BrazilMarket::Exchange),
    ),
  )
  assert_eq(
    settlement.holiday_list(
      @time.Date::new(2005, 1, 1),
      @time.Date::new(2006, 12, 31),
    ),
    [
      @time.Date::new(2005, 2, 7),
      @time.Date::new(2005, 2, 8),
      @time.Date::new(2005, 3, 25),
      @time.Date::new(2005, 4, 21),
      @time.Date::new(2005, 5, 26),
      @time.Date::new(2005, 9, 7),
      @time.Date::new(2005, 10, 12),
      @time.Date::new(2005, 11, 2),
      @time.Date::new(2005, 11, 15),
      @time.Date::new(2006, 2, 27),
      @time.Date::new(2006, 2, 28),
      @time.Date::new(2006, 4, 14),
      @time.Date::new(2006, 4, 21),
      @time.Date::new(2006, 5, 1),
      @time.Date::new(2006, 6, 15),
      @time.Date::new(2006, 9, 7),
      @time.Date::new(2006, 10, 12),
      @time.Date::new(2006, 11, 2),
      @time.Date::new(2006, 11, 15),
      @time.Date::new(2006, 12, 25),
    ],
  )
  let christmas_eve = @time.Date::new(2024, 12, 24)
  assert_true(settlement.is_business_day(christmas_eve))
  assert_true(exchange.is_holiday(christmas_eve))
}

///|
test "calendars.cpp::testDenmark" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Denmark::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2020, 1, 1), @time.Date::new(2022, 12, 31)),
    [
      @time.Date::new(2020, 1, 1),
      @time.Date::new(2020, 4, 9),
      @time.Date::new(2020, 4, 10),
      @time.Date::new(2020, 4, 13),
      @time.Date::new(2020, 5, 8),
      @time.Date::new(2020, 5, 21),
      @time.Date::new(2020, 5, 22),
      @time.Date::new(2020, 6, 1),
      @time.Date::new(2020, 6, 5),
      @time.Date::new(2020, 12, 24),
      @time.Date::new(2020, 12, 25),
      @time.Date::new(2020, 12, 31),
      @time.Date::new(2021, 1, 1),
      @time.Date::new(2021, 4, 1),
      @time.Date::new(2021, 4, 2),
      @time.Date::new(2021, 4, 5),
      @time.Date::new(2021, 4, 30),
      @time.Date::new(2021, 5, 13),
      @time.Date::new(2021, 5, 14),
      @time.Date::new(2021, 5, 24),
      @time.Date::new(2021, 12, 24),
      @time.Date::new(2021, 12, 31),
      @time.Date::new(2022, 4, 14),
      @time.Date::new(2022, 4, 15),
      @time.Date::new(2022, 4, 18),
      @time.Date::new(2022, 5, 13),
      @time.Date::new(2022, 5, 26),
      @time.Date::new(2022, 5, 27),
      @time.Date::new(2022, 6, 6),
      @time.Date::new(2022, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testSouthKoreanSettlement" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.SouthKorea::new(market=@calendars.SouthKoreaMarket::Settlement),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2004, 1, 1), @time.Date::new(2050, 12, 31)),
    [
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 1, 21),
      @time.Date::new(2004, 1, 22),
      @time.Date::new(2004, 1, 23),
      @time.Date::new(2004, 3, 1),
      @time.Date::new(2004, 4, 5),
      @time.Date::new(2004, 4, 15),
      @time.Date::new(2004, 5, 5),
      @time.Date::new(2004, 5, 26),
      @time.Date::new(2004, 9, 27),
      @time.Date::new(2004, 9, 28),
      @time.Date::new(2004, 9, 29),
      @time.Date::new(2005, 2, 8),
      @time.Date::new(2005, 2, 9),
      @time.Date::new(2005, 2, 10),
      @time.Date::new(2005, 3, 1),
      @time.Date::new(2005, 4, 5),
      @time.Date::new(2005, 5, 5),
      @time.Date::new(2005, 6, 6),
      @time.Date::new(2005, 8, 15),
      @time.Date::new(2005, 9, 19),
      @time.Date::new(2005, 10, 3),
      @time.Date::new(2006, 1, 30),
      @time.Date::new(2006, 3, 1),
      @time.Date::new(2006, 5, 1),
      @time.Date::new(2006, 5, 5),
      @time.Date::new(2006, 5, 31),
      @time.Date::new(2006, 6, 6),
      @time.Date::new(2006, 7, 17),
      @time.Date::new(2006, 8, 15),
      @time.Date::new(2006, 10, 3),
      @time.Date::new(2006, 10, 5),
      @time.Date::new(2006, 10, 6),
      @time.Date::new(2006, 12, 25),
      @time.Date::new(2007, 1, 1),
      @time.Date::new(2007, 2, 19),
      @time.Date::new(2007, 3, 1),
      @time.Date::new(2007, 5, 1),
      @time.Date::new(2007, 5, 24),
      @time.Date::new(2007, 6, 6),
      @time.Date::new(2007, 7, 17),
      @time.Date::new(2007, 8, 15),
      @time.Date::new(2007, 9, 24),
      @time.Date::new(2007, 9, 25),
      @time.Date::new(2007, 9, 26),
      @time.Date::new(2007, 10, 3),
      @time.Date::new(2007, 12, 19),
      @time.Date::new(2007, 12, 25),
      @time.Date::new(2008, 1, 1),
      @time.Date::new(2008, 2, 6),
      @time.Date::new(2008, 2, 7),
      @time.Date::new(2008, 2, 8),
      @time.Date::new(2008, 4, 9),
      @time.Date::new(2008, 5, 1),
      @time.Date::new(2008, 5, 5),
      @time.Date::new(2008, 5, 12),
      @time.Date::new(2008, 6, 6),
      @time.Date::new(2008, 8, 15),
      @time.Date::new(2008, 9, 15),
      @time.Date::new(2008, 10, 3),
      @time.Date::new(2008, 12, 25),
      @time.Date::new(2009, 1, 1),
      @time.Date::new(2009, 1, 26),
      @time.Date::new(2009, 1, 27),
      @time.Date::new(2009, 5, 1),
      @time.Date::new(2009, 5, 5),
      @time.Date::new(2009, 10, 2),
      @time.Date::new(2009, 12, 25),
      @time.Date::new(2010, 1, 1),
      @time.Date::new(2010, 2, 15),
      @time.Date::new(2010, 3, 1),
      @time.Date::new(2010, 5, 5),
      @time.Date::new(2010, 5, 21),
      @time.Date::new(2010, 6, 2),
      @time.Date::new(2010, 9, 21),
      @time.Date::new(2010, 9, 22),
      @time.Date::new(2010, 9, 23),
      @time.Date::new(2011, 2, 2),
      @time.Date::new(2011, 2, 3),
      @time.Date::new(2011, 2, 4),
      @time.Date::new(2011, 3, 1),
      @time.Date::new(2011, 5, 5),
      @time.Date::new(2011, 5, 10),
      @time.Date::new(2011, 6, 6),
      @time.Date::new(2011, 8, 15),
      @time.Date::new(2011, 9, 12),
      @time.Date::new(2011, 9, 13),
      @time.Date::new(2011, 10, 3),
      @time.Date::new(2012, 1, 23),
      @time.Date::new(2012, 1, 24),
      @time.Date::new(2012, 3, 1),
      @time.Date::new(2012, 4, 11),
      @time.Date::new(2012, 5, 1),
      @time.Date::new(2012, 5, 28),
      @time.Date::new(2012, 6, 6),
      @time.Date::new(2012, 8, 15),
      @time.Date::new(2012, 10, 1),
      @time.Date::new(2012, 10, 3),
      @time.Date::new(2012, 12, 19),
      @time.Date::new(2012, 12, 25),
      @time.Date::new(2013, 1, 1),
      @time.Date::new(2013, 2, 11),
      @time.Date::new(2013, 3, 1),
      @time.Date::new(2013, 5, 1),
      @time.Date::new(2013, 5, 17),
      @time.Date::new(2013, 6, 6),
      @time.Date::new(2013, 8, 15),
      @time.Date::new(2013, 9, 18),
      @time.Date::new(2013, 9, 19),
      @time.Date::new(2013, 9, 20),
      @time.Date::new(2013, 10, 3),
      @time.Date::new(2013, 10, 9),
      @time.Date::new(2013, 12, 25),
      @time.Date::new(2014, 1, 1),
      @time.Date::new(2014, 1, 30),
      @time.Date::new(2014, 1, 31),
      @time.Date::new(2014, 5, 1),
      @time.Date::new(2014, 5, 5),
      @time.Date::new(2014, 5, 6),
      @time.Date::new(2014, 6, 4),
      @time.Date::new(2014, 6, 6),
      @time.Date::new(2014, 8, 15),
      @time.Date::new(2014, 9, 8),
      @time.Date::new(2014, 9, 9),
      @time.Date::new(2014, 9, 10),
      @time.Date::new(2014, 10, 3),
      @time.Date::new(2014, 10, 9),
      @time.Date::new(2014, 12, 25),
      @time.Date::new(2015, 1, 1),
      @time.Date::new(2015, 2, 18),
      @time.Date::new(2015, 2, 19),
      @time.Date::new(2015, 2, 20),
      @time.Date::new(2015, 5, 1),
      @time.Date::new(2015, 5, 5),
      @time.Date::new(2015, 5, 25),
      @time.Date::new(2015, 8, 14),
      @time.Date::new(2015, 9, 28),
      @time.Date::new(2015, 9, 29),
      @time.Date::new(2015, 10, 9),
      @time.Date::new(2015, 12, 25),
      @time.Date::new(2016, 1, 1),
      @time.Date::new(2016, 2, 8),
      @time.Date::new(2016, 2, 9),
      @time.Date::new(2016, 2, 10),
      @time.Date::new(2016, 3, 1),
      @time.Date::new(2016, 4, 13),
      @time.Date::new(2016, 5, 5),
      @time.Date::new(2016, 6, 6),
      @time.Date::new(2016, 8, 15),
      @time.Date::new(2016, 9, 14),
      @time.Date::new(2016, 9, 15),
      @time.Date::new(2016, 9, 16),
      @time.Date::new(2016, 10, 3),
      @time.Date::new(2017, 1, 27),
      @time.Date::new(2017, 1, 30),
      @time.Date::new(2017, 3, 1),
      @time.Date::new(2017, 5, 1),
      @time.Date::new(2017, 5, 3),
      @time.Date::new(2017, 5, 5),
      @time.Date::new(2017, 5, 9),
      @time.Date::new(2017, 6, 6),
      @time.Date::new(2017, 8, 15),
      @time.Date::new(2017, 10, 3),
      @time.Date::new(2017, 10, 4),
      @time.Date::new(2017, 10, 5),
      @time.Date::new(2017, 10, 6),
      @time.Date::new(2017, 10, 9),
      @time.Date::new(2017, 12, 25),
      @time.Date::new(2018, 1, 1),
      @time.Date::new(2018, 2, 15),
      @time.Date::new(2018, 2, 16),
      @time.Date::new(2018, 3, 1),
      @time.Date::new(2018, 5, 1),
      @time.Date::new(2018, 5, 7),
      @time.Date::new(2018, 5, 22),
      @time.Date::new(2018, 6, 6),
      @time.Date::new(2018, 6, 13),
      @time.Date::new(2018, 8, 15),
      @time.Date::new(2018, 9, 24),
      @time.Date::new(2018, 9, 25),
      @time.Date::new(2018, 9, 26),
      @time.Date::new(2018, 10, 3),
      @time.Date::new(2018, 10, 9),
      @time.Date::new(2018, 12, 25),
      @time.Date::new(2019, 1, 1),
      @time.Date::new(2019, 2, 4),
      @time.Date::new(2019, 2, 5),
      @time.Date::new(2019, 2, 6),
      @time.Date::new(2019, 3, 1),
      @time.Date::new(2019, 5, 1),
      @time.Date::new(2019, 5, 6),
      @time.Date::new(2019, 6, 6),
      @time.Date::new(2019, 8, 15),
      @time.Date::new(2019, 9, 12),
      @time.Date::new(2019, 9, 13),
      @time.Date::new(2019, 10, 3),
      @time.Date::new(2019, 10, 9),
      @time.Date::new(2019, 12, 25),
      @time.Date::new(2020, 1, 1),
      @time.Date::new(2020, 1, 24),
      @time.Date::new(2020, 1, 27),
      @time.Date::new(2020, 4, 15),
      @time.Date::new(2020, 4, 30),
      @time.Date::new(2020, 5, 1),
      @time.Date::new(2020, 5, 5),
      @time.Date::new(2020, 8, 17),
      @time.Date::new(2020, 9, 30),
      @time.Date::new(2020, 10, 1),
      @time.Date::new(2020, 10, 2),
      @time.Date::new(2020, 10, 9),
      @time.Date::new(2020, 12, 25),
      @time.Date::new(2021, 1, 1),
      @time.Date::new(2021, 2, 11),
      @time.Date::new(2021, 2, 12),
      @time.Date::new(2021, 3, 1),
      @time.Date::new(2021, 5, 5),
      @time.Date::new(2021, 5, 19),
      @time.Date::new(2021, 8, 16),
      @time.Date::new(2021, 9, 20),
      @time.Date::new(2021, 9, 21),
      @time.Date::new(2021, 9, 22),
      @time.Date::new(2021, 10, 4),
      @time.Date::new(2021, 10, 11),
      @time.Date::new(2022, 1, 31),
      @time.Date::new(2022, 2, 1),
      @time.Date::new(2022, 2, 2),
      @time.Date::new(2022, 3, 1),
      @time.Date::new(2022, 3, 9),
      @time.Date::new(2022, 5, 5),
      @time.Date::new(2022, 6, 1),
      @time.Date::new(2022, 6, 6),
      @time.Date::new(2022, 8, 15),
      @time.Date::new(2022, 9, 9),
      @time.Date::new(2022, 9, 12),
      @time.Date::new(2022, 10, 3),
      @time.Date::new(2022, 10, 10),
      @time.Date::new(2023, 1, 23),
      @time.Date::new(2023, 1, 24),
      @time.Date::new(2023, 3, 1),
      @time.Date::new(2023, 5, 1),
      @time.Date::new(2023, 5, 5),
      @time.Date::new(2023, 5, 29),
      @time.Date::new(2023, 6, 6),
      @time.Date::new(2023, 8, 15),
      @time.Date::new(2023, 9, 28),
      @time.Date::new(2023, 9, 29),
      @time.Date::new(2023, 10, 2),
      @time.Date::new(2023, 10, 3),
      @time.Date::new(2023, 10, 9),
      @time.Date::new(2023, 12, 25),
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 2, 9),
      @time.Date::new(2024, 2, 12),
      @time.Date::new(2024, 3, 1),
      @time.Date::new(2024, 4, 10),
      @time.Date::new(2024, 5, 1),
      @time.Date::new(2024, 5, 6),
      @time.Date::new(2024, 5, 15),
      @time.Date::new(2024, 6, 6),
      @time.Date::new(2024, 8, 15),
      @time.Date::new(2024, 9, 16),
      @time.Date::new(2024, 9, 17),
      @time.Date::new(2024, 9, 18),
      @time.Date::new(2024, 10, 1),
      @time.Date::new(2024, 10, 3),
      @time.Date::new(2024, 10, 9),
      @time.Date::new(2024, 12, 25),
      @time.Date::new(2025, 1, 1),
      @time.Date::new(2025, 1, 27),
      @time.Date::new(2025, 1, 28),
      @time.Date::new(2025, 1, 29),
      @time.Date::new(2025, 1, 30),
      @time.Date::new(2025, 3, 3),
      @time.Date::new(2025, 5, 1),
      @time.Date::new(2025, 5, 5),
      @time.Date::new(2025, 5, 6),
      @time.Date::new(2025, 6, 6),
      @time.Date::new(2025, 8, 15),
      @time.Date::new(2025, 10, 3),
      @time.Date::new(2025, 10, 6),
      @time.Date::new(2025, 10, 7),
      @time.Date::new(2025, 10, 8),
      @time.Date::new(2025, 10, 9),
      @time.Date::new(2025, 12, 25),
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 2, 16),
      @time.Date::new(2026, 2, 17),
      @time.Date::new(2026, 2, 18),
      @time.Date::new(2026, 3, 2),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 5, 5),
      @time.Date::new(2026, 5, 25),
      @time.Date::new(2026, 8, 17),
      @time.Date::new(2026, 9, 24),
      @time.Date::new(2026, 9, 25),
      @time.Date::new(2026, 10, 5),
      @time.Date::new(2026, 10, 9),
      @time.Date::new(2026, 12, 25),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 2, 8),
      @time.Date::new(2027, 2, 9),
      @time.Date::new(2027, 3, 1),
      @time.Date::new(2027, 5, 5),
      @time.Date::new(2027, 5, 13),
      @time.Date::new(2027, 8, 16),
      @time.Date::new(2027, 9, 14),
      @time.Date::new(2027, 9, 15),
      @time.Date::new(2027, 9, 16),
      @time.Date::new(2027, 10, 4),
      @time.Date::new(2027, 10, 11),
      @time.Date::new(2027, 12, 27),
      @time.Date::new(2028, 1, 26),
      @time.Date::new(2028, 1, 27),
      @time.Date::new(2028, 1, 28),
      @time.Date::new(2028, 3, 1),
      @time.Date::new(2028, 5, 1),
      @time.Date::new(2028, 5, 2),
      @time.Date::new(2028, 5, 5),
      @time.Date::new(2028, 6, 6),
      @time.Date::new(2028, 8, 15),
      @time.Date::new(2028, 10, 2),
      @time.Date::new(2028, 10, 3),
      @time.Date::new(2028, 10, 4),
      @time.Date::new(2028, 10, 5),
      @time.Date::new(2028, 10, 9),
      @time.Date::new(2028, 12, 25),
      @time.Date::new(2029, 1, 1),
      @time.Date::new(2029, 2, 12),
      @time.Date::new(2029, 2, 13),
      @time.Date::new(2029, 2, 14),
      @time.Date::new(2029, 3, 1),
      @time.Date::new(2029, 5, 1),
      @time.Date::new(2029, 5, 7),
      @time.Date::new(2029, 5, 21),
      @time.Date::new(2029, 6, 6),
      @time.Date::new(2029, 8, 15),
      @time.Date::new(2029, 9, 21),
      @time.Date::new(2029, 9, 24),
      @time.Date::new(2029, 10, 3),
      @time.Date::new(2029, 10, 9),
      @time.Date::new(2029, 12, 25),
      @time.Date::new(2030, 1, 1),
      @time.Date::new(2030, 2, 4),
      @time.Date::new(2030, 2, 5),
      @time.Date::new(2030, 3, 1),
      @time.Date::new(2030, 5, 1),
      @time.Date::new(2030, 5, 6),
      @time.Date::new(2030, 5, 9),
      @time.Date::new(2030, 6, 6),
      @time.Date::new(2030, 8, 15),
      @time.Date::new(2030, 9, 11),
      @time.Date::new(2030, 9, 12),
      @time.Date::new(2030, 9, 13),
      @time.Date::new(2030, 10, 3),
      @time.Date::new(2030, 10, 9),
      @time.Date::new(2030, 12, 25),
      @time.Date::new(2031, 1, 1),
      @time.Date::new(2031, 1, 22),
      @time.Date::new(2031, 1, 23),
      @time.Date::new(2031, 1, 24),
      @time.Date::new(2031, 3, 3),
      @time.Date::new(2031, 5, 1),
      @time.Date::new(2031, 5, 5),
      @time.Date::new(2031, 5, 28),
      @time.Date::new(2031, 6, 6),
      @time.Date::new(2031, 8, 15),
      @time.Date::new(2031, 9, 30),
      @time.Date::new(2031, 10, 1),
      @time.Date::new(2031, 10, 2),
      @time.Date::new(2031, 10, 3),
      @time.Date::new(2031, 10, 9),
      @time.Date::new(2031, 12, 25),
      @time.Date::new(2032, 1, 1),
      @time.Date::new(2032, 2, 10),
      @time.Date::new(2032, 2, 11),
      @time.Date::new(2032, 2, 12),
      @time.Date::new(2032, 3, 1),
      @time.Date::new(2032, 5, 5),
      @time.Date::new(2032, 5, 17),
      @time.Date::new(2032, 8, 16),
      @time.Date::new(2032, 9, 20),
      @time.Date::new(2032, 9, 21),
      @time.Date::new(2032, 10, 4),
      @time.Date::new(2032, 10, 11),
      @time.Date::new(2032, 12, 27),
      @time.Date::new(2033, 1, 31),
      @time.Date::new(2033, 2, 1),
      @time.Date::new(2033, 2, 2),
      @time.Date::new(2033, 3, 1),
      @time.Date::new(2033, 5, 5),
      @time.Date::new(2033, 5, 6),
      @time.Date::new(2033, 6, 6),
      @time.Date::new(2033, 8, 15),
      @time.Date::new(2033, 9, 7),
      @time.Date::new(2033, 9, 8),
      @time.Date::new(2033, 9, 9),
      @time.Date::new(2033, 10, 3),
      @time.Date::new(2033, 10, 10),
      @time.Date::new(2033, 12, 26),
      @time.Date::new(2034, 2, 20),
      @time.Date::new(2034, 2, 21),
      @time.Date::new(2034, 3, 1),
      @time.Date::new(2034, 5, 1),
      @time.Date::new(2034, 5, 5),
      @time.Date::new(2034, 5, 25),
      @time.Date::new(2034, 6, 6),
      @time.Date::new(2034, 8, 15),
      @time.Date::new(2034, 9, 26),
      @time.Date::new(2034, 9, 27),
      @time.Date::new(2034, 9, 28),
      @time.Date::new(2034, 10, 3),
      @time.Date::new(2034, 10, 9),
      @time.Date::new(2034, 12, 25),
      @time.Date::new(2035, 1, 1),
      @time.Date::new(2035, 2, 7),
      @time.Date::new(2035, 2, 8),
      @time.Date::new(2035, 2, 9),
      @time.Date::new(2035, 3, 1),
      @time.Date::new(2035, 5, 1),
      @time.Date::new(2035, 5, 7),
      @time.Date::new(2035, 5, 15),
      @time.Date::new(2035, 6, 6),
      @time.Date::new(2035, 8, 15),
      @time.Date::new(2035, 9, 17),
      @time.Date::new(2035, 9, 18),
      @time.Date::new(2035, 10, 3),
      @time.Date::new(2035, 10, 9),
      @time.Date::new(2035, 12, 25),
      @time.Date::new(2036, 1, 1),
      @time.Date::new(2036, 1, 28),
      @time.Date::new(2036, 1, 29),
      @time.Date::new(2036, 1, 30),
      @time.Date::new(2036, 3, 3),
      @time.Date::new(2036, 5, 1),
      @time.Date::new(2036, 5, 5),
      @time.Date::new(2036, 5, 6),
      @time.Date::new(2036, 6, 6),
      @time.Date::new(2036, 8, 15),
      @time.Date::new(2036, 10, 3),
      @time.Date::new(2036, 10, 6),
      @time.Date::new(2036, 10, 7),
      @time.Date::new(2036, 10, 9),
      @time.Date::new(2036, 12, 25),
      @time.Date::new(2037, 1, 1),
      @time.Date::new(2037, 2, 16),
      @time.Date::new(2037, 2, 17),
      @time.Date::new(2037, 3, 2),
      @time.Date::new(2037, 5, 1),
      @time.Date::new(2037, 5, 5),
      @time.Date::new(2037, 5, 22),
      @time.Date::new(2037, 8, 17),
      @time.Date::new(2037, 9, 23),
      @time.Date::new(2037, 9, 24),
      @time.Date::new(2037, 9, 25),
      @time.Date::new(2037, 10, 5),
      @time.Date::new(2037, 10, 9),
      @time.Date::new(2037, 12, 25),
      @time.Date::new(2038, 1, 1),
      @time.Date::new(2038, 2, 3),
      @time.Date::new(2038, 2, 4),
      @time.Date::new(2038, 2, 5),
      @time.Date::new(2038, 3, 1),
      @time.Date::new(2038, 5, 5),
      @time.Date::new(2038, 5, 11),
      @time.Date::new(2038, 8, 16),
      @time.Date::new(2038, 9, 13),
      @time.Date::new(2038, 9, 14),
      @time.Date::new(2038, 9, 15),
      @time.Date::new(2038, 10, 4),
      @time.Date::new(2038, 10, 11),
      @time.Date::new(2038, 12, 27),
      @time.Date::new(2039, 1, 24),
      @time.Date::new(2039, 1, 25),
      @time.Date::new(2039, 1, 26),
      @time.Date::new(2039, 3, 1),
      @time.Date::new(2039, 5, 2),
      @time.Date::new(2039, 5, 5),
      @time.Date::new(2039, 6, 6),
      @time.Date::new(2039, 8, 15),
      @time.Date::new(2039, 10, 3),
      @time.Date::new(2039, 10, 4),
      @time.Date::new(2039, 10, 5),
      @time.Date::new(2039, 10, 10),
      @time.Date::new(2039, 12, 26),
      @time.Date::new(2040, 2, 13),
      @time.Date::new(2040, 2, 14),
      @time.Date::new(2040, 3, 1),
      @time.Date::new(2040, 5, 1),
      @time.Date::new(2040, 5, 7),
      @time.Date::new(2040, 5, 18),
      @time.Date::new(2040, 6, 6),
      @time.Date::new(2040, 8, 15),
      @time.Date::new(2040, 9, 20),
      @time.Date::new(2040, 9, 21),
      @time.Date::new(2040, 10, 3),
      @time.Date::new(2040, 10, 9),
      @time.Date::new(2040, 12, 25),
      @time.Date::new(2041, 1, 1),
      @time.Date::new(2041, 1, 31),
      @time.Date::new(2041, 2, 1),
      @time.Date::new(2041, 3, 1),
      @time.Date::new(2041, 5, 1),
      @time.Date::new(2041, 5, 6),
      @time.Date::new(2041, 5, 7),
      @time.Date::new(2041, 6, 6),
      @time.Date::new(2041, 8, 15),
      @time.Date::new(2041, 9, 9),
      @time.Date::new(2041, 9, 10),
      @time.Date::new(2041, 9, 11),
      @time.Date::new(2041, 10, 3),
      @time.Date::new(2041, 10, 9),
      @time.Date::new(2041, 12, 25),
      @time.Date::new(2042, 1, 1),
      @time.Date::new(2042, 1, 21),
      @time.Date::new(2042, 1, 22),
      @time.Date::new(2042, 1, 23),
      @time.Date::new(2042, 3, 3),
      @time.Date::new(2042, 5, 1),
      @time.Date::new(2042, 5, 5),
      @time.Date::new(2042, 5, 26),
      @time.Date::new(2042, 6, 6),
      @time.Date::new(2042, 8, 15),
      @time.Date::new(2042, 9, 29),
      @time.Date::new(2042, 9, 30),
      @time.Date::new(2042, 10, 3),
      @time.Date::new(2042, 10, 9),
      @time.Date::new(2042, 12, 25),
      @time.Date::new(2043, 1, 1),
      @time.Date::new(2043, 2, 9),
      @time.Date::new(2043, 2, 10),
      @time.Date::new(2043, 2, 11),
      @time.Date::new(2043, 3, 2),
      @time.Date::new(2043, 5, 1),
      @time.Date::new(2043, 5, 5),
      @time.Date::new(2043, 5, 18),
      @time.Date::new(2043, 8, 17),
      @time.Date::new(2043, 9, 16),
      @time.Date::new(2043, 9, 17),
      @time.Date::new(2043, 9, 18),
      @time.Date::new(2043, 10, 5),
      @time.Date::new(2043, 10, 9),
      @time.Date::new(2043, 12, 25),
      @time.Date::new(2044, 1, 1),
      @time.Date::new(2044, 1, 29),
      @time.Date::new(2044, 2, 1),
      @time.Date::new(2044, 3, 1),
      @time.Date::new(2044, 5, 5),
      @time.Date::new(2044, 5, 6),
      @time.Date::new(2044, 6, 6),
      @time.Date::new(2044, 8, 15),
      @time.Date::new(2044, 10, 3),
      @time.Date::new(2044, 10, 4),
      @time.Date::new(2044, 10, 5),
      @time.Date::new(2044, 10, 6),
      @time.Date::new(2044, 10, 10),
      @time.Date::new(2044, 12, 26),
      @time.Date::new(2045, 2, 16),
      @time.Date::new(2045, 2, 17),
      @time.Date::new(2045, 3, 1),
      @time.Date::new(2045, 5, 1),
      @time.Date::new(2045, 5, 5),
      @time.Date::new(2045, 5, 24),
      @time.Date::new(2045, 6, 6),
      @time.Date::new(2045, 8, 15),
      @time.Date::new(2045, 9, 25),
      @time.Date::new(2045, 9, 26),
      @time.Date::new(2045, 9, 27),
      @time.Date::new(2045, 10, 3),
      @time.Date::new(2045, 10, 9),
      @time.Date::new(2045, 12, 25),
      @time.Date::new(2046, 1, 1),
      @time.Date::new(2046, 2, 5),
      @time.Date::new(2046, 2, 6),
      @time.Date::new(2046, 2, 7),
      @time.Date::new(2046, 3, 1),
      @time.Date::new(2046, 5, 1),
      @time.Date::new(2046, 5, 7),
      @time.Date::new(2046, 5, 14),
      @time.Date::new(2046, 6, 6),
      @time.Date::new(2046, 8, 15),
      @time.Date::new(2046, 9, 14),
      @time.Date::new(2046, 9, 17),
      @time.Date::new(2046, 10, 3),
      @time.Date::new(2046, 10, 9),
      @time.Date::new(2046, 12, 25),
      @time.Date::new(2047, 1, 1),
      @time.Date::new(2047, 1, 25),
      @time.Date::new(2047, 1, 28),
      @time.Date::new(2047, 3, 1),
      @time.Date::new(2047, 5, 1),
      @time.Date::new(2047, 5, 2),
      @time.Date::new(2047, 5, 6),
      @time.Date::new(2047, 6, 6),
      @time.Date::new(2047, 8, 15),
      @time.Date::new(2047, 10, 3),
      @time.Date::new(2047, 10, 4),
      @time.Date::new(2047, 10, 7),
      @time.Date::new(2047, 10, 9),
      @time.Date::new(2047, 12, 25),
      @time.Date::new(2048, 1, 1),
      @time.Date::new(2048, 2, 13),
      @time.Date::new(2048, 2, 14),
      @time.Date::new(2048, 3, 2),
      @time.Date::new(2048, 5, 1),
      @time.Date::new(2048, 5, 5),
      @time.Date::new(2048, 5, 20),
      @time.Date::new(2048, 8, 17),
      @time.Date::new(2048, 9, 21),
      @time.Date::new(2048, 9, 22),
      @time.Date::new(2048, 9, 23),
      @time.Date::new(2048, 10, 5),
      @time.Date::new(2048, 10, 9),
      @time.Date::new(2048, 12, 25),
      @time.Date::new(2049, 1, 1),
      @time.Date::new(2049, 2, 1),
      @time.Date::new(2049, 2, 2),
      @time.Date::new(2049, 2, 3),
      @time.Date::new(2049, 3, 1),
      @time.Date::new(2049, 5, 5),
      @time.Date::new(2049, 5, 10),
      @time.Date::new(2049, 8, 16),
      @time.Date::new(2049, 9, 10),
      @time.Date::new(2049, 9, 13),
      @time.Date::new(2049, 10, 4),
      @time.Date::new(2049, 10, 11),
      @time.Date::new(2049, 12, 27),
      @time.Date::new(2050, 1, 24),
      @time.Date::new(2050, 1, 25),
      @time.Date::new(2050, 3, 1),
      @time.Date::new(2050, 5, 5),
      @time.Date::new(2050, 5, 30),
      @time.Date::new(2050, 6, 6),
      @time.Date::new(2050, 8, 15),
      @time.Date::new(2050, 9, 29),
      @time.Date::new(2050, 9, 30),
      @time.Date::new(2050, 10, 3),
      @time.Date::new(2050, 10, 10),
      @time.Date::new(2050, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testKoreaStockExchange" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.SouthKorea::new(market=@calendars.SouthKoreaMarket::KRX),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2004, 1, 1), @time.Date::new(2050, 12, 31)),
    [
      @time.Date::new(2004, 1, 1),
      @time.Date::new(2004, 1, 21),
      @time.Date::new(2004, 1, 22),
      @time.Date::new(2004, 1, 23),
      @time.Date::new(2004, 3, 1),
      @time.Date::new(2004, 4, 5),
      @time.Date::new(2004, 4, 15),
      @time.Date::new(2004, 5, 5),
      @time.Date::new(2004, 5, 26),
      @time.Date::new(2004, 9, 27),
      @time.Date::new(2004, 9, 28),
      @time.Date::new(2004, 9, 29),
      @time.Date::new(2004, 12, 31),
      @time.Date::new(2005, 2, 8),
      @time.Date::new(2005, 2, 9),
      @time.Date::new(2005, 2, 10),
      @time.Date::new(2005, 3, 1),
      @time.Date::new(2005, 4, 5),
      @time.Date::new(2005, 5, 5),
      @time.Date::new(2005, 6, 6),
      @time.Date::new(2005, 8, 15),
      @time.Date::new(2005, 9, 19),
      @time.Date::new(2005, 10, 3),
      @time.Date::new(2005, 12, 30),
      @time.Date::new(2006, 1, 30),
      @time.Date::new(2006, 3, 1),
      @time.Date::new(2006, 5, 1),
      @time.Date::new(2006, 5, 5),
      @time.Date::new(2006, 5, 31),
      @time.Date::new(2006, 6, 6),
      @time.Date::new(2006, 7, 17),
      @time.Date::new(2006, 8, 15),
      @time.Date::new(2006, 10, 3),
      @time.Date::new(2006, 10, 5),
      @time.Date::new(2006, 10, 6),
      @time.Date::new(2006, 12, 25),
      @time.Date::new(2006, 12, 29),
      @time.Date::new(2007, 1, 1),
      @time.Date::new(2007, 2, 19),
      @time.Date::new(2007, 3, 1),
      @time.Date::new(2007, 5, 1),
      @time.Date::new(2007, 5, 24),
      @time.Date::new(2007, 6, 6),
      @time.Date::new(2007, 7, 17),
      @time.Date::new(2007, 8, 15),
      @time.Date::new(2007, 9, 24),
      @time.Date::new(2007, 9, 25),
      @time.Date::new(2007, 9, 26),
      @time.Date::new(2007, 10, 3),
      @time.Date::new(2007, 12, 19),
      @time.Date::new(2007, 12, 25),
      @time.Date::new(2007, 12, 31),
      @time.Date::new(2008, 1, 1),
      @time.Date::new(2008, 2, 6),
      @time.Date::new(2008, 2, 7),
      @time.Date::new(2008, 2, 8),
      @time.Date::new(2008, 4, 9),
      @time.Date::new(2008, 5, 1),
      @time.Date::new(2008, 5, 5),
      @time.Date::new(2008, 5, 12),
      @time.Date::new(2008, 6, 6),
      @time.Date::new(2008, 8, 15),
      @time.Date::new(2008, 9, 15),
      @time.Date::new(2008, 10, 3),
      @time.Date::new(2008, 12, 25),
      @time.Date::new(2008, 12, 31),
      @time.Date::new(2009, 1, 1),
      @time.Date::new(2009, 1, 26),
      @time.Date::new(2009, 1, 27),
      @time.Date::new(2009, 5, 1),
      @time.Date::new(2009, 5, 5),
      @time.Date::new(2009, 10, 2),
      @time.Date::new(2009, 12, 25),
      @time.Date::new(2009, 12, 31),
      @time.Date::new(2010, 1, 1),
      @time.Date::new(2010, 2, 15),
      @time.Date::new(2010, 3, 1),
      @time.Date::new(2010, 5, 5),
      @time.Date::new(2010, 5, 21),
      @time.Date::new(2010, 6, 2),
      @time.Date::new(2010, 9, 21),
      @time.Date::new(2010, 9, 22),
      @time.Date::new(2010, 9, 23),
      @time.Date::new(2010, 12, 31),
      @time.Date::new(2011, 2, 2),
      @time.Date::new(2011, 2, 3),
      @time.Date::new(2011, 2, 4),
      @time.Date::new(2011, 3, 1),
      @time.Date::new(2011, 5, 5),
      @time.Date::new(2011, 5, 10),
      @time.Date::new(2011, 6, 6),
      @time.Date::new(2011, 8, 15),
      @time.Date::new(2011, 9, 12),
      @time.Date::new(2011, 9, 13),
      @time.Date::new(2011, 10, 3),
      @time.Date::new(2011, 12, 30),
      @time.Date::new(2012, 1, 23),
      @time.Date::new(2012, 1, 24),
      @time.Date::new(2012, 3, 1),
      @time.Date::new(2012, 4, 11),
      @time.Date::new(2012, 5, 1),
      @time.Date::new(2012, 5, 28),
      @time.Date::new(2012, 6, 6),
      @time.Date::new(2012, 8, 15),
      @time.Date::new(2012, 10, 1),
      @time.Date::new(2012, 10, 3),
      @time.Date::new(2012, 12, 19),
      @time.Date::new(2012, 12, 25),
      @time.Date::new(2012, 12, 31),
      @time.Date::new(2013, 1, 1),
      @time.Date::new(2013, 2, 11),
      @time.Date::new(2013, 3, 1),
      @time.Date::new(2013, 5, 1),
      @time.Date::new(2013, 5, 17),
      @time.Date::new(2013, 6, 6),
      @time.Date::new(2013, 8, 15),
      @time.Date::new(2013, 9, 18),
      @time.Date::new(2013, 9, 19),
      @time.Date::new(2013, 9, 20),
      @time.Date::new(2013, 10, 3),
      @time.Date::new(2013, 10, 9),
      @time.Date::new(2013, 12, 25),
      @time.Date::new(2013, 12, 31),
      @time.Date::new(2014, 1, 1),
      @time.Date::new(2014, 1, 30),
      @time.Date::new(2014, 1, 31),
      @time.Date::new(2014, 5, 1),
      @time.Date::new(2014, 5, 5),
      @time.Date::new(2014, 5, 6),
      @time.Date::new(2014, 6, 4),
      @time.Date::new(2014, 6, 6),
      @time.Date::new(2014, 8, 15),
      @time.Date::new(2014, 9, 8),
      @time.Date::new(2014, 9, 9),
      @time.Date::new(2014, 9, 10),
      @time.Date::new(2014, 10, 3),
      @time.Date::new(2014, 10, 9),
      @time.Date::new(2014, 12, 25),
      @time.Date::new(2014, 12, 31),
      @time.Date::new(2015, 1, 1),
      @time.Date::new(2015, 2, 18),
      @time.Date::new(2015, 2, 19),
      @time.Date::new(2015, 2, 20),
      @time.Date::new(2015, 5, 1),
      @time.Date::new(2015, 5, 5),
      @time.Date::new(2015, 5, 25),
      @time.Date::new(2015, 8, 14),
      @time.Date::new(2015, 9, 28),
      @time.Date::new(2015, 9, 29),
      @time.Date::new(2015, 10, 9),
      @time.Date::new(2015, 12, 25),
      @time.Date::new(2015, 12, 31),
      @time.Date::new(2016, 1, 1),
      @time.Date::new(2016, 2, 8),
      @time.Date::new(2016, 2, 9),
      @time.Date::new(2016, 2, 10),
      @time.Date::new(2016, 3, 1),
      @time.Date::new(2016, 4, 13),
      @time.Date::new(2016, 5, 5),
      @time.Date::new(2016, 5, 6),
      @time.Date::new(2016, 6, 6),
      @time.Date::new(2016, 8, 15),
      @time.Date::new(2016, 9, 14),
      @time.Date::new(2016, 9, 15),
      @time.Date::new(2016, 9, 16),
      @time.Date::new(2016, 10, 3),
      @time.Date::new(2016, 12, 30),
      @time.Date::new(2017, 1, 27),
      @time.Date::new(2017, 1, 30),
      @time.Date::new(2017, 3, 1),
      @time.Date::new(2017, 5, 1),
      @time.Date::new(2017, 5, 3),
      @time.Date::new(2017, 5, 5),
      @time.Date::new(2017, 5, 9),
      @time.Date::new(2017, 6, 6),
      @time.Date::new(2017, 8, 15),
      @time.Date::new(2017, 10, 2),
      @time.Date::new(2017, 10, 3),
      @time.Date::new(2017, 10, 4),
      @time.Date::new(2017, 10, 5),
      @time.Date::new(2017, 10, 6),
      @time.Date::new(2017, 10, 9),
      @time.Date::new(2017, 12, 25),
      @time.Date::new(2017, 12, 29),
      @time.Date::new(2018, 1, 1),
      @time.Date::new(2018, 2, 15),
      @time.Date::new(2018, 2, 16),
      @time.Date::new(2018, 3, 1),
      @time.Date::new(2018, 5, 1),
      @time.Date::new(2018, 5, 7),
      @time.Date::new(2018, 5, 22),
      @time.Date::new(2018, 6, 6),
      @time.Date::new(2018, 6, 13),
      @time.Date::new(2018, 8, 15),
      @time.Date::new(2018, 9, 24),
      @time.Date::new(2018, 9, 25),
      @time.Date::new(2018, 9, 26),
      @time.Date::new(2018, 10, 3),
      @time.Date::new(2018, 10, 9),
      @time.Date::new(2018, 12, 25),
      @time.Date::new(2018, 12, 31),
      @time.Date::new(2019, 1, 1),
      @time.Date::new(2019, 2, 4),
      @time.Date::new(2019, 2, 5),
      @time.Date::new(2019, 2, 6),
      @time.Date::new(2019, 3, 1),
      @time.Date::new(2019, 5, 1),
      @time.Date::new(2019, 5, 6),
      @time.Date::new(2019, 6, 6),
      @time.Date::new(2019, 8, 15),
      @time.Date::new(2019, 9, 12),
      @time.Date::new(2019, 9, 13),
      @time.Date::new(2019, 10, 3),
      @time.Date::new(2019, 10, 9),
      @time.Date::new(2019, 12, 25),
      @time.Date::new(2019, 12, 31),
      @time.Date::new(2020, 1, 1),
      @time.Date::new(2020, 1, 24),
      @time.Date::new(2020, 1, 27),
      @time.Date::new(2020, 4, 15),
      @time.Date::new(2020, 4, 30),
      @time.Date::new(2020, 5, 1),
      @time.Date::new(2020, 5, 5),
      @time.Date::new(2020, 8, 17),
      @time.Date::new(2020, 9, 30),
      @time.Date::new(2020, 10, 1),
      @time.Date::new(2020, 10, 2),
      @time.Date::new(2020, 10, 9),
      @time.Date::new(2020, 12, 25),
      @time.Date::new(2020, 12, 31),
      @time.Date::new(2021, 1, 1),
      @time.Date::new(2021, 2, 11),
      @time.Date::new(2021, 2, 12),
      @time.Date::new(2021, 3, 1),
      @time.Date::new(2021, 5, 5),
      @time.Date::new(2021, 5, 19),
      @time.Date::new(2021, 8, 16),
      @time.Date::new(2021, 9, 20),
      @time.Date::new(2021, 9, 21),
      @time.Date::new(2021, 9, 22),
      @time.Date::new(2021, 10, 4),
      @time.Date::new(2021, 10, 11),
      @time.Date::new(2021, 12, 31),
      @time.Date::new(2022, 1, 31),
      @time.Date::new(2022, 2, 1),
      @time.Date::new(2022, 2, 2),
      @time.Date::new(2022, 3, 1),
      @time.Date::new(2022, 3, 9),
      @time.Date::new(2022, 5, 5),
      @time.Date::new(2022, 6, 1),
      @time.Date::new(2022, 6, 6),
      @time.Date::new(2022, 8, 15),
      @time.Date::new(2022, 9, 9),
      @time.Date::new(2022, 9, 12),
      @time.Date::new(2022, 10, 3),
      @time.Date::new(2022, 10, 10),
      @time.Date::new(2022, 12, 30),
      @time.Date::new(2023, 1, 23),
      @time.Date::new(2023, 1, 24),
      @time.Date::new(2023, 3, 1),
      @time.Date::new(2023, 5, 1),
      @time.Date::new(2023, 5, 5),
      @time.Date::new(2023, 5, 29),
      @time.Date::new(2023, 6, 6),
      @time.Date::new(2023, 8, 15),
      @time.Date::new(2023, 9, 28),
      @time.Date::new(2023, 9, 29),
      @time.Date::new(2023, 10, 2),
      @time.Date::new(2023, 10, 3),
      @time.Date::new(2023, 10, 9),
      @time.Date::new(2023, 12, 25),
      @time.Date::new(2023, 12, 29),
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 2, 9),
      @time.Date::new(2024, 2, 12),
      @time.Date::new(2024, 3, 1),
      @time.Date::new(2024, 4, 10),
      @time.Date::new(2024, 5, 1),
      @time.Date::new(2024, 5, 6),
      @time.Date::new(2024, 5, 15),
      @time.Date::new(2024, 6, 6),
      @time.Date::new(2024, 8, 15),
      @time.Date::new(2024, 9, 16),
      @time.Date::new(2024, 9, 17),
      @time.Date::new(2024, 9, 18),
      @time.Date::new(2024, 10, 1),
      @time.Date::new(2024, 10, 3),
      @time.Date::new(2024, 10, 9),
      @time.Date::new(2024, 12, 25),
      @time.Date::new(2024, 12, 31),
      @time.Date::new(2025, 1, 1),
      @time.Date::new(2025, 1, 27),
      @time.Date::new(2025, 1, 28),
      @time.Date::new(2025, 1, 29),
      @time.Date::new(2025, 1, 30),
      @time.Date::new(2025, 3, 3),
      @time.Date::new(2025, 5, 1),
      @time.Date::new(2025, 5, 5),
      @time.Date::new(2025, 5, 6),
      @time.Date::new(2025, 6, 6),
      @time.Date::new(2025, 8, 15),
      @time.Date::new(2025, 10, 3),
      @time.Date::new(2025, 10, 6),
      @time.Date::new(2025, 10, 7),
      @time.Date::new(2025, 10, 8),
      @time.Date::new(2025, 10, 9),
      @time.Date::new(2025, 12, 25),
      @time.Date::new(2025, 12, 31),
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 2, 16),
      @time.Date::new(2026, 2, 17),
      @time.Date::new(2026, 2, 18),
      @time.Date::new(2026, 3, 2),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 5, 5),
      @time.Date::new(2026, 5, 25),
      @time.Date::new(2026, 8, 17),
      @time.Date::new(2026, 9, 24),
      @time.Date::new(2026, 9, 25),
      @time.Date::new(2026, 10, 5),
      @time.Date::new(2026, 10, 9),
      @time.Date::new(2026, 12, 25),
      @time.Date::new(2026, 12, 31),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 2, 8),
      @time.Date::new(2027, 2, 9),
      @time.Date::new(2027, 3, 1),
      @time.Date::new(2027, 5, 5),
      @time.Date::new(2027, 5, 13),
      @time.Date::new(2027, 8, 16),
      @time.Date::new(2027, 9, 14),
      @time.Date::new(2027, 9, 15),
      @time.Date::new(2027, 9, 16),
      @time.Date::new(2027, 10, 4),
      @time.Date::new(2027, 10, 11),
      @time.Date::new(2027, 12, 27),
      @time.Date::new(2027, 12, 31),
      @time.Date::new(2028, 1, 26),
      @time.Date::new(2028, 1, 27),
      @time.Date::new(2028, 1, 28),
      @time.Date::new(2028, 3, 1),
      @time.Date::new(2028, 5, 1),
      @time.Date::new(2028, 5, 2),
      @time.Date::new(2028, 5, 5),
      @time.Date::new(2028, 6, 6),
      @time.Date::new(2028, 8, 15),
      @time.Date::new(2028, 10, 2),
      @time.Date::new(2028, 10, 3),
      @time.Date::new(2028, 10, 4),
      @time.Date::new(2028, 10, 5),
      @time.Date::new(2028, 10, 9),
      @time.Date::new(2028, 12, 25),
      @time.Date::new(2028, 12, 29),
      @time.Date::new(2029, 1, 1),
      @time.Date::new(2029, 2, 12),
      @time.Date::new(2029, 2, 13),
      @time.Date::new(2029, 2, 14),
      @time.Date::new(2029, 3, 1),
      @time.Date::new(2029, 5, 1),
      @time.Date::new(2029, 5, 7),
      @time.Date::new(2029, 5, 21),
      @time.Date::new(2029, 6, 6),
      @time.Date::new(2029, 8, 15),
      @time.Date::new(2029, 9, 21),
      @time.Date::new(2029, 9, 24),
      @time.Date::new(2029, 10, 3),
      @time.Date::new(2029, 10, 9),
      @time.Date::new(2029, 12, 25),
      @time.Date::new(2029, 12, 31),
      @time.Date::new(2030, 1, 1),
      @time.Date::new(2030, 2, 4),
      @time.Date::new(2030, 2, 5),
      @time.Date::new(2030, 3, 1),
      @time.Date::new(2030, 5, 1),
      @time.Date::new(2030, 5, 6),
      @time.Date::new(2030, 5, 9),
      @time.Date::new(2030, 6, 6),
      @time.Date::new(2030, 8, 15),
      @time.Date::new(2030, 9, 11),
      @time.Date::new(2030, 9, 12),
      @time.Date::new(2030, 9, 13),
      @time.Date::new(2030, 10, 3),
      @time.Date::new(2030, 10, 9),
      @time.Date::new(2030, 12, 25),
      @time.Date::new(2030, 12, 31),
      @time.Date::new(2031, 1, 1),
      @time.Date::new(2031, 1, 22),
      @time.Date::new(2031, 1, 23),
      @time.Date::new(2031, 1, 24),
      @time.Date::new(2031, 3, 3),
      @time.Date::new(2031, 5, 1),
      @time.Date::new(2031, 5, 5),
      @time.Date::new(2031, 5, 28),
      @time.Date::new(2031, 6, 6),
      @time.Date::new(2031, 8, 15),
      @time.Date::new(2031, 9, 30),
      @time.Date::new(2031, 10, 1),
      @time.Date::new(2031, 10, 2),
      @time.Date::new(2031, 10, 3),
      @time.Date::new(2031, 10, 9),
      @time.Date::new(2031, 12, 25),
      @time.Date::new(2031, 12, 31),
      @time.Date::new(2032, 1, 1),
      @time.Date::new(2032, 2, 10),
      @time.Date::new(2032, 2, 11),
      @time.Date::new(2032, 2, 12),
      @time.Date::new(2032, 3, 1),
      @time.Date::new(2032, 5, 5),
      @time.Date::new(2032, 5, 17),
      @time.Date::new(2032, 8, 16),
      @time.Date::new(2032, 9, 20),
      @time.Date::new(2032, 9, 21),
      @time.Date::new(2032, 10, 4),
      @time.Date::new(2032, 10, 11),
      @time.Date::new(2032, 12, 27),
      @time.Date::new(2032, 12, 31),
      @time.Date::new(2033, 1, 31),
      @time.Date::new(2033, 2, 1),
      @time.Date::new(2033, 2, 2),
      @time.Date::new(2033, 3, 1),
      @time.Date::new(2033, 5, 5),
      @time.Date::new(2033, 5, 6),
      @time.Date::new(2033, 6, 6),
      @time.Date::new(2033, 8, 15),
      @time.Date::new(2033, 9, 7),
      @time.Date::new(2033, 9, 8),
      @time.Date::new(2033, 9, 9),
      @time.Date::new(2033, 10, 3),
      @time.Date::new(2033, 10, 10),
      @time.Date::new(2033, 12, 26),
      @time.Date::new(2033, 12, 30),
      @time.Date::new(2034, 2, 20),
      @time.Date::new(2034, 2, 21),
      @time.Date::new(2034, 3, 1),
      @time.Date::new(2034, 5, 1),
      @time.Date::new(2034, 5, 5),
      @time.Date::new(2034, 5, 25),
      @time.Date::new(2034, 6, 6),
      @time.Date::new(2034, 8, 15),
      @time.Date::new(2034, 9, 26),
      @time.Date::new(2034, 9, 27),
      @time.Date::new(2034, 9, 28),
      @time.Date::new(2034, 10, 3),
      @time.Date::new(2034, 10, 9),
      @time.Date::new(2034, 12, 25),
      @time.Date::new(2034, 12, 29),
      @time.Date::new(2035, 1, 1),
      @time.Date::new(2035, 2, 7),
      @time.Date::new(2035, 2, 8),
      @time.Date::new(2035, 2, 9),
      @time.Date::new(2035, 3, 1),
      @time.Date::new(2035, 5, 1),
      @time.Date::new(2035, 5, 7),
      @time.Date::new(2035, 5, 15),
      @time.Date::new(2035, 6, 6),
      @time.Date::new(2035, 8, 15),
      @time.Date::new(2035, 9, 17),
      @time.Date::new(2035, 9, 18),
      @time.Date::new(2035, 10, 3),
      @time.Date::new(2035, 10, 9),
      @time.Date::new(2035, 12, 25),
      @time.Date::new(2035, 12, 31),
      @time.Date::new(2036, 1, 1),
      @time.Date::new(2036, 1, 28),
      @time.Date::new(2036, 1, 29),
      @time.Date::new(2036, 1, 30),
      @time.Date::new(2036, 3, 3),
      @time.Date::new(2036, 5, 1),
      @time.Date::new(2036, 5, 5),
      @time.Date::new(2036, 5, 6),
      @time.Date::new(2036, 6, 6),
      @time.Date::new(2036, 8, 15),
      @time.Date::new(2036, 10, 3),
      @time.Date::new(2036, 10, 6),
      @time.Date::new(2036, 10, 7),
      @time.Date::new(2036, 10, 9),
      @time.Date::new(2036, 12, 25),
      @time.Date::new(2036, 12, 31),
      @time.Date::new(2037, 1, 1),
      @time.Date::new(2037, 2, 16),
      @time.Date::new(2037, 2, 17),
      @time.Date::new(2037, 3, 2),
      @time.Date::new(2037, 5, 1),
      @time.Date::new(2037, 5, 5),
      @time.Date::new(2037, 5, 22),
      @time.Date::new(2037, 8, 17),
      @time.Date::new(2037, 9, 23),
      @time.Date::new(2037, 9, 24),
      @time.Date::new(2037, 9, 25),
      @time.Date::new(2037, 10, 5),
      @time.Date::new(2037, 10, 9),
      @time.Date::new(2037, 12, 25),
      @time.Date::new(2037, 12, 31),
      @time.Date::new(2038, 1, 1),
      @time.Date::new(2038, 2, 3),
      @time.Date::new(2038, 2, 4),
      @time.Date::new(2038, 2, 5),
      @time.Date::new(2038, 3, 1),
      @time.Date::new(2038, 5, 5),
      @time.Date::new(2038, 5, 11),
      @time.Date::new(2038, 8, 16),
      @time.Date::new(2038, 9, 13),
      @time.Date::new(2038, 9, 14),
      @time.Date::new(2038, 9, 15),
      @time.Date::new(2038, 10, 4),
      @time.Date::new(2038, 10, 11),
      @time.Date::new(2038, 12, 27),
      @time.Date::new(2038, 12, 31),
      @time.Date::new(2039, 1, 24),
      @time.Date::new(2039, 1, 25),
      @time.Date::new(2039, 1, 26),
      @time.Date::new(2039, 3, 1),
      @time.Date::new(2039, 5, 2),
      @time.Date::new(2039, 5, 5),
      @time.Date::new(2039, 6, 6),
      @time.Date::new(2039, 8, 15),
      @time.Date::new(2039, 10, 3),
      @time.Date::new(2039, 10, 4),
      @time.Date::new(2039, 10, 5),
      @time.Date::new(2039, 10, 10),
      @time.Date::new(2039, 12, 26),
      @time.Date::new(2039, 12, 30),
      @time.Date::new(2040, 2, 13),
      @time.Date::new(2040, 2, 14),
      @time.Date::new(2040, 3, 1),
      @time.Date::new(2040, 5, 1),
      @time.Date::new(2040, 5, 7),
      @time.Date::new(2040, 5, 18),
      @time.Date::new(2040, 6, 6),
      @time.Date::new(2040, 8, 15),
      @time.Date::new(2040, 9, 20),
      @time.Date::new(2040, 9, 21),
      @time.Date::new(2040, 10, 3),
      @time.Date::new(2040, 10, 9),
      @time.Date::new(2040, 12, 25),
      @time.Date::new(2040, 12, 31),
      @time.Date::new(2041, 1, 1),
      @time.Date::new(2041, 1, 31),
      @time.Date::new(2041, 2, 1),
      @time.Date::new(2041, 3, 1),
      @time.Date::new(2041, 5, 1),
      @time.Date::new(2041, 5, 6),
      @time.Date::new(2041, 5, 7),
      @time.Date::new(2041, 6, 6),
      @time.Date::new(2041, 8, 15),
      @time.Date::new(2041, 9, 9),
      @time.Date::new(2041, 9, 10),
      @time.Date::new(2041, 9, 11),
      @time.Date::new(2041, 10, 3),
      @time.Date::new(2041, 10, 9),
      @time.Date::new(2041, 12, 25),
      @time.Date::new(2041, 12, 31),
      @time.Date::new(2042, 1, 1),
      @time.Date::new(2042, 1, 21),
      @time.Date::new(2042, 1, 22),
      @time.Date::new(2042, 1, 23),
      @time.Date::new(2042, 3, 3),
      @time.Date::new(2042, 5, 1),
      @time.Date::new(2042, 5, 5),
      @time.Date::new(2042, 5, 26),
      @time.Date::new(2042, 6, 6),
      @time.Date::new(2042, 8, 15),
      @time.Date::new(2042, 9, 29),
      @time.Date::new(2042, 9, 30),
      @time.Date::new(2042, 10, 3),
      @time.Date::new(2042, 10, 9),
      @time.Date::new(2042, 12, 25),
      @time.Date::new(2042, 12, 31),
      @time.Date::new(2043, 1, 1),
      @time.Date::new(2043, 2, 9),
      @time.Date::new(2043, 2, 10),
      @time.Date::new(2043, 2, 11),
      @time.Date::new(2043, 3, 2),
      @time.Date::new(2043, 5, 1),
      @time.Date::new(2043, 5, 5),
      @time.Date::new(2043, 5, 18),
      @time.Date::new(2043, 8, 17),
      @time.Date::new(2043, 9, 16),
      @time.Date::new(2043, 9, 17),
      @time.Date::new(2043, 9, 18),
      @time.Date::new(2043, 10, 5),
      @time.Date::new(2043, 10, 9),
      @time.Date::new(2043, 12, 25),
      @time.Date::new(2043, 12, 31),
      @time.Date::new(2044, 1, 1),
      @time.Date::new(2044, 1, 29),
      @time.Date::new(2044, 2, 1),
      @time.Date::new(2044, 3, 1),
      @time.Date::new(2044, 5, 5),
      @time.Date::new(2044, 5, 6),
      @time.Date::new(2044, 6, 6),
      @time.Date::new(2044, 8, 15),
      @time.Date::new(2044, 10, 3),
      @time.Date::new(2044, 10, 4),
      @time.Date::new(2044, 10, 5),
      @time.Date::new(2044, 10, 6),
      @time.Date::new(2044, 10, 10),
      @time.Date::new(2044, 12, 26),
      @time.Date::new(2044, 12, 30),
      @time.Date::new(2045, 2, 16),
      @time.Date::new(2045, 2, 17),
      @time.Date::new(2045, 3, 1),
      @time.Date::new(2045, 5, 1),
      @time.Date::new(2045, 5, 5),
      @time.Date::new(2045, 5, 24),
      @time.Date::new(2045, 6, 6),
      @time.Date::new(2045, 8, 15),
      @time.Date::new(2045, 9, 25),
      @time.Date::new(2045, 9, 26),
      @time.Date::new(2045, 9, 27),
      @time.Date::new(2045, 10, 3),
      @time.Date::new(2045, 10, 9),
      @time.Date::new(2045, 12, 25),
      @time.Date::new(2045, 12, 29),
      @time.Date::new(2046, 1, 1),
      @time.Date::new(2046, 2, 5),
      @time.Date::new(2046, 2, 6),
      @time.Date::new(2046, 2, 7),
      @time.Date::new(2046, 3, 1),
      @time.Date::new(2046, 5, 1),
      @time.Date::new(2046, 5, 7),
      @time.Date::new(2046, 5, 14),
      @time.Date::new(2046, 6, 6),
      @time.Date::new(2046, 8, 15),
      @time.Date::new(2046, 9, 14),
      @time.Date::new(2046, 9, 17),
      @time.Date::new(2046, 10, 3),
      @time.Date::new(2046, 10, 9),
      @time.Date::new(2046, 12, 25),
      @time.Date::new(2046, 12, 31),
      @time.Date::new(2047, 1, 1),
      @time.Date::new(2047, 1, 25),
      @time.Date::new(2047, 1, 28),
      @time.Date::new(2047, 3, 1),
      @time.Date::new(2047, 5, 1),
      @time.Date::new(2047, 5, 2),
      @time.Date::new(2047, 5, 6),
      @time.Date::new(2047, 6, 6),
      @time.Date::new(2047, 8, 15),
      @time.Date::new(2047, 10, 3),
      @time.Date::new(2047, 10, 4),
      @time.Date::new(2047, 10, 7),
      @time.Date::new(2047, 10, 9),
      @time.Date::new(2047, 12, 25),
      @time.Date::new(2047, 12, 31),
      @time.Date::new(2048, 1, 1),
      @time.Date::new(2048, 2, 13),
      @time.Date::new(2048, 2, 14),
      @time.Date::new(2048, 3, 2),
      @time.Date::new(2048, 5, 1),
      @time.Date::new(2048, 5, 5),
      @time.Date::new(2048, 5, 20),
      @time.Date::new(2048, 8, 17),
      @time.Date::new(2048, 9, 21),
      @time.Date::new(2048, 9, 22),
      @time.Date::new(2048, 9, 23),
      @time.Date::new(2048, 10, 5),
      @time.Date::new(2048, 10, 9),
      @time.Date::new(2048, 12, 25),
      @time.Date::new(2048, 12, 31),
      @time.Date::new(2049, 1, 1),
      @time.Date::new(2049, 2, 1),
      @time.Date::new(2049, 2, 2),
      @time.Date::new(2049, 2, 3),
      @time.Date::new(2049, 3, 1),
      @time.Date::new(2049, 5, 5),
      @time.Date::new(2049, 5, 10),
      @time.Date::new(2049, 8, 16),
      @time.Date::new(2049, 9, 10),
      @time.Date::new(2049, 9, 13),
      @time.Date::new(2049, 10, 4),
      @time.Date::new(2049, 10, 11),
      @time.Date::new(2049, 12, 27),
      @time.Date::new(2049, 12, 31),
      @time.Date::new(2050, 1, 24),
      @time.Date::new(2050, 1, 25),
      @time.Date::new(2050, 3, 1),
      @time.Date::new(2050, 5, 5),
      @time.Date::new(2050, 5, 30),
      @time.Date::new(2050, 6, 6),
      @time.Date::new(2050, 8, 15),
      @time.Date::new(2050, 9, 29),
      @time.Date::new(2050, 9, 30),
      @time.Date::new(2050, 10, 3),
      @time.Date::new(2050, 10, 10),
      @time.Date::new(2050, 12, 26),
      @time.Date::new(2050, 12, 30),
    ],
  )
}

///|
test "calendars.cpp::testChinaSSE" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.China::new(market=@calendars.ChinaMarket::SSE),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2014, 1, 1), @time.Date::new(2026, 12, 31)),
    [
      @time.Date::new(2014, 1, 1),
      @time.Date::new(2014, 1, 31),
      @time.Date::new(2014, 2, 3),
      @time.Date::new(2014, 2, 4),
      @time.Date::new(2014, 2, 5),
      @time.Date::new(2014, 2, 6),
      @time.Date::new(2014, 4, 7),
      @time.Date::new(2014, 5, 1),
      @time.Date::new(2014, 5, 2),
      @time.Date::new(2014, 6, 2),
      @time.Date::new(2014, 9, 8),
      @time.Date::new(2014, 10, 1),
      @time.Date::new(2014, 10, 2),
      @time.Date::new(2014, 10, 3),
      @time.Date::new(2014, 10, 6),
      @time.Date::new(2014, 10, 7),
      @time.Date::new(2015, 1, 1),
      @time.Date::new(2015, 1, 2),
      @time.Date::new(2015, 2, 18),
      @time.Date::new(2015, 2, 19),
      @time.Date::new(2015, 2, 20),
      @time.Date::new(2015, 2, 23),
      @time.Date::new(2015, 2, 24),
      @time.Date::new(2015, 4, 6),
      @time.Date::new(2015, 5, 1),
      @time.Date::new(2015, 6, 22),
      @time.Date::new(2015, 9, 3),
      @time.Date::new(2015, 9, 4),
      @time.Date::new(2015, 10, 1),
      @time.Date::new(2015, 10, 2),
      @time.Date::new(2015, 10, 5),
      @time.Date::new(2015, 10, 6),
      @time.Date::new(2015, 10, 7),
      @time.Date::new(2016, 1, 1),
      @time.Date::new(2016, 2, 8),
      @time.Date::new(2016, 2, 9),
      @time.Date::new(2016, 2, 10),
      @time.Date::new(2016, 2, 11),
      @time.Date::new(2016, 2, 12),
      @time.Date::new(2016, 4, 4),
      @time.Date::new(2016, 5, 2),
      @time.Date::new(2016, 6, 9),
      @time.Date::new(2016, 6, 10),
      @time.Date::new(2016, 9, 15),
      @time.Date::new(2016, 9, 16),
      @time.Date::new(2016, 10, 3),
      @time.Date::new(2016, 10, 4),
      @time.Date::new(2016, 10, 5),
      @time.Date::new(2016, 10, 6),
      @time.Date::new(2016, 10, 7),
      @time.Date::new(2017, 1, 2),
      @time.Date::new(2017, 1, 27),
      @time.Date::new(2017, 1, 30),
      @time.Date::new(2017, 1, 31),
      @time.Date::new(2017, 2, 1),
      @time.Date::new(2017, 2, 2),
      @time.Date::new(2017, 4, 3),
      @time.Date::new(2017, 4, 4),
      @time.Date::new(2017, 5, 1),
      @time.Date::new(2017, 5, 29),
      @time.Date::new(2017, 5, 30),
      @time.Date::new(2017, 10, 2),
      @time.Date::new(2017, 10, 3),
      @time.Date::new(2017, 10, 4),
      @time.Date::new(2017, 10, 5),
      @time.Date::new(2017, 10, 6),
      @time.Date::new(2018, 1, 1),
      @time.Date::new(2018, 2, 15),
      @time.Date::new(2018, 2, 16),
      @time.Date::new(2018, 2, 19),
      @time.Date::new(2018, 2, 20),
      @time.Date::new(2018, 2, 21),
      @time.Date::new(2018, 4, 5),
      @time.Date::new(2018, 4, 6),
      @time.Date::new(2018, 4, 30),
      @time.Date::new(2018, 5, 1),
      @time.Date::new(2018, 6, 18),
      @time.Date::new(2018, 9, 24),
      @time.Date::new(2018, 10, 1),
      @time.Date::new(2018, 10, 2),
      @time.Date::new(2018, 10, 3),
      @time.Date::new(2018, 10, 4),
      @time.Date::new(2018, 10, 5),
      @time.Date::new(2018, 12, 31),
      @time.Date::new(2019, 1, 1),
      @time.Date::new(2019, 2, 4),
      @time.Date::new(2019, 2, 5),
      @time.Date::new(2019, 2, 6),
      @time.Date::new(2019, 2, 7),
      @time.Date::new(2019, 2, 8),
      @time.Date::new(2019, 4, 5),
      @time.Date::new(2019, 5, 1),
      @time.Date::new(2019, 5, 2),
      @time.Date::new(2019, 5, 3),
      @time.Date::new(2019, 6, 7),
      @time.Date::new(2019, 9, 13),
      @time.Date::new(2019, 10, 1),
      @time.Date::new(2019, 10, 2),
      @time.Date::new(2019, 10, 3),
      @time.Date::new(2019, 10, 4),
      @time.Date::new(2019, 10, 7),
      @time.Date::new(2020, 1, 1),
      @time.Date::new(2020, 1, 24),
      @time.Date::new(2020, 1, 27),
      @time.Date::new(2020, 1, 28),
      @time.Date::new(2020, 1, 29),
      @time.Date::new(2020, 1, 30),
      @time.Date::new(2020, 1, 31),
      @time.Date::new(2020, 4, 6),
      @time.Date::new(2020, 5, 1),
      @time.Date::new(2020, 5, 4),
      @time.Date::new(2020, 5, 5),
      @time.Date::new(2020, 6, 25),
      @time.Date::new(2020, 6, 26),
      @time.Date::new(2020, 10, 1),
      @time.Date::new(2020, 10, 2),
      @time.Date::new(2020, 10, 5),
      @time.Date::new(2020, 10, 6),
      @time.Date::new(2020, 10, 7),
      @time.Date::new(2020, 10, 8),
      @time.Date::new(2021, 1, 1),
      @time.Date::new(2021, 2, 11),
      @time.Date::new(2021, 2, 12),
      @time.Date::new(2021, 2, 15),
      @time.Date::new(2021, 2, 16),
      @time.Date::new(2021, 2, 17),
      @time.Date::new(2021, 4, 5),
      @time.Date::new(2021, 5, 3),
      @time.Date::new(2021, 5, 4),
      @time.Date::new(2021, 5, 5),
      @time.Date::new(2021, 6, 14),
      @time.Date::new(2021, 9, 20),
      @time.Date::new(2021, 9, 21),
      @time.Date::new(2021, 10, 1),
      @time.Date::new(2021, 10, 4),
      @time.Date::new(2021, 10, 5),
      @time.Date::new(2021, 10, 6),
      @time.Date::new(2021, 10, 7),
      @time.Date::new(2022, 1, 3),
      @time.Date::new(2022, 1, 31),
      @time.Date::new(2022, 2, 1),
      @time.Date::new(2022, 2, 2),
      @time.Date::new(2022, 2, 3),
      @time.Date::new(2022, 2, 4),
      @time.Date::new(2022, 4, 4),
      @time.Date::new(2022, 4, 5),
      @time.Date::new(2022, 5, 2),
      @time.Date::new(2022, 5, 3),
      @time.Date::new(2022, 5, 4),
      @time.Date::new(2022, 6, 3),
      @time.Date::new(2022, 9, 12),
      @time.Date::new(2022, 10, 3),
      @time.Date::new(2022, 10, 4),
      @time.Date::new(2022, 10, 5),
      @time.Date::new(2022, 10, 6),
      @time.Date::new(2022, 10, 7),
      @time.Date::new(2023, 1, 2),
      @time.Date::new(2023, 1, 23),
      @time.Date::new(2023, 1, 24),
      @time.Date::new(2023, 1, 25),
      @time.Date::new(2023, 1, 26),
      @time.Date::new(2023, 1, 27),
      @time.Date::new(2023, 4, 5),
      @time.Date::new(2023, 5, 1),
      @time.Date::new(2023, 5, 2),
      @time.Date::new(2023, 5, 3),
      @time.Date::new(2023, 6, 22),
      @time.Date::new(2023, 6, 23),
      @time.Date::new(2023, 9, 29),
      @time.Date::new(2023, 10, 2),
      @time.Date::new(2023, 10, 3),
      @time.Date::new(2023, 10, 4),
      @time.Date::new(2023, 10, 5),
      @time.Date::new(2023, 10, 6),
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 2, 9),
      @time.Date::new(2024, 2, 12),
      @time.Date::new(2024, 2, 13),
      @time.Date::new(2024, 2, 14),
      @time.Date::new(2024, 2, 15),
      @time.Date::new(2024, 2, 16),
      @time.Date::new(2024, 4, 4),
      @time.Date::new(2024, 4, 5),
      @time.Date::new(2024, 5, 1),
      @time.Date::new(2024, 5, 2),
      @time.Date::new(2024, 5, 3),
      @time.Date::new(2024, 6, 10),
      @time.Date::new(2024, 9, 16),
      @time.Date::new(2024, 9, 17),
      @time.Date::new(2024, 10, 1),
      @time.Date::new(2024, 10, 2),
      @time.Date::new(2024, 10, 3),
      @time.Date::new(2024, 10, 4),
      @time.Date::new(2024, 10, 7),
      @time.Date::new(2025, 1, 1),
      @time.Date::new(2025, 1, 28),
      @time.Date::new(2025, 1, 29),
      @time.Date::new(2025, 1, 30),
      @time.Date::new(2025, 1, 31),
      @time.Date::new(2025, 2, 3),
      @time.Date::new(2025, 2, 4),
      @time.Date::new(2025, 4, 4),
      @time.Date::new(2025, 5, 1),
      @time.Date::new(2025, 5, 2),
      @time.Date::new(2025, 5, 5),
      @time.Date::new(2025, 6, 2),
      @time.Date::new(2025, 10, 1),
      @time.Date::new(2025, 10, 2),
      @time.Date::new(2025, 10, 3),
      @time.Date::new(2025, 10, 6),
      @time.Date::new(2025, 10, 7),
      @time.Date::new(2025, 10, 8),
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 1, 2),
      @time.Date::new(2026, 2, 16),
      @time.Date::new(2026, 2, 17),
      @time.Date::new(2026, 2, 18),
      @time.Date::new(2026, 2, 19),
      @time.Date::new(2026, 2, 20),
      @time.Date::new(2026, 2, 23),
      @time.Date::new(2026, 4, 6),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 5, 4),
      @time.Date::new(2026, 5, 5),
      @time.Date::new(2026, 6, 19),
      @time.Date::new(2026, 9, 25),
      @time.Date::new(2026, 10, 1),
      @time.Date::new(2026, 10, 2),
      @time.Date::new(2026, 10, 5),
      @time.Date::new(2026, 10, 6),
      @time.Date::new(2026, 10, 7),
    ],
  )
}

///|
test "calendars.cpp::testSHIRCalendar" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.Israel::new(market=@calendars.IsraelMarket::SHIR),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2022, 5, 5), @time.Date::new(2025, 12, 31)),
    [
      @time.Date::new(2022, 5, 5),
      @time.Date::new(2022, 6, 3),
      @time.Date::new(2022, 9, 26),
      @time.Date::new(2022, 9, 27),
      @time.Date::new(2022, 10, 4),
      @time.Date::new(2022, 10, 5),
      @time.Date::new(2022, 10, 10),
      @time.Date::new(2022, 10, 17),
      @time.Date::new(2022, 11, 1),
      @time.Date::new(2022, 12, 26),
      @time.Date::new(2023, 1, 2),
      @time.Date::new(2023, 3, 7),
      @time.Date::new(2023, 3, 8),
      @time.Date::new(2023, 4, 5),
      @time.Date::new(2023, 4, 6),
      @time.Date::new(2023, 4, 7),
      @time.Date::new(2023, 4, 10),
      @time.Date::new(2023, 4, 12),
      @time.Date::new(2023, 4, 26),
      @time.Date::new(2023, 5, 26),
      @time.Date::new(2023, 5, 29),
      @time.Date::new(2023, 7, 27),
      @time.Date::new(2023, 9, 15),
      @time.Date::new(2023, 9, 25),
      @time.Date::new(2023, 12, 25),
      @time.Date::new(2023, 12, 26),
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 2, 27),
      @time.Date::new(2024, 3, 25),
      @time.Date::new(2024, 3, 29),
      @time.Date::new(2024, 4, 22),
      @time.Date::new(2024, 4, 23),
      @time.Date::new(2024, 4, 29),
      @time.Date::new(2024, 5, 14),
      @time.Date::new(2024, 5, 27),
      @time.Date::new(2024, 6, 12),
      @time.Date::new(2024, 8, 13),
      @time.Date::new(2024, 10, 2),
      @time.Date::new(2024, 10, 3),
      @time.Date::new(2024, 10, 4),
      @time.Date::new(2024, 10, 11),
      @time.Date::new(2024, 10, 17),
      @time.Date::new(2024, 10, 24),
      @time.Date::new(2024, 12, 25),
      @time.Date::new(2024, 12, 26),
      @time.Date::new(2025, 1, 1),
      @time.Date::new(2025, 3, 14),
      @time.Date::new(2025, 4, 18),
      @time.Date::new(2025, 5, 1),
      @time.Date::new(2025, 5, 26),
      @time.Date::new(2025, 6, 2),
      @time.Date::new(2025, 9, 22),
      @time.Date::new(2025, 9, 23),
      @time.Date::new(2025, 9, 24),
      @time.Date::new(2025, 10, 1),
      @time.Date::new(2025, 10, 2),
      @time.Date::new(2025, 10, 7),
      @time.Date::new(2025, 10, 14),
      @time.Date::new(2025, 12, 25),
      @time.Date::new(2025, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testTelborCalendar" {
  let c = @time.Calendar::new(
    implementation=Some(
      @calendars.Israel::new(market=@calendars.IsraelMarket::Telbor),
    ),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2022, 5, 5), @time.Date::new(2025, 12, 31)),
    [
      @time.Date::new(2022, 5, 5),
      @time.Date::new(2022, 5, 30),
      @time.Date::new(2022, 9, 26),
      @time.Date::new(2022, 9, 27),
      @time.Date::new(2022, 10, 5),
      @time.Date::new(2022, 10, 10),
      @time.Date::new(2022, 10, 17),
      @time.Date::new(2022, 12, 26),
      @time.Date::new(2023, 3, 7),
      @time.Date::new(2023, 3, 8),
      @time.Date::new(2023, 4, 5),
      @time.Date::new(2023, 4, 6),
      @time.Date::new(2023, 4, 12),
      @time.Date::new(2023, 4, 26),
      @time.Date::new(2023, 5, 26),
      @time.Date::new(2023, 5, 29),
      @time.Date::new(2023, 7, 27),
      @time.Date::new(2023, 9, 25),
      @time.Date::new(2023, 12, 25),
      @time.Date::new(2023, 12, 26),
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 3, 25),
      @time.Date::new(2024, 4, 22),
      @time.Date::new(2024, 4, 23),
      @time.Date::new(2024, 4, 29),
      @time.Date::new(2024, 5, 14),
      @time.Date::new(2024, 5, 27),
      @time.Date::new(2024, 6, 12),
      @time.Date::new(2024, 8, 13),
      @time.Date::new(2024, 10, 3),
      @time.Date::new(2024, 10, 4),
      @time.Date::new(2024, 10, 17),
      @time.Date::new(2024, 10, 24),
      @time.Date::new(2024, 12, 25),
      @time.Date::new(2024, 12, 26),
      @time.Date::new(2025, 1, 1),
      @time.Date::new(2025, 3, 14),
      @time.Date::new(2025, 5, 1),
      @time.Date::new(2025, 5, 26),
      @time.Date::new(2025, 6, 2),
      @time.Date::new(2025, 9, 23),
      @time.Date::new(2025, 9, 24),
      @time.Date::new(2025, 10, 2),
      @time.Date::new(2025, 10, 7),
      @time.Date::new(2025, 10, 14),
      @time.Date::new(2025, 12, 25),
      @time.Date::new(2025, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testMalta" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Malta::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2026, 1, 1), @time.Date::new(2027, 12, 31)),
    [
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 2, 10),
      @time.Date::new(2026, 3, 19),
      @time.Date::new(2026, 3, 31),
      @time.Date::new(2026, 4, 6),
      @time.Date::new(2026, 6, 29),
      @time.Date::new(2026, 9, 8),
      @time.Date::new(2026, 9, 21),
      @time.Date::new(2026, 12, 8),
      @time.Date::new(2026, 12, 13),
      @time.Date::new(2026, 12, 24),
      @time.Date::new(2026, 12, 31),
      @time.Date::new(2027, 2, 10),
      @time.Date::new(2027, 3, 29),
      @time.Date::new(2027, 3, 31),
      @time.Date::new(2027, 6, 29),
      @time.Date::new(2027, 8, 15),
      @time.Date::new(2027, 9, 8),
      @time.Date::new(2027, 9, 21),
      @time.Date::new(2027, 12, 8),
      @time.Date::new(2027, 12, 13),
      @time.Date::new(2027, 12, 26),
    ],
  )
}

///|
test "calendars.cpp::testMontenegro" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Montenegro::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2026, 1, 1), @time.Date::new(2027, 12, 31)),
    [
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 1, 2),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 5, 21),
      @time.Date::new(2026, 5, 22),
      @time.Date::new(2026, 7, 13),
      @time.Date::new(2026, 7, 14),
      @time.Date::new(2026, 11, 13),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 5, 21),
      @time.Date::new(2027, 7, 13),
      @time.Date::new(2027, 7, 14),
    ],
  )
}

///|
test "calendars.cpp::testNorthMacedonia" {
  let c = @time.Calendar::new(
    implementation=Some(@calendars.NorthMacedonia::new()),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2026, 1, 1), @time.Date::new(2027, 12, 31)),
    [
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 1, 7),
      @time.Date::new(2026, 3, 20),
      @time.Date::new(2026, 4, 13),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 5, 27),
      @time.Date::new(2026, 9, 8),
      @time.Date::new(2026, 10, 23),
      @time.Date::new(2026, 12, 8),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 1, 7),
      @time.Date::new(2027, 3, 10),
      @time.Date::new(2027, 5, 3),
      @time.Date::new(2027, 5, 17),
      @time.Date::new(2027, 5, 24),
      @time.Date::new(2027, 8, 2),
      @time.Date::new(2027, 9, 8),
      @time.Date::new(2027, 10, 11),
      @time.Date::new(2027, 12, 8),
    ],
  )
}

///|
test "calendars.cpp::testSerbia" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Serbia::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2026, 1, 1), @time.Date::new(2027, 12, 31)),
    [
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 1, 2),
      @time.Date::new(2026, 1, 7),
      @time.Date::new(2026, 2, 16),
      @time.Date::new(2026, 4, 3),
      @time.Date::new(2026, 4, 6),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 11, 11),
      @time.Date::new(2026, 12, 31),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 1, 7),
      @time.Date::new(2027, 2, 15),
      @time.Date::new(2027, 2, 16),
      @time.Date::new(2027, 3, 26),
      @time.Date::new(2027, 3, 29),
      @time.Date::new(2027, 11, 11),
      @time.Date::new(2027, 12, 31),
    ],
  )
}

///|
test "calendars.cpp::testSlovenia" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Slovenia::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2026, 1, 1), @time.Date::new(2027, 12, 31)),
    [
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 1, 2),
      @time.Date::new(2026, 4, 3),
      @time.Date::new(2026, 4, 6),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 6, 25),
      @time.Date::new(2026, 12, 24),
      @time.Date::new(2026, 12, 25),
      @time.Date::new(2026, 12, 31),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 3, 26),
      @time.Date::new(2027, 3, 29),
      @time.Date::new(2027, 6, 25),
      @time.Date::new(2027, 12, 24),
      @time.Date::new(2027, 12, 31),
    ],
  )
}

///|
test "calendars.cpp::testCroatia" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Croatia::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2026, 1, 1), @time.Date::new(2027, 12, 31)),
    [
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 1, 6),
      @time.Date::new(2026, 4, 3),
      @time.Date::new(2026, 4, 6),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 6, 4),
      @time.Date::new(2026, 6, 22),
      @time.Date::new(2026, 8, 5),
      @time.Date::new(2026, 11, 18),
      @time.Date::new(2026, 12, 24),
      @time.Date::new(2026, 12, 25),
      @time.Date::new(2026, 12, 31),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 1, 6),
      @time.Date::new(2027, 3, 26),
      @time.Date::new(2027, 3, 29),
      @time.Date::new(2027, 5, 27),
      @time.Date::new(2027, 6, 22),
      @time.Date::new(2027, 8, 5),
      @time.Date::new(2027, 11, 18),
      @time.Date::new(2027, 12, 24),
      @time.Date::new(2027, 12, 31),
    ],
  )
}

///|
test "calendars.cpp::testMalaysia" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Malaysia::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2024, 1, 1), @time.Date::new(2025, 12, 31)),
    [
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 1, 25),
      @time.Date::new(2024, 2, 1),
      @time.Date::new(2024, 2, 12),
      @time.Date::new(2024, 3, 28),
      @time.Date::new(2024, 4, 10),
      @time.Date::new(2024, 4, 11),
      @time.Date::new(2024, 5, 1),
      @time.Date::new(2024, 5, 22),
      @time.Date::new(2024, 6, 3),
      @time.Date::new(2024, 6, 17),
      @time.Date::new(2024, 7, 8),
      @time.Date::new(2024, 9, 16),
      @time.Date::new(2024, 10, 31),
      @time.Date::new(2024, 12, 25),
      @time.Date::new(2025, 1, 1),
      @time.Date::new(2025, 1, 29),
      @time.Date::new(2025, 1, 30),
      @time.Date::new(2025, 2, 11),
      @time.Date::new(2025, 3, 18),
      @time.Date::new(2025, 3, 31),
      @time.Date::new(2025, 4, 1),
      @time.Date::new(2025, 5, 1),
      @time.Date::new(2025, 5, 12),
      @time.Date::new(2025, 6, 2),
      @time.Date::new(2025, 6, 27),
      @time.Date::new(2025, 9, 1),
      @time.Date::new(2025, 9, 5),
      @time.Date::new(2025, 9, 15),
      @time.Date::new(2025, 9, 16),
      @time.Date::new(2025, 10, 20),
      @time.Date::new(2025, 12, 25),
    ],
  )
}

///|
test "calendars.cpp::testPhilippines" {
  let c = @time.Calendar::new(
    implementation=Some(@calendars.Philippines::new()),
  )
  assert_eq(
    c.holiday_list(@time.Date::new(2024, 1, 1), @time.Date::new(2026, 12, 31)),
    [
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 2, 9),
      @time.Date::new(2024, 3, 28),
      @time.Date::new(2024, 3, 29),
      @time.Date::new(2024, 4, 9),
      @time.Date::new(2024, 4, 10),
      @time.Date::new(2024, 5, 1),
      @time.Date::new(2024, 6, 12),
      @time.Date::new(2024, 6, 17),
      @time.Date::new(2024, 7, 24),
      @time.Date::new(2024, 8, 23),
      @time.Date::new(2024, 8, 26),
      @time.Date::new(2024, 11, 1),
      @time.Date::new(2024, 12, 24),
      @time.Date::new(2024, 12, 25),
      @time.Date::new(2024, 12, 30),
      @time.Date::new(2024, 12, 31),
      @time.Date::new(2025, 1, 1),
      @time.Date::new(2025, 1, 29),
      @time.Date::new(2025, 4, 1),
      @time.Date::new(2025, 4, 9),
      @time.Date::new(2025, 4, 17),
      @time.Date::new(2025, 4, 18),
      @time.Date::new(2025, 5, 1),
      @time.Date::new(2025, 5, 12),
      @time.Date::new(2025, 6, 6),
      @time.Date::new(2025, 6, 12),
      @time.Date::new(2025, 8, 21),
      @time.Date::new(2025, 8, 25),
      @time.Date::new(2025, 10, 31),
      @time.Date::new(2025, 12, 8),
      @time.Date::new(2025, 12, 24),
      @time.Date::new(2025, 12, 25),
      @time.Date::new(2025, 12, 30),
      @time.Date::new(2025, 12, 31),
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 2, 17),
      @time.Date::new(2026, 3, 20),
      @time.Date::new(2026, 4, 2),
      @time.Date::new(2026, 4, 3),
      @time.Date::new(2026, 4, 9),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 5, 27),
      @time.Date::new(2026, 6, 12),
      @time.Date::new(2026, 8, 21),
      @time.Date::new(2026, 8, 31),
      @time.Date::new(2026, 11, 2),
      @time.Date::new(2026, 11, 30),
      @time.Date::new(2026, 12, 8),
      @time.Date::new(2026, 12, 24),
      @time.Date::new(2026, 12, 25),
      @time.Date::new(2026, 12, 30),
      @time.Date::new(2026, 12, 31),
    ],
  )
}

///|
test "calendars.cpp::testUzbekistan" {
  let c = @time.Calendar::new(implementation=Some(@calendars.Uzbekistan::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2026, 1, 1), @time.Date::new(2027, 12, 31)),
    [
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2026, 3, 20),
      @time.Date::new(2026, 5, 27),
      @time.Date::new(2026, 9, 1),
      @time.Date::new(2026, 10, 1),
      @time.Date::new(2026, 12, 8),
      @time.Date::new(2027, 1, 1),
      @time.Date::new(2027, 3, 8),
      @time.Date::new(2027, 3, 10),
      @time.Date::new(2027, 5, 17),
      @time.Date::new(2027, 9, 1),
      @time.Date::new(2027, 10, 1),
      @time.Date::new(2027, 12, 8),
    ],
  )
}

///|
test "calendars.cpp::testIndia" {
  let c = @time.Calendar::new(implementation=Some(@calendars.India::new()))
  assert_eq(
    c.holiday_list(@time.Date::new(2026, 1, 1), @time.Date::new(2026, 12, 31)),
    [
      @time.Date::new(2026, 1, 15),
      @time.Date::new(2026, 1, 26),
      @time.Date::new(2026, 2, 19),
      @time.Date::new(2026, 3, 3),
      @time.Date::new(2026, 3, 19),
      @time.Date::new(2026, 3, 26),
      @time.Date::new(2026, 3, 31),
      @time.Date::new(2026, 4, 1),
      @time.Date::new(2026, 4, 3),
      @time.Date::new(2026, 4, 14),
      @time.Date::new(2026, 5, 1),
      @time.Date::new(2026, 5, 28),
      @time.Date::new(2026, 6, 26),
      @time.Date::new(2026, 8, 26),
      @time.Date::new(2026, 9, 14),
      @time.Date::new(2026, 10, 2),
      @time.Date::new(2026, 10, 20),
      @time.Date::new(2026, 11, 10),
      @time.Date::new(2026, 11, 24),
      @time.Date::new(2026, 12, 25),
    ],
  )

  for
    date in [
      @time.Date::new(2005, 1, 21),
      @time.Date::new(2006, 1, 11),
      @time.Date::new(2007, 1, 1),
      @time.Date::new(2008, 3, 6),
      @time.Date::new(2009, 1, 8),
      @time.Date::new(2010, 1, 1),
      @time.Date::new(2011, 3, 2),
      @time.Date::new(2012, 2, 20),
      @time.Date::new(2013, 3, 27),
      @time.Date::new(2014, 2, 27),
      @time.Date::new(2019, 2, 19),
      @time.Date::new(2020, 2, 19),
      @time.Date::new(2021, 2, 19),
      @time.Date::new(2022, 3, 1),
      @time.Date::new(2023, 3, 7),
      @time.Date::new(2024, 1, 22),
      @time.Date::new(2025, 2, 19),
    ] {
    assert_true(c.is_holiday(date))
  }
}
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

///|
test "calendars.cpp::testChinaIB" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.China::new(market=@calendars.ChinaMarket::IB),
    ),
  )
  let expected = [
    @time.Date::new(2014, 1, 26),
    @time.Date::new(2014, 2, 8),
    @time.Date::new(2014, 5, 4),
    @time.Date::new(2014, 9, 28),
    @time.Date::new(2014, 10, 11),
    @time.Date::new(2015, 1, 4),
    @time.Date::new(2015, 2, 15),
    @time.Date::new(2015, 2, 28),
    @time.Date::new(2015, 9, 6),
    @time.Date::new(2015, 10, 10),
    @time.Date::new(2016, 2, 6),
    @time.Date::new(2016, 2, 14),
    @time.Date::new(2016, 6, 12),
    @time.Date::new(2016, 9, 18),
    @time.Date::new(2016, 10, 8),
    @time.Date::new(2016, 10, 9),
    @time.Date::new(2017, 1, 22),
    @time.Date::new(2017, 2, 4),
    @time.Date::new(2017, 4, 1),
    @time.Date::new(2017, 5, 27),
    @time.Date::new(2017, 9, 30),
    @time.Date::new(2018, 2, 11),
    @time.Date::new(2018, 2, 24),
    @time.Date::new(2018, 4, 8),
    @time.Date::new(2018, 4, 28),
    @time.Date::new(2018, 9, 29),
    @time.Date::new(2018, 9, 30),
    @time.Date::new(2018, 12, 29),
    @time.Date::new(2019, 2, 2),
    @time.Date::new(2019, 2, 3),
    @time.Date::new(2019, 4, 28),
    @time.Date::new(2019, 5, 5),
    @time.Date::new(2019, 9, 29),
    @time.Date::new(2019, 10, 12),
    @time.Date::new(2020, 1, 19),
    @time.Date::new(2020, 4, 26),
    @time.Date::new(2020, 5, 9),
    @time.Date::new(2020, 6, 28),
    @time.Date::new(2020, 9, 27),
    @time.Date::new(2020, 10, 10),
    @time.Date::new(2021, 2, 7),
    @time.Date::new(2021, 2, 20),
    @time.Date::new(2021, 4, 25),
    @time.Date::new(2021, 5, 8),
    @time.Date::new(2021, 9, 18),
    @time.Date::new(2021, 9, 26),
    @time.Date::new(2021, 10, 9),
    @time.Date::new(2022, 1, 29),
    @time.Date::new(2022, 1, 30),
    @time.Date::new(2022, 4, 2),
    @time.Date::new(2022, 4, 24),
    @time.Date::new(2022, 5, 7),
    @time.Date::new(2022, 10, 8),
    @time.Date::new(2022, 10, 9),
    @time.Date::new(2023, 1, 28),
    @time.Date::new(2023, 1, 29),
    @time.Date::new(2023, 4, 23),
    @time.Date::new(2023, 5, 6),
    @time.Date::new(2023, 6, 25),
    @time.Date::new(2023, 10, 7),
    @time.Date::new(2023, 10, 8),
    @time.Date::new(2024, 2, 4),
    @time.Date::new(2024, 2, 18),
    @time.Date::new(2024, 4, 7),
    @time.Date::new(2024, 4, 28),
    @time.Date::new(2024, 5, 11),
    @time.Date::new(2024, 9, 14),
    @time.Date::new(2024, 9, 29),
    @time.Date::new(2024, 10, 12),
    @time.Date::new(2025, 1, 26),
    @time.Date::new(2025, 2, 8),
    @time.Date::new(2025, 4, 27),
    @time.Date::new(2025, 9, 28),
    @time.Date::new(2025, 10, 11),
    @time.Date::new(2026, 1, 4),
    @time.Date::new(2026, 2, 14),
    @time.Date::new(2026, 2, 28),
    @time.Date::new(2026, 5, 9),
    @time.Date::new(2026, 9, 20),
    @time.Date::new(2026, 10, 10),
  ]
  let actual : Array[@time.Date] = []
  let first = @time.Date::new(2014, 1, 1)
  let last = @time.Date::new(2026, 12, 31)
  for date = first; date <= last; date = date.add_days(1) {
    if calendar.is_business_day(date) && calendar.is_weekend(date.weekday()) {
      actual.push(date)
    }
  }
  assert_eq(actual, expected)
}

///|
test "calendars.cpp::testGermanyEuwaxCalendar" {
  let euwax = @time.Calendar::new(
    implementation=Some(
      @calendars.Germany::new(market=@calendars.GermanyMarket::Euwax),
    ),
  )
  let xetra = @time.Calendar::new(
    implementation=Some(
      @calendars.Germany::new(market=@calendars.GermanyMarket::Xetra),
    ),
  )
  let whit_monday = @time.Date::new(2024, 5, 20)
  assert_eq(euwax.name(), "Euwax")
  assert_true(euwax.is_holiday(whit_monday))
  assert_true(xetra.is_business_day(whit_monday))
}

///|
test "calendars.cpp::testGermanySettlementCalendar" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.Germany::new(market=@calendars.GermanyMarket::Settlement),
    ),
  )
  let frankfurt = @time.Calendar::new(
    implementation=Some(
      @calendars.Germany::new(
        market=@calendars.GermanyMarket::FrankfurtStockExchange,
      ),
    ),
  )
  let corpus_christi = @time.Date::new(2024, 5, 30)
  assert_eq(settlement.name(), "German settlement")
  assert_true(settlement.is_holiday(corpus_christi))
  assert_true(frankfurt.is_business_day(corpus_christi))
}

///|
test "calendars.cpp::testMexicoInaugurationDay" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.Mexico::new()),
  )
  for
    date in [
      @time.Date::new(2024, 10, 1),
      @time.Date::new(2030, 10, 1),
      @time.Date::new(2036, 10, 1),
      @time.Date::new(2042, 10, 1),
      @time.Date::new(2048, 10, 1),
    ] {
    assert_true(calendar.is_holiday(date))
  }
  for
    date in [
      @time.Date::new(2018, 10, 1),
      @time.Date::new(2025, 10, 1),
      @time.Date::new(2026, 10, 1),
      @time.Date::new(2027, 10, 1),
      @time.Date::new(2029, 10, 1),
      @time.Date::new(2031, 10, 1),
      @time.Date::new(2032, 10, 1),
      @time.Date::new(2035, 10, 1),
    ] {
    assert_true(calendar.is_business_day(date))
  }
}

///|
test "calendars.cpp::testNewZealand" {
  let auckland = @time.Calendar::new(
    implementation=Some(
      @calendars.NewZealand::new(market=@calendars.NewZealandMarket::Auckland),
    ),
  )
  let wellington = @time.Calendar::new(
    implementation=Some(
      @calendars.NewZealand::new(market=@calendars.NewZealandMarket::Wellington),
    ),
  )
  for calendar in [auckland, wellington] {
    assert_true(calendar.is_holiday(@time.Date::new(2025, 1, 1)))
    assert_true(calendar.is_holiday(@time.Date::new(2025, 1, 2)))
    assert_true(calendar.is_business_day(@time.Date::new(2025, 1, 3)))
    assert_true(calendar.is_holiday(@time.Date::new(2023, 1, 1)))
    assert_true(calendar.is_holiday(@time.Date::new(2023, 1, 2)))
    assert_true(calendar.is_holiday(@time.Date::new(2023, 1, 3)))
    assert_true(calendar.is_business_day(@time.Date::new(2023, 1, 4)))
    assert_true(calendar.is_holiday(@time.Date::new(2022, 1, 1)))
    assert_true(calendar.is_holiday(@time.Date::new(2022, 1, 2)))
    assert_true(calendar.is_holiday(@time.Date::new(2022, 1, 3)))
    assert_true(calendar.is_holiday(@time.Date::new(2022, 1, 4)))
    assert_true(calendar.is_business_day(@time.Date::new(2022, 1, 5)))
    assert_true(calendar.is_holiday(@time.Date::new(2027, 1, 1)))
    assert_true(calendar.is_holiday(@time.Date::new(2027, 1, 2)))
    assert_true(calendar.is_holiday(@time.Date::new(2027, 1, 3)))
    assert_true(calendar.is_holiday(@time.Date::new(2027, 1, 4)))
    assert_true(calendar.is_business_day(@time.Date::new(2027, 1, 5)))
    assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 25)))
    assert_true(calendar.is_holiday(@time.Date::new(2024, 12, 26)))
    assert_true(calendar.is_business_day(@time.Date::new(2024, 12, 27)))
    assert_true(calendar.is_holiday(@time.Date::new(2022, 12, 25)))
    assert_true(calendar.is_holiday(@time.Date::new(2022, 12, 26)))
    assert_true(calendar.is_holiday(@time.Date::new(2022, 12, 27)))
    assert_true(calendar.is_business_day(@time.Date::new(2022, 12, 28)))
    assert_true(calendar.is_holiday(@time.Date::new(2021, 12, 25)))
    assert_true(calendar.is_holiday(@time.Date::new(2021, 12, 26)))
    assert_true(calendar.is_holiday(@time.Date::new(2021, 12, 27)))
    assert_true(calendar.is_holiday(@time.Date::new(2021, 12, 28)))
    assert_true(calendar.is_business_day(@time.Date::new(2021, 12, 29)))
    assert_true(calendar.is_holiday(@time.Date::new(2026, 12, 25)))
    assert_true(calendar.is_holiday(@time.Date::new(2026, 12, 26)))
    assert_true(calendar.is_holiday(@time.Date::new(2026, 12, 27)))
    assert_true(calendar.is_holiday(@time.Date::new(2026, 12, 28)))
    assert_true(calendar.is_business_day(@time.Date::new(2026, 12, 29)))
    assert_true(calendar.is_holiday(@time.Date::new(2021, 2, 8)))
    assert_true(calendar.is_holiday(@time.Date::new(2022, 2, 7)))
    assert_true(calendar.is_business_day(@time.Date::new(2010, 2, 8)))
    assert_true(calendar.is_business_day(@time.Date::new(2011, 2, 7)))
    assert_true(calendar.is_holiday(@time.Date::new(2020, 4, 27)))
    assert_true(calendar.is_holiday(@time.Date::new(2021, 4, 26)))
    assert_true(calendar.is_business_day(@time.Date::new(2009, 4, 27)))
    assert_true(calendar.is_business_day(@time.Date::new(2010, 4, 26)))
  }
  assert_true(auckland.is_business_day(@time.Date::new(2024, 1, 22)))
  assert_true(wellington.is_holiday(@time.Date::new(2024, 1, 22)))
  assert_true(auckland.is_holiday(@time.Date::new(2024, 1, 29)))
  assert_true(wellington.is_business_day(@time.Date::new(2024, 1, 29)))
  assert_true(auckland.is_business_day(@time.Date::new(2026, 1, 19)))
  assert_true(wellington.is_holiday(@time.Date::new(2026, 1, 19)))
  assert_true(auckland.is_holiday(@time.Date::new(2026, 1, 26)))
  assert_true(wellington.is_business_day(@time.Date::new(2026, 1, 26)))
  assert_true(auckland.is_business_day(@time.Date::new(2027, 1, 25)))
  assert_true(wellington.is_holiday(@time.Date::new(2027, 1, 25)))
  assert_true(auckland.is_holiday(@time.Date::new(2027, 2, 1)))
  assert_true(wellington.is_business_day(@time.Date::new(2027, 2, 1)))
}

///|
test "calendars.cpp::testSOFR" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(market=@calendars.UnitedStatesMarket::SOFR),
    ),
  )
  assert_eq(calendar.name(), "SOFR fixing calendar")
  for
    date in [
      @time.Date::new(2017, 4, 14),
      @time.Date::new(2018, 3, 30),
      @time.Date::new(2019, 4, 19),
      @time.Date::new(2020, 4, 10),
      @time.Date::new(2021, 4, 2),
      @time.Date::new(2022, 4, 15),
      @time.Date::new(2023, 4, 7),
      @time.Date::new(2024, 3, 29),
      @time.Date::new(2025, 4, 18),
      @time.Date::new(2026, 4, 3),
      @time.Date::new(2027, 3, 26),
      @time.Date::new(2028, 4, 14),
      @time.Date::new(2029, 3, 30),
      @time.Date::new(2030, 4, 19),
      @time.Date::new(2031, 4, 11),
    ] {
    assert_true(calendar.is_holiday(date))
  }
}

///|
test "calendars.cpp::testTASECalendar" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.Israel::new(market=@calendars.IsraelMarket::TASE),
    ),
  )
  let expected_2013 = [
    @time.Date::new(2013, 2, 24),
    @time.Date::new(2013, 3, 25),
    @time.Date::new(2013, 3, 26),
    @time.Date::new(2013, 3, 31),
    @time.Date::new(2013, 4, 1),
    @time.Date::new(2013, 4, 15),
    @time.Date::new(2013, 4, 16),
    @time.Date::new(2013, 5, 14),
    @time.Date::new(2013, 5, 15),
    @time.Date::new(2013, 7, 16),
    @time.Date::new(2013, 9, 4),
    @time.Date::new(2013, 9, 5),
    @time.Date::new(2013, 9, 18),
    @time.Date::new(2013, 9, 19),
    @time.Date::new(2013, 9, 25),
    @time.Date::new(2013, 9, 26),
  ]
  let expected_2025 = [
    @time.Date::new(2025, 4, 13),
    @time.Date::new(2025, 4, 30),
    @time.Date::new(2025, 5, 1),
    @time.Date::new(2025, 6, 2),
    @time.Date::new(2025, 8, 3),
    @time.Date::new(2025, 9, 23),
    @time.Date::new(2025, 9, 24),
    @time.Date::new(2025, 10, 1),
    @time.Date::new(2025, 10, 2),
    @time.Date::new(2025, 10, 6),
    @time.Date::new(2025, 10, 7),
    @time.Date::new(2025, 10, 13),
    @time.Date::new(2025, 10, 14),
  ]
  let holidays_2013 = calendar.holiday_list(
    @time.Date::new(2013, 1, 1),
    @time.Date::new(2013, 12, 31),
    include_week_ends=true,
  )
  let filtered_2013 : Array[@time.Date] = []
  for date in holidays_2013 {
    if date.weekday() != @time.Friday && date.weekday() != @time.Saturday {
      filtered_2013.push(date)
    }
  }
  assert_eq(filtered_2013, expected_2013)
  let holidays_2025 = calendar.holiday_list(
    @time.Date::new(2025, 1, 1),
    @time.Date::new(2025, 12, 31),
    include_week_ends=true,
  )
  let filtered_2025 : Array[@time.Date] = []
  for date in holidays_2025 {
    if date.weekday() != @time.Friday && date.weekday() != @time.Saturday {
      filtered_2025.push(date)
    }
  }
  assert_eq(filtered_2025, expected_2025)
}

///|
test "calendars.cpp::testUSFederalReserveJuneteenth" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::FederalReserve,
      ),
    ),
  )
  assert_eq(calendar.name(), "Federal Reserve Bankwire System")
  for
    date in [
      @time.Date::new(2022, 6, 20),
      @time.Date::new(2023, 6, 19),
      @time.Date::new(2024, 6, 19),
      @time.Date::new(2025, 6, 19),
      @time.Date::new(2027, 6, 19),
      @time.Date::new(2028, 6, 19),
      @time.Date::new(2029, 6, 19),
      @time.Date::new(2030, 6, 19),
      @time.Date::new(2031, 6, 19),
      @time.Date::new(2033, 6, 20),
    ] {
    assert_true(calendar.is_holiday(date))
  }
  assert_false(calendar.is_holiday(@time.Date::new(2027, 6, 18)))
}

///|
test "calendars.cpp::testUSLiborImpactCalendar" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::Settlement,
      ),
    ),
  )
  let libor = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::LiborImpact,
      ),
    ),
  )
  let observed = @time.Date::new(2020, 7, 3)
  assert_eq(libor.name(), "US with Libor impact")
  assert_true(settlement.is_holiday(observed))
  assert_true(libor.is_business_day(observed))
}

///|
test "calendars.cpp::testUSNercCalendar" {
  let settlement = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::Settlement,
      ),
    ),
  )
  let nerc = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(market=@calendars.UnitedStatesMarket::NERC),
    ),
  )
  let juneteenth = @time.Date::new(2024, 6, 19)
  assert_eq(nerc.name(), "North American Energy Reliability Council")
  assert_true(settlement.is_holiday(juneteenth))
  assert_true(nerc.is_business_day(juneteenth))
}
