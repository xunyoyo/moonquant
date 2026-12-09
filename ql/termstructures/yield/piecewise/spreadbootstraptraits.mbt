// Ported from QuantLib v1.44 ql/termstructures/yield/spreadbootstraptraits.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// The C++ `SpreadTraits<Discount>::curve<Interpolator>::type` maps to the
/// existing non-generic interpolated spread discount curve. Its interpolator
/// is supplied at construction in MoonBit.
pub type SpreadDiscountCurve = @yield.InterpolatedSpreadDiscountCurve
