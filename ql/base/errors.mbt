// Ported from QuantLib v1.44 ql/errors.hpp.
// Ported from QuantLib v1.44 ql/errors.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
/// Distinguishes failures from the four QuantLib error macros.
#derive(Debug)
pub suberror QlError {
  Requirement(String)
  Failure(String)
  Postcondition(String)
  Assertion(String)
}

///|
/// Returns the supplied message, matching QuantLib's default error formatting.
pub fn QlError::message(self : QlError) -> String {
  match self {
    Requirement(message)
    | Failure(message)
    | Postcondition(message)
    | Assertion(message) => message
  }
}

///|
pub fn ql_require(condition : Bool, message : String) -> Unit raise QlError {
  if !condition {
    raise Requirement(message)
  }
}

///|
pub fn[T] ql_fail(message : String) -> T raise QlError {
  raise Failure(message)
}

///|
pub fn ql_ensure(condition : Bool, message : String) -> Unit raise QlError {
  if !condition {
    raise Postcondition(message)
  }
}

///|
pub fn ql_assert(condition : Bool, message : String) -> Unit raise QlError {
  if !condition {
    raise Assertion(message)
  }
}
