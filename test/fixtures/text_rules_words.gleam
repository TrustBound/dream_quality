//// Rules of the tests that read texts.

import dream_errors.{get_cause}
import dream_quality.{
  FileOutcome, OnTexts, create_example, create_rule, create_text_finding,
  create_texts_setting, get_text, get_text_files, get_texts, set_name,
}
import gleam/list.{filter, flat_map, index_map, map}
import gleam/option.{None, Some}
import gleam/string.{contains, split}

/// The cause of the error of the outcome, or None when it has a report.
pub fn get_error_cause(outcome: dream_quality.FileOutcome) {
  let FileOutcome(report:, ..) = outcome
  case report {
    Ok(_) -> None
    Error(error) -> Some(get_cause(error))
  }
}

/// The setting `words`: the words to report.
pub fn words_setting() {
  create_texts_setting(
    name: "words",
    description: "The words to report.",
    default: ["TODO"],
  )
}

/// A rule that reports each line with a word of its setting, with the word.
pub fn create_words_rule(paths: List(String)) {
  let paths = case paths {
    [] -> ["notes.txt"]
    _ -> paths
  }
  create_rule(
    name: "Test.Words",
    description: "Reports the words.",
    check: OnTexts(paths:, find: fn(files, settings) {
      let words = get_texts(settings, words_setting())
      flat_map(get_text_files(files), fn(file) {
        split(get_text(file), "\n")
        |> index_map(fn(line, index) { #(line, index + 1) })
        |> flat_map(fn(line) {
          words
          |> filter(contains(line.0, _))
          |> map(fn(word) {
            create_text_finding(file, line: line.1, message: word)
          })
        })
      })
    }),
  )
}

/// The rule `Test.Word`, which reports TODO in notes.txt.
pub fn create_word_rule() {
  create_words_rule([])
  |> set_name("Test.Word")
}

/// An example of notes.txt: TODO is bad, done is good.
pub fn create_word_example() {
  create_example(path: "notes.txt", bad: "TODO", good: "done")
}
