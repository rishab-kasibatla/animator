//// Animator -- an application for program-generated drawings.
import animals.{type Animal, Lion, Elephant, Snake, Eagle, Mouse}
import data
import gleam/int
import gleam/float
import gleam/list
import render
import builtins
import drawing
import editor
import errors
import gleam/result
import gleam/string
import lustre
import lustre/attribute as attr
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import parser
import shape.{type Path, Point}

/// Your app's public address, once you've deployed it in Problem 13, such as
/// "https://your-username.github.io/animator/".
pub const public_url = "https://rishab-kasibatla.github.io/animator/"

/// Set to True if you would like your app's URL included in the course gallery.
pub const include_app_in_gallery = False

/// A link to your video from Problem 14, which anyone with the link can watch.
pub const video_url = ""

/// Set to True if you would like your video included in the course gallery.
pub const include_video_in_gallery = False

const default_code = "fn draw(shape_slider: Int) -> List(Path) {\n  [Path(Line(Point(0, 0), Point(100, 100)), 0, 10, 2)]\n}\n"

// ── Model ──────────────────────────────────────────────────────────────────────

pub type Model {
  Model(
    source: String,
    code_open: Bool,
    output: String,
    shape_slider: Int,
    speed: Float,
    drawings: List(#(String, String)),
    selected: String,
    game_open: Bool,
    player_health: Int,
    computer_health: Int,
    player_animal: String,
    computer_animal: String,
    battle_result: String,
    player_animation: String,
    computer_animation: String,
    round: Int,
  )
}

pub type Msg {
  SetCode(String)
  ToggleCode
  SetShape(String)
  SetSpeed(String)
  SelectDrawing(String)
  ToggleGame
  ChooseAnimal(Animal)
  RestartGame
}

// ── Init ───────────────────────────────────────────────────────────────────────

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  let drawings = data.load_library()
  let selected = data.load_selected()

  let #(selected, source) =
    list.find(drawings, fn(drawing) {
      drawing.0 == selected
    })
    |> result.unwrap(#("fan", default_code))

  #(
    Model(
      source: source,
      code_open: True,
      output: "",
      shape_slider: 10,
      speed: 1.0,
      drawings: drawings,
      selected: selected,
      game_open: False,
      player_health: 100,
      computer_health: 100,
      player_animal: "?",
      computer_animal: "?",
      battle_result: "Choose your animal!",
      player_animation: "",
      computer_animation: "",
      round: 0,
    ),
    effect.batch([
      editor.mount(source, SetCode),
      effect.from(fn(dispatch) {
        dispatch(SetCode(source))
      }),
    ]),
  )
}

// Parse and evaluate a draw function at the given shape-slider value, returning
// the rendered paths on success, or a human-readable message on failure.
fn run_source(shape_slider: Int, source: String) -> Result(List(Path), String) {
  case parser.parse_program(source, builtins.global_frame()) {
    Error(msg) -> Error(msg)
    Ok(program) ->
      drawing.try_draw(shape_slider, program)
      // Convert Error(EvalError) to Error(String) with a useful error message.
      |> result.map_error(errors.error_message)
  }
}

// ── Update ─────────────────────────────────────────────────────────────────────

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    ToggleGame ->
  #(Model(..model, game_open: !model.game_open), effect.none())

RestartGame -> {
  render.set_battle_drawing([])
  #(
    Model(
      ..model,
      player_health: 100,
      computer_health: 100,
      player_animal: "?",
      computer_animal: "?",
      battle_result: "Choose your animal!",
      player_animation: "",
      computer_animation: "",
      round: 0,
    ),
    effect.none(),
  )
}
ChooseAnimal(player) -> {
  case model.player_health == 0 || model.computer_health == 0 {
    True -> #(model, effect.none())

    False -> {
      let computer = animals.random_animal()
      case player == computer {
  True -> render.set_battle_drawing([])
  False -> {
    case animals.beats(player, computer) {
      True -> render.set_battle_drawing(attack_effect(player))
      False -> render.set_battle_drawing(attack_effect(computer))
    }
  }
}

      let player_animation = case player == computer {
  True -> ""
  False -> {
    case animals.beats(player, computer) {
      True -> animals.attack(player)
      False -> "damage"
    }
  }
}

let computer_animation = case player == computer {
  True -> ""
  False -> {
    case animals.beats(computer, player) {
      True -> animals.attack(computer)
      False -> "damage"
    }
  }
}

      let #(ph, ch) = animals.battle(
        player,
        computer,
        model.player_health,
        model.computer_health,
      )

      let message = case ph, ch {
        0, _ -> "Game over! Computer wins!"
        _, 0 -> "Congratulations! You win!"
        _, _ -> {
          case player == computer {
            True -> "Tie! No damage dealt."
            False -> {
              case animals.beats(player, computer) {
                True -> "You win the round! Computer loses 20 HP."
                False -> "Computer wins the round! You lose 20 HP."
              }
            }
          }
        }
      }

      #(
        Model(
          ..model,
          player_health: ph,
          computer_health: ch,
          player_animal: animals.name(player),
          computer_animal: animals.name(computer),
          battle_result: message,
          player_animation: player_animation,
          computer_animation: computer_animation,
          round: model.round + 1,
        ),
        effect.none(),
      )
    }
  }
}
    ToggleCode ->
      #(Model(..model, code_open: !model.code_open), effect.none())

    SetCode(text) -> {
      let drawings = list.map(model.drawings, fn(drawing) {
        case drawing.0 == model.selected {
          True -> #(drawing.0, text)
          False -> drawing
        }
      })

      data.save_library(drawings)
      data.save_selected(model.selected)

      let model = Model(..model, drawings: drawings, source: text)

      case run_source(model.shape_slider, text) {
        Ok(paths) -> {
          render.set_drawing(
            list.map(paths, fn(path) {
              render.render_path(path, "black")
            })
          )
          render.reset_clock()
          #(Model(..model, output: ""), effect.none())
        }

        Error(msg) -> {
          render.set_drawing([])
          #(Model(..model, output: msg), effect.none())
        }
      }
    }

    SetShape(text) ->
      case int.parse(text) {
        Ok(value) ->
          update(
            Model(..model, shape_slider: value),
            SetCode(model.source),
          )
        Error(_) -> #(model, effect.none())
      }

SetSpeed(value) -> {
  case int.parse(value) {
    Ok(speed) -> {
      render.set_speed(int.to_float(speed))
      #(model, effect.none())
    }
    Error(_) -> #(model, effect.none())
  }
}

    SelectDrawing(name) -> {
      case name == "" {
        True -> {
          let new_name = data.prompt_drawing_name()

          case new_name == "" {
            True -> #(model, effect.none())

            False -> {
              case list.find(model.drawings, fn(drawing) {
                drawing.0 == new_name
              }) {
                Ok(_) -> update(model, SelectDrawing(new_name))

                Error(_) -> {
                  let drawings = list.append(
                    model.drawings,
                    [#(new_name, default_code)],
                  )

                  data.save_library(drawings)

                  update(
                    Model(..model, drawings: drawings),
                    SelectDrawing(new_name),
                  )
                }
              }
            }
          }
        }

        False -> {
          case list.find(model.drawings, fn(drawing) {
            drawing.0 == name
          }) {
            Error(_) -> #(model, effect.none())

            Ok(#(_, source)) -> {
              let #(new_model, effects) =
                update(
                  Model(..model, selected: name),
                  SetCode(source),
                )

              #(
                new_model,
                effect.batch([
                  effects,
                  editor.mount(source, SetCode),
                ]),
              )
            }
          }
        }
      }
    }
  }
}

// ── View ──────────────────────────────────────────────────────────────────
//
// Two side-by-side panes: the code editor on the left and its rendered output on
// the right. The code column can be hidden to expand the right pane.

pub fn view(model: Model) -> Element(Msg) {
  let app_class = case model.code_open {
    True -> "app"
    False -> "app code-hidden"
  }

  html.div([], [
    html.button([
      event.on_click(ToggleGame),
      attr.attribute(
        "style",
        "padding: 10px; margin: 5px;",
      ),
    ], [
      html.text(case model.game_open {
        True -> "Return to Animator"
        False -> "Play Animal Kingdom"
      }),
    ]),

    html.div([
      attr.class(app_class),
      attr.attribute("style", case model.game_open {
        True -> "display: none;"
        False -> ""
      }),
    ], [
      html.div([attr.class("code-col")], [
        editor.view_panel(ToggleCode),
      ]),
      view_anim(model),
    ]),

    case model.game_open {
      True -> view_game(model)
      False -> element.none()
    },
  ])
}

fn view_anim(model: Model) -> Element(Msg) {
  html.div([attr.class("canvas-area")], [
  view_reveal_code(model),
  view_library(model),

    html.canvas([
      attr.id("animation-canvas"),
      attr.class("canvas"),
    ]),

    html.div([], [
      html.text("Shape"),

      html.input([
        attr.type_("range"),
        attr.attribute("min", "0"),
        attr.attribute("max", "100"),
        attr.value(int.to_string(model.shape_slider)),
        attr.attribute("data-test-id", "shape-slider"),
        event.on_input(SetShape),
      ]),

      html.text("Speed"),

      html.input([
        attr.type_("range"),
        attr.attribute("min", "-3.0"),
        attr.attribute("max", "3.0"),
        attr.attribute("step", "0.1"),
        attr.value(float.to_string(model.speed)),
        attr.attribute("data-test-id", "speed-slider"),
        event.on_input(SetSpeed),
      ]),
    ]),

    html.pre([attr.class("output")], [
      html.text(model.output),
    ]),
  ])
}

fn view_library(model: Model) -> Element(Msg) {
  html.select(
    [
      attr.attribute("data-test-id", "drawing-select"),
      event.on_input(SelectDrawing),
    ],
    list.append(
      list.map(model.drawings, fn(drawing) {
        html.option([
          attr.value(drawing.0),
          attr.selected(drawing.0 == model.selected),
        ], drawing.0)
      }),
      [
        html.option([attr.value("")], "New Drawing"),
      ],
    ),
  )
}

// The button that brings the code column back, overlaid on the top-left of the
// right pane. Nothing is rendered while the column is already showing (its own
// header holds the button that hides it).
fn view_reveal_code(model: Model) -> Element(Msg) {
  case model.code_open {
    True -> element.none()
    False ->
      html.button(
        [
          attr.class("icon-btn reveal-code"),
          attr.attribute("title", "Show code"),
          event.on_click(ToggleCode),
        ],
        [html.text("⟩")],
      )
  }
}

fn health_bar(health: Int) -> Element(Msg) {
  let color = case health > 60, health > 20 {
    True, _ -> "green"
    False, True -> "orange"
    False, False -> "red"
  }

  html.div([
    attr.attribute(
      "style",
      "background: #ddd; width: 100%; height: 25px; border-radius: 8px;",
    ),
  ], [
    html.div([
      attr.class("health-fill"),
      attr.attribute(
        "style",
        "height: 25px; border-radius: 8px; background: "
        <> color
        <> "; width: "
        <> int.to_string(health)
        <> "%;",
      ),
    ], []),
  ])
}

fn animal_button(animal: Animal, model: Model) -> Element(Msg) {
  html.button([
    attr.class("animal-button"),
    event.on_click(ChooseAnimal(animal)),
    attr.disabled(
      model.player_health == 0 || model.computer_health == 0,
    ),
  ], [
    html.text(animals.name(animal)),
  ])
}

fn view_game(model: Model) -> Element(Msg) {
  html.div([attr.class("animal-game")], [
    html.h1([], [
      html.text("ANIMAL KINGDOM: BATTLE OF FIVE"),
    ]),

    html.h3([], [
      html.text("Player: " <> int.to_string(model.player_health) <> " HP"),
    ]),

    health_bar(model.player_health),

    html.h3([], [
      html.text("Computer: " <> int.to_string(model.computer_health) <> " HP"),
    ]),

    health_bar(model.computer_health),

    html.div([attr.class("battle-arena")], [
      html.canvas([
  attr.id("battle-canvas"),
  attr.class("battle-canvas"),
  attr.attribute("width", "1000"),
  attr.attribute("height", "500"),
]),
  html.div([attr.class("fighter player")], [
    html.div([
      attr.class(
        model.player_animation
        <> animation_suffix(model.round)
      ),
    ], [
      html.text(model.player_animal),
    ]),
  ]),

  html.h2([], [html.text("VS")]),

  html.div([attr.class("fighter computer")], [
    html.div([
      attr.class(
        model.computer_animation
        <> animation_suffix(model.round)
      ),
    ], [
      html.text(model.computer_animal),
    ]),
  ]),
]),

    html.h3([
  attr.class(case model.player_health, model.computer_health {
    0, _ -> "battle-result defeat"
    _, 0 -> "battle-result victory"
    _, _ -> "battle-result"
  }),
], [
  html.text(model.battle_result),
]),

    html.h3([], [
      html.text("CHOOSE YOUR FIGHTER"),
    ]),

    html.div([], [
      animal_button(Lion, model),
      animal_button(Elephant, model),
      animal_button(Snake, model),
      animal_button(Eagle, model),
      animal_button(Mouse, model),
    ]),

    html.button([
      attr.class("restart-button"),
      event.on_click(RestartGame),
    ], [
      html.text("Restart Battle"),
    ]),

    html.div([attr.class("rules-panel")], [
      html.h2([], [html.text("Battle Rules")]),
      html.p([], [html.text("🦁 Lion defeats Eagle and Mouse")]),
      html.p([], [html.text("🐘 Elephant defeats Lion and Snake")]),
      html.p([], [html.text("🐍 Snake defeats Lion and Mouse")]),
      html.p([], [html.text("🦅 Eagle defeats Snake and Elephant")]),
      html.p([], [html.text("🐭 Mouse defeats Elephant and Eagle")]),
      html.p([], [html.text("Each loss costs 20 HP. Ties deal no damage.")]),
    ]),
  ])
}

fn animation_suffix(round: Int) -> String {
  case round % 2 == 0 {
    True -> " even"
    False -> " odd"
  }
}

// ── Main ───────────────────────────────────────────────────────────────────────

pub fn main() -> Nil {
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", Nil)
  Nil
}

fn attack_line(
  x1: Float,
  y1: Float,
  x2: Float,
  y2: Float,
  color: String,
) -> render.RenderPath {
  render.RenderPath(
    [Point(x1, y1), Point(x2, y2)],
    12.0,
    color,
    0.0,
    5.0,
  )
}

fn attack_effect(animal: Animal) -> List(render.RenderPath) {
  case animal {
    Lion -> [
      attack_line(-200.0, -250.0, -50.0, 250.0, "orange"),
      attack_line(-50.0, -250.0, 100.0, 250.0, "orange"),
      attack_line(100.0, -250.0, 250.0, 250.0, "orange"),
    ]

    Elephant -> [
      attack_line(0.0, 0.0, -350.0, -300.0, "white"),
      attack_line(0.0, 0.0, 350.0, -300.0, "white"),
      attack_line(0.0, 0.0, -350.0, 300.0, "white"),
      attack_line(0.0, 0.0, 350.0, 300.0, "white"),
      attack_line(-350.0, 0.0, 350.0, 0.0, "white"),
    ]

    Snake -> [
      attack_line(-300.0, -200.0, -100.0, 200.0, "lime"),
      attack_line(-100.0, 200.0, 100.0, -200.0, "lime"),
      attack_line(100.0, -200.0, 300.0, 200.0, "lime"),
    ]

    Eagle -> [
      attack_line(-350.0, -350.0, 250.0, 250.0, "cyan"),
      attack_line(-200.0, -350.0, 400.0, 250.0, "cyan"),
    ]

    Mouse -> [
      attack_line(-400.0, -150.0, 400.0, -150.0, "yellow"),
      attack_line(-300.0, 0.0, 300.0, 0.0, "yellow"),
      attack_line(-400.0, 150.0, 400.0, 150.0, "yellow"),
    ]
  }
}
