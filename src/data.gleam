//// The library of saved drawings. A drawing is a name and the source of its draw
//// function.

// ── localStorage (data_ffi.mjs) ───────────────────────────────────────────────

import examples
import gleam/list
import gleam/string
import gleam/result

/// The string stored in localStorage under key, or an Error if there isn't one.
@external(javascript, "./data_ffi.mjs", "storageGet")
pub fn storage_get(key: String) -> Result(String, Nil)

/// Store value in localStorage under key, replacing anything already there. If that
/// isn't possible, this logs the reason to the browser console.
@external(javascript, "./data_ffi.mjs", "storageSet")
pub fn storage_set(key: String, value: String) -> Nil

// ── The new-drawing prompt (data_ffi.mjs) ─────────────────────────────────────

/// Prompt the user to name a new drawing; "" (empty string) means they
/// cancelled or left it blank.
@external(javascript, "./data_ffi.mjs", "promptDrawingName")
pub fn prompt_drawing_name() -> String

pub fn save_library(drawings: List(#(String, String))) -> Nil {
  let names = list.map(drawings, fn(drawing) {
    drawing.0
  })

  storage_set("drawing_names", string.join(names, "\n"))

  list.each(drawings, fn(drawing) {
    storage_set("drawing_" <> drawing.0, drawing.1)
  })
}

pub fn load_library() -> List(#(String, String)) {
  case storage_get("drawing_names") {
    Error(_) -> examples.all

    Ok(names) ->
      list.map(string.split(names, "\n"), fn(name) {
        let source =
          storage_get("drawing_" <> name)
          |> result.unwrap("")

        #(name, source)
      })
  }
}

pub fn save_selected(name: String) -> Nil {
  storage_set("selected_drawing", name)
}

pub fn load_selected() -> String {
  storage_get("selected_drawing")
  |> result.unwrap("fan")
}
