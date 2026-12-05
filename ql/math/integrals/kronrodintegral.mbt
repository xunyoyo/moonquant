// Ported from QuantLib v1.44 ql/math/integrals/kronrodintegral.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/kronrodintegral.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2003 Niels Elken Sønderby
// Copyright (C) 2006 François du Vignaud

// Gauss–Kronrod–Patterson nodes and weights for QUADPACK's QNG routine.

///|
let kronrod_x1 : FixedArray[Double] = [
  0.973906528517171720077964012084452, 0.865063366688984510732096688423493, 0.679409568299024406234327365114874,
  0.433395394129247190799265943165784, 0.148874338981631210884826001129720,
]

///|
let kronrod_w10 : FixedArray[Double] = [
  0.066671344308688137593568809893332, 0.149451349150580593145776339657697, 0.219086362515982043995534934228163,
  0.269266719309996355091226921569469, 0.295524224714752870173892994651338,
]

///|
let kronrod_x2 : FixedArray[Double] = [
  0.995657163025808080735527280689003, 0.930157491355708226001207180059508, 0.780817726586416897063717578345042,
  0.562757134668604683339000099272694, 0.294392862701460198131126603103866,
]

///|
let kronrod_w21a : FixedArray[Double] = [
  0.032558162307964727478818972459390, 0.075039674810919952767043140916190, 0.109387158802297641899210590325805,
  0.134709217311473325928054001771707, 0.147739104901338491374841515972068,
]

///|
let kronrod_w21b : FixedArray[Double] = [
  0.011694638867371874278064396062192, 0.054755896574351996031381300244580, 0.093125454583697605535065465083366,
  0.123491976262065851077958109831074, 0.142775938577060080797094273138717, 0.149445554002916905664936468389821,
]

///|
let kronrod_x3 : FixedArray[Double] = [
  0.999333360901932081394099323919911, 0.987433402908088869795961478381209, 0.954807934814266299257919200290473,
  0.900148695748328293625099494069092, 0.825198314983114150847066732588520, 0.732148388989304982612354848755461,
  0.622847970537725238641159120344323, 0.499479574071056499952214885499755, 0.364901661346580768043989548502644,
  0.222254919776601296498260928066212, 0.074650617461383322043914435796506,
]

///|
let kronrod_w43a : FixedArray[Double] = [
  0.016296734289666564924281974617663, 0.037522876120869501461613795898115, 0.054694902058255442147212685465005,
  0.067355414609478086075553166302174, 0.073870199632393953432140695251367, 0.005768556059769796184184327908655,
  0.027371890593248842081276069289151, 0.046560826910428830743339154433824, 0.061744995201442564496240336030883,
  0.071387267268693397768559114425516,
]

///|
let kronrod_w43b : FixedArray[Double] = [
  0.001844477640212414100389106552965, 0.010798689585891651740465406741293, 0.021895363867795428102523123075149,
  0.032597463975345689443882222526137, 0.042163137935191811847627924327955, 0.050741939600184577780189020092084,
  0.058379395542619248375475369330206, 0.064746404951445885544689259517511, 0.069566197912356484528633315038405,
  0.072824441471833208150939535192842, 0.074507751014175118273571813842889, 0.074722147517403005594425168280423,
]

///|
let kronrod_x4 : FixedArray[Double] = [
  0.999902977262729234490529830591582, 0.997989895986678745427496322365960, 0.992175497860687222808523352251425,
  0.981358163572712773571916941623894, 0.965057623858384619128284110607926, 0.943167613133670596816416634507426,
  0.915806414685507209591826430720050, 0.883221657771316501372117548744163, 0.845710748462415666605902011504855,
  0.803557658035230982788739474980964, 0.757005730685495558328942793432020, 0.706273209787321819824094274740840,
  0.651589466501177922534422205016736, 0.593223374057961088875273770349144, 0.531493605970831932285268948562671,
  0.466763623042022844871966781659270, 0.399424847859218804732101665817923, 0.329874877106188288265053371824597,
  0.258503559202161551802280975429025, 0.185695396568346652015917141167606, 0.111842213179907468172398359241362,
  0.037352123394619870814998165437704,
]

///|
let kronrod_w87a : FixedArray[Double] = [
  0.008148377384149172900002878448190, 0.018761438201562822243935059003794, 0.027347451050052286161582829741283,
  0.033677707311637930046581056957588, 0.036935099820427907614589586742499, 0.002884872430211530501334156248695,
  0.013685946022712701888950035273128, 0.023280413502888311123409291030404, 0.030872497611713358675466394126442,
  0.035693633639418770719351355457044, 0.000915283345202241360843392549948, 0.005399280219300471367738743391053,
  0.010947679601118931134327826856808, 0.016298731696787335262665703223280, 0.021081568889203835112433060188190,
  0.025370969769253827243467999831710, 0.029189697756475752501446154084920, 0.032373202467202789685788194889595,
  0.034783098950365142750781997949596, 0.036412220731351787562801163687577, 0.037253875503047708539592001191226,
]

///|
let kronrod_w87b : FixedArray[Double] = [
  0.000274145563762072350016527092881, 0.001807124155057942948341311753254, 0.004096869282759164864458070683480,
  0.006758290051847378699816577897424, 0.009549957672201646536053581325377, 0.012329447652244853694626639963780,
  0.015010447346388952376697286041943, 0.017548967986243191099665352925900, 0.019938037786440888202278192730714,
  0.022194935961012286796332102959499, 0.024339147126000805470360647041454, 0.026374505414839207241503786552615,
  0.028286910788771200659968002987960, 0.030052581128092695322521110347341, 0.031646751371439929404586051078883,
  0.033050413419978503290785944862689, 0.034255099704226061787082821046821, 0.035262412660156681033782717998428,
  0.036076989622888701185500318003895, 0.036698604498456094498018047441094, 0.037120549269832576114119958413599,
  0.037334228751935040321235449094698, 0.037361073762679023410321241766599,
]

///|
fn kronrod_rescale_error(
  error : Double,
  result_abs : Double,
  result_asc : Double,
) -> Double {
  let mut error = error.abs()
  if result_asc != 0.0 && error != 0.0 {
    let scale = @core_math.pow(200.0 * error / result_asc, 1.5)
    error = if scale < 1.0 { result_asc * scale } else { result_asc }
  }
  if result_abs > @base.QL_MIN_POSITIVE_REAL / (50.0 * @base.QL_EPSILON) {
    let minimum_error = 50.0 * @base.QL_EPSILON * result_abs
    if minimum_error > error {
      error = minimum_error
    }
  }
  error
}

///|
/// Nested 21-, 43-, and 87-point Gauss–Kronrod–Patterson quadrature.
pub struct GaussKronrodNonAdaptive {
  priv state : IntegratorBase
  priv mut relative_accuracy : Double
}

///|
pub fn GaussKronrodNonAdaptive::new(
  absolute_accuracy : Double,
  max_evaluations : @base.Size,
  relative_accuracy : Double,
) -> GaussKronrodNonAdaptive raise @base.QlError {
  {
    state: IntegratorBase::new(absolute_accuracy, max_evaluations),
    relative_accuracy,
  }
}

///|
pub fn GaussKronrodNonAdaptive::set_relative_accuracy(
  self : GaussKronrodNonAdaptive,
  relative_accuracy : Double,
) -> Unit {
  self.relative_accuracy = relative_accuracy
}

///|
pub fn GaussKronrodNonAdaptive::relative_accuracy(
  self : GaussKronrodNonAdaptive,
) -> Double {
  self.relative_accuracy
}

///|
pub impl Integrator for GaussKronrodNonAdaptive with fn base(self) {
  self.state
}

///|
pub impl Integrator for GaussKronrodNonAdaptive with fn integrate(self, f, a, b) {
  @base.ql_require(a < b, "b must be greater than a)")
  let half_length = 0.5 * (b - a)
  let center = 0.5 * (b + a)
  let f_center = f(center)

  // Retain the individual samples for the 21-point error estimate and the
  // paired sums for reuse in the 43- and 87-point rules.
  let values_x1 = FixedArray::make(5, (0.0, 0.0))
  let values_x2 = FixedArray::make(5, (0.0, 0.0))
  let saved_sums = FixedArray::make(21, 0.0)
  let mut res10 = 0.0
  let mut res21 = kronrod_w21b[5] * f_center
  let mut res_abs = kronrod_w21b[5] * f_center.abs()
  for k in 0..<5 {
    let abscissa = half_length * kronrod_x1[k]
    let plus = f(center + abscissa)
    let minus = f(center - abscissa)
    let sum = plus + minus
    res10 += kronrod_w10[k] * sum
    res21 += kronrod_w21a[k] * sum
    res_abs += kronrod_w21a[k] * (plus.abs() + minus.abs())
    saved_sums[k] = sum
    values_x1[k] = (plus, minus)
  }
  for k in 0..<5 {
    let abscissa = half_length * kronrod_x2[k]
    let plus = f(center + abscissa)
    let minus = f(center - abscissa)
    let sum = plus + minus
    res21 += kronrod_w21b[k] * sum
    res_abs += kronrod_w21b[k] * (plus.abs() + minus.abs())
    saved_sums[k + 5] = sum
    values_x2[k] = (plus, minus)
  }

  let result21 = res21 * half_length
  res_abs *= half_length
  let mean = 0.5 * res21
  let mut res_asc = kronrod_w21b[5] * (f_center - mean).abs()
  for k in 0..<5 {
    let (plus_x1, minus_x1) = values_x1[k]
    let (plus_x2, minus_x2) = values_x2[k]
    res_asc += kronrod_w21a[k] *
      ((plus_x1 - mean).abs() + (minus_x1 - mean).abs()) +
      kronrod_w21b[k] * ((plus_x2 - mean).abs() + (minus_x2 - mean).abs())
  }
  // QuantLib rescales the first error before scaling res_asc by half_length.
  let error21 = kronrod_rescale_error(
    (res21 - res10) * half_length,
    res_abs,
    res_asc,
  )
  res_asc *= half_length
  if error21 < Integrator::absolute_accuracy(self) ||
    error21 < self.relative_accuracy * result21.abs() {
    self.state.set_absolute_error(error21)
    self.state.set_number_of_evaluations(21)
    return result21
  }

  let mut res43 = kronrod_w43b[11] * f_center
  for k in 0..<10 {
    res43 += saved_sums[k] * kronrod_w43a[k]
  }
  for k in 0..<11 {
    let abscissa = half_length * kronrod_x3[k]
    let sum = f(center + abscissa) + f(center - abscissa)
    res43 += sum * kronrod_w43b[k]
    saved_sums[k + 10] = sum
  }
  let result43 = res43 * half_length
  let error43 = kronrod_rescale_error(
    (res43 - res21) * half_length,
    res_abs,
    res_asc,
  )
  if error43 < Integrator::absolute_accuracy(self) ||
    error43 < self.relative_accuracy * result43.abs() {
    self.state.set_absolute_error(error43)
    self.state.set_number_of_evaluations(43)
    return result43
  }

  let mut res87 = kronrod_w87b[22] * f_center
  for k in 0..<21 {
    res87 += saved_sums[k] * kronrod_w87a[k]
  }
  for k in 0..<22 {
    let abscissa = half_length * kronrod_x4[k]
    res87 += kronrod_w87b[k] * (f(center + abscissa) + f(center - abscissa))
  }
  let error87 = kronrod_rescale_error(
    (res87 - res43) * half_length,
    res_abs,
    res_asc,
  )
  self.state.set_absolute_error(error87)
  self.state.set_number_of_evaluations(87)
  res87 * half_length
}

// Symmetric 7-point Gauss and 15-point Gauss–Kronrod rules.

///|
let kronrod_g7w : FixedArray[Double] = [
  0.417959183673469, 0.381830050505119, 0.279705391489277, 0.129484966168870,
]

///|
let kronrod_k15w : FixedArray[Double] = [
  0.209482141084728, 0.204432940075298, 0.190350578064785, 0.169004726639267, 0.140653259715525,
  0.104790010322250, 0.063092092629979, 0.022935322010529,
]

///|
let kronrod_k15t : FixedArray[Double] = [
  0.000000000000000, 0.207784955007898, 0.405845151377397, 0.586087235467691, 0.741531185599394,
  0.864864423359769, 0.949107912342758, 0.991455371120813,
]

///|
/// Adaptive integration with a 15-point Gauss–Kronrod rule.
pub struct GaussKronrodAdaptive {
  priv state : IntegratorBase
}

///|
pub fn GaussKronrodAdaptive::new(
  tolerance : Double,
  max_function_evaluations~ : @base.Size = @base.null(),
) -> GaussKronrodAdaptive raise @base.QlError {
  let state = IntegratorBase::new(tolerance, max_function_evaluations)
  @base.ql_require(
    max_function_evaluations >= 15,
    "required maxEvaluations (\{max_function_evaluations}) not allowed. It must be >= 15",
  )
  { state, }
}

///|
pub impl Integrator for GaussKronrodAdaptive with fn base(self) {
  self.state
}

///|
pub impl Integrator for GaussKronrodAdaptive with fn integrate(self, f, a, b) {
  self.integrate_recursively(f, a, b, Integrator::absolute_accuracy(self))
}

///|
fn GaussKronrodAdaptive::integrate_recursively(
  self : GaussKronrodAdaptive,
  f : (Double) -> Double raise,
  a : Double,
  b : Double,
  tolerance : Double,
) -> Double raise {
  let half_length = (b - a) / 2.0
  let center = (a + b) / 2.0
  let fc = f(center)
  let mut gauss = fc * kronrod_g7w[0]
  let mut kronrod = fc * kronrod_k15w[0]
  for j in 1..<4 {
    let j2 = 2 * j
    let t = half_length * kronrod_k15t[j2]
    let sum = f(center - t) + f(center + t)
    gauss += sum * kronrod_g7w[j]
    kronrod += sum * kronrod_k15w[j2]
  }
  for j2 = 1; j2 < 8; j2 = j2 + 2 {
    let t = half_length * kronrod_k15t[j2]
    let sum = f(center - t) + f(center + t)
    kronrod += sum * kronrod_k15w[j2]
  }
  gauss = half_length * gauss
  kronrod = half_length * kronrod
  self.state.increase_number_of_evaluations(15)
  if (kronrod - gauss).abs() < tolerance {
    return kronrod
  }
  @base.ql_require(
    Integrator::number_of_evaluations(self) + 30 <=
    Integrator::max_evaluations(self),
    "maximum number of function evaluations exceeded",
  )
  self.integrate_recursively(f, a, center, tolerance / 2.0) +
  self.integrate_recursively(f, center, b, tolerance / 2.0)
}
