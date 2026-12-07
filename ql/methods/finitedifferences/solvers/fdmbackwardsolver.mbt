// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmbackwardsolver.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/solvers/fdmbackwardsolver.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Andreas Gaida
// Copyright (C) 2009 Ralph Schreyer
// Copyright (C) 2009 Klaus Spanderen

///|
/// Finite-difference scheme types supported by the backward solver.
#derive(Eq)
pub(all) enum FdmSchemeType {
  HundsdorferType
  DouglasType
  CraigSneydType
  ModifiedCraigSneydType
  ImplicitEulerType
  ExplicitEulerType
  MethodOfLinesType
  TrBDF2Type
  CrankNicolsonType
}

///|
/// Parameters selecting a finite-difference scheme.
pub struct FdmSchemeDesc {
  type_ : FdmSchemeType
  theta : Double
  mu : Double
}

///|
pub fn FdmSchemeDesc::new(
  type_ : FdmSchemeType,
  theta : Double,
  mu : Double,
) -> FdmSchemeDesc {
  { type_, theta, mu, }
}

///|
pub fn FdmSchemeDesc::type_(self : FdmSchemeDesc) -> FdmSchemeType {
  self.type_
}

///|
pub fn FdmSchemeDesc::theta(self : FdmSchemeDesc) -> Double {
  self.theta
}

///|
pub fn FdmSchemeDesc::mu(self : FdmSchemeDesc) -> Double {
  self.mu
}

///|
pub fn FdmSchemeDesc::douglas() -> FdmSchemeDesc {
  FdmSchemeDesc::new(DouglasType, 0.5, 0.0)
}

///|
pub fn FdmSchemeDesc::crank_nicolson() -> FdmSchemeDesc {
  FdmSchemeDesc::new(CrankNicolsonType, 0.5, 0.0)
}

///|
pub fn FdmSchemeDesc::implicit_euler() -> FdmSchemeDesc {
  FdmSchemeDesc::new(ImplicitEulerType, 0.0, 0.0)
}

///|
pub fn FdmSchemeDesc::explicit_euler() -> FdmSchemeDesc {
  FdmSchemeDesc::new(ExplicitEulerType, 0.0, 0.0)
}

///|
pub fn FdmSchemeDesc::craig_sneyd() -> FdmSchemeDesc {
  FdmSchemeDesc::new(CraigSneydType, 0.5, 0.5)
}

///|
pub fn FdmSchemeDesc::modified_craig_sneyd() -> FdmSchemeDesc {
  FdmSchemeDesc::new(ModifiedCraigSneydType, 1.0 / 3.0, 1.0 / 3.0)
}

///|
pub fn FdmSchemeDesc::hundsdorfer() -> FdmSchemeDesc {
  FdmSchemeDesc::new(HundsdorferType, 0.5 + 3.0.sqrt() / 6.0, 0.5)
}

///|
pub fn FdmSchemeDesc::modified_hundsdorfer() -> FdmSchemeDesc {
  FdmSchemeDesc::new(HundsdorferType, 1.0 - 2.0.sqrt() / 2.0, 0.5)
}

///|
pub fn FdmSchemeDesc::method_of_lines(
  eps~ : Double = 0.001,
  rel_init_step_size~ : Double = 0.01,
) -> FdmSchemeDesc {
  FdmSchemeDesc::new(MethodOfLinesType, eps, rel_init_step_size)
}

///|
pub fn FdmSchemeDesc::tr_bdf2() -> FdmSchemeDesc {
  FdmSchemeDesc::new(TrBDF2Type, 2.0 - @base.M_SQRT2, 1.0e-8)
}

///|
/// Backward finite-difference solver state. The C++ members are protected.
pub struct FdmBackwardSolverBase {
  pub map : &@grid.FdmLinearOpComposite
  pub bc_set : @grid.FdmBoundaryConditionSet
  pub condition : @models.FdmStepConditionComposite
  pub scheme_desc : FdmSchemeDesc
}

///|

///|
/// Concrete solver corresponding to QuantLib's FdmBackwardSolver.
pub struct FdmBackwardSolver {
  base_ : FdmBackwardSolverBase
}

///|
pub fn FdmBackwardSolver::new(
  map : &@grid.FdmLinearOpComposite,
  bc_set : @grid.FdmBoundaryConditionSet,
  condition? : @models.FdmStepConditionComposite,
  scheme_desc : FdmSchemeDesc,
) -> FdmBackwardSolver {
  let default_condition = @models.FdmStepConditionComposite::new([], [])
  let condition = match condition {
    Some(condition) => condition
    None => default_condition
  }
  { base_: { map, bc_set, condition, scheme_desc, }, }
}

///|
fn[E] make_fd_model(
  evolver : E,
  stopping_times : Array[Double],
  set_step : (E, Double) -> E raise,
  step : (E, Ref[@linear_algebra.QlArray], Double) -> E raise,
) -> @legacy.FiniteDifferenceModel[E, @linear_algebra.QlArray, E] {
  @legacy.FiniteDifferenceModel::new(
    evolver,
    fn(e) { e },
    set_step,
    step,
    stopping_times~,
  )
}

///|
pub fn FdmBackwardSolver::base(
  self : FdmBackwardSolver,
) -> FdmBackwardSolverBase {
  self.base_
}

///|
/// Adapts Craig-Sneyd to the trapezoidal interface used by TrBDF2.
struct CraigSneydTrapezoidal {
  scheme : @schemes.CraigSneydScheme
}

///|
impl @schemes.TrapezoidalScheme for CraigSneydTrapezoidal with fn set_step(
  self,
  dt,
) {
  self.scheme.set_step(dt)
}

///|
impl @schemes.TrapezoidalScheme for CraigSneydTrapezoidal with fn step(
  self,
  values,
  time,
) {
  self.scheme.step(values, time)
}

///|
pub fn FdmBackwardSolver::rollback(
  self : FdmBackwardSolver,
  rhs : Ref[@linear_algebra.QlArray],
  from : Double,
  to : Double,
  steps : Int32,
  damping_steps : Int32,
) -> Unit raise {
  let base = self.base_
  let delta_t = from - to
  let all_steps = steps + damping_steps
  let damping_to = from -
    delta_t * damping_steps.to_double() / all_steps.to_double()
  let stopping_times = base.condition.stoppingTimes()

  if damping_steps != 0 && base.scheme_desc.type_ != ImplicitEulerType {
    let evolver = @schemes.ImplicitEulerScheme::new(
      base.map,
      bc_set=base.bc_set,
    )
    let model = make_fd_model(
      evolver,
      stopping_times,
      (e, dt) => {
        e.set_step(dt)
        e
      },
      (e, state, time) => {
        e.step(state.val, time)
        e
      },
    )
    model.rollback(rhs, from, damping_to, damping_steps, condition=(state, time) => {
      base.condition.applyTo(state.val, time)
    })
  }

  match base.scheme_desc.type_ {
    HundsdorferType => {
      let e = @schemes.HundsdorferScheme::new(
        base.scheme_desc.theta,
        base.scheme_desc.mu,
        base.map,
        bc_set=base.bc_set,
      )
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, damping_to, to, steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
    DouglasType => {
      let e = @schemes.DouglasScheme::new(
        base.scheme_desc.theta,
        base.map,
        bc_set=base.bc_set,
      )
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, damping_to, to, steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
    CrankNicolsonType => {
      let e = @schemes.CrankNicolsonScheme::new(
        base.scheme_desc.theta,
        base.map,
        bc_set=base.bc_set,
      )
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, damping_to, to, steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
    CraigSneydType => {
      let e = @schemes.CraigSneydScheme::new(
        base.scheme_desc.theta,
        base.scheme_desc.mu,
        base.map,
        bc_set=base.bc_set,
      )
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, damping_to, to, steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
    ModifiedCraigSneydType => {
      let e = @schemes.ModifiedCraigSneydScheme::new(
        base.scheme_desc.theta,
        base.scheme_desc.mu,
        base.map,
        bc_set=base.bc_set,
      )
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, damping_to, to, steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
    ImplicitEulerType => {
      let e = @schemes.ImplicitEulerScheme::new(base.map, bc_set=base.bc_set)
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, from, to, all_steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
    ExplicitEulerType => {
      let e = @schemes.ExplicitEulerScheme::new(base.map, bc_set=base.bc_set)
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, damping_to, to, steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
    MethodOfLinesType => {
      let e = @schemes.MethodOfLinesScheme::new(
        base.scheme_desc.theta,
        base.scheme_desc.mu,
        base.map,
        bc_set=base.bc_set,
      )
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, damping_to, to, steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
    TrBDF2Type => {
      let tr_desc = FdmSchemeDesc::craig_sneyd()
      let predictor = CraigSneydTrapezoidal::{
        scheme: @schemes.CraigSneydScheme::new(
          tr_desc.theta,
          tr_desc.mu,
          base.map,
          bc_set=base.bc_set,
        ),
      }
      let e = @schemes.TrBDF2Scheme::new(
        base.scheme_desc.theta,
        base.map,
        predictor,
        bc_set=base.bc_set,
        rel_tol=base.scheme_desc.mu,
      )
      let m = make_fd_model(
        e,
        stopping_times,
        (x, dt) => {
          x.set_step(dt)
          x
        },
        (x, s, t) => {
          x.step(s.val, t)
          x
        },
      )
      m.rollback(rhs, damping_to, to, steps, condition=(s, t) => {
        base.condition.applyTo(s.val, t)
      })
    }
  }
}
