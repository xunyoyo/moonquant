// Ported from QuantLib v1.44 ql/errors.hpp.
// Ported from QuantLib v1.44 ql/errors.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
/// QuantLib's error type, with a variant for each error macro.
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
/// Raises a requirement error when the condition is false.
pub fn ql_require(condition : Bool, message : String) -> Unit raise QlError {
  if !condition {
    raise Requirement(message)
  }
}

///|
/// Raises a failure with the supplied message.
pub fn[T] ql_fail(message : String) -> T raise QlError {
  raise Failure(message)
}

///|
/// Narrows arbitrary callback errors at a QlError-typed boundary.
pub fn[T] ql_wrap(f : () -> T raise) -> T raise QlError {
  f() catch {
    QlError::_ as ql_error => raise ql_error
    error => raise Failure(error.to_string())
  }
}

///|
/// Raises a postcondition error when the condition is false.
pub fn ql_ensure(condition : Bool, message : String) -> Unit raise QlError {
  if !condition {
    raise Postcondition(message)
  }
}

///|
/// Raises an assertion error when the condition is false.
pub fn ql_assert(condition : Bool, message : String) -> Unit raise QlError {
  if !condition {
    raise Assertion(message)
  }
}
