// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/gaussian1dmodel.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/gaussian1dmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2015 Peter Caspers
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Protected state shared by derived Gaussian models.
pub struct Gaussian1dModelBase {
  priv curve_base : @models.TermStructureConsistentModelBase
  priv lazy_base : @observe.LazyObjectBase
  priv mut process : &@processes.StochasticProcess1D?
  priv mut evaluation_date : @time.Date
  priv mut enforces_todays_historic_fixings : Bool
  priv swap_cache : Map[
    (String, Int32, Int32, String),
    @coupons_swaps.VanillaSwap,
  ]
}

///|
/// Maps the protected C++ constructor. Derived models register with the curve
/// when their calculations depend on it.
pub fn Gaussian1dModelBase::new(
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let lazy_base = @observe.LazyObjectBase::new()
  lazy_base.node().register_with(@observe.Settings::node())
  {
    curve_base: @models.TermStructureConsistentModelBase::new(curve),
    lazy_base,
    process: None,
    evaluation_date: @base.null(),
    enforces_todays_historic_fixings: false,
    swap_cache: {},
  }
}

///|
pub fn Gaussian1dModelBase::term_structure_base(
  self : Self,
) -> @models.TermStructureConsistentModelBase {
  self.curve_base
}

///|
pub fn Gaussian1dModelBase::lazy_object_base(
  self : Self,
) -> @observe.LazyObjectBase {
  self.lazy_base
}

///|
/// Access to the protected C++ stateProcess_ field for derived models.
pub fn Gaussian1dModelBase::set_state_process(
  self : Self,
  process : &@processes.StochasticProcess1D?,
) -> Unit {
  self.process = process
}

///|
/// Access to the protected C++ evaluationDate_ field.
pub fn Gaussian1dModelBase::evaluation_date(self : Self) -> @time.Date {
  self.evaluation_date
}

///|
/// Access to the protected C++ enforcesTodaysHistoricFixings_ field.
pub fn Gaussian1dModelBase::enforces_todays_historic_fixings(
  self : Self,
) -> Bool {
  self.enforces_todays_historic_fixings
}

///|
/// Derived LazyObjectBehavior implementations delegate to this protected
/// calculation to refresh the model's settings snapshot.
pub fn Gaussian1dModelBase::perform_calculations(
  self : Self,
) -> Unit raise @base.QlError {
  let settings = @observe.Settings::current()
  self.evaluation_date = match settings.evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  self.enforces_todays_historic_fixings = settings.enforces_todays_historic_fixings()
}

///|
/// The state y is standardized. Conditional variance must be independent of x.
/// Derived models implement the protected pricing hooks and delegate their
/// term structure, observable node and lazy calculation to Gaussian1dModelBase.
pub(open) trait Gaussian1dModel: @models.TermStructureConsistentModel + @observe.LazyObjectBehavior {
  fn gaussian1d_base(Self) -> Gaussian1dModelBase
  fn numeraire_impl(
    Self,
    Double,
    Double,
    @observe.Handle[&@yield.YieldTermStructure],
  ) -> Double raise
  fn zerobond_impl(
    Self,
    Double,
    Double,
    Double,
    @observe.Handle[&@yield.YieldTermStructure],
  ) -> Double raise
}

///|
/// Maps the protected C++ generateArguments method.
pub fn Gaussian1dModelBase::generate_arguments(
  self : Self,
  model : &Gaussian1dModel,
) -> Unit raise {
  @observe.LazyObjectBehavior::calculate(model)
  let calculated = self.lazy_base.is_calculated()
  self.lazy_base.node().touch()
  if calculated {
    self.lazy_base.set_calculated(true)
  }
}

///|
pub fn &Gaussian1dModel::state_process(
  self : &Gaussian1dModel,
) -> &@processes.StochasticProcess1D raise @base.QlError {
  require_gaussian_input(
    self.gaussian1d_base().process,
    "state process not set",
  )
}

///|
fn empty_gaussian_curve() -> @observe.Handle[&@yield.YieldTermStructure] {
  @observe.Handle::new(curve => @observe.Observable::node(curve))
}

///|
fn[T] require_gaussian_input(
  input : T?,
  message : String,
) -> T raise @base.QlError {
  @base.ql_require(input is Some(_), message)
  input.unwrap()
}

///|
pub fn &Gaussian1dModel::numeraire(
  self : &Gaussian1dModel,
  time : Double,
  y~ : Double = 0.0,
  yts~ : @observe.Handle[&@yield.YieldTermStructure] = empty_gaussian_curve(),
) -> Double raise {
  self.numeraire_impl(time, y, yts)
}

///|
pub fn &Gaussian1dModel::zerobond(
  self : &Gaussian1dModel,
  maturity : Double,
  time~ : Double = 0.0,
  y~ : Double = 0.0,
  yts~ : @observe.Handle[&@yield.YieldTermStructure] = empty_gaussian_curve(),
) -> Double raise {
  self.zerobond_impl(maturity, time, y, yts)
}

///|
pub fn &Gaussian1dModel::numeraire_date(
  self : &Gaussian1dModel,
  reference_date : @time.Date,
  y~ : Double = 0.0,
  yts~ : @observe.Handle[&@yield.YieldTermStructure] = empty_gaussian_curve(),
) -> Double raise {
  let curve = @models.TermStructureConsistentModel::term_structure(self).get()
  let time = @curvebase.TermStructure::time_from_reference(
    curve, reference_date,
  )
  self.numeraire(time, y~, yts~)
}

///|
pub fn &Gaussian1dModel::zerobond_date(
  self : &Gaussian1dModel,
  maturity : @time.Date,
  reference_date~ : @time.Date = @base.null(),
  y~ : Double = 0.0,
  yts~ : @observe.Handle[&@yield.YieldTermStructure] = empty_gaussian_curve(),
) -> Double raise {
  let curve = @models.TermStructureConsistentModel::term_structure(self).get()
  let maturity_time = @curvebase.TermStructure::time_from_reference(
    curve, maturity,
  )
  let time = if @base.is_null(reference_date) {
    0.0
  } else {
    @curvebase.TermStructure::time_from_reference(curve, reference_date)
  }
  self.zerobond(maturity_time, time~, y~, yts~)
}

///|
fn Gaussian1dModelBase::uses_historical_fixing(
  self : Self,
  fixing : @time.Date,
) -> Bool {
  fixing < self.evaluation_date ||
  (fixing == self.evaluation_date && self.enforces_todays_historic_fixings)
}

///|
pub fn &Gaussian1dModel::forward_rate(
  self : &Gaussian1dModel,
  fixing : @time.Date,
  reference_date~ : @time.Date = @base.null(),
  y~ : Double = 0.0,
  ibor_index? : @indexes.IborIndex,
) -> Double raise {
  let index = require_gaussian_input(ibor_index, "no ibor index given")
  @observe.LazyObjectBehavior::calculate(self)
  if self.gaussian1d_base().uses_historical_fixing(fixing) {
    return @indexes.InterestRateIndex::fixing(index, fixing)
  }
  let yts = index.ibor_base().term_structure_
  let value_date = index.value_date(fixing)
  let end_date = @indexes.InterestRateIndex::fixing_calendar(index).advance_period(
    value_date,
    @indexes.InterestRateIndex::tenor(index),
    convention=index.business_day_convention(),
    end_of_month=index.end_of_month(),
  )
  let accrual = @indexes.InterestRateIndex::day_counter(index).year_fraction(
    value_date, end_date,
  )
  let start_bond = self.zerobond_date(value_date, reference_date~, y~, yts~)
  let end_bond = self.zerobond_date(end_date, reference_date~, y~, yts~)
  (start_bond - end_bond) / (accrual * end_bond)
}

///|
pub fn &Gaussian1dModel::compounded_rate(
  self : &Gaussian1dModel,
  coupon : @coupons_swaps.OvernightIndexedCoupon,
  reference_date~ : @time.Date = @base.null(),
  y~ : Double = 0.0,
  yts~ : @observe.Handle[&@yield.YieldTermStructure] = empty_gaussian_curve(),
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  let rate_dates = if coupon.applyObservationShift() &&
    @coupons_swaps.FloatingRateCoupon::fixingDays(coupon) > 0 {
    coupon.valueDates()
  } else {
    coupon.interestDates()
  }
  let rate_start = rate_dates[0]
  let rate_end = rate_dates[rate_dates.length() - 1]
  let index = @coupons_swaps.FloatingRateCoupon::index(coupon)
  let accrual = @indexes.InterestRateIndex::day_counter(index).year_fraction(
    rate_start, rate_end,
  )
  let projection_curve = if yts.empty() {
    @models.TermStructureConsistentModel::term_structure(self)
  } else {
    yts
  }
  let compounding = if rate_start < reference_date {
    let curve = projection_curve.get()
    curve.discount(rate_start, extrapolate=true) /
    curve.discount(reference_date, extrapolate=true)
  } else {
    self.zerobond_date(rate_start, reference_date~, y~, yts~)
  }
  (compounding / self.zerobond_date(rate_end, reference_date~, y~, yts~) - 1.0) /
  accrual
}

///|
fn gaussian_swap_ibor(
  index : &@coupons_swaps.SwapIndex,
) -> @indexes.IborIndex raise @base.QlError {
  match index.iborIndex() {
    Some(ibor) => ibor
    // D0329, K0078. C++ passes the overnight index as Ibor to the regular
    // SwapIndex constructor. Some MoonBit indices have no Ibor representation.
    None => @base.ql_fail("SwapIndex tenor clone requires an Ibor index")
  }
}

///|
/// QuantLib v1.44 ql/indexes/swapindex.cpp:155-178 constructs a regular
/// SwapIndex for a tenor clone, including when the source index is derived.
fn clone_swap_index_with_tenor(
  index : &@coupons_swaps.SwapIndex,
  tenor : @time.Period,
) -> &@coupons_swaps.SwapIndex raise @base.QlError {
  let discounting = if index.exogenousDiscount() {
    Some(index.discountingTermStructure())
  } else {
    None
  }
  let cloned : &@coupons_swaps.SwapIndex = @coupons_swaps.SwapIndexBase::new(
    @indexes.InterestRateIndex::family_name(index),
    tenor,
    @indexes.InterestRateIndex::fixing_days(index),
    @indexes.InterestRateIndex::currency(index),
    @indexes.InterestRateIndex::fixing_calendar(index),
    index.fixedLegTenor(),
    index.fixedLegConvention(),
    @indexes.InterestRateIndex::day_counter(index),
    gaussian_swap_ibor(index),
    discounting?,
  )
  cloned
}

///|
/// Maps the protected C++ underlyingSwap method.
pub fn Gaussian1dModelBase::underlying_swap(
  self : Self,
  index : &@coupons_swaps.SwapIndex,
  fixing : @time.Date,
  tenor : @time.Period,
) -> @coupons_swaps.VanillaSwap raise @base.QlError {
  let key = (
    @indexes.InterestRateIndex::name(index),
    fixing.serial_number(),
    tenor.length(),
    Show::to_string(tenor.units()),
  )
  match self.swap_cache.get(key) {
    Some(swap) => swap
    None => {
      let swap = clone_swap_index_with_tenor(index, tenor).underlying_vanilla_swap(
        fixing,
      )
      self.swap_cache[key] = swap
      swap
    }
  }
}

///|
pub fn &Gaussian1dModel::swap_annuity(
  self : &Gaussian1dModel,
  fixing : @time.Date,
  tenor : @time.Period,
  reference_date~ : @time.Date = @base.null(),
  y~ : Double = 0.0,
  swap_index? : &@coupons_swaps.SwapIndex,
) -> Double raise {
  let index = require_gaussian_input(swap_index, "no swap index given")
  @observe.LazyObjectBehavior::calculate(self)
  let yts = index.discountingTermStructure()
  let swap = self.gaussian1d_base().underlying_swap(index, fixing, tenor)
  let schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap)
  let convention = @swapbase.FixedVsFloatingSwap::payment_convention(swap)
  let day_counter = @indexes.InterestRateIndex::day_counter(index)
  let mut annuity = 0.0
  for j in 1..<schedule.size() {
    let payment_date = schedule.calendar().adjust(schedule.date(j), convention~)
    let discount = self.zerobond_date(payment_date, reference_date~, y~, yts~)
    annuity += discount *
      day_counter.year_fraction(schedule.date(j - 1), schedule.date(j))
  }
  annuity
}

///|
pub fn &Gaussian1dModel::swap_rate(
  self : &Gaussian1dModel,
  fixing : @time.Date,
  tenor : @time.Period,
  reference_date~ : @time.Date = @base.null(),
  y~ : Double = 0.0,
  swap_index? : &@coupons_swaps.SwapIndex,
) -> Double raise {
  let index = require_gaussian_input(swap_index, "no swap index given")
  @observe.LazyObjectBehavior::calculate(self)
  let base = self.gaussian1d_base()
  if base.uses_historical_fixing(fixing) {
    return @indexes.InterestRateIndex::fixing(index, fixing)
  }
  let forwarding = gaussian_swap_ibor(index).ibor_base().term_structure_
  let discounting = index.discountingTermStructure()
  let swap = base.underlying_swap(index, fixing, tenor)
  let fixed_schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap)
  // The C++ dynamic cast tests the original index, before the tenor clone.
  let floating_schedule = if index.as_overnight_indexed_swap_index() is Some(_) {
    fixed_schedule
  } else {
    @swapbase.FixedVsFloatingSwap::floating_schedule(swap)
  }
  let convention = @swapbase.FixedVsFloatingSwap::payment_convention(swap)
  let annuity = self.swap_annuity(
    fixing,
    tenor,
    reference_date~,
    y~,
    swap_index=index,
  )
  let mut float_leg = 0.0
  if forwarding.empty() && discounting.empty() {
    float_leg = self.zerobond_date(fixed_schedule.front(), reference_date~, y~) -
      self.zerobond_date(
        fixed_schedule.calendar().adjust(fixed_schedule.back(), convention~),
        reference_date~,
        y~,
      )
  } else {
    for i in 1..<floating_schedule.size() {
      let start = floating_schedule.date(i - 1)
      let end = floating_schedule.date(i)
      let projected = self.zerobond_date(
          start,
          reference_date~,
          y~,
          yts=forwarding,
        ) /
        self.zerobond_date(end, reference_date~, y~, yts=forwarding) -
        1.0
      let payment = floating_schedule.calendar().adjust(end, convention~)
      float_leg += projected *
        self.zerobond_date(payment, reference_date~, y~, yts=discounting)
    }
  }
  float_leg / annuity
}

///|
pub fn gaussian_polynomial_integral(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
  y0 : Double,
  y1 : Double,
) -> Double {
  let aa = 4.0 * a
  let ba = 2.0 * @base.M_SQRT2 * b
  let ca = 2.0 * c
  let da = @base.M_SQRT2 * d
  let primitive = (x : Double) => {
    0.125 * (3.0 * aa + 2.0 * ca + 4.0 * e) * @ql_math.erf(x) -
    1.0 /
    (4.0 * @base.M_SQRTPI) *
    @math.exp(-x * x) *
    (
      2.0 * aa * x * x * x +
      3.0 * aa * x +
      2.0 * ba * (x * x + 1.0) +
      2.0 * ca * x +
      2.0 * da
    )
  }
  primitive(y1 * @base.M_SQRT1_2) - primitive(y0 * @base.M_SQRT1_2)
}

///|
pub fn gaussian_shifted_polynomial_integral(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  e : Double,
  h : Double,
  x0 : Double,
  x1 : Double,
) -> Double {
  gaussian_polynomial_integral(
    a,
    -4.0 * a * h + b,
    6.0 * a * h * h - 3.0 * b * h + c,
    -4.0 * a * h * h * h + 3.0 * b * h * h - 2.0 * c * h + d,
    a * h * h * h * h - b * h * h * h + c * h * h - d * h + e,
    x0,
    x1,
  )
}

///|
pub fn &Gaussian1dModel::y_grid(
  self : &Gaussian1dModel,
  std_devs : Double,
  grid_points : Int32,
  maturity~ : Double = 1.0,
  time~ : Double = 0.0,
  y~ : Double = 0.0,
) -> @linear_algebra.QlArray raise @base.QlError {
  let process = self.state_process()
  let result = @linear_algebra.QlArray::new(2 * grid_points + 1)
  let unconditional_std_dev = process.std_deviation(0.0, 0.0, maturity)
  let unconditional_mean = process.expectation(0.0, 0.0, maturity)
  let (conditional_std_dev, conditional_mean) = if time < @base.QL_EPSILON {
    (unconditional_std_dev, unconditional_mean)
  } else {
    let state_std_dev = process.std_deviation(0.0, 0.0, time)
    let conditional_std_dev = process.std_deviation(time, 0.0, maturity - time)
    let state_mean = process.expectation(0.0, 0.0, time)
    let x = y * state_std_dev + state_mean
    (conditional_std_dev, process.expectation(time, x, maturity - time))
  }
  let step = std_devs / grid_points.to_double()
  for i in 0..<result.length() {
    let offset = (i - grid_points).to_double()
    result[i] = (
        conditional_mean +
        conditional_std_dev * offset * step -
        unconditional_mean
      ) /
      unconditional_std_dev
  }
  result
}

///|
pub fn &Gaussian1dModel::zerobond_option(
  self : &Gaussian1dModel,
  option_type : @valuation.OptionType,
  expiry : @time.Date,
  value_date : @time.Date,
  maturity : @time.Date,
  strike : Double,
  reference_date~ : @time.Date = @base.null(),
  y~ : Double = 0.0,
  yts~ : @observe.Handle[&@yield.YieldTermStructure] = empty_gaussian_curve(),
  y_std_devs~ : Double = 7.0,
  y_grid_points~ : Int32 = 64,
  extrapolate_payoff~ : Bool = true,
  flat_payoff_extrapolation~ : Bool = false,
) -> Double raise {
  @observe.LazyObjectBehavior::calculate(self)
  let curve = @models.TermStructureConsistentModel::term_structure(self).get()
  let fixing_time = @curvebase.TermStructure::time_from_reference(curve, expiry)
  let reference_time = if @base.is_null(reference_date) {
    0.0
  } else {
    @curvebase.TermStructure::time_from_reference(curve, reference_date)
  }
  let yg = self.y_grid(
    y_std_devs,
    y_grid_points,
    maturity=fixing_time,
    time=reference_time,
    y~,
  )
  let z = self.y_grid(y_std_devs, y_grid_points).iter().collect()
  let p = Array::make(yg.length(), 0.0)
  let sign = if option_type == @valuation.Call { 1.0 } else { -1.0 }
  for i in 0..<yg.length() {
    let state = yg[i]
    let value_discount = self.zerobond_date(
      value_date,
      reference_date=expiry,
      y=state,
      yts~,
    )
    let discount = self.zerobond_date(
        maturity,
        reference_date=expiry,
        y=state,
        yts~,
      ) /
      value_discount
    let payoff = sign * (discount - strike)
    let positive_payoff = if payoff < 0.0 { 0.0 } else { payoff }
    p[i] = positive_payoff /
      self.numeraire(fixing_time, y=state, yts~) *
      value_discount
  }
  let payoff = @interpolations.CubicInterpolation::new(
    z,
    p,
    approximation=@interpolations.Spline,
    monotonic=true,
    left_condition=@interpolations.Lagrange,
    right_condition=@interpolations.Lagrange,
  )
  let a = payoff.a_coefficients()
  let b = payoff.b_coefficients()
  let c = payoff.c_coefficients()
  let integrate = (i, left, right) => {
    gaussian_shifted_polynomial_integral(
      0.0,
      c[i],
      b[i],
      a[i],
      p[i],
      z[i],
      left,
      right,
    )
  }
  let last = z.length() - 1
  let mut price = 0.0
  for i in 0..<last {
    price += integrate(i, z[i], z[i + 1])
  }
  if extrapolate_payoff {
    if flat_payoff_extrapolation {
      // QuantLib uses the penultimate payoff for the flat right tail.
      price += gaussian_shifted_polynomial_integral(
        0.0,
        0.0,
        0.0,
        0.0,
        p[last - 1],
        z[last - 1],
        z[last],
        100.0,
      )
      price += gaussian_shifted_polynomial_integral(
        0.0,
        0.0,
        0.0,
        0.0,
        p[0],
        z[0],
        -100.0,
        z[0],
      )
    } else if option_type == @valuation.Call {
      price += integrate(last - 1, z[last], 100.0)
    } else {
      price += integrate(0, -100.0, z[0])
    }
  }
  self.numeraire(reference_time, y~, yts~) * price
}
