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
pub(all) struct Choice {
  text : String
  index : Int32
  target_path : Path
  thread_at_generation : Thread
  tags : Array[String]
}
