// Ported from QuantLib v1.44 ql/methods/lattices/binomialtree.hpp.
// Ported from QuantLib v1.44 ql/methods/lattices/binomialtree.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005 StatPro Italia srl

///|
/// Branch count marker for binomial trees.
pub(all) enum Branches {
  Two
  Three
}

///|
/// Number of branches in a binomial tree.
pub const BINOMIAL_BRANCHES : Int32 = 2

///|
/// Number of branches in a trinomial tree.
pub const TRINOMIAL_BRANCHES : Int32 = 3

///|
pub struct BinomialTreeBase {
  priv tree : TreeBase
  priv mut x0_ : Double
  priv mut drift_per_step_ : Double
  priv mut dt_ : Double
}

///|
/// Creates base state from values already obtained from a process.
pub fn BinomialTreeBase::from_values(
  x0 : Double,
  drift_per_step : Double,
  dt : Double,
  steps : Int32,
) -> BinomialTreeBase {
  {
    tree: TreeBase::new(steps + 1),
    x0_: x0,
    drift_per_step_: drift_per_step,
    dt_: dt,
  }
}

///|
pub fn BinomialTreeBase::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
) -> BinomialTreeBase raise @base.QlError {
  let x0 = process.x0()
  let dt = end / steps.to_double()
  let drift_per_step = process.drift(0.0, x0) * dt
  {
    tree: TreeBase::new(steps + 1),
    x0_: x0,
    drift_per_step_: drift_per_step,
    dt_: dt,
  }
}

///|
pub fn BinomialTreeBase::x0(self : BinomialTreeBase) -> Double {
  self.x0_
}

///|
/// Provides the inherited C++ Tree state to concrete BinomialTree adapters.
pub fn BinomialTreeBase::tree_base(self : BinomialTreeBase) -> TreeBase {
  self.tree
}

///|
pub fn BinomialTreeBase::drift_per_step(self : BinomialTreeBase) -> Double {
  self.drift_per_step_
}

///|
pub fn BinomialTreeBase::dt(self : BinomialTreeBase) -> Double {
  self.dt_
}

///|
/// Updates the protected C++ `x0_` state for derived tree construction.
pub fn BinomialTreeBase::set_x0(self : BinomialTreeBase, x0 : Double) -> Unit {
  self.x0_ = x0
}

///|
/// Updates the protected C++ `driftPerStep_` state for derived tree construction.
pub fn BinomialTreeBase::set_drift_per_step(
  self : BinomialTreeBase,
  drift_per_step : Double,
) -> Unit {
  self.drift_per_step_ = drift_per_step
}

///|
/// Updates the protected C++ `dt_` state for derived tree construction.
pub fn BinomialTreeBase::set_dt(self : BinomialTreeBase, dt : Double) -> Unit {
  self.dt_ = dt
}

///|
pub(open) trait BinomialTree: Tree {
  fn binomial_tree_base(Self) -> BinomialTreeBase
  fn base(Self) -> TreeBase = _
  fn size(Self, Int32) -> Int32 = _
  fn underlying(Self, Int32, Int32) -> Double
  fn descendant(Self, Int32, Int32, Int32) -> Int32 = _
  fn probability(Self, Int32, Int32, Int32) -> Double
}

///|
impl BinomialTree with fn base(self) {
  self.binomial_tree_base().tree_base()
}

///|
/// C++ equal-probabilities CRTP base.
pub(open) trait EqualProbabilitiesBinomialTree: BinomialTree {
  fn up(Self) -> Double
  fn underlying(Self, Int32, Int32) -> Double = _
  fn probability(Self, Int32, Int32, Int32) -> Double = _
}

///|
/// C++ equal-jumps CRTP base.
pub(open) trait EqualJumpsBinomialTree: BinomialTree {
  fn dx(Self) -> Double
  fn up_probability(Self) -> Double
  fn down_probability(Self) -> Double
  fn underlying(Self, Int32, Int32) -> Double = _
  fn probability(Self, Int32, Int32, Int32) -> Double = _
}

///|
impl BinomialTree with fn size(_self, level) {
  level + 1
}

///|
impl BinomialTree with fn descendant(_self, _level, index, branch) {
  index + branch
}

///|
impl EqualProbabilitiesBinomialTree with fn underlying(self, level, index) {
  let base = BinomialTree::binomial_tree_base(self)
  let j = 2 * index - level
  base.x0() *
  @core_math.exp(
    level.to_double() * base.drift_per_step() + j.to_double() * self.up(),
  )
}

///|
impl EqualProbabilitiesBinomialTree with fn probability(
  _self,
  _level,
  _index,
  _branch,
) {
  0.5
}

///|
impl EqualJumpsBinomialTree with fn underlying(self, level, index) {
  let base = BinomialTree::binomial_tree_base(self)
  let j = 2 * index - level
  base.x0() * @core_math.exp(j.to_double() * self.dx())
}

///|
impl EqualJumpsBinomialTree with fn probability(self, _level, _index, branch) {
  if branch == 1 {
    self.up_probability()
  } else {
    self.down_probability()
  }
}

///|

///|
pub struct EqualProbabilitiesBinomialTreeBase {
  priv binomial : BinomialTreeBase
  priv mut up_ : Double
}

///|
/// Builds equal-probability state around a base initialized exactly once.
pub fn EqualProbabilitiesBinomialTreeBase::new(
  binomial : BinomialTreeBase,
  up : Double,
) -> EqualProbabilitiesBinomialTreeBase {
  { binomial, up_: up, }
}

///|
pub fn EqualProbabilitiesBinomialTreeBase::underlying(
  self : EqualProbabilitiesBinomialTreeBase,
  level : Int32,
  index : Int32,
) -> Double {
  let base = self.binomial
  let j = 2 * index - level
  base.x0_ *
  @core_math.exp(
    level.to_double() * base.drift_per_step_ + j.to_double() * self.up_,
  )
}

///|
pub fn EqualProbabilitiesBinomialTreeBase::up(
  self : EqualProbabilitiesBinomialTreeBase,
) -> Double {
  self.up_
}

///|
pub fn EqualProbabilitiesBinomialTreeBase::set_up(
  self : EqualProbabilitiesBinomialTreeBase,
  value : Double,
) -> Unit {
  self.up_ = value
}

///|
pub fn EqualProbabilitiesBinomialTreeBase::binomial_tree_base(
  self : EqualProbabilitiesBinomialTreeBase,
) -> BinomialTreeBase {
  self.binomial
}

///|
pub struct EqualJumpsBinomialTreeBase {
  priv binomial : BinomialTreeBase
  priv mut dx_ : Double
  priv mut pu_ : Double
  priv mut pd_ : Double
}

///|
/// Builds equal-jumps state around a base initialized exactly once.
pub fn EqualJumpsBinomialTreeBase::new(
  binomial : BinomialTreeBase,
  dx : Double,
  pu : Double,
  pd : Double,
) -> EqualJumpsBinomialTreeBase {
  { binomial, dx_: dx, pu_: pu, pd_: pd, }
}

///|
pub fn EqualJumpsBinomialTreeBase::underlying(
  self : EqualJumpsBinomialTreeBase,
  level : Int32,
  index : Int32,
) -> Double {
  let j = 2 * index - level
  self.binomial.x0_ * @core_math.exp(j.to_double() * self.dx_)
}

///|
pub fn EqualJumpsBinomialTreeBase::dx(
  self : EqualJumpsBinomialTreeBase,
) -> Double {
  self.dx_
}

///|
pub fn EqualJumpsBinomialTreeBase::up_probability(
  self : EqualJumpsBinomialTreeBase,
) -> Double {
  self.pu_
}

///|
pub fn EqualJumpsBinomialTreeBase::down_probability(
  self : EqualJumpsBinomialTreeBase,
) -> Double {
  self.pd_
}

///|
pub fn EqualJumpsBinomialTreeBase::set_dx(
  self : EqualJumpsBinomialTreeBase,
  value : Double,
) -> Unit {
  self.dx_ = value
}

///|
pub fn EqualJumpsBinomialTreeBase::set_up_probability(
  self : EqualJumpsBinomialTreeBase,
  value : Double,
) -> Unit {
  self.pu_ = value
}

///|
pub fn EqualJumpsBinomialTreeBase::set_down_probability(
  self : EqualJumpsBinomialTreeBase,
  value : Double,
) -> Unit {
  self.pd_ = value
}

///|
pub fn EqualJumpsBinomialTreeBase::binomial_tree_base(
  self : EqualJumpsBinomialTreeBase,
) -> BinomialTreeBase {
  self.binomial
}

///|
pub struct JarrowRudd {
  priv base_ : BinomialTreeBase
  priv mut up_ : Double
}

///|
pub fn JarrowRudd::up(self : JarrowRudd) -> Double {
  self.up_
}

///|
pub fn JarrowRudd::set_up(self : JarrowRudd, value : Double) -> Unit {
  self.up_ = value
}

///|
pub fn JarrowRudd::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> JarrowRudd raise @base.QlError {
  let base = BinomialTreeBase::new(process, end, steps)
  let up = process.std_deviation(0.0, base.x0_, base.dt_)
  { base_: base, up_: up, }
}

///|
pub impl Tree for JarrowRudd with fn base(self) {
  self.base_.tree
}

///|
pub impl BinomialTree for JarrowRudd with fn binomial_tree_base(self) {
  self.base_
}

///|
pub impl BinomialTree for JarrowRudd with fn size(_self, level) {
  level + 1
}

///|
pub impl BinomialTree for JarrowRudd with fn underlying(self, level, index) {
  let j = 2 * index - level
  self.base_.x0_ *
  @core_math.exp(
    level.to_double() * self.base_.drift_per_step_ + j.to_double() * self.up_,
  )
}

///|
pub impl BinomialTree for JarrowRudd with fn descendant(
  _self,
  _level,
  index,
  branch,
) {
  index + branch
}

///|
pub impl BinomialTree for JarrowRudd with fn probability(
  _self,
  _level,
  _index,
  _branch,
) {
  0.5
}

///|
pub impl EqualProbabilitiesBinomialTree for JarrowRudd

///|
pub impl EqualProbabilitiesBinomialTree for JarrowRudd with fn up(self) {
  self.up_
}

///|
pub struct CoxRossRubinstein {
  priv base_ : BinomialTreeBase
  priv mut dx_ : Double
  priv mut pu_ : Double
  priv mut pd_ : Double
}

///|
pub fn CoxRossRubinstein::dx(self : CoxRossRubinstein) -> Double {
  self.dx_
}

///|
pub fn CoxRossRubinstein::up_probability(self : CoxRossRubinstein) -> Double {
  self.pu_
}

///|
pub fn CoxRossRubinstein::down_probability(self : CoxRossRubinstein) -> Double {
  self.pd_
}

///|
pub fn CoxRossRubinstein::set_dx(
  self : CoxRossRubinstein,
  value : Double,
) -> Unit {
  self.dx_ = value
}

///|
pub fn CoxRossRubinstein::set_up_probability(
  self : CoxRossRubinstein,
  value : Double,
) -> Unit {
  self.pu_ = value
}

///|
pub fn CoxRossRubinstein::set_down_probability(
  self : CoxRossRubinstein,
  value : Double,
) -> Unit {
  self.pd_ = value
}

///|
pub fn CoxRossRubinstein::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> CoxRossRubinstein raise @base.QlError {
  let base = BinomialTreeBase::new(process, end, steps)
  let dx = process.std_deviation(0.0, base.x0_, base.dt_)
  let pu = 0.5 + 0.5 * base.drift_per_step_ / dx
  @base.ql_require(pu <= 1.0, "negative probability")
  @base.ql_require(pu >= 0.0, "negative probability")
  { base_: base, dx_: dx, pu_: pu, pd_: 1.0 - pu, }
}

///|
pub impl Tree for CoxRossRubinstein with fn base(self) {
  self.base_.tree
}

///|
pub impl BinomialTree for CoxRossRubinstein with fn binomial_tree_base(self) {
  self.base_
}

///|
pub impl BinomialTree for CoxRossRubinstein with fn size(_self, level) {
  level + 1
}

///|
pub impl BinomialTree for CoxRossRubinstein with fn underlying(
  self,
  level,
  index,
) {
  let j = 2 * index - level
  self.base_.x0_ * @core_math.exp(j.to_double() * self.dx_)
}

///|
pub impl BinomialTree for CoxRossRubinstein with fn descendant(
  _self,
  _level,
  index,
  branch,
) {
  index + branch
}

///|
pub impl BinomialTree for CoxRossRubinstein with fn probability(
  self,
  _level,
  _index,
  branch,
) {
  if branch == 1 {
    self.pu_
  } else {
    self.pd_
  }
}

///|
pub impl EqualJumpsBinomialTree for CoxRossRubinstein

///|
pub impl EqualJumpsBinomialTree for CoxRossRubinstein with fn dx(self) {
  self.dx_
}

///|
pub impl EqualJumpsBinomialTree for CoxRossRubinstein with fn up_probability(
  self,
) {
  self.pu_
}

///|
pub impl EqualJumpsBinomialTree for CoxRossRubinstein with fn down_probability(
  self,
) {
  self.pd_
}

///|
pub struct AdditiveEQPBinomialTree {
  priv base_ : BinomialTreeBase
  priv mut up_ : Double
}

///|
pub fn AdditiveEQPBinomialTree::up(self : AdditiveEQPBinomialTree) -> Double {
  self.up_
}

///|
pub fn AdditiveEQPBinomialTree::set_up(
  self : AdditiveEQPBinomialTree,
  value : Double,
) -> Unit {
  self.up_ = value
}

///|
pub fn AdditiveEQPBinomialTree::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> AdditiveEQPBinomialTree raise @base.QlError {
  let base = BinomialTreeBase::new(process, end, steps)
  let variance = process.variance(0.0, base.x0_, base.dt_)
  let radicand = 4.0 * variance -
    3.0 * base.drift_per_step_ * base.drift_per_step_
  @base.ql_require(
    radicand >= 0.0,
    "drift per step too large for the additive EQP tree: more steps are needed",
  )
  { base_: base, up_: -0.5 * base.drift_per_step_ + 0.5 * radicand.sqrt(), }
}

///|
pub impl Tree for AdditiveEQPBinomialTree with fn base(self) {
  self.base_.tree
}

///|
pub impl BinomialTree for AdditiveEQPBinomialTree with fn binomial_tree_base(
  self,
) {
  self.base_
}

///|
pub impl BinomialTree for AdditiveEQPBinomialTree with fn size(_self, level) {
  level + 1
}

///|
pub impl BinomialTree for AdditiveEQPBinomialTree with fn underlying(
  self,
  level,
  index,
) {
  let j = 2 * index - level
  self.base_.x0_ *
  @core_math.exp(
    level.to_double() * self.base_.drift_per_step_ + j.to_double() * self.up_,
  )
}

///|
pub impl BinomialTree for AdditiveEQPBinomialTree with fn descendant(
  _self,
  _level,
  index,
  branch,
) {
  index + branch
}

///|
pub impl BinomialTree for AdditiveEQPBinomialTree with fn probability(
  _self,
  _level,
  _index,
  _branch,
) {
  0.5
}

///|
pub impl EqualProbabilitiesBinomialTree for AdditiveEQPBinomialTree

///|
pub impl EqualProbabilitiesBinomialTree for AdditiveEQPBinomialTree with fn up(
  self,
) {
  self.up_
}

///|
pub struct Trigeorgis {
  priv base_ : BinomialTreeBase
  priv mut dx_ : Double
  priv mut pu_ : Double
  priv mut pd_ : Double
}

///|
pub fn Trigeorgis::dx(self : Trigeorgis) -> Double {
  self.dx_
}

///|
pub fn Trigeorgis::up_probability(self : Trigeorgis) -> Double {
  self.pu_
}

///|
pub fn Trigeorgis::down_probability(self : Trigeorgis) -> Double {
  self.pd_
}

///|
pub fn Trigeorgis::set_dx(self : Trigeorgis, value : Double) -> Unit {
  self.dx_ = value
}

///|
pub fn Trigeorgis::set_up_probability(
  self : Trigeorgis,
  value : Double,
) -> Unit {
  self.pu_ = value
}

///|
pub fn Trigeorgis::set_down_probability(
  self : Trigeorgis,
  value : Double,
) -> Unit {
  self.pd_ = value
}

///|
pub fn Trigeorgis::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> Trigeorgis raise @base.QlError {
  let base = BinomialTreeBase::new(process, end, steps)
  let variance = process.variance(0.0, base.x0_, base.dt_)
  let dx = (variance + base.drift_per_step_ * base.drift_per_step_).sqrt()
  let pu = 0.5 + 0.5 * base.drift_per_step_ / dx
  @base.ql_require(pu <= 1.0, "negative probability")
  @base.ql_require(pu >= 0.0, "negative probability")
  { base_: base, dx_: dx, pu_: pu, pd_: 1.0 - pu, }
}

///|
pub impl Tree for Trigeorgis with fn base(self) {
  self.base_.tree
}

///|
pub impl BinomialTree for Trigeorgis with fn binomial_tree_base(self) {
  self.base_
}

///|
pub impl BinomialTree for Trigeorgis with fn size(_self, level) {
  level + 1
}

///|
pub impl BinomialTree for Trigeorgis with fn underlying(self, level, index) {
  let j = 2 * index - level
  self.base_.x0_ * @core_math.exp(j.to_double() * self.dx_)
}

///|
pub impl BinomialTree for Trigeorgis with fn descendant(
  _self,
  _level,
  index,
  branch,
) {
  index + branch
}

///|
pub impl BinomialTree for Trigeorgis with fn probability(
  self,
  _level,
  _index,
  branch,
) {
  if branch == 1 {
    self.pu_
  } else {
    self.pd_
  }
}

///|
pub impl EqualJumpsBinomialTree for Trigeorgis

///|
pub impl EqualJumpsBinomialTree for Trigeorgis with fn dx(self) {
  self.dx_
}

///|
pub impl EqualJumpsBinomialTree for Trigeorgis with fn up_probability(self) {
  self.pu_
}

///|
pub impl EqualJumpsBinomialTree for Trigeorgis with fn down_probability(self) {
  self.pd_
}

///|
pub struct Tian {
  priv base_ : BinomialTreeBase
  priv mut up_ : Double
  priv mut down_ : Double
  priv mut pu_ : Double
  priv mut pd_ : Double
}

///|
pub fn Tian::up(self : Tian) -> Double {
  self.up_
}

///|
pub fn Tian::down(self : Tian) -> Double {
  self.down_
}

///|
pub fn Tian::up_probability(self : Tian) -> Double {
  self.pu_
}

///|
pub fn Tian::down_probability(self : Tian) -> Double {
  self.pd_
}

///|
pub fn Tian::set_up(self : Tian, value : Double) -> Unit {
  self.up_ = value
}

///|
pub fn Tian::set_down(self : Tian, value : Double) -> Unit {
  self.down_ = value
}

///|
pub fn Tian::set_up_probability(self : Tian, value : Double) -> Unit {
  self.pu_ = value
}

///|
pub fn Tian::set_down_probability(self : Tian, value : Double) -> Unit {
  self.pd_ = value
}

///|
pub fn Tian::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  _strike : Double,
) -> Tian raise @base.QlError {
  let base = BinomialTreeBase::new(process, end, steps)
  let variance = process.variance(0.0, base.x0_, base.dt_)
  let q = @core_math.exp(variance)
  let r = @core_math.exp(base.drift_per_step_) * q.sqrt()
  let root = (q * q + 2.0 * q - 3.0).sqrt()
  let up = 0.5 * r * q * (q + 1.0 + root)
  let down = 0.5 * r * q * (q + 1.0 - root)
  let pu = (r - down) / (up - down)
  @base.ql_require(pu <= 1.0, "negative probability")
  @base.ql_require(pu >= 0.0, "negative probability")
  { base_: base, up_: up, down_: down, pu_: pu, pd_: 1.0 - pu, }
}

///|
pub impl Tree for Tian with fn base(self) {
  self.base_.tree
}

///|
pub impl BinomialTree for Tian with fn binomial_tree_base(self) {
  self.base_
}

///|
pub impl BinomialTree for Tian with fn size(_self, level) {
  level + 1
}

///|
pub impl BinomialTree for Tian with fn underlying(self, level, index) {
  self.base_.x0_ *
  @core_math.pow(self.down_, (level - index).to_double()) *
  @core_math.pow(self.up_, index.to_double())
}

///|
pub impl BinomialTree for Tian with fn descendant(_self, _level, index, branch) {
  index + branch
}

///|
pub impl BinomialTree for Tian with fn probability(self, _level, _index, branch) {
  if branch == 1 {
    self.pu_
  } else {
    self.pd_
  }
}

///|
pub struct LeisenReimer {
  priv base_ : BinomialTreeBase
  priv mut up_ : Double
  priv mut down_ : Double
  priv mut pu_ : Double
  priv mut pd_ : Double
}

///|
pub fn LeisenReimer::up(self : LeisenReimer) -> Double {
  self.up_
}

///|
pub fn LeisenReimer::down(self : LeisenReimer) -> Double {
  self.down_
}

///|
pub fn LeisenReimer::up_probability(self : LeisenReimer) -> Double {
  self.pu_
}

///|
pub fn LeisenReimer::down_probability(self : LeisenReimer) -> Double {
  self.pd_
}

///|
pub fn LeisenReimer::set_up(self : LeisenReimer, value : Double) -> Unit {
  self.up_ = value
}

///|
pub fn LeisenReimer::set_down(self : LeisenReimer, value : Double) -> Unit {
  self.down_ = value
}

///|
pub fn LeisenReimer::set_up_probability(
  self : LeisenReimer,
  value : Double,
) -> Unit {
  self.pu_ = value
}

///|
pub fn LeisenReimer::set_down_probability(
  self : LeisenReimer,
  value : Double,
) -> Unit {
  self.pd_ = value
}

///|
pub fn LeisenReimer::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  strike : Double,
) -> LeisenReimer raise @base.QlError {
  let odd_steps = if steps % 2 != 0 { steps } else { steps + 1 }
  let base = BinomialTreeBase::new(process, end, odd_steps)
  @base.ql_require(strike > 0.0, "strike must be positive")
  let variance = process.variance(0.0, base.x0_, end)
  let ermqdt = @core_math.exp(
    base.drift_per_step_ + 0.5 * variance / odd_steps.to_double(),
  )
  let d2 = (
      @core_math.ln(base.x0_ / strike) +
      base.drift_per_step_ * odd_steps.to_double()
    ) /
    variance.sqrt()
  let pu = @distributions.peizer_pratt_method2_inversion(
    d2,
    odd_steps.to_uint64(),
  )
  @base.ql_require(pu > 0.0 && pu < 1.0, "invalid up probability: \{pu}")
  let pd = 1.0 - pu
  let pdash = @distributions.peizer_pratt_method2_inversion(
    d2 + variance.sqrt(),
    odd_steps.to_uint64(),
  )
  let up = ermqdt * pdash / pu
  let down = (ermqdt - pu * up) / (1.0 - pu)
  { base_: base, up_: up, down_: down, pu_: pu, pd_: pd, }
}

///|
pub impl Tree for LeisenReimer with fn base(self) {
  self.base_.tree
}

///|
pub impl BinomialTree for LeisenReimer with fn binomial_tree_base(self) {
  self.base_
}

///|
pub impl BinomialTree for LeisenReimer with fn size(_self, level) {
  level + 1
}

///|
pub impl BinomialTree for LeisenReimer with fn underlying(self, level, index) {
  self.base_.x0_ *
  @core_math.pow(self.down_, (level - index).to_double()) *
  @core_math.pow(self.up_, index.to_double())
}

///|
pub impl BinomialTree for LeisenReimer with fn descendant(
  _self,
  _level,
  index,
  branch,
) {
  index + branch
}

///|
pub impl BinomialTree for LeisenReimer with fn probability(
  self,
  _level,
  _index,
  branch,
) {
  if branch == 1 {
    self.pu_
  } else {
    self.pd_
  }
}

///|
pub struct Joshi4 {
  priv base_ : BinomialTreeBase
  priv mut up_ : Double
  priv mut down_ : Double
  priv mut pu_ : Double
  priv mut pd_ : Double
}

///|
pub fn Joshi4::up(self : Joshi4) -> Double {
  self.up_
}

///|
pub fn Joshi4::down(self : Joshi4) -> Double {
  self.down_
}

///|
pub fn Joshi4::up_probability(self : Joshi4) -> Double {
  self.pu_
}

///|
pub fn Joshi4::down_probability(self : Joshi4) -> Double {
  self.pd_
}

///|
pub fn Joshi4::set_up(self : Joshi4, value : Double) -> Unit {
  self.up_ = value
}

///|
pub fn Joshi4::set_down(self : Joshi4, value : Double) -> Unit {
  self.down_ = value
}

///|
pub fn Joshi4::set_up_probability(self : Joshi4, value : Double) -> Unit {
  self.pu_ = value
}

///|
pub fn Joshi4::set_down_probability(self : Joshi4, value : Double) -> Unit {
  self.pd_ = value
}

///|
pub fn joshi_compute_up_prob(k : Double, dj : Double) -> Double {
  let alpha = dj / 8.0.sqrt()
  let alpha2 = alpha * alpha
  let alpha3 = alpha * alpha2
  let alpha5 = alpha3 * alpha2
  let alpha7 = alpha5 * alpha2
  let beta = -0.375 * alpha - alpha3
  let gamma = 5.0 / 6.0 * alpha5 + 13.0 / 12.0 * alpha3 + 25.0 / 128.0 * alpha
  let delta = -0.1025 * alpha - 0.9285 * alpha3 - 1.43 * alpha5 - 0.5 * alpha7
  let rootk = k.sqrt()
  0.5 +
  alpha / rootk +
  beta / (k * rootk) +
  gamma / (k * k * rootk) +
  delta / (k * k * k * rootk)
}

///|
pub fn Joshi4::new(
  process : &@processes.StochasticProcess1D,
  end : Double,
  steps : Int32,
  strike : Double,
) -> Joshi4 raise @base.QlError {
  let odd_steps = if steps % 2 != 0 { steps } else { steps + 1 }
  let base = BinomialTreeBase::new(process, end, odd_steps)
  @base.ql_require(strike > 0.0, "strike must be positive")
  let variance = process.variance(0.0, base.x0_, end)
  let ermqdt = @core_math.exp(
    base.drift_per_step_ + 0.5 * variance / odd_steps.to_double(),
  )
  let d2 = (
      @core_math.ln(base.x0_ / strike) +
      base.drift_per_step_ * odd_steps.to_double()
    ) /
    variance.sqrt()
  let pu = joshi_compute_up_prob((odd_steps.to_double() - 1.0) / 2.0, d2)
  @base.ql_require(pu > 0.0 && pu < 1.0, "invalid up probability: \{pu}")
  let pd = 1.0 - pu
  let pdash = joshi_compute_up_prob(
    (odd_steps.to_double() - 1.0) / 2.0,
    d2 + variance.sqrt(),
  )
  let up = ermqdt * pdash / pu
  let down = (ermqdt - pu * up) / (1.0 - pu)
  { base_: base, up_: up, down_: down, pu_: pu, pd_: pd, }
}

///|
pub impl Tree for Joshi4 with fn base(self) {
  self.base_.tree
}

///|
pub impl BinomialTree for Joshi4 with fn binomial_tree_base(self) {
  self.base_
}

///|
pub impl BinomialTree for Joshi4 with fn size(_self, level) {
  level + 1
}

///|
pub impl BinomialTree for Joshi4 with fn underlying(self, level, index) {
  self.base_.x0_ *
  @core_math.pow(self.down_, (level - index).to_double()) *
  @core_math.pow(self.up_, index.to_double())
}

///|
pub impl BinomialTree for Joshi4 with fn descendant(
  _self,
  _level,
  index,
  branch,
) {
  index + branch
}

///|
pub impl BinomialTree for Joshi4 with fn probability(
  self,
  _level,
  _index,
  branch,
) {
  if branch == 1 {
    self.pu_
  } else {
    self.pd_
  }
}
