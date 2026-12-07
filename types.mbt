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

///|
#derive(Eq, Debug)
pub(all) enum ControlCommand {
  EvalStart
  EvalOutput
  EvalEnd
  Duplicate
  PopEvaluatedValue
  PopFunction
  PopTunnel
  BeginString
  EndString
  NoOp
  ChoiceCount
  Turns
  TurnsSince
  ReadCount
  Random
  SeedRandom
  VisitIndex
  SequenceShuffleIndex
  StartThread
  Done
  End
  BeginTag
  EndTag
}

///|
#derive(Eq, Debug)
pub(all) struct Divert {
  target_path : Path?
  variable_divert_name : String?
  pushes_to_stack : Bool
  stack_push_type : PushPopType
  is_external : Bool
  external_args : Int32
  is_conditional : Bool
}

///|
#derive(Eq, Debug)
pub(all) struct ChoicePoint {
  path_on_choice : Path
  has_condition : Bool
  has_start_content : Bool
  has_choice_only_content : Bool
  once_only : Bool
  is_invisible_default : Bool
}

///|
#derive(Eq, Debug)
pub(all) enum RuntimeObject {
  Val(Value)
  Container(Container)
  Divert(Divert)
  Control(ControlCommand)
  ChoicePoint(ChoicePoint)
  VarRef(name~ : String, path_for_count~ : Path?)
  VarAssign(name~ : String, is_new_decl~ : Bool, is_global~ : Bool)
  NativeCall(String)
  Glue
  Void
  Tag(String)
}

///|
#derive(Eq, Debug)
pub(all) struct Container {
  name : String?
  content : Array[RuntimeObject]
  named_content : Map[String, Container]
  visits_should_be_counted : Bool
  turn_index_should_be_counted : Bool
  counting_at_start_only : Bool
}

///|
pub fn Container::new(
  name~ : String? = None,
  content~ : Array[RuntimeObject] = [],
  named_content~ : Map[String, Container] = Map::new(),
  visits_should_be_counted~ : Bool = false,
  turn_index_should_be_counted~ : Bool = false,
  counting_at_start_only~ : Bool = false,
) -> Container {
  {
    name,
    content,
    named_content,
    visits_should_be_counted,
    turn_index_should_be_counted,
    counting_at_start_only,
  }
}
