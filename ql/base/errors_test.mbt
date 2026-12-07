// Ported from QuantLib v1.44 ql/errors.hpp.
// Ported from QuantLib v1.44 ql/errors.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
test "any error, category, and message" {
  let failure : Result[Unit, Error] = Ok(@base.ql_fail("missing input")) catch {
    error => Err(error)
  }
  assert_true(failure is Err(_))
  assert_true(failure is Err(@base.QlError::Failure("missing input")))
  let requirement : Result[Unit, @base.QlError] = Ok(
    @base.ql_require(false, "positive value required"),
  ) catch {
    error => Err(error)
  }
  assert_true(requirement is Err(@base.QlError::Requirement(_)))
  match requirement {
    Err(error) => assert_true(error.message().contains("positive value"))
    Ok(_) => fail("expected a requirement error")
  }
}

///|
test "error messages follow QuantLib's default formatting" {
  for message in ["", "  missing input\n"] {
    let result : Result[Unit, @base.QlError] = Ok(@base.ql_fail(message)) catch {
      error => Err(error)
    }
    match result {
      Err(error) => assert_eq(error.message(), message)
      Ok(_) => fail("expected a failure")
    }
  }
}

///|
test "postconditions and assertions" {
  @base.ql_require(true, "valid input")
  @base.ql_ensure(true, "valid output")
  @base.ql_assert(true, "valid invariant")
  assert_true(
    (Ok(@base.ql_ensure(false, "output")) catch { error => Err(error) })
    is Err(@base.QlError::Postcondition("output")),
  )
  assert_true(
    (Ok(@base.ql_assert(false, "invariant")) catch { error => Err(error) })
    is Err(@base.QlError::Assertion("invariant")),
  )
}

///|
priv suberror WrappedCallbackError {
  WrappedCallbackError(String)
}

///|
test "ql_wrap preserves QlError values" {
  let result : Result[Int32, @base.QlError] = Ok(
    @base.ql_wrap(fn() -> Int32 raise {
      @base.ql_require(false, "original")
      7
    }),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement("original")))
}

///|
test "ql_wrap converts arbitrary errors and preserves their message" {
  let original = WrappedCallbackError("callback failed")
  let original_result : Result[Unit, Error] = Ok(
    (fn() -> Unit raise { raise original })(),
  ) catch {
    error => Err(error)
  }
  let expected = match original_result {
    Err(error) => error.to_string()
    Ok(_) => fail("expected custom error")
  }
  let result : Result[Int32, @base.QlError] = Ok(
    @base.ql_wrap(fn() -> Int32 raise { raise original }),
  ) catch {
    error => Err(error)
  }
  match result {
    Err(@base.QlError::Failure(message)) => assert_eq(message, expected)
    _ => fail("expected wrapped callback failure")
  }
}
