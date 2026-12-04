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
