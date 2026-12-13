// Ported from QuantLib v1.44 ql/experimental/credit/pool.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/pool.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
priv struct PoolName(String)

///|
impl Eq for PoolName with fn equal(self, other) {
  self.0 == other.0
}

///|
// Unicode code point order matches QuantLib's UTF-8 byte order.
impl Compare for PoolName with fn compare(self, other) {
  let left = self.0.iter()
  let right = other.0.iter()
  for ;; {
    match (left.next(), right.next()) {
      (Some(a), Some(b)) => if a != b { break a.compare(b) }
      (None, None) => break 0
      (None, Some(_)) => break -1
      (Some(_), None) => break 1
    }
  }
}

///|
/// A collection of named issuers, their default keys, and simulated default times.
pub struct Pool {
  priv issuers : Map[String, Issuer]
  priv times : Map[String, Double]
  priv mut names_ : Array[String]
  priv default_keys : @sorted_map.SortedMap[PoolName, DefaultProbKey]
}

///|
pub fn Pool::new() -> Pool {
  {
    issuers: Map([]),
    times: Map([]),
    names_: [],
    default_keys: @sorted_map.SortedMap([]),
  }
}

///|
pub fn Pool::size(self : Pool) -> Int32 {
  self.names_.length()
}

///|
/// Clears issuers, names, and times. QuantLib v1.44 retains the keys returned
/// by `defaultKeys()` (pool.cpp, Pool::clear).
pub fn Pool::clear(self : Pool) -> Unit {
  self.issuers.clear()
  self.times.clear()
  self.names_ = []
}

///|
pub fn Pool::has(self : Pool, name : String) -> Bool {
  self.issuers.contains(name)
}

///|
/// Adds an issuer if its name is absent and initializes its default time to zero.
/// Use `as_default_prob_key()` to pass a NorthAmericaCorpDefaultKey as the trigger.
pub fn Pool::add(
  self : Pool,
  name : String,
  issuer : Issuer,
  contract_trigger? : DefaultProbKey,
) -> Unit raise @base.QlError {
  let key = match contract_trigger {
    Some(key) => key
    None =>
      NorthAmericaCorpDefaultKey::new(
        Default::default(),
        Seniority::senior_sec(),
        grace_failure_to_pay=Default::default(),
        amount_failure=1.0,
      ).as_default_prob_key()
  }
  if !self.has(name) {
    self.issuers[name] = issuer
    self.times[name] = 0.0
    self.names_.push(name)
    self.default_keys[PoolName(name)] = key
  }
}

///|
pub fn Pool::get(self : Pool, name : String) -> Issuer raise @base.QlError {
  @base.ql_require(self.has(name), "\{name} not found")
  self.issuers[name]
}

///|
pub fn Pool::defaultKey(
  self : Pool,
  name : String,
) -> DefaultProbKey raise @base.QlError {
  @base.ql_require(self.has(name), "\{name} not found")
  self.default_keys[PoolName(name)]
}

///|
/// Stores a time even for an unregistered name (QuantLib v1.44 pool.cpp,
/// Pool::setTime). Adding the issuer later initializes its time to zero.
pub fn Pool::setTime(self : Pool, name : String, time : Double) -> Unit {
  self.times[name] = time
}

///|
pub fn Pool::getTime(self : Pool, name : String) -> Double raise @base.QlError {
  @base.ql_require(self.has(name), "\{name} not found")
  self.times[name]
}

///|
/// Returns a copy of the names in insertion order (K0033).
pub fn Pool::names(self : Pool) -> Array[String] {
  self.names_.copy()
}

///|
/// Returns all stored default keys in lexicographic order of issuer name.
pub fn Pool::defaultKeys(self : Pool) -> Array[DefaultProbKey] {
  self.default_keys.values().collect()
}
