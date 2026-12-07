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
