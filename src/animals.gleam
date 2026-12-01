import gleam/int

pub type Animal {
  Lion
  Elephant
  Snake
  Eagle
  Mouse
}

pub fn beats(a: Animal, b: Animal) -> Bool {
  case a {
    Lion -> b == Eagle || b == Mouse
    Elephant -> b == Lion || b == Snake
    Snake -> b == Lion || b == Mouse
    Eagle -> b == Snake || b == Elephant
    Mouse -> b == Elephant || b == Eagle
  }
}

pub fn battle(
  player: Animal,
  computer: Animal,
  player_health: Int,
  computer_health: Int,
) -> #(Int, Int) {
  case player == computer {
    True -> #(player_health, computer_health)
    False -> {
      case beats(player, computer) {
        True -> #(player_health, computer_health - 20)
        False -> #(player_health - 20, computer_health)
      }
    }
  }
}

pub fn random_animal() -> Animal {
  case int.random(5) {
    0 -> Lion
    1 -> Elephant
    2 -> Snake
    3 -> Eagle
    _ -> Mouse
  }
}

pub fn name(animal: Animal) -> String {
  case animal {
    Lion -> "🦁 Lion"
    Elephant -> "🐘 Elephant"
    Snake -> "🐍 Snake"
    Eagle -> "🦅 Eagle"
    Mouse -> "🐭 Mouse"
  }
}

pub fn attack(animal: Animal) -> String {
  case animal {
    Lion -> "lion-attack"
    Elephant -> "elephant-attack"
    Snake -> "snake-attack"
    Eagle -> "eagle-attack"
    Mouse -> "mouse-attack"
  }
}