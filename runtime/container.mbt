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
  named_content~ : Map[String, Container] = Map([]),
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
