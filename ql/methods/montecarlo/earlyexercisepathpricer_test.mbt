///|
test "EarlyExercisePathPricer adapts regression bases and copies array states" {
  let copied_basis = fn(state : @linear_algebra.QlArray) raise {
    state[0] = state[0] * state[0]
    state[0]
  }
  let read_basis = fn(state : @linear_algebra.QlArray) raise { state[0] }
  let pricer : EarlyExercisePathPricer[
    Path,
    @linear_algebra.QlArray,
    Int32,
    Double,
  ] = EarlyExercisePathPricer::new(
    call=fn(_path, _time) { 0.0 },
    state=fn(_path, _time) { @linear_algebra.QlArray::from_iter([2.0].iter()) },
    basis_system=fn() { [copied_basis, read_basis] },
  )
  let functions = pricer.basis_system()
  let state = @linear_algebra.QlArray::from_iter([2.0].iter())
  assert_eq(functions[0](state), 4.0)
  assert_eq(functions[1](state), 2.0)

  let ls_pricer : EarlyExercisePathPricer[Path, Double, Int32, Double] = EarlyExercisePathPricer::new(
    call=fn(_path, _time) { 0.0 },
    state=fn(_path, _time) { 1.0 },
    basis_system=fn() raise { LsmBasisSystem::path_basis_system(2, Monomial) },
  )
  assert_eq(ls_pricer.basis_system().length(), 3)
}
