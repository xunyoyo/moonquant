// Ported from QuantLib v1.44 ql/experimental/commodities/quantity.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/quantity.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
#derive(Eq, @debug.Debug)
pub(all) enum QuantityConversionType {
  NoConversion
  BaseUnitOfMeasureConversion
  AutomatedConversion
}

///|
pub type ConversionType = QuantityConversionType

///|
pub struct Quantity {
  commodity_type_ : CommodityType
  mut unit_of_measure_ : UnitOfMeasure
  mut amount_ : Double
}

///|
pub impl Default for Quantity with fn default() {
  {
    commodity_type_: { data: None, },
    unit_of_measure_: { data: None, },
    amount_: 0.0,
  }
}

///|
let quantity_conversion_type : Ref[QuantityConversionType] = Ref(NoConversion)

///|
let quantity_base_unit : Ref[UnitOfMeasure] = Ref({ data: None, })

///|
pub fn Quantity::new(
  commodity_type : CommodityType,
  unit_of_measure : UnitOfMeasure,
  amount : Double,
) -> Quantity {
  {
    commodity_type_: commodity_type,
    unit_of_measure_: unit_of_measure,
    amount_: amount,
  }
}

///|
pub fn Quantity::conversion_type() -> QuantityConversionType {
  quantity_conversion_type.val
}

///|
pub fn Quantity::set_conversion_type(value : QuantityConversionType) -> Unit {
  quantity_conversion_type.val = value
}

///|
pub fn Quantity::base_unit_of_measure() -> UnitOfMeasure {
  quantity_base_unit.val
}

///|
pub fn Quantity::set_base_unit_of_measure(value : UnitOfMeasure) -> Unit {
  quantity_base_unit.val = value
}

///|
pub fn Quantity::commodityType(self : Quantity) -> CommodityType {
  self.commodity_type_
}

///|
pub fn Quantity::unitOfMeasure(self : Quantity) -> UnitOfMeasure {
  self.unit_of_measure_
}

///|
pub fn Quantity::amount(self : Quantity) -> Double {
  self.amount_
}

///|
pub fn Quantity::format(self : Quantity) -> String raise @base.QlError {
  self.commodity_type_.code() +
  " " +
  format_unit_price(self.amount_) +
  " " +
  self.unit_of_measure_.code()
}

///|
pub fn Quantity::rounded(self : Quantity) -> Quantity raise @base.QlError {
  Quantity::new(
    self.commodity_type_,
    self.unit_of_measure_,
    self.unit_of_measure_.rounding().round(self.amount_),
  )
}

///|
fn quantity_convert_to(
  quantity : Quantity,
  target : UnitOfMeasure,
) -> Quantity raise @base.QlError {
  if quantity.unit_of_measure_ == target {
    quantity
  } else {
    UnitOfMeasureConversionManager::instance()
    .lookup(quantity.commodity_type_, quantity.unit_of_measure_, target)
    .convert(quantity)
    .rounded()
  }
}

///|
fn quantity_convert_to_base(
  quantity : Quantity,
) -> Quantity raise @base.QlError {
  let base = quantity_base_unit.val
  @base.ql_require(!base.empty(), "no base unitOfMeasure set")
  quantity_convert_to(quantity, base)
}

///|
fn quantity_convert_pair(
  left : Quantity,
  right : Quantity,
) -> (Quantity, Quantity) raise @base.QlError {
  match quantity_conversion_type.val {
    BaseUnitOfMeasureConversion =>
      (quantity_convert_to_base(left), quantity_convert_to_base(right))
    AutomatedConversion =>
      (left, quantity_convert_to(right, left.unit_of_measure_))
    NoConversion =>
      @base.ql_fail("unitOfMeasure mismatch and no conversion specified")
  }
}

///|
pub fn Quantity::add_assign(
  self : Quantity,
  other : Quantity,
) -> Unit raise @base.QlError {
  if self.unit_of_measure_ == other.unit_of_measure_ {
    self.amount_ += other.amount_
  } else if quantity_conversion_type.val == BaseUnitOfMeasureConversion {
    let left = quantity_convert_to_base(self)
    self.unit_of_measure_ = left.unit_of_measure_
    self.amount_ = left.amount_
    let right = quantity_convert_to_base(other)
    self.amount_ += right.amount_
  } else {
    let (left, right) = quantity_convert_pair(self, other)
    self.unit_of_measure_ = left.unit_of_measure_
    self.amount_ = left.amount_ + right.amount_
  }
}

///|
pub fn Quantity::sub_assign(
  self : Quantity,
  other : Quantity,
) -> Unit raise @base.QlError {
  if self.unit_of_measure_ == other.unit_of_measure_ {
    self.amount_ -= other.amount_
  } else if quantity_conversion_type.val == BaseUnitOfMeasureConversion {
    let left = quantity_convert_to_base(self)
    self.unit_of_measure_ = left.unit_of_measure_
    self.amount_ = left.amount_
    let right = quantity_convert_to_base(other)
    self.amount_ -= right.amount_
  } else {
    let (left, right) = quantity_convert_pair(self, other)
    self.unit_of_measure_ = left.unit_of_measure_
    self.amount_ = left.amount_ - right.amount_
  }
}

///|
pub fn Quantity::mul_assign(self : Quantity, value : Double) -> Unit {
  self.amount_ *= value
}

///|
pub fn Quantity::div_assign(self : Quantity, value : Double) -> Unit {
  self.amount_ /= value
}

///|
/// Checked form of C++ `Quantity + Quantity`, following K0052.
pub fn Quantity::add_checked(
  self : Quantity,
  other : Quantity,
) -> Quantity raise @base.QlError {
  let result = Quantity::new(
    self.commodity_type_,
    self.unit_of_measure_,
    self.amount_,
  )
  result.add_assign(other)
  result
}

///|
/// Checked form of C++ `Quantity - Quantity`, following K0052.
pub fn Quantity::sub_checked(
  self : Quantity,
  other : Quantity,
) -> Quantity raise @base.QlError {
  let result = Quantity::new(
    self.commodity_type_,
    self.unit_of_measure_,
    self.amount_,
  )
  result.sub_assign(other)
  result
}

///|
pub fn Quantity::negate(self : Quantity) -> Quantity {
  Quantity::new(self.commodity_type_, self.unit_of_measure_, -self.amount_)
}

///|
pub fn Quantity::positive(self : Quantity) -> Quantity {
  Quantity::new(self.commodity_type_, self.unit_of_measure_, self.amount_)
}

///|
pub fn Quantity::multiply(self : Quantity, value : Double) -> Quantity {
  Quantity::new(
    self.commodity_type_,
    self.unit_of_measure_,
    self.amount_ * value,
  )
}

///|
/// C++ `Quantity * Real` maps to this scalar operation under K0052.
pub fn Quantity::mul_scalar(self : Quantity, value : Double) -> Quantity {
  self.multiply(value)
}

///|
pub fn Quantity::divide(self : Quantity, value : Double) -> Quantity {
  Quantity::new(
    self.commodity_type_,
    self.unit_of_measure_,
    self.amount_ / value,
  )
}

///|
/// C++ `Quantity / Real` maps to this scalar operation under K0052.
pub fn Quantity::div_scalar(self : Quantity, value : Double) -> Quantity {
  self.divide(value)
}

///|
pub fn Quantity::divide_quantity(
  self : Quantity,
  other : Quantity,
) -> Double raise @base.QlError {
  if self.unit_of_measure_ == other.unit_of_measure_ {
    self.amount_ / other.amount_
  } else {
    let (converted_self, converted) = quantity_convert_pair(self, other)
    converted_self.amount_ / converted.amount_
  }
}

///|
/// Checked form of C++ `Quantity / Quantity`, whose result is a scalar.
pub fn Quantity::div_checked(
  self : Quantity,
  other : Quantity,
) -> Double raise @base.QlError {
  self.divide_quantity(other)
}

///|
pub fn Quantity::equal(
  self : Quantity,
  other : Quantity,
) -> Bool raise @base.QlError {
  if self.unit_of_measure_ == other.unit_of_measure_ {
    self.amount_ == other.amount_
  } else {
    let (converted_self, converted) = quantity_convert_pair(self, other)
    converted_self.amount_ == converted.amount_
  }
}

///|
pub fn Quantity::less_than(
  self : Quantity,
  other : Quantity,
) -> Bool raise @base.QlError {
  if self.unit_of_measure_ == other.unit_of_measure_ {
    self.amount_ < other.amount_
  } else {
    let (converted_self, converted) = quantity_convert_pair(self, other)
    converted_self.amount_ < converted.amount_
  }
}

///|
pub fn Quantity::less_equal(
  self : Quantity,
  other : Quantity,
) -> Bool raise @base.QlError {
  if self.unit_of_measure_ == other.unit_of_measure_ {
    self.amount_ <= other.amount_
  } else {
    let (converted_self, converted) = quantity_convert_pair(self, other)
    converted_self.amount_ <= converted.amount_
  }
}

///|
pub fn Quantity::greater_than(
  self : Quantity,
  other : Quantity,
) -> Bool raise @base.QlError {
  other.less_than(self)
}

///|
pub fn Quantity::greater_equal(
  self : Quantity,
  other : Quantity,
) -> Bool raise @base.QlError {
  other.less_equal(self)
}

///|
pub fn Quantity::close(
  self : Quantity,
  other : Quantity,
  n~ : Int32 = 42,
) -> Bool raise @base.QlError {
  if self.unit_of_measure_ == other.unit_of_measure_ {
    @math.close(self.amount_, other.amount_, n~)
  } else {
    let (converted_self, converted) = quantity_convert_pair(self, other)
    @math.close(converted_self.amount_, converted.amount_, n~)
  }
}

///|
pub fn Quantity::close_enough(
  self : Quantity,
  other : Quantity,
  n~ : Int32 = 42,
) -> Bool raise @base.QlError {
  if self.unit_of_measure_ == other.unit_of_measure_ {
    @math.close_enough(self.amount_, other.amount_, n~)
  } else {
    let (converted_self, converted) = quantity_convert_pair(self, other)
    @math.close_enough(converted_self.amount_, converted.amount_, n~)
  }
}

///|
pub fn close(
  left : Quantity,
  right : Quantity,
  n~ : Int32 = 42,
) -> Bool raise @base.QlError {
  left.close(right, n~)
}

///|
pub fn close_enough(
  left : Quantity,
  right : Quantity,
  n~ : Int32 = 42,
) -> Bool raise @base.QlError {
  left.close_enough(right, n~)
}

///|
pub impl Add for Quantity with fn add(self, other) {
  self.add_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Sub for Quantity with fn sub(self, other) {
  self.sub_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub impl Neg for Quantity with fn neg(self) {
  self.negate()
}

///|
pub impl Show for Quantity with fn output(self, out) {
  try {
    let formatted = self.format()
    out.write_string(formatted)
  } catch {
    error => abort(error.message())
  }
}
