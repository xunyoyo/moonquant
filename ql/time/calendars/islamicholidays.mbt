// Ported from QuantLib v1.44 ql/time/calendars/islamicholidays.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/islamicholidays.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 SoftSolution srl

///|
/// Returns whether the date is Eid al-Fitr according to the moon-sighting dates.
pub fn is_eid_al_fitr(d : @time.Date) -> Bool {
  match d.year_month_day() {
    (2026, 3, 20) => true
    (2027, 3, 10) => true
    (2028, 2, 27) => true
    (2029, 2, 15) => true
    (2030, 2, 5) => true
    (2031, 1, 25) => true
    (2032, 1, 14) => true
    (2033, 1, 2) => true
    (2033, 12, 23) => true
    (2034, 12, 12) => true
    (2035, 12, 1) => true
    (2036, 11, 19) => true
    (2037, 11, 8) => true
    (2038, 10, 29) => true
    (2039, 10, 19) => true
    (2040, 10, 7) => true
    _ => false
  }
}

///|
/// Returns whether the date is Eid al-Adha according to the moon-sighting dates.
pub fn is_eid_al_adha(d : @time.Date) -> Bool {
  match d.year_month_day() {
    (2026, 5, 27) => true
    (2027, 5, 17) => true
    (2028, 5, 5) => true
    (2029, 4, 24) => true
    (2030, 4, 13) => true
    (2031, 4, 3) => true
    (2032, 3, 22) => true
    (2033, 3, 11) => true
    (2034, 2, 28) => true
    (2035, 2, 18) => true
    (2036, 2, 7) => true
    (2037, 1, 27) => true
    (2038, 1, 16) => true
    (2039, 1, 5) => true
    (2039, 12, 26) => true
    (2040, 12, 15) => true
    _ => false
  }
}
