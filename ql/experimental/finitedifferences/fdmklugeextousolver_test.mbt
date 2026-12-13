// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmklugeextousolver.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
test "Kluge solver reprices the third factor after process relinking" {
  let (_, curve) = jump_solver_test_inputs()
  let jump = jump_solver_test_process(0.1)
  let handle = @observe.Handle::new(p => @observe.Observable::node(p))
  let ou = fn(level : Double) raise {
    @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
      1.0,
      0.1,
      0.0,
      _ => level,
    )
  }
  handle.link_to(
    Some(@experimental_processes.KlugeExtOUProcess::new(0.2, jump, ou(0.0))),
  )
  let mesh = @grid.UniformGridMesher::new(
    @grid.FdmLinearOpLayout::new([5, 5, 5]),
    [(-2.0, 2.0), (0.0, 2.0), (-2.0, 2.0)],
  )
  let calculator = @models.FdmCellAveragingInnerValue::new(
    @options.VanillaForwardPayoff::new(Call, 0.0),
    mesh,
    2,
  )
  let desc = @models.FdmSolverDesc::new(
    mesh,
    [],
    @models.FdmStepConditionComposite::new([], []),
    calculator,
    0.25,
    16,
    0,
  )
  let solver = FdmKlugeExtOUSolver::new(handle, curve, desc)
  let point = [0.0, 0.5, 0.0]
  assert_true(solver.valueAt(point).abs() < 1.0e-10)
  handle.link_to(
    Some(@experimental_processes.KlugeExtOUProcess::new(0.2, jump, ou(1.0))),
  )
  assert_true(
    (solver.valueAt(point) - (1.0 - @core_math.exp(-0.25))).abs() < 0.001,
  )
}
