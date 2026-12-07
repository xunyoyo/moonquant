// Ported from QuantLib v1.44 ql/methods/montecarlo/pathpricer.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Base interface for pricers that return a value for a supplied path.
pub struct PathPricer[PathType] {
  price : (PathType) -> Double raise
}

///|
/// Path pricer for a result type other than the default `Double`.
pub struct PathPricerWithValue[PathType, ValueType] {
  price : (PathType) -> ValueType raise
}

///|
/// Creates a path pricer from its pricing callback.
pub fn[PathType] PathPricer::new(
  price : (PathType) -> Double raise,
) -> PathPricer[PathType] {
  { price, }
}

///|
/// Prices one path.
pub fn[PathType] PathPricer::call(
  self : PathPricer[PathType],
  path : PathType,
) -> Double raise {
  (self.price)(path)
}

///|
/// Creates a typed path pricer from its pricing callback.
pub fn[PathType, ValueType] PathPricerWithValue::new(
  price : (PathType) -> ValueType raise,
) -> PathPricerWithValue[PathType, ValueType] {
  { price, }
}

///|
/// Prices one path and returns its configured result type.
pub fn[PathType, ValueType] PathPricerWithValue::call(
  self : PathPricerWithValue[PathType, ValueType],
  path : PathType,
) -> ValueType raise {
  (self.price)(path)
}
