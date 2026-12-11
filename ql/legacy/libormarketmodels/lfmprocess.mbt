// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmprocess.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lfmprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// LIBOR forward model process using a rolling forward measure and predictor-corrector step.
pub struct LiborForwardModelProcess {
  priv base : @processes.StochasticProcessBase
  priv size_ : Int32
  priv index_ : @indexes.IborIndex
  priv mut lfm_parameter : &LfmCovarianceParameterization?
  priv initial_values : @linear_algebra.QlArray
  priv fixing_times : Array[Double]
  priv fixing_dates : Array[@time.Date]
  priv accrual_start_times : Array[Double]
  priv accrual_end_times : Array[Double]
  priv accrual_periods : Array[Double]
}

///|
pub fn LiborForwardModelProcess::new(
  size : Int32,
  index : @indexes.IborIndex,
) -> Self raise @base.QlError {
  // An empty leg would make flows[0] undefined in the upstream constructor (D0317).
  @base.ql_require(
    size > 0,
    "LiborForwardModelProcess requires at least one cash flow",
  )
  let base = @processes.StochasticProcessBase::new(
    discretization=Some(@processes_core.EulerDiscretization::new()),
  )
  let self = {
    base,
    size_: size,
    index_: index,
    lfm_parameter: None,
    initial_values: @linear_algebra.QlArray::new(size),
    fixing_times: Array::make(size, 0.0),
    fixing_dates: Array::make(size, Default::default()),
    accrual_start_times: Array::make(size, 0.0),
    accrual_end_times: Array::make(size, 0.0),
    accrual_periods: Array::make(size, 0.0),
  }
  let day_counter = @indexes.InterestRateIndex::day_counter(index)
  let flows = self.cashFlows()
  @base.ql_require(size == flows.length(), "wrong number of cashflows")
  let settlement = @curvebase.TermStructure::reference_date(
    index.forwarding_term_structure().get(),
  )
  let first_flow = flows[0]
  let first_coupon = @coupons_swaps.as_ibor_coupon(first_flow)
  let start_date = match first_coupon {
    Some(coupon) => @coupons_swaps.IborCoupon::fixingDate(coupon)
    None => @base.ql_fail("cash flow is not an IborCoupon")
  }
  for i in 0..<size {
    let coupon = @coupons_swaps.as_ibor_coupon(flows[i])
    match coupon {
      Some(coupon) => {
        @base.ql_require(
          @observe.Event::date(coupon) == @core.Coupon::accrual_end_date(coupon),
          "irregular coupon types are not suppported",
        )
        self.initial_values.set(i, @core.Coupon::rate(coupon))
        self.accrual_periods[i] = @core.Coupon::accrual_period(coupon)
        self.fixing_dates[i] = @coupons_swaps.IborCoupon::fixingDate(coupon)
        self.fixing_times[i] = day_counter.year_fraction(
          start_date,
          self.fixing_dates[i],
        )
        self.accrual_start_times[i] = day_counter.year_fraction(
          settlement,
          @core.Coupon::accrual_start_date(coupon),
        )
        self.accrual_end_times[i] = day_counter.year_fraction(
          settlement,
          @core.Coupon::accrual_end_date(coupon),
        )
      }
      None => @base.ql_fail("cash flow is not an IborCoupon")
    }
  }
  self
}

///|
pub impl @observe.Observable for LiborForwardModelProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn base(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn size(
  self,
) {
  self.size_
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn factors(
  self,
) {
  try! self.factors_checked()
}

///|
/// Checked form of the non-raising StochasticProcess slot, per K0059 and D0317.
pub fn LiborForwardModelProcess::factors_checked(
  self : Self,
) -> Int32 raise @base.QlError {
  LfmCovarianceParameterization::factors(self.require_covar_parameter())
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn initial_values(
  self,
) raise @base.QlError {
  self.initial_values.copy()
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn drift(
  self,
  time,
  state,
) raise @base.QlError {
  let parameter = self.require_covar_parameter()
  let covariance = LfmCovarianceParameterization::covariance(
    parameter, time, state,
  )
  let result = @linear_algebra.QlArray::new(self.size_)
  let m = LiborForwardModelProcess::nextIndexReset(self, time)
  let m1 = @linear_algebra.QlArray::new(self.size_)
  @base.ql_require(
    m == self.size_ || state.length() >= self.size_,
    "state too short in drift",
  )
  for k in m..<self.size_ {
    let y = self.accrual_periods[k] * state[k]
    m1.set(k, y / (1.0 + y))
    let mut sum = 0.0
    for j in m..<=k {
      sum += m1[j] * covariance.get_checked(j, k)
    }
    result.set(k, sum - 0.5 * covariance.get_checked(k, k))
  }
  result
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn diffusion(
  self,
  time,
  state,
) raise @base.QlError {
  LfmCovarianceParameterization::diffusion(
    self.require_covar_parameter(),
    time,
    state,
  )
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn covariance(
  self,
  time,
  state,
  dt,
) raise @base.QlError {
  LfmCovarianceParameterization::covariance(
    self.require_covar_parameter(),
    time,
    state,
  ).mul_scalar(dt)
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn apply(
  self,
  x0,
  dx,
) raise @base.QlError {
  @base.ql_require(
    x0.length() >= self.size_ && dx.length() >= self.size_,
    "incompatible array sizes",
  )
  let result = @linear_algebra.QlArray::new(self.size_)
  for k in 0..<self.size_ {
    result.set(k, x0[k] * @core_math.exp(dx[k]))
  }
  result
}

///|
pub impl @processes.StochasticProcess for LiborForwardModelProcess with fn evolve(
  self,
  time0,
  x0,
  dt,
  dw,
) raise @base.QlError {
  let parameter = self.require_covar_parameter()
  let m = LiborForwardModelProcess::nextIndexReset(self, time0)
  let sqrt_dt = dt.sqrt()
  let result = x0.copy()
  let diffusion = LfmCovarianceParameterization::diffusion(parameter, time0, x0)
  let covariance = LfmCovarianceParameterization::covariance(
    parameter, time0, x0,
  )
  let m1 = @linear_algebra.QlArray::new(self.size_)
  let m2 = @linear_algebra.QlArray::new(self.size_)
  @base.ql_require(
    m == self.size_ ||
    (x0.length() >= self.size_ && dw.length() >= diffusion.columns()),
    "incompatible array sizes in evolve",
  )
  for k in m..<self.size_ {
    let y = self.accrual_periods[k] * x0[k]
    m1.set(k, y / (1.0 + y))
    let mut drift0 = 0.0
    for j in m..<=k {
      drift0 += m1[j] * covariance.get_checked(j, k)
    }
    drift0 = (drift0 - 0.5 * covariance.get_checked(k, k)) * dt
    let mut random = 0.0
    for j in 0..<diffusion.columns() {
      random += diffusion.get_checked(k, j) * dw[j]
    }
    random *= sqrt_dt
    let predicted = y * @core_math.exp(drift0 + random)
    m2.set(k, predicted / (1.0 + predicted))
    let mut drift1 = 0.0
    for j in m..<=k {
      drift1 += m2[j] * covariance.get_checked(j, k)
    }
    drift1 = (drift1 - 0.5 * covariance.get_checked(k, k)) * dt
    result.set(k, x0[k] * @core_math.exp(0.5 * (drift0 + drift1) + random))
  }
  result
}

///|
fn LiborForwardModelProcess::require_covar_parameter(
  self : LiborForwardModelProcess,
) -> &LfmCovarianceParameterization raise @base.QlError {
  match self.lfm_parameter {
    Some(parameter) => parameter
    // A null lfmParam_ dereference in the upstream process is undefined (D0317).
    None =>
      @base.ql_fail(
        "LiborForwardModelProcess covariance parameterization not set",
      )
  }
}

///|
pub fn LiborForwardModelProcess::index(
  self : LiborForwardModelProcess,
) -> @indexes.IborIndex {
  self.index_
}

///|
pub fn LiborForwardModelProcess::cashFlows(
  self : LiborForwardModelProcess,
  amount~ : Double = 1.0,
) -> Array[&@core.CashFlow] raise @base.QlError {
  let reference_date = @curvebase.TermStructure::reference_date(
    self.index_.forwarding_term_structure().get(),
  )
  let tenor = @indexes.InterestRateIndex::tenor(self.index_)
  let end_date = @time.Date::add_period(
    reference_date,
    @time.Period::new(tenor.length() * self.size_, tenor.units()),
  )
  let convention = @indexes.IborIndex::business_day_convention(self.index_)
  let schedule = @schedules.Schedule::new(
    reference_date,
    end_date,
    tenor,
    @indexes.InterestRateIndex::fixing_calendar(self.index_),
    convention,
    convention,
    @time.DateGeneration::Forward,
    false,
  )
  @coupons_swaps.IborLeg::new(schedule, self.index_)
  .with_notional(amount)
  .with_payment_day_counter(
    @indexes.InterestRateIndex::day_counter(self.index_),
  )
  .with_payment_adjustment(convention)
  .with_fixing_days(@indexes.InterestRateIndex::fixing_days(self.index_))
  .build()
}

///|
pub fn LiborForwardModelProcess::setCovarParam(
  self : LiborForwardModelProcess,
  parameter : &LfmCovarianceParameterization?,
) -> Unit {
  self.lfm_parameter = parameter
}

///|
pub fn LiborForwardModelProcess::covarParam(
  self : LiborForwardModelProcess,
) -> &LfmCovarianceParameterization? {
  self.lfm_parameter
}

///|
pub fn LiborForwardModelProcess::nextIndexReset(
  self : LiborForwardModelProcess,
  time : Double,
) -> Int32 {
  lfm_upper_bound(self.fixing_times, self.fixing_times.length(), time)
}

///|
fn lfm_upper_bound(times : Array[Double], end : Int32, time : Double) -> Int32 {
  let mut first = 0
  let mut last = end
  while first < last {
    let middle = first + (last - first) / 2
    if time < times[middle] {
      last = middle
    } else {
      first = middle + 1
    }
  }
  first
}

///|
pub fn LiborForwardModelProcess::fixingTimes(
  self : LiborForwardModelProcess,
) -> Array[Double] {
  self.fixing_times.copy()
}

///|
pub fn LiborForwardModelProcess::fixingDates(
  self : LiborForwardModelProcess,
) -> Array[@time.Date] {
  self.fixing_dates.copy()
}

///|
pub fn LiborForwardModelProcess::accrualStartTimes(
  self : LiborForwardModelProcess,
) -> Array[Double] {
  self.accrual_start_times.copy()
}

///|
pub fn LiborForwardModelProcess::accrualEndTimes(
  self : LiborForwardModelProcess,
) -> Array[Double] {
  self.accrual_end_times.copy()
}

///|
pub fn LiborForwardModelProcess::discountBond(
  self : LiborForwardModelProcess,
  rates : Array[Double],
) -> Array[Double] raise @base.QlError {
  @base.ql_require(
    rates.length() >= self.size_,
    "too few rates in discountBond",
  )
  let result = Array::make(self.size_, 0.0)
  result[0] = 1.0 / (1.0 + rates[0] * self.accrual_periods[0])
  for i in 1..<self.size_ {
    result[i] = result[i - 1] / (1.0 + rates[i] * self.accrual_periods[i])
  }
  result
}
