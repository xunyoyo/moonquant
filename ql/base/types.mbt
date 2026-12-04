// Ported from QuantLib v1.44 ql/types.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
/// Signed integer.
pub type Integer = Int32

///|
/// Wide signed integer.
pub type BigInteger = Int64

///|
/// Unsigned integer, including zero.
pub type Natural = UInt32

///|
/// Wide unsigned integer, including zero.
pub type BigNatural = UInt64

///|
/// Real number in double precision.
pub type Real = Double

///|
/// Decimal-valued real number.
pub type Decimal = Real

///|
/// Container size, using the MoonBit array length type.
pub type Size = Int32

///|
/// Continuous time in years.
pub type Time = Real

///|
/// Discount factor between dates.
pub type DiscountFactor = Real

///|
/// Interest rate.
pub type Rate = Real

///|
/// Interest rate spread.
pub type Spread = Real

///|
/// Volatility.
pub type Volatility = Real

///|
/// Probability.
pub type Probability = Real
