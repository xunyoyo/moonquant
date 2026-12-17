// Ported from QuantLib v1.44 ql/experimental/volatility/volcube.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/volcube.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano

///|
/// Collection of interest-rate volatility surfaces and ATM curves.
pub struct VolatilityCube {
  priv surfaces_ : Array[@observe.Handle[&InterestRateVolSurface]]
  priv curves_ : Array[@observe.Handle[AbcdAtmVolCurve]]
  priv min_index_tenor_ : @time.Period
  priv max_index_tenor_ : @time.Period
}

///|
pub fn VolatilityCube::new(
  surfaces : Array[@observe.Handle[&InterestRateVolSurface]],
  curves : Array[@observe.Handle[AbcdAtmVolCurve]],
) -> VolatilityCube raise @base.QlError {
  @base.ql_require(surfaces.length() > 1, "at least 2 surfaces are needed")
  let reference_date = @curvebase.TermStructure::reference_date(
    surfaces[0].get(),
  )
  let first_tenor = @indexes.InterestRateIndex::tenor(
    InterestRateVolSurface::index(surfaces[0].get()),
  )
  let mut min_tenor = first_tenor
  let mut max_tenor = first_tenor
  for surface in surfaces {
    @base.ql_require(
      @curvebase.TermStructure::reference_date(surface.get()) == reference_date,
      "different reference dates",
    )
    let tenor = @indexes.InterestRateIndex::tenor(
      InterestRateVolSurface::index(surface.get()),
    )
    if tenor.less_than(min_tenor) {
      min_tenor = tenor
    }
    if tenor.greater_than(max_tenor) {
      max_tenor = tenor
    }
  }
  for curve in curves {
    @base.ql_require(
      @curvebase.TermStructure::reference_date(curve.get()) == reference_date,
      "different reference dates",
    )
  }
  {
    surfaces_: surfaces.copy(),
    curves_: curves.copy(),
    min_index_tenor_: min_tenor,
    max_index_tenor_: max_tenor,
  }
}

///|
pub fn VolatilityCube::min_index_tenor(self : VolatilityCube) -> @time.Period {
  self.min_index_tenor_.copy()
}

///|
pub fn VolatilityCube::max_index_tenor(self : VolatilityCube) -> @time.Period {
  self.max_index_tenor_.copy()
}

///|
pub fn VolatilityCube::surfaces(
  self : VolatilityCube,
) -> Array[@observe.Handle[&InterestRateVolSurface]] {
  self.surfaces_.copy()
}

///|
pub fn VolatilityCube::curves(
  self : VolatilityCube,
) -> Array[@observe.Handle[AbcdAtmVolCurve]] {
  self.curves_.copy()
}
