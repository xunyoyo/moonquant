// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmsolverdesc.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Solver inputs collected for a finite-difference pricing run.
pub struct FdmSolverDesc {
  mesher : &@grid.FdmMesher
  bc_set : @grid.FdmBoundaryConditionSet
  condition : FdmStepConditionComposite
  calculator : &FdmInnerValueCalculator
  maturity : Double
  time_steps : Int32
  damping_steps : Int32
}

///|
pub fn FdmSolverDesc::new(
  mesher : &@grid.FdmMesher,
  bc_set : @grid.FdmBoundaryConditionSet,
  condition : FdmStepConditionComposite,
  calculator : &FdmInnerValueCalculator,
  maturity : Double,
  time_steps : Int32,
  damping_steps : Int32,
) -> FdmSolverDesc {
  {
    mesher,
    bc_set,
    condition,
    calculator,
    maturity,
    time_steps,
    damping_steps,
  }
}
