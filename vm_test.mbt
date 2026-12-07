///|
test "vm_linear_dialogue_and_tags" {
  let json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "^Line 1", {"#": "tag1"}, "\n",
    #|    "^Line 2", "\n",
    #|    "done",
    #|    null
    #|  ]
    #|}
  let story = Story::from_json(json)
  assert_eq(story.can_continue(), true)
  let line1 = story.continue_story()
  assert_eq(line1, "Line 1\n")
  assert_eq(story.current_tags(), ["tag1"])

  let line2 = story.continue_story()
  assert_eq(line2, "Line 2\n")
  assert_eq(story.current_tags(), [])
  let end_str = story.continue_story()
  assert_eq(end_str, "")
  assert_eq(story.can_continue(), false)
}

///|
test "vm_glue" {
  let json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "^Hello ", "\n", "<>", "\n", "^world!", "\n", "done", null
    #|  ]
    #|}
  let story = Story::from_json(json)
  let text = story.continue_maximally()
  assert_eq(text, "Hello world!\n")
}

///|
test "vm_choices_and_divert" {
  let json2 =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "^What do you do?", "\n",
    #|    "ev", "^Go left", "/ev", {"*": "c-0", "flg": 4},
    #|    "ev", "^Go right", "/ev", {"*": "c-1", "flg": 4},
    #|    "done",
    #|    {"c-0": ["^You went left.", "\n", "done", {"#f": 5}], "c-1": ["^You went right.", "\n", "done", {"#f": 5}]}
    #|  ]
    #|}
  let story = Story::from_json(json2)
  let intro = story.continue_maximally()
  assert_eq(intro, "What do you do?\n")
  let choices = story.current_choices()
  assert_eq(choices.length(), 2)
  assert_eq(choices[0].text, "Go left")
  assert_eq(choices[1].text, "Go right")

  story.choose_choice_index(1)
  let outcome = story.continue_maximally()
  assert_eq(outcome, "You went right.\n")
}
