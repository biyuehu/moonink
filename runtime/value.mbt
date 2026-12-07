///|
#derive(Eq, Debug)
pub(all) suberror InkError {
  InvalidJson(String)
  UnsupportedVersion(Int32)
  InvalidPath(String)
  RuntimeError(String)
  InvalidChoiceIndex(Int32)
  InvalidState(String)
}

///|
#derive(Eq, Debug)
pub(all) enum PushPopType {
  Tunnel
  Function
  FunctionEvaluationFromGame
}

///|
#derive(Eq, Debug)
pub(all) enum Value {
  Int(Int32)
  Float(Double)
  String(String)
  Bool(Bool)
  DivertTarget(Path)
  VariablePointer(String, Int32)
}
