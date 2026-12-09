// Ported from QuantLib v1.44 ql/processes/blackscholesprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/blackscholesprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2009 StatPro Italia srl
// Copyright (C) 2015 Peter Caspers

///|
/// Generalized Black-Scholes stochastic process, calculated internally on log prices.
pub struct GeneralizedBlackScholesProcess {
  priv base_ : @processes.StochasticProcess1DBase
  priv x0_ : @observe.Handle[&@quotes.Quote]
  priv risk_free_rate_ : @observe.Handle[&@yield.YieldTermStructure]
  priv dividend_yield_ : @observe.Handle[&@yield.YieldTermStructure]
  priv black_volatility_ : @observe.Handle[&@equityfx.BlackVolTermStructure]
  priv external_local_volatility_ : @observe.Handle[
    &@equityfx.LocalVolTermStructure,
  ]?
  priv force_discretization_ : Bool
  priv has_external_local_vol_ : Bool
  priv local_volatility_ : @observe.Handle[&@equityfx.LocalVolTermStructure]
  priv mut updated_ : Bool
  priv mut is_strike_independent_ : Bool
  priv mut local_volatility_revision_ : UInt64
}

///|
fn make_generalized_black_scholes_process(
  x0 : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  discretization : &@processes.StochasticProcess1DDiscretization?,
  force_discretization : Bool,
  external_local_volatility : @observe.Handle[&@equityfx.LocalVolTermStructure]?,
) -> GeneralizedBlackScholesProcess raise @base.QlError {
  let discretization = match discretization {
    Some(discretization) => Some(discretization)
    None => Some(@core.EulerDiscretization::new())
  }
  let local_volatility_handle = @observe.Handle::new(fn(
    local_vol : &@equityfx.LocalVolTermStructure,
  ) {
    @observe.Observable::node(local_vol)
  })
  let process = GeneralizedBlackScholesProcess::{
    base_: @processes.StochasticProcess1DBase::new(discretization~),
    x0_: x0,
    risk_free_rate_: risk_free_rate,
    dividend_yield_: dividend_yield,
    black_volatility_: black_volatility,
    external_local_volatility_: external_local_volatility,
    force_discretization_: force_discretization,
    has_external_local_vol_: external_local_volatility is Some(_),
    local_volatility_: local_volatility_handle,
    updated_: false,
    is_strike_independent_: false,
    local_volatility_revision_: 0UL,
  }
  let node = process.base_1d().node()
  node.register_with(@observe.Observable::node(x0))
  node.register_with(@observe.Observable::node(risk_free_rate))
  node.register_with(@observe.Observable::node(dividend_yield))
  node.register_with(@observe.Observable::node(black_volatility))
  match external_local_volatility {
    Some(local_volatility) =>
      node.register_with(@observe.Observable::node(local_volatility))
    None => ()
  }
  process
}

///|
/// Constructs a process using the supplied one-dimensional discretization.
pub fn GeneralizedBlackScholesProcess::new(
  x0 : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  discretization? : &@processes.StochasticProcess1DDiscretization,
  force_discretization? : Bool,
) -> GeneralizedBlackScholesProcess raise @base.QlError {
  make_generalized_black_scholes_process(
    x0,
    dividend_yield,
    risk_free_rate,
    black_volatility,
    discretization,
    force_discretization.unwrap_or(false),
    None,
  )
}

///|
/// Constructs a process that uses the supplied local-volatility structure directly.
pub fn GeneralizedBlackScholesProcess::with_local_volatility(
  x0 : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  local_volatility : @observe.Handle[&@equityfx.LocalVolTermStructure],
) -> GeneralizedBlackScholesProcess raise @base.QlError {
  make_generalized_black_scholes_process(
    x0,
    dividend_yield,
    risk_free_rate,
    black_volatility,
    None,
    false,
    Some(local_volatility),
  )
}

///|
/// Protected C++ observer state exposed for process implementations.
pub fn GeneralizedBlackScholesProcess::base_1d(
  self : GeneralizedBlackScholesProcess,
) -> @processes.StochasticProcess1DBase {
  self.base_
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn base_1d(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for GeneralizedBlackScholesProcess with fn node(
  self,
) {
  self.base_1d().node()
}

///|
/// Publishes the shared process through StochasticProcess1D (D0236, K0056).
pub fn publish_generalized_black_scholes_process(
  process : GeneralizedBlackScholesProcess,
) -> Unit {
  generalized_black_scholes_process_slot.val = Some(process)
}

///|
let generalized_black_scholes_process_slot : Ref[
  GeneralizedBlackScholesProcess?,
] = Ref(None)

///|
/// Recovers a Black-Scholes process after erasing its one-dimensional type.
pub fn as_generalized_black_scholes_process(
  process : &@processes.StochasticProcess1D,
) -> GeneralizedBlackScholesProcess? {
  generalized_black_scholes_process_slot.val = None
  @processes.StochasticProcess1D::publish_self(process)
  let result = generalized_black_scholes_process_slot.val
  generalized_black_scholes_process_slot.val = None
  result
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn publish_self(
  self,
) {
  publish_generalized_black_scholes_process(self)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn publish_self(
  self,
) {
  publish_generalized_black_scholes_process(self.process)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn publish_self(
  self,
) {
  publish_generalized_black_scholes_process(self.process)
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn publish_self(
  self,
) {
  publish_generalized_black_scholes_process(self.process)
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn publish_self(
  self,
) {
  publish_generalized_black_scholes_process(self.process)
}

///|
/// Returns the current underlying value.
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn x0(
  self,
) raise @base.QlError {
  self.x0_.get().value()
}

///|
/// Returns the log-price drift using a short forward-rate interval.
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn drift(
  self,
  time,
  underlying,
) raise @base.QlError {
  let sigma = @processes.StochasticProcess1D::diffusion(self, time, underlying)
  let time1 = time + 0.0001
  @yield.YieldTermStructure::forward_rate_times(
    self.risk_free_rate_.get(),
    time,
    time1,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  ).rate() -
  @yield.YieldTermStructure::forward_rate_times(
    self.dividend_yield_.get(),
    time,
    time1,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  ).rate() -
  0.5 * sigma * sigma
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn diffusion(
  self,
  time,
  underlying,
) raise @base.QlError {
  self
  .local_volatility()
  .get()
  .local_vol_time(time, underlying, extrapolate=true)
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn apply(
  _,
  x0,
  dx,
) {
  x0 * @core_math.exp(dx)
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn expectation(
  self,
  time0,
  underlying,
  dt,
) raise @base.QlError {
  ignore(self.local_volatility())
  if self.is_strike_independent_ && !self.force_discretization_ {
    let risk_free = @yield.YieldTermStructure::forward_rate_times(
      self.risk_free_rate_.get(),
      time0,
      time0 + dt,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
      extrapolate=true,
    ).rate()
    let dividend = @yield.YieldTermStructure::forward_rate_times(
      self.dividend_yield_.get(),
      time0,
      time0 + dt,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
      extrapolate=true,
    ).rate()
    underlying * @core_math.exp(dt * (risk_free - dividend))
  } else {
    @base.ql_fail("not implemented")
  }
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn std_deviation(
  self,
  time0,
  underlying,
  dt,
) raise @base.QlError {
  ignore(self.local_volatility())
  if self.is_strike_independent_ && !self.force_discretization_ {
    @processes.StochasticProcess1D::variance(self, time0, underlying, dt).sqrt()
  } else {
    match self.base_.discretization {
      Some(discretization) =>
        discretization.diffusion(self, time0, underlying, dt)
      None => @base.ql_fail("stochastic process discretization is not set")
    }
  }
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn variance(
  self,
  time0,
  underlying,
  dt,
) raise @base.QlError {
  ignore(self.local_volatility())
  if self.is_strike_independent_ && !self.force_discretization_ {
    let black_volatility = self.black_volatility_.get()
    @equityfx.BlackVolTermStructure::black_variance_time(
      black_volatility,
      time0 + dt,
      0.01,
    ) -
    @equityfx.BlackVolTermStructure::black_variance_time(
      black_volatility, time0, 0.01,
    )
  } else {
    match self.base_.discretization {
      Some(discretization) =>
        discretization.variance(self, time0, underlying, dt)
      None => @base.ql_fail("stochastic process discretization is not set")
    }
  }
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn evolve(
  self,
  time0,
  underlying,
  dt,
  dw,
) raise @base.QlError {
  ignore(self.local_volatility())
  if self.is_strike_independent_ && !self.force_discretization_ {
    let variance = @processes.StochasticProcess1D::variance(
      self, time0, underlying, dt,
    )
    let risk_free = @yield.YieldTermStructure::forward_rate_times(
      self.risk_free_rate_.get(),
      time0,
      time0 + dt,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
      extrapolate=true,
    ).rate()
    let dividend = @yield.YieldTermStructure::forward_rate_times(
      self.dividend_yield_.get(),
      time0,
      time0 + dt,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
      extrapolate=true,
    ).rate()
    let drift = (risk_free - dividend) * dt - 0.5 * variance
    @processes.StochasticProcess1D::apply(
      self,
      underlying,
      variance.sqrt() * dw + drift,
    )
  } else {
    let discretization = match self.base_.discretization {
      Some(discretization) => discretization
      None => @base.ql_fail("stochastic process discretization is not set")
    }
    @processes.StochasticProcess1D::apply(
      self,
      underlying,
      discretization.drift(self, time0, underlying, dt) +
      @processes.StochasticProcess1D::std_deviation(self, time0, underlying, dt) *
      dw,
    )
  }
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn time(
  self,
  date,
) raise @base.QlError {
  let risk_free = self.risk_free_rate_.get()
  @curvebase.TermStructure::day_counter(risk_free).year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    date,
  )
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedBlackScholesProcess with fn update(
  self,
) {
  self.updated_ = false
  self.base_1d().process_base().node().touch()
}

///|
/// Returns the underlying quote handle.
pub fn GeneralizedBlackScholesProcess::state_variable(
  self : GeneralizedBlackScholesProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.x0_
}

///|
pub fn GeneralizedBlackScholesProcess::dividend_yield(
  self : GeneralizedBlackScholesProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.dividend_yield_
}

///|
pub fn GeneralizedBlackScholesProcess::risk_free_rate(
  self : GeneralizedBlackScholesProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.risk_free_rate_
}

///|
pub fn GeneralizedBlackScholesProcess::black_volatility(
  self : GeneralizedBlackScholesProcess,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  self.black_volatility_
}

///|
/// Lazily selects the local-volatility representation according to D0183.
pub fn GeneralizedBlackScholesProcess::local_volatility(
  self : GeneralizedBlackScholesProcess,
) -> @observe.Handle[&@equityfx.LocalVolTermStructure] raise @base.QlError {
  let input_revision = self.base_1d().node().verify()
  if self.updated_ && input_revision > self.local_volatility_revision_ {
    self.updated_ = false
  }
  if self.has_external_local_vol_ {
    match self.external_local_volatility_ {
      Some(local_volatility) => local_volatility
      None => @base.ql_fail("external local volatility is not set")
    }
  } else if !self.updated_ {
    self.is_strike_independent_ = true
    let black_volatility = self.black_volatility_.get()
    match black_volatility.as_black_constant_vol() {
      Some(constant_volatility) => {
        let underlying = self.x0_.get().value()
        let local_volatility : &@equityfx.LocalVolTermStructure = @equityfx.LocalConstantVol::new(
          @curvebase.TermStructure::reference_date(constant_volatility),
          @equityfx.BlackVolTermStructure::black_vol_time(
            constant_volatility, 0.0, underlying,
          ),
          @curvebase.TermStructure::day_counter(constant_volatility),
        )
        self.local_volatility_.link_to(Some(local_volatility))
        self.updated_ = true
        self.local_volatility_revision_ = input_revision
        self.local_volatility_
      }
      None =>
        match black_volatility.as_black_variance_curve() {
          Some(variance_curve) => {
            let curve : &@equityfx.BlackVarianceTermStructure = variance_curve
            let curve_handle = @observe.Handle::new(fn(
              linked_curve : &@equityfx.BlackVarianceTermStructure,
            ) {
              @observe.Observable::node(linked_curve)
            })
            curve_handle.link_to(Some(curve))
            let local_volatility : &@equityfx.LocalVolTermStructure = @equityfx.LocalVolCurve::new(
              curve_handle,
            )
            self.local_volatility_.link_to(Some(local_volatility))
            self.updated_ = true
            self.local_volatility_revision_ = input_revision
            self.local_volatility_
          }
          None => {
            let underlying = self.x0_.get().value()
            let local_volatility : &@equityfx.LocalVolTermStructure = @equityfx.LocalVolSurface::new(
              self.black_volatility_,
              self.risk_free_rate_,
              self.dividend_yield_,
              underlying,
            )
            self.local_volatility_.link_to(Some(local_volatility))
            self.updated_ = true
            self.is_strike_independent_ = false
            self.local_volatility_revision_ = input_revision
            self.local_volatility_
          }
        }
    }
  } else {
    self.local_volatility_
  }
}

///|
/// The zero-settlement FlatForward used by BlackScholesProcess. The moving
/// FlatForward constructor in the yield package requires an anchored date.
priv struct ZeroDividendYield {
  yield_base_ : @yield.YieldTermStructureBase
  calendar_ : @time.Calendar
  today_ : () -> @time.Date raise @base.QlError
  mut cached_reference_ : (UInt64, @time.Date)?
}

///|
fn ZeroDividendYield::new(
  today~ : () -> @time.Date raise @base.QlError = @time.Date::todays_date,
) -> ZeroDividendYield raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let yield_base = @yield.YieldTermStructureBase::new(day_counter~)
  yield_base.term_structure().node.register_with(@observe.Settings::node())
  let curve : ZeroDividendYield = {
    yield_base_: yield_base,
    calendar_: calendar,
    today_: today,
    cached_reference_: None,
  }
  // YieldTermStructure initializes its jump dates from referenceDate(),
  // including when the jump list is empty.
  yield_base.update_jumps(@curvebase.TermStructure::reference_date(curve))
  curve
}

///|
impl @observe.Observable for ZeroDividendYield with fn node(self) {
  self.yield_base_.term_structure().node
}

///|
impl @curvebase.TermStructure for ZeroDividendYield with fn base(self) {
  self.yield_base_.term_structure()
}

///|
impl @curvebase.TermStructure for ZeroDividendYield with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @curvebase.TermStructure for ZeroDividendYield with fn calendar(self) {
  self.calendar_
}

///|
impl @curvebase.TermStructure for ZeroDividendYield with fn settlement_days(_) raise @base.QlError {
  0
}

///|
impl @curvebase.TermStructure for ZeroDividendYield with fn reference_date(self) raise @base.QlError {
  let revision = self.yield_base_.term_structure().node.verify()
  if self.cached_reference_ is Some((cached_revision, date)) &&
    cached_revision == revision {
    return date
  }
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => (self.today_)()
  }
  let date = self.calendar_.advance(evaluation_date, 0, @time.Days)
  self.cached_reference_ = Some((revision, date))
  date
}

///|
impl @curvebase.TermStructure for ZeroDividendYield with fn update(self) {
  self.cached_reference_ = None
  self.yield_base_.term_structure().update()
  self.yield_base_.update_jumps(@curvebase.TermStructure::reference_date(self)) catch {
    _ => ()
  }
}

///|
impl @yield.YieldTermStructure for ZeroDividendYield with fn update(self) {
  @curvebase.TermStructure::update(self)
}

///|
impl @yield.YieldTermStructure for ZeroDividendYield with fn yield_base(self) {
  self.yield_base_
}

///|
impl @yield.YieldTermStructure for ZeroDividendYield with fn zero_yield_impl(
  _,
  _,
) raise @base.QlError {
  0.0
}

///|
/// Black-Scholes (1973) process with a zero dividend yield.
pub struct BlackScholesProcess {
  priv process : GeneralizedBlackScholesProcess
}

///|
pub fn BlackScholesProcess::new(
  x0 : @observe.Handle[&@quotes.Quote],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  discretization? : &@processes.StochasticProcess1DDiscretization,
  force_discretization? : Bool,
) -> BlackScholesProcess raise @base.QlError {
  let zero_yield = ZeroDividendYield::new()
  let dividend_yield : &@yield.YieldTermStructure = zero_yield
  let dividend_yield_handle = @observe.Handle::new(fn(
    structure : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(structure)
  })
  dividend_yield_handle.link_to(Some(dividend_yield))
  {
    process: GeneralizedBlackScholesProcess::new(
      x0,
      dividend_yield_handle,
      risk_free_rate,
      black_volatility,
      discretization?,
      force_discretization=force_discretization.unwrap_or(false),
    ),
  }
}

///|
pub impl @observe.Observable for BlackScholesProcess with fn node(self) {
  @observe.Observable::node(self.process)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn base_1d(
  self,
) {
  self.process.base_1d()
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn x0(self) raise {
  @processes.StochasticProcess1D::x0(self.process)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn drift(
  self,
  time,
  underlying,
) raise {
  @processes.StochasticProcess1D::drift(self.process, time, underlying)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn diffusion(
  self,
  time,
  underlying,
) raise {
  @processes.StochasticProcess1D::diffusion(self.process, time, underlying)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn expectation(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::expectation(
    self.process,
    time0,
    underlying,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn variance(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::variance(self.process, time0, underlying, dt)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn std_deviation(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::std_deviation(
    self.process,
    time0,
    underlying,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn evolve(
  self,
  time0,
  underlying,
  dt,
  dw,
) raise {
  @processes.StochasticProcess1D::evolve(
    self.process,
    time0,
    underlying,
    dt,
    dw,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn apply(
  self,
  underlying,
  dx,
) {
  @processes.StochasticProcess1D::apply(self.process, underlying, dx)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn time(
  self,
  date,
) raise {
  @processes.StochasticProcess1D::time(self.process, date)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesProcess with fn update(
  self,
) {
  @processes.StochasticProcess1D::update(self.process)
}

///|
pub fn BlackScholesProcess::state_variable(
  self : BlackScholesProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.process.state_variable()
}

///|
pub fn BlackScholesProcess::dividend_yield(
  self : BlackScholesProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.dividend_yield()
}

///|
pub fn BlackScholesProcess::risk_free_rate(
  self : BlackScholesProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.risk_free_rate()
}

///|
pub fn BlackScholesProcess::black_volatility(
  self : BlackScholesProcess,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  self.process.black_volatility()
}

///|
pub fn BlackScholesProcess::local_volatility(
  self : BlackScholesProcess,
) -> @observe.Handle[&@equityfx.LocalVolTermStructure] raise @base.QlError {
  self.process.local_volatility()
}

///|
/// Black-Scholes-Merton process with continuous dividend yield.
pub struct BlackScholesMertonProcess {
  priv process : GeneralizedBlackScholesProcess
}

///|
pub fn BlackScholesMertonProcess::new(
  x0 : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  discretization? : &@processes.StochasticProcess1DDiscretization,
  force_discretization? : Bool,
) -> BlackScholesMertonProcess raise @base.QlError {
  {
    process: GeneralizedBlackScholesProcess::new(
      x0,
      dividend_yield,
      risk_free_rate,
      black_volatility,
      discretization?,
      force_discretization=force_discretization.unwrap_or(false),
    ),
  }
}

///|
pub impl @observe.Observable for BlackScholesMertonProcess with fn node(self) {
  @observe.Observable::node(self.process)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn base_1d(
  self,
) {
  self.process.base_1d()
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn x0(
  self,
) raise {
  @processes.StochasticProcess1D::x0(self.process)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn drift(
  self,
  time,
  underlying,
) raise {
  @processes.StochasticProcess1D::drift(self.process, time, underlying)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn diffusion(
  self,
  time,
  underlying,
) raise {
  @processes.StochasticProcess1D::diffusion(self.process, time, underlying)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn expectation(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::expectation(
    self.process,
    time0,
    underlying,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn variance(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::variance(self.process, time0, underlying, dt)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn std_deviation(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::std_deviation(
    self.process,
    time0,
    underlying,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn evolve(
  self,
  time0,
  underlying,
  dt,
  dw,
) raise {
  @processes.StochasticProcess1D::evolve(
    self.process,
    time0,
    underlying,
    dt,
    dw,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn apply(
  self,
  underlying,
  dx,
) {
  @processes.StochasticProcess1D::apply(self.process, underlying, dx)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn time(
  self,
  date,
) raise {
  @processes.StochasticProcess1D::time(self.process, date)
}

///|
pub impl @processes.StochasticProcess1D for BlackScholesMertonProcess with fn update(
  self,
) {
  @processes.StochasticProcess1D::update(self.process)
}

///|
pub fn BlackScholesMertonProcess::state_variable(
  self : BlackScholesMertonProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.process.state_variable()
}

///|
pub fn BlackScholesMertonProcess::dividend_yield(
  self : BlackScholesMertonProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.dividend_yield()
}

///|
pub fn BlackScholesMertonProcess::risk_free_rate(
  self : BlackScholesMertonProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.risk_free_rate()
}

///|
pub fn BlackScholesMertonProcess::black_volatility(
  self : BlackScholesMertonProcess,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  self.process.black_volatility()
}

///|
pub fn BlackScholesMertonProcess::local_volatility(
  self : BlackScholesMertonProcess,
) -> @observe.Handle[&@equityfx.LocalVolTermStructure] raise @base.QlError {
  self.process.local_volatility()
}

///|
/// Black (1976) process for a forward or futures contract.
pub struct BlackProcess {
  priv process : GeneralizedBlackScholesProcess
}

///|
pub fn BlackProcess::new(
  x0 : @observe.Handle[&@quotes.Quote],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  discretization? : &@processes.StochasticProcess1DDiscretization,
  force_discretization? : Bool,
) -> BlackProcess raise @base.QlError {
  {
    process: GeneralizedBlackScholesProcess::new(
      x0,
      risk_free_rate,
      risk_free_rate,
      black_volatility,
      discretization?,
      force_discretization=force_discretization.unwrap_or(false),
    ),
  }
}

///|
pub impl @observe.Observable for BlackProcess with fn node(self) {
  @observe.Observable::node(self.process)
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn base_1d(self) {
  self.process.base_1d()
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn x0(self) raise {
  @processes.StochasticProcess1D::x0(self.process)
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn drift(
  self,
  time,
  underlying,
) raise {
  @processes.StochasticProcess1D::drift(self.process, time, underlying)
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn diffusion(
  self,
  time,
  underlying,
) raise {
  @processes.StochasticProcess1D::diffusion(self.process, time, underlying)
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn expectation(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::expectation(
    self.process,
    time0,
    underlying,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn variance(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::variance(self.process, time0, underlying, dt)
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn std_deviation(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::std_deviation(
    self.process,
    time0,
    underlying,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn evolve(
  self,
  time0,
  underlying,
  dt,
  dw,
) raise {
  @processes.StochasticProcess1D::evolve(
    self.process,
    time0,
    underlying,
    dt,
    dw,
  )
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn apply(
  self,
  underlying,
  dx,
) {
  @processes.StochasticProcess1D::apply(self.process, underlying, dx)
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn time(
  self,
  date,
) raise {
  @processes.StochasticProcess1D::time(self.process, date)
}

///|
pub impl @processes.StochasticProcess1D for BlackProcess with fn update(self) {
  @processes.StochasticProcess1D::update(self.process)
}

///|
pub fn BlackProcess::state_variable(
  self : BlackProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.process.state_variable()
}

///|
pub fn BlackProcess::dividend_yield(
  self : BlackProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.dividend_yield()
}

///|
pub fn BlackProcess::risk_free_rate(
  self : BlackProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.risk_free_rate()
}

///|
pub fn BlackProcess::black_volatility(
  self : BlackProcess,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  self.process.black_volatility()
}

///|
pub fn BlackProcess::local_volatility(
  self : BlackProcess,
) -> @observe.Handle[&@equityfx.LocalVolTermStructure] raise @base.QlError {
  self.process.local_volatility()
}

///|
/// Garman-Kohlhagen process for foreign exchange rates.
pub struct GarmanKohlagenProcess {
  priv process : GeneralizedBlackScholesProcess
}

///|
pub fn GarmanKohlagenProcess::new(
  x0 : @observe.Handle[&@quotes.Quote],
  foreign_risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  domestic_risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  discretization? : &@processes.StochasticProcess1DDiscretization,
  force_discretization? : Bool,
) -> GarmanKohlagenProcess raise @base.QlError {
  {
    process: GeneralizedBlackScholesProcess::new(
      x0,
      foreign_risk_free_rate,
      domestic_risk_free_rate,
      black_volatility,
      discretization?,
      force_discretization=force_discretization.unwrap_or(false),
    ),
  }
}

///|
pub impl @observe.Observable for GarmanKohlagenProcess with fn node(self) {
  @observe.Observable::node(self.process)
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn base_1d(
  self,
) {
  self.process.base_1d()
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn x0(
  self,
) raise {
  @processes.StochasticProcess1D::x0(self.process)
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn drift(
  self,
  time,
  underlying,
) raise {
  @processes.StochasticProcess1D::drift(self.process, time, underlying)
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn diffusion(
  self,
  time,
  underlying,
) raise {
  @processes.StochasticProcess1D::diffusion(self.process, time, underlying)
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn expectation(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::expectation(
    self.process,
    time0,
    underlying,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn variance(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::variance(self.process, time0, underlying, dt)
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn std_deviation(
  self,
  time0,
  underlying,
  dt,
) raise {
  @processes.StochasticProcess1D::std_deviation(
    self.process,
    time0,
    underlying,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn evolve(
  self,
  time0,
  underlying,
  dt,
  dw,
) raise {
  @processes.StochasticProcess1D::evolve(
    self.process,
    time0,
    underlying,
    dt,
    dw,
  )
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn apply(
  self,
  underlying,
  dx,
) {
  @processes.StochasticProcess1D::apply(self.process, underlying, dx)
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn time(
  self,
  date,
) raise {
  @processes.StochasticProcess1D::time(self.process, date)
}

///|
pub impl @processes.StochasticProcess1D for GarmanKohlagenProcess with fn update(
  self,
) {
  @processes.StochasticProcess1D::update(self.process)
}

///|
pub fn GarmanKohlagenProcess::state_variable(
  self : GarmanKohlagenProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.process.state_variable()
}

///|
pub fn GarmanKohlagenProcess::dividend_yield(
  self : GarmanKohlagenProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.dividend_yield()
}

///|
pub fn GarmanKohlagenProcess::risk_free_rate(
  self : GarmanKohlagenProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.risk_free_rate()
}

///|
pub fn GarmanKohlagenProcess::black_volatility(
  self : GarmanKohlagenProcess,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  self.process.black_volatility()
}

///|
pub fn GarmanKohlagenProcess::local_volatility(
  self : GarmanKohlagenProcess,
) -> @observe.Handle[&@equityfx.LocalVolTermStructure] raise @base.QlError {
  self.process.local_volatility()
}
