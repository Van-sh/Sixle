import gleam/bool
import gleam/dict
import gleam/int
import gleam/list
import gleam/option
import gleam/string
import lustre
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import words

pub fn main() -> Nil {
  let assert [word] = words.list() |> list.sample(1)
  let app = lustre.simple(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", word)

  Nil
}

type Model {
  Model(word: List(UtfCodepoint), guesses: List(Guess))
}

type Guess {
  Guessed(word: List(UtfCodepoint), checks: List(LetterMatches))
  Guessing(reversed_word: List(UtfCodepoint))
}

type LetterMatches {
  NoMatch
  LetterMatchesButNotLocation
  ExactMatch
}

fn init(word: String) -> Model {
  Model(word: string.to_utf_codepoints(word), guesses: [new_guess()])
}

type Message {
  Noop
  UserPressedBackspace
  UserPressedKey(UtfCodepoint)
  UserSubmitted
}

fn update(model: Model, message: Message) -> Model {
  case message {
    Noop -> model
    UserPressedBackspace -> {
      case model.guesses {
        [Guessing(word), ..rest] -> {
          let word = case word {
            [] -> word
            [_, ..word] -> word
          }
          Model(..model, guesses: [Guessing(reversed_word: word), ..rest])
        }
        _ -> model
      }
    }
    UserPressedKey(key) -> {
      case model.guesses {
        [Guessing(word), ..rest] -> {
          let word = case list.length(word) {
            6 -> word
            _ -> [key, ..word]
          }

          Model(..model, guesses: [Guessing(reversed_word: word), ..rest])
        }
        _ -> model
      }
    }
    UserSubmitted -> {
      case model.guesses {
        [Guessing(word), ..rest] ->
          case list.length(word) {
            6 -> {
              let word = list.reverse(word)

              let is_word_invalid =
                word
                |> string.from_utf_codepoints
                |> list.contains(words.list(), _)
                |> bool.negate

              use <- bool.guard(is_word_invalid, model)

              let diff_result = diff_words(model.word, word)
              Model(..model, guesses: [
                new_guess(),
                Guessed(word:, checks: diff_result),
                ..rest
              ])
            }
            _ -> model
          }
        _ -> model
      }
    }
  }
}

fn keypress_handler(key: String) -> Message {
  case key {
    "Backspace" -> UserPressedBackspace
    "Enter" -> UserSubmitted
    key -> {
      let key = string.lowercase(key)
      case key {
        "a"
        | "b"
        | "c"
        | "d"
        | "e"
        | "f"
        | "g"
        | "h"
        | "j"
        | "i"
        | "k"
        | "l"
        | "m"
        | "n"
        | "o"
        | "p"
        | "q"
        | "r"
        | "s"
        | "t"
        | "u"
        | "v"
        | "x"
        | "y"
        | "z" -> {
          let assert [key] = string.to_utf_codepoints(key)
          UserPressedKey(key)
        }
        _ -> Noop
      }
    }
  }
}

fn view(model: Model) -> Element(Message) {
  html.div(
    [
      attribute.class(
        "h-dvh w-dvw bg-(--background) text-(--foreground) flex flex-col justify-center items-center",
      ),
      attribute.tabindex(0),
      attribute.autofocus(True),
      event.on_keydown(keypress_handler),
    ],
    [
      html.text(string.inspect(model)),
    ],
  )
}

fn new_guess() -> Guess {
  Guessing(reversed_word: [])
}

// TODO: This needs to move to the backend once that's implemented
fn diff_words(
  original: List(UtfCodepoint),
  check: List(UtfCodepoint),
) -> List(LetterMatches) {
  let exact_matches = list.map2(check, original, fn(a, b) { a == b })

  let leftover_letters =
    list.zip(original, exact_matches)
    |> list.fold(dict.new(), fn(acc, val) {
      let #(original_letter, exact_match) = val
      use <- bool.guard(exact_match, acc)

      dict.upsert(acc, original_letter, fn(val) {
        option.unwrap(val, 0) |> int.add(1)
      })
    })

  let #(reversed_matches, _) =
    list.zip(check, exact_matches)
    |> list.fold(#([], leftover_letters), fn(acc, val) {
      let #(check_letter, exact_match) = val
      let #(reversed_matches, leftover_letters) = acc
      case exact_match {
        True -> #([ExactMatch, ..reversed_matches], leftover_letters)
        False ->
          case dict.get(leftover_letters, check_letter) {
            Ok(count) if count > 0 -> {
              #(
                [LetterMatchesButNotLocation, ..reversed_matches],
                dict.insert(leftover_letters, check_letter, count - 1),
              )
            }
            _ -> #([NoMatch, ..reversed_matches], leftover_letters)
          }
      }
    })

  list.reverse(reversed_matches)
}
