// Ported from QuantLib v1.44 ql/money.hpp.
// Ported from QuantLib v1.44 ql/money.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Decillion Pty(Ltd)
// Copyright (C) 2004, 2005, 2006 StatPro Italia srl

///|
#derive(Eq, Debug)
pub(all) enum ConversionType {
  NoConversion
  BaseCurrencyConversion
  AutomatedConversion
}

///|
pub struct Money {
  priv mut value_ : Double
  priv mut currency_ : @currency.Currency
}

///|
pub impl Default for Money with fn default() {
  { value_: 0.0, currency_: Default::default(), }
}

///|
pub fn Money::new(currency : @currency.Currency, value : Double) -> Money {
  { value_: value, currency_: currency, }
}

///|
pub fn Money::from_value(
  value : Double,
  currency : @currency.Currency,
) -> Money {
  Money::new(currency, value)
}

///|
pub fn Money::currency(self : Money) -> @currency.Currency {
  self.currency_
}

///|
pub fn Money::value(self : Money) -> Double {
  self.value_
}

///|
pub fn Money::rounded(self : Money) -> Money raise @base.QlError {
  Money::new(self.currency_, self.currency_.rounding().round(self.value_))
}

///|
pub struct Settings {
  priv conversion_type_ : @ref.Ref[ConversionType]
  priv base_currency_ : @ref.Ref[@currency.Currency]
}

///|
let money_settings : Settings = {
  conversion_type_: @ref.Ref(NoConversion),
  base_currency_: @ref.Ref(Default::default()),
}

///|
pub fn Settings::instance() -> Settings {
  money_settings
}

///|
pub fn Settings::conversion_type(self : Settings) -> ConversionType {
  self.conversion_type_.val
}

///|
pub fn Settings::set_conversion_type(
  self : Settings,
  conversion_type : ConversionType,
) -> Unit {
  self.conversion_type_.val = conversion_type
}

///|
pub fn Settings::base_currency(self : Settings) -> @currency.Currency {
  self.base_currency_.val
}

///|
pub fn Settings::set_base_currency(
  self : Settings,
  currency : @currency.Currency,
) -> Unit {
  self.base_currency_.val = currency
}

///|
fn convert_to(
  money : Money,
  target : @currency.Currency,
) -> Money raise @base.QlError {
  if money.currency() == target {
    return money
  }
  let rate = ExchangeRateManager::instance().lookup(money.currency(), target)
  rate.exchange(money).rounded()
}

///|
fn convert_to_base(money : Money) -> Money raise @base.QlError {
  let base = Settings::instance().base_currency()
  @base.ql_require(!base.empty(), "no base currency set")
  convert_to(money, base)
}

///|
fn[T] apply_values(
  left : Money,
  right : Money,
  f : (Double, Double) -> T,
) -> T raise @base.QlError {
  let mode = Settings::instance().conversion_type()
  if left.currency() == right.currency() {
    f(left.value(), right.value())
  } else if mode == BaseCurrencyConversion {
    let left = convert_to_base(left)
    let right = convert_to_base(right)
    f(left.value(), right.value())
  } else if mode == AutomatedConversion {
    let right = convert_to(right, left.currency())
    f(left.value(), right.value())
  } else {
    @base.ql_fail("currency mismatch and no conversion specified")
  }
}

///|
pub fn Money::add(self : Money, other : Money) -> Money raise @base.QlError {
  if self.currency_ == other.currency_ {
    Money::new(self.currency_, self.value_ + other.value_)
  } else {
    let value = apply_values(self, other, (left, right) => left + right)
    let currency = match Settings::instance().conversion_type() {
      BaseCurrencyConversion => Settings::instance().base_currency()
      _ => self.currency_
    }
    Money::new(currency, value)
  }
}

///|
/// Maps C++ `Money + Money` under D0182, following QlArray.
pub fn Money::add_checked(
  self : Money,
  other : Money,
) -> Money raise @base.QlError {
  self.add(other)
}

///|
pub fn Money::subtract(
  self : Money,
  other : Money,
) -> Money raise @base.QlError {
  self.add(-other)
}

///|
/// Maps C++ `Money - Money` under D0182, following QlArray.
pub fn Money::sub_checked(
  self : Money,
  other : Money,
) -> Money raise @base.QlError {
  self.subtract(other)
}

///|
/// Maps C++ `Money / Money` under D0182, following QlArray.
pub fn Money::div_checked(
  self : Money,
  other : Money,
) -> Double raise @base.QlError {
  self.ratio(other)
}

///|
pub fn Money::multiply(self : Money, factor : Double) -> Money {
  Money::new(self.currency_, self.value_ * factor)
}

///|
/// Maps C++ `Money * Decimal` under D0182, following QlArray.
/// For C++ `Decimal * Money`, pass the Decimal to this method as well.
pub fn Money::mul_scalar(self : Money, factor : Double) -> Money {
  self.multiply(factor)
}

///|
pub fn Money::divide(self : Money, divisor : Double) -> Money {
  Money::new(self.currency_, self.value_ / divisor)
}

///|
/// Maps C++ `Money / Decimal` under D0182, following QlArray.
pub fn Money::div_scalar(self : Money, divisor : Double) -> Money {
  self.divide(divisor)
}

///|
/// Maps C++ `Money += Money` under D0182, following QlArray.
pub fn Money::add_assign(
  self : Money,
  other : Money,
) -> Unit raise @base.QlError {
  let result = self.add_checked(other)
  self.value_ = result.value_
  self.currency_ = result.currency_
}

///|
/// Maps C++ `Money -= Money` under D0182, following QlArray.
pub fn Money::sub_assign(
  self : Money,
  other : Money,
) -> Unit raise @base.QlError {
  let result = self.sub_checked(other)
  self.value_ = result.value_
  self.currency_ = result.currency_
}

///|
/// Maps C++ `Money *= Decimal` under D0182, following QlArray.
pub fn Money::mul_scalar_assign(self : Money, factor : Double) -> Unit {
  self.value_ = self.value_ * factor
}

///|
/// Maps C++ `Money /= Decimal` under D0182, following QlArray.
pub fn Money::div_scalar_assign(self : Money, divisor : Double) -> Unit {
  self.value_ = self.value_ / divisor
}

///|
/// Maps C++ `Money + Money` under D0182, following QlArray.
pub impl Add for Money with fn add(self, other) {
  self.add_checked(other) catch {
    error => abort(error.message())
  }
}

///|
/// Maps C++ `Money - Money` under D0182, following QlArray.
pub impl Sub for Money with fn sub(self, other) {
  self.sub_checked(other) catch {
    error => abort(error.message())
  }
}

///|
pub fn Money::ratio(self : Money, other : Money) -> Double raise @base.QlError {
  apply_values(self, other, (left, right) => left / right)
}

///|
pub fn Money::equal(self : Money, other : Money) -> Bool raise @base.QlError {
  apply_values(self, other, (left, right) => left == right)
}

///|
pub fn Money::less_than(
  self : Money,
  other : Money,
) -> Bool raise @base.QlError {
  apply_values(self, other, (left, right) => left < right)
}

///|
pub fn Money::less_equal(
  self : Money,
  other : Money,
) -> Bool raise @base.QlError {
  apply_values(self, other, (left, right) => left <= right)
}

///|
pub fn Money::greater_than(
  self : Money,
  other : Money,
) -> Bool raise @base.QlError {
  other.less_than(self)
}

///|
pub fn Money::greater_equal(
  self : Money,
  other : Money,
) -> Bool raise @base.QlError {
  other.less_equal(self)
}

///|
pub fn Money::close(
  self : Money,
  other : Money,
  n? : Int32,
) -> Bool raise @base.QlError {
  apply_values(self, other, (left, right) => {
    @math.close(left, right, n=n.unwrap_or(42))
  })
}

///|
pub fn Money::close_enough(
  self : Money,
  other : Money,
  n? : Int32,
) -> Bool raise @base.QlError {
  apply_values(self, other, (left, right) => {
    @math.close_enough(left, right, n=n.unwrap_or(42))
  })
}

///|
pub fn close(
  left : Money,
  right : Money,
  n? : Int32,
) -> Bool raise @base.QlError {
  left.close(right, n=n.unwrap_or(42))
}

///|
pub fn close_enough(
  left : Money,
  right : Money,
  n? : Int32,
) -> Bool raise @base.QlError {
  left.close_enough(right, n=n.unwrap_or(42))
}

///|
pub impl Neg for Money with fn neg(self) {
  Money::new(self.currency_, -self.value_)
}

///|
