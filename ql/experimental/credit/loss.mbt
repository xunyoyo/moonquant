// Ported from QuantLib v1.44 ql/experimental/credit/loss.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
pub(all) struct Loss {
  mut time : Double
  mut amount : Double
}

///|
pub fn Loss::new(time? : Double, amount? : Double) -> Loss {
  { time: time.unwrap_or(0.0), amount: amount.unwrap_or(0.0), }
}

///|
pub fn Loss::less_than(self : Loss, other : Loss) -> Bool {
  self.time < other.time
}

///|
pub fn Loss::greater_than(self : Loss, other : Loss) -> Bool {
  self.time > other.time
}

///|
pub impl Eq for Loss with fn equal(self, other) {
  self.time == other.time
}

///|
pub impl Compare for Loss with fn compare(self, other) {
  self.time.compare(other.time)
}
