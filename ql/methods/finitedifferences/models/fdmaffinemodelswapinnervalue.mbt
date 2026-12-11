// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmaffinemodelswapinnervalue.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmaffinemodelswapinnervalue.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// State extraction supported by the QuantLib Hull-White and G2 specializations.
pub(open) trait FdmAffineModelState: @affine_models.AffineModel {
  fn state(Self, Double, @grid.FdmLinearOpIterator, &@grid.FdmMesher, Int32) -> @linear_algebra.QlArray raise
  fn term_structure(Self) -> &@yield.YieldTermStructure raise @base.QlError
}

///|
pub impl FdmAffineModelState for @onefactormodels.HullWhite with fn state(
  self,
  t,
  iter,
  mesher,
  direction,
) raise {
  let dynamics = @shortrate.OneFactorModel::dynamics(self)
  let state = @linear_algebra.QlArray::new(1)
  state[0] = dynamics.short_rate(
    t,
    @grid.FdmMesher::location(mesher, iter, direction),
  )
  state
}

///|
pub impl FdmAffineModelState for @onefactormodels.HullWhite with fn term_structure(
  self,
) raise @base.QlError {
  @affine_models.TermStructureConsistentModel::term_structure(self).get()
}

///|
pub impl FdmAffineModelState for @twofactormodels.G2 with fn state(
  _self,
  _t,
  iter,
  mesher,
  direction,
) {
  let state = @linear_algebra.QlArray::new(2)
  state[0] = @grid.FdmMesher::location(mesher, iter, direction)
  state[1] = @grid.FdmMesher::location(mesher, iter, direction + 1)
  state
}

///|
pub impl FdmAffineModelState for @twofactormodels.G2 with fn term_structure(
  self,
) raise @base.QlError {
  @affine_models.TermStructureConsistentModel::term_structure(self).get()
}

///|
priv struct FdmAffineSwapCurves {
  exercise_date : @time.Date
  discount : FdmAffineModelTermStructure
  forward : FdmAffineModelTermStructure
}

///|
pub struct FdmAffineModelSwapInnerValue[M] {
  priv dis_model : M
  priv fwd_model : M
  priv swap : &@swapbase.FixedVsFloatingSwap
  priv exercise_dates : @sorted_map.SortedMap[Double, @time.Date]
  priv mesher : &@grid.FdmMesher
  priv direction : Int32
  priv fwd_ts : @observe.Handle[&@yield.YieldTermStructure]
  priv mut curves : FdmAffineSwapCurves?
}

///|
pub fn[M : FdmAffineModelState] FdmAffineModelSwapInnerValue::new(
  dis_model : M,
  fwd_model : M,
  swap : &@swapbase.FixedVsFloatingSwap,
  exercise_dates : @sorted_map.SortedMap[Double, @time.Date],
  mesher : &@grid.FdmMesher,
  direction : Int32,
) -> FdmAffineModelSwapInnerValue[M] raise @base.QlError {
  let fwd_ts : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let rebuilt_swap : &@swapbase.FixedVsFloatingSwap = match
    @coupons_swaps.as_overnight_indexed_swap(swap) {
    Some(ois) => {
      let index = ois.overnight_index().as_ibor_index().clone(fwd_ts)
      guard @indexes.OvernightIndex::from_ibor_index(index)
        is Some(cloned_index) else {
        @base.ql_fail("failed to clone OvernightIndex")
      }
      let clone = @coupons_swaps.OvernightIndexedSwap::new(
        @swapbase.FixedVsFloatingSwap::type_(swap),
        @base.ql_wrap(() => @swapbase.FixedVsFloatingSwap::nominal(swap)),
        @swapbase.FixedVsFloatingSwap::fixed_schedule(swap),
        @swapbase.FixedVsFloatingSwap::fixed_rate(swap),
        @swapbase.FixedVsFloatingSwap::fixed_day_count(swap),
        cloned_index,
        overnight_schedule=@coupons_swaps.OvernightIndexedSwap::overnight_schedule(
          ois,
        ),
        spread=@swapbase.FixedVsFloatingSwap::spread(swap),
        payment_lag=@coupons_swaps.OvernightIndexedSwap::payment_lag(ois),
        payment_adjustment=@swapbase.FixedVsFloatingSwap::payment_convention(
          swap,
        ),
        payment_calendar=@coupons_swaps.OvernightIndexedSwap::payment_calendar(
          ois,
        ),
        telescopic_value_dates=@coupons_swaps.OvernightIndexedSwap::telescopic_value_dates(
          ois,
        ),
        averaging_method=@coupons_swaps.OvernightIndexedSwap::averaging_method(
          ois,
        ),
        lookback_days=@coupons_swaps.OvernightIndexedSwap::lookback_days(ois),
        lockout_days=@coupons_swaps.OvernightIndexedSwap::lockout_days(ois),
        observation_shift=@coupons_swaps.OvernightIndexedSwap::apply_observation_shift(
          ois,
        ),
      )
      let clone : &@swapbase.FixedVsFloatingSwap = clone
      clone
    }
    None => {
      let cloned_index = @indexes.IborIndex::clone(
        @swapbase.FixedVsFloatingSwap::ibor_index(swap),
        fwd_ts,
      )
      let clone = @coupons_swaps.VanillaSwap::new(
        @swapbase.FixedVsFloatingSwap::type_(swap),
        @base.ql_wrap(() => @swapbase.FixedVsFloatingSwap::nominal(swap)),
        @swapbase.FixedVsFloatingSwap::fixed_schedule(swap),
        @swapbase.FixedVsFloatingSwap::fixed_rate(swap),
        @swapbase.FixedVsFloatingSwap::fixed_day_count(swap),
        @swapbase.FixedVsFloatingSwap::floating_schedule(swap),
        cloned_index,
        @swapbase.FixedVsFloatingSwap::spread(swap),
        @swapbase.FixedVsFloatingSwap::floating_day_count(swap),
        payment_convention=@swapbase.FixedVsFloatingSwap::payment_convention(
          swap,
        ),
      )
      let clone : &@swapbase.FixedVsFloatingSwap = clone
      clone
    }
  }
  {
    dis_model,
    fwd_model,
    swap: rebuilt_swap,
    exercise_dates: @sorted_map.SortedMap::from_iter(exercise_dates.iter()),
    mesher,
    direction,
    fwd_ts,
    curves: None,
  }
}

///|
fn[M : FdmAffineModelState] affine_swap_curve(
  model : M,
  state : @linear_algebra.QlArray,
  exercise_date : @time.Date,
) -> FdmAffineModelTermStructure raise @base.QlError {
  let curve = model.term_structure()
  FdmAffineModelTermStructure::new(
    state,
    @curvebase.TermStructure::calendar(curve),
    @curvebase.TermStructure::day_counter(curve),
    exercise_date,
    @curvebase.TermStructure::reference_date(curve),
    model,
  )
}

///|
pub fn[M : FdmAffineModelState] FdmAffineModelSwapInnerValue::innerValue(
  self : FdmAffineModelSwapInnerValue[M],
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise @base.QlError {
  let exercise_date = match self.exercise_dates.get(t) {
    Some(date) => date
    // QuantLib dereferences the failed lookup. Report a QlError for this case (D0317).
    None => @base.ql_fail("exercise date not found for time \{t}")
  }
  let dis_rate = @base.ql_wrap(() => {
    self.dis_model.state(t, iter, self.mesher, self.direction)
  })
  let fwd_rate = @base.ql_wrap(() => {
    self.fwd_model.state(t, iter, self.mesher, self.direction)
  })
  let discount = match self.curves {
    Some(curves) if curves.exercise_date == exercise_date => {
      curves.discount.set_variable(dis_rate)
      curves.forward.set_variable(fwd_rate)
      curves.discount
    }
    _ => {
      let discount = affine_swap_curve(self.dis_model, dis_rate, exercise_date)
      let forward = affine_swap_curve(self.fwd_model, fwd_rate, exercise_date)
      self.fwd_ts.link_to(Some(forward))
      self.curves = Some({ exercise_date, discount, forward, })
      discount
    }
  }
  let mut npv = 0.0
  for leg_index in 0..<2 {
    let leg = @base.ql_wrap(() => @swapbase.Swap::leg(self.swap, leg_index))
    for cashflow in leg {
      let coupon = match @core.CashFlow::as_coupon(cashflow) {
        Some(value) => value
        None => @base.ql_fail("expected coupon on swap leg")
      }
      if @core.Coupon::accrual_start_date(coupon) >= exercise_date {
        npv += @core.CashFlow::amount(cashflow) *
          @yield.YieldTermStructure::discount(
            discount,
            @observe.Event::date(cashflow),
          )
      }
    }
    if leg_index == 0 {
      npv *= -1.0
    }
  }
  if @swapbase.FixedVsFloatingSwap::type_(self.swap) == @swapbase.Receiver {
    npv *= -1.0
  }
  if npv > 0.0 {
    npv
  } else {
    0.0
  }
}

///|
pub fn[M : FdmAffineModelState] FdmAffineModelSwapInnerValue::avgInnerValue(
  self : FdmAffineModelSwapInnerValue[M],
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise @base.QlError {
  self.innerValue(iter, t)
}

///|
pub impl[M : FdmAffineModelState] FdmInnerValueCalculator for FdmAffineModelSwapInnerValue[
  M,
] with fn innerValue(self, iter, t) raise {
  self.innerValue(iter, t)
}

///|
pub impl[M : FdmAffineModelState] FdmInnerValueCalculator for FdmAffineModelSwapInnerValue[
  M,
] with fn avgInnerValue(self, iter, t) raise {
  self.avgInnerValue(iter, t)
}
