///|
test "save_and_load_state_consistency" {
  let json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "ev", 5, {"VAR=": "hp", "re": false}, "/ev",
    #|    "^HP: ", "ev", {"VAR?": "hp"}, "out", "/ev", "\n",
    #|    "ev", "^Heal", "/ev", {"*": "c-0", "flg": 4},
    #|    "ev", "^Fight", "/ev", {"*": "c-1", "flg": 4},
    #|    "done",
    #|    {
    #|      "c-0": ["ev", {"VAR?": "hp"}, 3, "+", {"VAR=": "hp", "re": true}, "/ev", "^Healed to ", "ev", {"VAR?": "hp"}, "out", "/ev", "\n", "done", {"#f": 5}],
    #|      "c-1": ["^Fought!", "\n", "done", {"#f": 5}]
    #|    }
    #|  ]
    #|}
  let story1 = Story::from_json(json)
  let out1 = story1.continue_maximally()
  assert_eq(out1, "HP: 5\n")
  let saved = story1.save_state_json()

  // 在 story1 上直接选择
  story1.choose_choice_index(0)
  let res1 = story1.continue_maximally()

  // 在 story2 上加载存档后再选择
  let story2 = Story::from_json(json)
  story2.load_state_json(saved)
  story2.choose_choice_index(0)
  let res2 = story2.continue_maximally()

  assert_eq(res1, "Healed to 8\n")
  assert_eq(res1, res2)
}

///|
test "deterministic_random" {
  let json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "ev", 12345, "srnd", "pop", "/ev",
    #|    "ev", 1, 100, "rnd", "out", "/ev", "\n",
    #|    "done",
    #|    null
    #|  ]
    #|}
  let s1 = Story::from_json(json)
  let s2 = Story::from_json(json)
  assert_eq(s1.continue_maximally(), s2.continue_maximally())
}
