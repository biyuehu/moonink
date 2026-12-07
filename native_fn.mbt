///|
fn to_bool(v : Value) -> Bool {
  match v {
    Bool(b) => b
    Int(i) => i != 0
    Float(f) => f != 0.0
    String(s) => s.length() > 0
    _ => true
  }
}

///|
fn to_double(v : Value) -> Double raise InkError {
  match v {
    Int(i) => i.to_double()
    Float(f) => f
    Bool(b) => if b { 1.0 } else { 0.0 }
    _ => raise RuntimeError("Cannot convert value to float")
  }
}

///|
fn to_string_val(v : Value) -> String {
  match v {
    String(s) => s
    Int(i) => i.to_string()
    Float(f) => f.to_string()
    Bool(b) => b.to_string()
    DivertTarget(p) => p.to_string()
    VariablePointer(n, _) => n
  }
}

///|
pub fn eval_native_call(
  name : String,
  stack : Array[RuntimeObject],
) -> Unit raise InkError {
  // 一元运算
  match name {
    "!" => {
      let a = pop_val(stack)
      stack.push(Val(Bool(!to_bool(a))))
      return
    }
    "_" | "~" => {
      let a = pop_val(stack)
      match a {
        Int(i) => stack.push(Val(Int(-i)))
        Float(f) => stack.push(Val(Float(-f)))
        _ => raise RuntimeError("Unary negate on non-number")
      }
      return
    }
    "FLOOR" => {
      let a = pop_val(stack)
      stack.push(Val(Int(to_double(a).floor().to_int())))
      return
    }
    "CEILING" => {
      let a = pop_val(stack)
      stack.push(Val(Int(to_double(a).ceil().to_int())))
      return
    }
    "INT" => {
      let a = pop_val(stack)
      match a {
        Int(i) => stack.push(Val(Int(i)))
        Float(f) => stack.push(Val(Int(f.to_int())))
        Bool(b) => stack.push(Val(Int(if b { 1 } else { 0 })))
        _ => raise RuntimeError("Cannot cast to INT")
      }
      return
    }
    "FLOAT" => {
      let a = pop_val(stack)
      stack.push(Val(Float(to_double(a))))
      return
    }
    _ => ()
  }

  // 二元运算：先弹出右操作数 b，再弹出左操作数 a
  let b = pop_val(stack)
  let a = pop_val(stack)
  let res : Value = match name {
    "+" =>
      match (a, b) {
        (Int(x), Int(y)) => Int(x + y)
        (Float(x), Float(y)) => Float(x + y)
        (Int(x), Float(y)) => Float(x.to_double() + y)
        (Float(x), Int(y)) => Float(x + y.to_double())
        (String(x), _) => String(x + to_string_val(b))
        (_, String(y)) => String(to_string_val(a) + y)
        _ => raise RuntimeError("Invalid operands for +")
      }
    "-" =>
      match (a, b) {
        (Int(x), Int(y)) => Int(x - y)
        (Float(x), Float(y)) => Float(x - y)
        (Int(x), Float(y)) => Float(x.to_double() - y)
        (Float(x), Int(y)) => Float(x - y.to_double())
        _ => raise RuntimeError("Invalid operands for -")
      }
    "*" =>
      match (a, b) {
        (Int(x), Int(y)) => Int(x * y)
        (Float(x), Float(y)) => Float(x * y)
        (Int(x), Float(y)) => Float(x.to_double() * y)
        (Float(x), Int(y)) => Float(x * y.to_double())
        _ => raise RuntimeError("Invalid operands for *")
      }
    "/" =>
      match (a, b) {
        (Int(x), Int(y)) => {
          if y == 0 {
            raise RuntimeError("Division by zero")
          }
          Int(x / y)
        }
        (Float(x), Float(y)) => Float(x / y)
        (Int(x), Float(y)) => Float(x.to_double() / y)
        (Float(x), Int(y)) => Float(x / y.to_double())
        _ => raise RuntimeError("Invalid operands for /")
      }
    "%" =>
      match (a, b) {
        (Int(x), Int(y)) => {
          if y == 0 {
            raise RuntimeError("Modulo by zero")
          }
          Int(x % y)
        }
        (Float(x), Float(y)) => Float(x % y)
        (Int(x), Float(y)) => Float(x.to_double() % y)
        (Float(x), Int(y)) => Float(x % y.to_double())
        _ => raise RuntimeError("Invalid operands for %")
      }
    "==" => Bool(values_equal(a, b))
    "!=" => Bool(!values_equal(a, b))
    "<" => Bool(compare_values(a, b) < 0)
    ">" => Bool(compare_values(a, b) > 0)
    "<=" => Bool(compare_values(a, b) <= 0)
    ">=" => Bool(compare_values(a, b) >= 0)
    "&&" => Bool(to_bool(a) && to_bool(b))
    "||" => Bool(to_bool(a) || to_bool(b))
    "MIN" => if compare_values(a, b) <= 0 { a } else { b }
    "MAX" => if compare_values(a, b) >= 0 { a } else { b }
    "POW" => Float(@math.pow(to_double(a), to_double(b)))
    "?" =>
      match (a, b) {
        (String(s1), String(s2)) => Bool(s1.contains(s2))
        _ => Bool(false)
      }
    "!?" =>
      match (a, b) {
        (String(s1), String(s2)) => Bool(!s1.contains(s2))
        _ => Bool(true)
      }
    _ => raise RuntimeError("Unknown native function: " + name)
  }
  stack.push(Val(res))
}

///|
fn pop_val(stack : Array[RuntimeObject]) -> Value raise InkError {
  match stack.pop() {
    Some(Val(v)) => v
    _ => raise RuntimeError("Expected Value on evaluation stack")
  }
}

///|
fn values_equal(a : Value, b : Value) -> Bool {
  match (a, b) {
    (Int(x), Float(y)) => x.to_double() == y
    (Float(x), Int(y)) => x == y.to_double()
    (Bool(x), Int(y)) => (if x { 1 } else { 0 }) == y
    (Int(x), Bool(y)) => x == (if y { 1 } else { 0 })
    _ => a == b
  }
}

///|
fn compare_values(a : Value, b : Value) -> Int32 raise InkError {
  match (a, b) {
    (Int(x), Int(y)) => if x < y { -1 } else if x > y { 1 } else { 0 }
    (Float(x), Float(y)) => if x < y { -1 } else if x > y { 1 } else { 0 }
    (Int(x), Float(y)) => {
      let dx = x.to_double()
      if dx < y {
        -1
      } else if dx > y {
        1
      } else {
        0
      }
    }
    (Float(x), Int(y)) => {
      let dy = y.to_double()
      if x < dy {
        -1
      } else if x > dy {
        1
      } else {
        0
      }
    }
    (String(x), String(y)) => x.compare(y)
    _ => raise RuntimeError("Cannot compare values")
  }
}
