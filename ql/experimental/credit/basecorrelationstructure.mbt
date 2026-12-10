// Ported from QuantLib v1.44 ql/experimental/credit/basecorrelationstructure.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/basecorrelationstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
pub struct BaseCorrelationTermStructure {
  priv base : CorrelationTermStructureBase
  priv correl_handles : Array[Array[@observe.Handle[&@quotes.Quote]]]
  priv correlations : @linear_algebra.Matrix
  priv tenors : Array[@time.Period]
  priv loss_levels : Array[Double]
  priv tranche_dates : Array[@time.Date]
  priv tranche_times : Array[Double]
  priv interpolation_type : BaseCorrelationInterpolation
}

///|
#derive(Eq)
pub(all) enum BaseCorrelationInterpolation {
  Bilinear
  BicubicSpline
}

///|
pub fn BaseCorrelationTermStructure::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  tenors : Array[@time.Period],
  loss_levels : Array[Double],
  correlations : Array[Array[@observe.Handle[&@quotes.Quote]]],
  day_counter? : @time.DayCounter,
  interpolation? : BaseCorrelationInterpolation,
) -> BaseCorrelationTermStructure raise @base.QlError {
  let base = CorrelationTermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    convention,
    day_counter?,
  )
  let rows = correlations.length()
  let columns = if rows == 0 { 0 } else { correlations[0].length() }
  @base.ql_require(
    rows == loss_levels.length(),
    "mismatch between number of loss levels and number of rows in the correl matrix",
  )
  @base.ql_require(
    columns == tenors.length(),
    "mismatch between number of tranche tenors and number of columns in the correl matrix",
  )
  for row in correlations {
    @base.ql_require(
      row.length() == columns,
      "correlation matrix rows have inconsistent sizes",
    )
  }
  let result = {
    base,
    correl_handles: correlations.map(row => row.copy()),
    correlations: @linear_algebra.Matrix::new(rows, columns),
    tenors: tenors.map(tenor => tenor.copy()),
    loss_levels: loss_levels.copy(),
    tranche_dates: [],
    tranche_times: [],
    interpolation_type: interpolation.unwrap_or(Bilinear),
  }
  result.check_tranche_tenors()
  for tenor in tenors {
    result.tranche_dates.push(
      @curvebase.TermStructure::calendar(result).advance_period(
        @curvebase.TermStructure::reference_date(result),
        tenor,
        convention~,
      ),
    )
  }
  result.initialize_tranche_times()
  result.update_matrix()
  result.register_with_market_data()
  ignore(result.interpolation())
  result
}

///|
pub fn BaseCorrelationTermStructure::check_tranche_tenors(
  self : BaseCorrelationTermStructure,
) -> Unit raise @base.QlError {
  @base.ql_require(self.tenors.length() > 0, "no tranche tenors")
  @base.ql_require(
    @time.Period::greater_than(self.tenors[0], @time.Period::new(0, @time.Days)),
    "first tranche tenor is negative",
  )
  for index in 1..<self.tenors.length() {
    @base.ql_require(
      @time.Period::greater_than(self.tenors[index], self.tenors[index - 1]),
      "non increasing tranche tenor",
    )
  }
}

///|
pub fn BaseCorrelationTermStructure::check_losses(
  self : BaseCorrelationTermStructure,
) -> Unit raise @base.QlError {
  @base.ql_require(self.loss_levels.length() > 0, "no loss levels")
  @base.ql_require(self.loss_levels[0] > 0.0, "first loss level is negative")
  @base.ql_require(
    self.loss_levels[0] <= 1.0,
    "First loss level larger than 100%",
  )
  for index in 1..<self.loss_levels.length() {
    @base.ql_require(
      self.loss_levels[index] > self.loss_levels[index - 1],
      "non increasing losses",
    )
    @base.ql_require(
      self.loss_levels[index] <= 1.0,
      "Loss level larger than 100%",
    )
  }
}

///|
pub fn BaseCorrelationTermStructure::check_inputs(
  self : BaseCorrelationTermStructure,
  rows : Int32,
  columns : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.loss_levels.length() == rows,
    "mismatch between number of loss levels and number of rows in the correl matrix",
  )
  @base.ql_require(
    self.tenors.length() == columns,
    "mismatch between number of tranche tenors and number of columns in the correl matrix",
  )
}

///|
pub fn BaseCorrelationTermStructure::initialize_tranche_times(
  self : BaseCorrelationTermStructure,
) -> Unit raise @base.QlError {
  self.tranche_times.clear()
  for date in self.tranche_dates {
    self.tranche_times.push(
      @curvebase.TermStructure::time_from_reference(self, date),
    )
  }
}

///|
pub fn BaseCorrelationTermStructure::register_with_market_data(
  self : BaseCorrelationTermStructure,
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self)
  for row in self.correl_handles {
    for handle in row {
      node.register_with(@observe.Observable::node(handle))
    }
  }
}

///|
pub fn BaseCorrelationTermStructure::update_matrix(
  self : BaseCorrelationTermStructure,
) -> Unit raise @base.QlError {
  for i in 0..<self.correl_handles.length() {
    for j in 0..<self.correl_handles[i].length() {
      self.correlations.set(
        (i, j),
        @quotes.Quote::value(self.correl_handles[i][j].get()),
      )
    }
  }
}

///|
pub fn BaseCorrelationTermStructure::update(
  self : BaseCorrelationTermStructure,
) -> Unit raise @base.QlError {
  self.update_matrix()
  @curvebase.TermStructureBase::update(self.base.term_structure())
}

///|
pub fn BaseCorrelationTermStructure::correlation_size(
  _self : BaseCorrelationTermStructure,
) -> Int32 {
  1
}

///|
pub fn BaseCorrelationTermStructure::max_date(
  self : BaseCorrelationTermStructure,
) -> @time.Date {
  self.tranche_dates[self.tranche_dates.length() - 1]
}

///|
pub fn BaseCorrelationTermStructure::correlation(
  self : BaseCorrelationTermStructure,
  date : @time.Date,
  loss_level : Double,
  extrapolate? : Bool,
) -> Double raise @base.QlError {
  let time = @curvebase.TermStructure::time_from_reference(self, date)
  self.correlation_time(time, loss_level, extrapolate?)
}

///|
pub fn BaseCorrelationTermStructure::correlation_time(
  self : BaseCorrelationTermStructure,
  time : Double,
  loss_level : Double,
  extrapolate? : Bool,
) -> Double raise @base.QlError {
  // QuantLib always extrapolates for both correlation overloads.
  ignore(extrapolate)
  // Pull current quotes when evaluating the surface, following K0046.
  self.update_matrix()
  let interpolation = self.interpolation()
  @base.ql_wrap(fn() raise {
    interpolation.call(time, loss_level, allow_extrapolation=true)
  })
}

///|
pub fn BaseCorrelationTermStructure::implicit_correlation(
  _self : BaseCorrelationTermStructure,
  _attachment : Double,
  _detachment : Double,
) -> Double raise @base.QlError {
  @base.ql_fail(
    "ImplicitCorrelation is declared but has no QuantLib definition",
  )
}

///|
fn BaseCorrelationTermStructure::interpolation(
  self : BaseCorrelationTermStructure,
) -> @interpolations.Interpolation2D raise @base.QlError {
  match self.interpolation_type {
    Bilinear =>
      @interpolations.BilinearInterpolation::new(
        self.tranche_times,
        self.loss_levels,
        self.correlations,
      )
    BicubicSpline =>
      @base.ql_wrap(fn() raise {
        @interpolations.BicubicSpline::new(
          self.tranche_times,
          self.loss_levels,
          self.correlations,
        ).as_interpolation()
      })
  }
}

///|
pub impl @observe.Observable for BaseCorrelationTermStructure with fn node(self) {
  self.base.term_structure().node
}

///|
pub impl @curvebase.TermStructure for BaseCorrelationTermStructure with fn base(
  self,
) {
  self.base.term_structure()
}

///|
pub impl @curvebase.TermStructure for BaseCorrelationTermStructure with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for BaseCorrelationTermStructure with fn publish_self(
  self,
) {
  ignore(self)
}

///|
pub impl @curvebase.TermStructure for BaseCorrelationTermStructure with fn update(
  self,
) {
  ignore(self.update() catch { _ => () })
}

///|
pub impl CorrelationTermStructure for BaseCorrelationTermStructure with fn correlation_base(
  self,
) {
  self.base
}

///|
pub impl CorrelationTermStructure for BaseCorrelationTermStructure with fn correlation_size(
  self,
) {
  1
}
