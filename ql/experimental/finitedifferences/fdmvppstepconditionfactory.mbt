// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmvppstepconditionfactory.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmvppstepconditionfactory.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
priv enum VppStepConditionType {
  Vanilla
  StartLimit
  RunningHourLimit
}

///|
/// Builds the state grid and step condition for a virtual power plant.
pub struct FdmVPPStepConditionFactory {
  priv kind : VppStepConditionType
  priv args : VanillaVPPOptionArguments
}

///|
pub fn FdmVPPStepConditionFactory::new(
  args : VanillaVPPOptionArguments,
) -> FdmVPPStepConditionFactory raise @base.QlError {
  let starts = args.nStarts.unwrap_or(@base.null())
  let hours = args.nRunningHours.unwrap_or(@base.null())
  @base.ql_require(
    @base.is_null(starts) || @base.is_null(hours),
    "start and running hour limt together is not supported",
  )
  let kind = if !@base.is_null(hours) {
    RunningHourLimit
  } else if !@base.is_null(starts) {
    StartLimit
  } else {
    Vanilla
  }
  // Copy the mutable arguments record to match the source's by-value constructor.
  let base_arguments = @valuation.OptionArguments::new(
    payoff?=args.base_arguments_.payoff,
    exercise?=args.base_arguments_.exercise,
  )
  { kind, args: { ..args, base_arguments_: base_arguments, }, }
}

///|
fn[T] require_vpp_argument(value : T?, name : String) -> T raise @base.QlError {
  @base.ql_require(value is Some(_), "missing VPP argument: \{name}")
  value.unwrap()
}

///|
pub fn FdmVPPStepConditionFactory::stateMesher(
  self : FdmVPPStepConditionFactory,
) -> &@grid.Fdm1dMesher raise @base.QlError {
  let args = self.args
  let n_states = match self.kind {
    Vanilla =>
      2 * require_vpp_argument(args.tMinUp, "tMinUp") +
      require_vpp_argument(args.tMinDown, "tMinDown")
    StartLimit =>
      FdmVPPStartLimitStepCondition::nStates(
        require_vpp_argument(args.tMinUp, "tMinUp"),
        require_vpp_argument(args.tMinDown, "tMinDown"),
        args.nStarts.unwrap_or(@base.null()),
      )
    RunningHourLimit => @base.ql_fail("vpp type is not supported")
  }
  @grid.Uniform1dMesher::new(0.0, 1.0, n_states)
}

///|
pub fn FdmVPPStepConditionFactory::build(
  self : FdmVPPStepConditionFactory,
  mesh : FdmVPPStepConditionMesher,
  fuel_cost_addon : Double,
  fuel : &@models.FdmInnerValueCalculator,
  spark : &@models.FdmInnerValueCalculator,
) -> &FdmVPPStepCondition raise @base.QlError {
  match self.kind {
    Vanilla | StartLimit => {
      let args = self.args
      let params : FdmVPPStepConditionParams = {
        heatRate: require_vpp_argument(args.heatRate, "heatRate"),
        pMin: require_vpp_argument(args.pMin, "pMin"),
        pMax: require_vpp_argument(args.pMax, "pMax"),
        tMinUp: require_vpp_argument(args.tMinUp, "tMinUp"),
        tMinDown: require_vpp_argument(args.tMinDown, "tMinDown"),
        startUpFuel: require_vpp_argument(args.startUpFuel, "startUpFuel"),
        startUpFixCost: require_vpp_argument(
          args.startUpFixCost,
          "startUpFixCost",
        ),
        fuelCostAddon: fuel_cost_addon,
      }
      FdmVPPStartLimitStepCondition::new(
        params,
        args.nStarts.unwrap_or(@base.null()),
        mesh,
        fuel,
        spark,
      )
    }
    RunningHourLimit => @base.ql_fail("vpp type is not supported")
  }
}
