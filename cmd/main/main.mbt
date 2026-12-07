///|
fn main {
  let demo_json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "ev", 10, {"VAR=": "coins", "re": false}, "/ev",
    #|    "^Welcome to MoonInk! You have ", "ev", {"VAR?": "coins"}, "out", "/ev", "^ coins.", "\n",
    #|    "ev", "^Buy a potion (5 coins)", "/ev", {"*": "c-0", "flg": 4},
    #|    "ev", "^Leave the shop", "/ev", {"*": "c-1", "flg": 4},
    #|    "done",
    #|    {
    #|      "c-0": [
    #|        "ev", {"VAR?": "coins"}, 5, "-", {"VAR=": "coins", "re": true}, "/ev",
    #|        "^You bought a potion! Coins left: ", "ev", {"VAR?": "coins"}, "out", "/ev", "\n",
    #|        "done",
    #|        {"#f": 5}
    #|      ],
    #|      "c-1": [
    #|        "^You left the shop safely.", "\n",
    #|        "done",
    #|        {"#f": 5}
    #|      ]
    #|    }
    #|  ]
    #|}
  let story = @runtime.Story::from_json(demo_json) catch {
    _ => {
      println("Error loading story")
      return
    }
  }
  println(story.continue_maximally() catch { _ => "" })
  let choices = story.current_choices()
  for i, c in choices {
    println("  [" + (i + 1).to_string() + "] " + c.text)
  }
  if choices.length() > 0 {
    println("\n> Choosing option 1...")
    story.choose_choice_index(0) catch {
      _ => return
    }
    println(story.continue_maximally() catch { _ => "" })
  }
}
