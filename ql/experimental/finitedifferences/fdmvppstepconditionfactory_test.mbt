///|
fn vpp_factory_test_arguments() -> @finitedifferences.VanillaVPPOptionArguments {
  let args = @finitedifferences.VanillaVPPOptionArguments::new()
  args.heatRate = Some(2.0)
  args.pMin = Some(3.0)
  args.pMax = Some(6.0)
  args.tMinUp = Some(1)
  args.tMinDown = Some(1)
  args.startUpFuel = Some(2.0)
  args.startUpFixCost = Some(3.0)
  args
}

///|
test "VPP factory snapshots vanilla and start-limited arguments" {
  let args = vpp_factory_test_arguments()
  args.nStarts = Some(@base.null())
  let vanilla = @finitedifferences.FdmVPPStepConditionFactory::new(args)
  args.nStarts = Some(1)
  let limited = @finitedifferences.FdmVPPStepConditionFactory::new(args)
  args.nRunningHours = Some(3)
  args.tMinDown = Some(2)
  args.pMin = Some(1.0)
  let zero = @models.FdmZeroInnerValue::new()
  for
    (factory, n_states, first_start_value) in [
      (vanilla, 3, 4.0),
      (limited, 6, 0.0),
    ] {
    let axis = factory.stateMesher()
    assert_eq(axis.size(), n_states)
    assert_eq(axis.location(0), 0.0)
    assert_eq(axis.location(n_states - 1), 1.0)
    let mesh : @finitedifferences.FdmVPPStepConditionMesher = {
      stateDirection: 0,
      mesher: @grid.FdmMesherComposite::one(axis),
    }
    let step = factory.build(mesh, 1.0, zero, zero)
    assert_eq(step.nStates(), n_states)
    let values = @linear_algebra.QlArray::new(n_states, fill=15.0)
    values[2] = 0.0
    values[n_states - 1] = 0.0
    step.applyTo(values, 0.5)
    // Both running states choose the larger payoff after the fuel adjustment.
    assert_eq(values[0], 9.0)
    assert_eq(values[1], 9.0)
    assert_eq(values[2], first_start_value)
    assert_eq(values[n_states - 1], 4.0)
  }
}

///|
test "VPP factory rejects combined limits at construction and running hours at use" {
  let args = vpp_factory_test_arguments()
  args.nRunningHours = Some(0)
  let factory = @finitedifferences.FdmVPPStepConditionFactory::new(args)
  let axis = @grid.Uniform1dMesher::new(0.0, 1.0, 3)
  let mesh : @finitedifferences.FdmVPPStepConditionMesher = {
    stateDirection: 0,
    mesher: @grid.FdmMesherComposite::one(axis),
  }
  let zero = @models.FdmZeroInnerValue::new()
  let grid_result = Ok(factory.stateMesher()) catch { err => Err(err) }
  let step_result = Ok(factory.build(mesh, 0.0, zero, zero)) catch {
    err => Err(err)
  }
  assert_true(
    grid_result is Err(@base.QlError::Failure("vpp type is not supported")),
  )
  assert_true(
    step_result is Err(@base.QlError::Failure("vpp type is not supported")),
  )
  args.nStarts = Some(0)
  let combined = Ok(@finitedifferences.FdmVPPStepConditionFactory::new(args)) catch {
    err => Err(err)
  }
  assert_true(
    combined
    is Err(
      @base.QlError::Requirement(
        "start and running hour limt together is not supported",
      ),
    ),
  )
}
