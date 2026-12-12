// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/liborforwardmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
priv struct SwaptionOverride {
  model : @libormarketmodels.LiborForwardModel
  matrix : @swaption.SwaptionVolatilityMatrix
}

///|
impl @observe.Observable for SwaptionOverride with fn node(self) {
  @observe.Observable::node(self.model)
}

///|
impl @models.CalibratedModel for SwaptionOverride with fn calibrated_model_base(
  self,
) {
  @models.CalibratedModel::calibrated_model_base(self.model)
}

///|
impl @models.AffineModel for SwaptionOverride with fn discount(self, t) {
  self.model.discount(t)
}

///|
impl @models.AffineModel for SwaptionOverride with fn discount_bond(
  self,
  now,
  maturity,
  factors,
) {
  self.model.discountBond(now, maturity, factors)
}

///|
impl @models.AffineModel for SwaptionOverride with fn discount_bond_option(
  self,
  kind,
  strike,
  maturity,
  bond_maturity,
) {
  self.model.discountBondOption(kind, strike, maturity, bond_maturity)
}

///|
impl @libormarketmodels.LiborForwardModelBehavior for SwaptionOverride with fn forward_model_base(
  self,
) {
  self.model
}

///|
impl @libormarketmodels.LiborForwardModelBehavior for SwaptionOverride with fn getSwaptionVolatilityMatrix(
  self,
) {
  self.matrix
}

///|
fn libor_model_test_index(
  tenor : @time.Period,
  reference_date : @time.Date,
) -> (@indexes.IborIndex, @observe.Handle[&@yield_curve.YieldTermStructure]) raise @base.QlError {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let end_date = @time.Date::new(2018, 9, 4)
  let dates = [reference_date, end_date]
  let rates = [0.01, 0.08]
  let curve = @yield_curve.InterpolatedZeroCurve::new(
    dates,
    rates,
    day_counter,
    calendar~,
  )
  let forwarding : @observe.Handle[&@yield_curve.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  forwarding.link_to(Some(curve))
  let index = @indexes.IborIndex::new(
    "LFM test",
    tenor,
    0,
    Default::default(),
    calendar,
    @time.Unadjusted,
    false,
    day_counter,
    forwarding~,
  )
  (index, forwarding)
}

///|
test "LIBOR forward model prices caplets and returns swaption volatility" {
  @observe.with_saved_settings(() => {
    let reference_date = @time.Date::new(2005, 9, 5)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let (index, _) = libor_model_test_index(
      @time.Period::new(1, @time.Years),
      reference_date,
    )
    let process = @libormarketmodels.LiborForwardModelProcess::new(10, index)
    let volatility_model = @libormarketmodels.LmLinearExponentialVolatilityModel::new(
      process.fixingTimes(),
      0.5,
      0.6,
      0.1,
      0.1,
    )
    let correlation_model = @libormarketmodels.LmExponentialCorrelationModel::new(
      10, 0.2,
    )
    let model = @libormarketmodels.LiborForwardModel::new(
      process, volatility_model, correlation_model,
    )
    let swap_rate = model.s_0(0, 1)
    assert_true(swap_rate > 0.0)
    let accrual_start = process.accrualStartTimes()[1]
    let accrual_end = process.accrualEndTimes()[1]
    let tenor = accrual_end - accrual_start
    let bond_strike = 1.0 / (1.0 + 0.04 * tenor)
    let caplet_value = model.discountBondOption(
      @valuation.Put,
      bond_strike,
      accrual_start,
      accrual_end,
    )
    assert_true(caplet_value > 0.0)
    let discount = model.discountBond(
      0.0,
      accrual_end,
      @linear_algebra.QlArray::new(0),
    )
    assert_true(discount > 0.0 && discount < 1.0)
    let swaption_volatility = model.getSwaptionVolatilityMatrix()
    assert_true(
      physical_equal(swaption_volatility, model.getSwaptionVolatilityMatrix()),
    )
    let parameters = @models.CalibratedModel::params(model)
    let original = parameters[0]
    parameters.set(0, original + 0.2)
    @models.CalibratedModel::set_params(model, parameters)
    assert_eq(
      @libormarketmodels.LmVolatilityModel::params(volatility_model)[0].params()[0],
      original + 0.2,
    )
    let recalculated = model.getSwaptionVolatilityMatrix()
    assert_false(physical_equal(swaption_volatility, recalculated))
    assert_eq(model.w_0(0, 1)[1], 1.0)
    let overridden : &@libormarketmodels.LiborForwardModelBehavior = SwaptionOverride::{
      model,
      matrix: swaption_volatility,
    }
    assert_true(
      physical_equal(
        overridden.getSwaptionVolatilityMatrix(),
        swaption_volatility,
      ),
    )
    // A too-short input changes the calibrated argument before it fails,
    // but neither recalibrates the volatility model nor clears the matrix.
    let short_input = @linear_algebra.QlArray::new(1, fill=original)
    let result = Ok(model.setParams(short_input)) catch { error => Err(error) }
    assert_true(result is Err(@base.Requirement(_)))
    assert_eq(@models.CalibratedModel::params(model)[0], original)
    assert_eq(
      @libormarketmodels.LmVolatilityModel::params(volatility_model)[0].params()[0],
      original + 0.2,
    )
    assert_true(
      physical_equal(recalculated, model.getSwaptionVolatilityMatrix()),
    )
    assert_true(
      @swaption.SwaptionVolatilityStructure::volatility_date_tenor(
        swaption_volatility,
        process.fixingDates()[1],
        @time.Period::new(1, @time.Years),
        0.04,
      ) >
      0.0,
    )
  })
}
