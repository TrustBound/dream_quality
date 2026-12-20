import dream_quality.{
  type Finding, type Rule, type Settings, type TextFile, type Texts,
  type TextsSetting, OnTexts, create_rule, create_text_finding,
  create_texts_setting, get_text, get_text_files, get_texts, set_texts,
}
import gleam/list.{append, filter, flat_map, map}
import gleam/string.{contains, split}

/// The words that README.md must not use. A team gives its own list.
pub fn words_setting() -> TextsSetting {
  create_texts_setting(
    name: "words",
    description: "The words that README.md must not use.",
    default: [],
  )
}

/// Reports each line of README.md with a word of the list.
pub fn banned_words() -> Rule {
  create_rule(
    name: "Docs.BannedWords",
    description: "README.md uses none of the banned words.",
    check: OnTexts(paths: ["README.md"], find: find_banned_words),
  )
  |> set_texts(setting: words_setting(), value: ["simply", "obviously"])
}

fn find_banned_words(texts: Texts, settings: Settings) -> List(Finding) {
  let words = get_texts(settings, words_setting())
  flat_map(get_text_files(texts), find_in_file(_, words))
}

fn find_in_file(file: TextFile, words: List(String)) -> List(Finding) {
  get_text(file)
  |> split("\n")
  |> find_in_lines(file:, words:, number: 1)
}

fn find_in_lines(
  lines: List(String),
  file file: TextFile,
  words words: List(String),
  number number: Int,
) -> List(Finding) {
  case lines {
    [] -> []
    [line, ..rest] ->
      filter(words, contains(line, _))
      |> map(create_text_finding(file, line: number, message: _))
      |> append(find_in_lines(rest, file:, words:, number: number + 1))
  }
}
