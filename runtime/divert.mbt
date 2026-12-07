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
