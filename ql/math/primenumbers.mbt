// Ported from QuantLib v1.44 ql/math/primenumbers.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2002 Peter Jäckel, Monte Carlo Methods in Finance
// Permission to use, copy, modify, and distribute this software is freely
// granted, provided this notice is preserved.

///|
/// Stateful prime-number cache, exposed through its static-style methods.
pub struct PrimeNumbers(Unit)

///|
let prime_numbers : Ref[Array[UInt64]] = Ref([])

///|
pub fn PrimeNumbers::get(absolute_index : Int32) -> UInt64 raise @base.QlError {
  @base.ql_require(absolute_index >= 0, "prime index must be nonnegative")
  if prime_numbers.val.is_empty() {
    prime_numbers.val = [
      2UL, 3UL, 5UL, 7UL, 11UL, 13UL, 17UL, 19UL, 23UL, 29UL, 31UL, 37UL, 41UL, 43UL,
      47UL,
    ]
  }
  while prime_numbers.val.length() <= absolute_index {
    ignore(next_prime_number())
  }
  prime_numbers.val[absolute_index]
}

///|
fn next_prime_number() -> UInt64 {
  let mut candidate = prime_numbers.val[prime_numbers.val.length() - 1]
  let mut prime = false
  while !prime {
    candidate += 2UL
    let limit = candidate.to_double().sqrt().to_uint64()
    let mut index = 1
    let mut divisor = prime_numbers.val[index]
    while candidate % divisor != 0UL && divisor <= limit {
      index += 1
      divisor = prime_numbers.val[index]
    }
    prime = divisor > limit
  }
  prime_numbers.val.push(candidate)
  candidate
}
