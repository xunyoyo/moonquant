// Ported from QuantLib v1.44 ql/qldefines.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2015 CompatibL

///|
/// Smallest value representable by QuantLib's default `QL_INTEGER` type.
pub const QL_MIN_INTEGER : Int32 = -2147483648

///|
/// Largest value representable by QuantLib's default `QL_INTEGER` type.
pub const QL_MAX_INTEGER : Int32 = 2147483647

///|
/// Smallest finite value representable by QuantLib's default `QL_REAL` type.
pub const QL_MIN_REAL : Double = -1.7976931348623157e308

///|
/// Largest finite value representable by QuantLib's default `QL_REAL` type.
pub const QL_MAX_REAL : Double = 1.7976931348623157e308

///|
/// Smallest positive normalized value representable by QuantLib's default `QL_REAL` type.
pub const QL_MIN_POSITIVE_REAL : Double = 2.2250738585072014e-308

///|
/// Machine epsilon for QuantLib's default `QL_REAL` type.
pub const QL_EPSILON : Double = 2.220446049250313e-16
