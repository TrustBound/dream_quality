# Commit messages

This guide takes a team from no commit rules to its own form of the title, its own template of the body, and its own words on how to write each part. Each step adds to the standards of a shop, runs them on one message, and shows the real output.

The commit rules are rules of messages. The `commit-msg` hook runs them on each commit, before Git makes it, and `check` runs them in CI on the commits of the branch. [Git hooks](git-hooks.md) installs the hook.

## Contents

- [Run the rules on one message](#run-the-rules-on-one-message)
- [Step 1: the form of the title](#step-1-the-form-of-the-title)
- [Step 2: the template of the body](#step-2-the-template-of-the-body)
- [Step 3: the words of your team](#step-3-the-words-of-your-team)
- [A message that passes](#a-message-that-passes)
- [A team that squashes](#a-team-that-squashes)
- [Common pitfalls](#common-pitfalls)

## Run the rules on one message

`message` runs the rules of messages on one file, as the hook does. Git keeps the message of the last commit in `.git/COMMIT_EDITMSG`, so you can try a rule on it with no commit.

### Check one message <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/message.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- message .git/COMMIT_EDITMSG
```

The first line of the file is the title, and the rest is the body. The tool cleans the message first, as Git does. The output names each problem with its line in the message.

## Step 1: the form of the title

Most teams start with the title. `create_title_form` takes the types of the team and whether a title needs a scope. Each step after it adds one thing that the team wants.

Each step is a function that gives its own standards, so that the guide can test it. In your package, put its imports and its `add_rule` lines in the file that `init` wrote, `dev/our_standards.gleam`, as [Choose the rules of your team](choosing-rules.md#try-one-rule) shows for an optional rule.

### The form of the title <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_commit_title.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/git.{
  LowerLetter, NeedsScope, commit_title, create_title_form, set_first_letter,
  set_scopes, title_end, title_length,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// Step 1 of the commit rules of a shop: the form of the title.
pub fn get_shop_title_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
    |> set_scopes(["cart", "pay", "stock"])
    |> set_first_letter(LowerLetter)
  create_standards()
  |> add_rule(commit_title(title))
  |> add_rule(title_length(max: 72))
  |> add_rule(title_end(endings: ["."]))
}
```

- **`NeedsScope`** asks for `type(scope): text`. `OptionalScope` lets a title have a scope or not, and `NoScope` forbids one.
- **`set_scopes`** names each scope that a title can have. `set_scope_patterns` takes patterns such as `DRM-{digits}` in its place, or with it.
- **`set_first_letter(LowerLetter)`** asks for a lower case letter after the colon.
- **`title_length` and `title_end`** are rules of their own: they check every title, also one that is not in the form.

This message has four mistakes in its title:

### A title with four mistakes <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/messages/shop_bad_title.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Fix(Cart): Keep the total.
```

### What step 1 reports <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/shop_commit_title.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.CommitTitle, 3 errors
commit message:1:1: [Git.CommitTitle] the scope Cart is not one of cart, pay, stock
commit message:1:1: [Git.CommitTitle] the text after the colon starts with "K", and your standards want a lower case letter
commit message:1:1: [Git.CommitTitle] the type Fix is not one of feat, fix, docs
  Better: fix(cart): keep the total.

Git.TitleEnd, 1 error
commit message:1:1: [Git.TitleEnd] the title ends with ., which your standards do not allow: remove it
  Better: Fix(Cart): Keep the total

4 problems.
```

Each problem names one part of the title that is wrong, so you can repair them one at a time. When each repair is certain, the first problem of a rule also carries the better title, for you to copy: `Git.CommitTitle` gives `fix(cart): keep the total.`, and `Git.TitleEnd` gives the title without the period. Each rule repairs only its own part, so make both repairs: `fix(cart): keep the total`. [The section of the rule](../rules.md#gitcommittitle) lists each repair.

## Step 2: the template of the body

A template asks each commit for the same sections. `create_template` takes the headings, and four rules take the same template, so they can never disagree.

### The title and the template <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_commit_template.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/rules/git.{
  LowerLetter, NeedsScope, commit_section_order, commit_sections, commit_title,
  create_template, create_title_form, empty_commit_sections, set_first_letter,
  set_free_types, set_scopes, text_before_sections, title_end, title_length,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// Step 2 of the commit rules of a shop: the title, and a template of two
/// sections that a commit of docs does not need.
pub fn get_shop_template_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
    |> set_scopes(["cart", "pay", "stock"])
    |> set_first_letter(LowerLetter)
  let template =
    create_template(headings: ["## Why", "## What"])
    |> set_free_types(types: ["docs"], form: title)
  create_standards()
  |> add_rule(commit_title(title))
  |> add_rule(title_length(max: 72))
  |> add_rule(title_end(endings: ["."]))
  |> add_rule(commit_sections(template))
  |> add_rule(commit_section_order(template))
  |> add_rule(empty_commit_sections(template))
  |> add_rule(text_before_sections(template))
}
```

- **`commit_sections`** asks for each heading.
- **`commit_section_order`** asks for them in the order of the list.
- **`empty_commit_sections`** asks for text below each one.
- **`text_before_sections`** asks for no text between the title and the first heading.
- **`set_free_types`** names the types that need no template, here `docs`. It takes the form of the title, so it reads the type the same way.

Headings that start with `#` need one more step. Git takes a line that starts with `#` for a comment, and by default it removes those lines when it opens the editor. Tell Git to keep them:

### Keep the headings <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/commands/commit_cleanup.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
git config commit.cleanup scissors
```

With `scissors`, Git removes only the lines below its scissors line. The tool reads the same settings as Git. When Git would remove a heading, the tool says so, and it says nothing when it cannot know.

This message has its sections in the wrong order, an empty section, and a line before the first heading:

### A body with three mistakes <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/messages/shop_bad_sections.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
fix(cart): keep the total

The total was off.

## What
- round the total one time

## Why
```

### What step 2 reports <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/shop_commit_template.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.CommitSectionOrder, 1 error
commit message:5:1: [Git.CommitSectionOrder] the heading "## What" comes before "## Why", and the list puts it after: move it

Git.EmptyCommitSection, 1 error
commit message:8:1: [Git.EmptyCommitSection] the section "## Why" has no text: write it

Git.TextBeforeSections, 1 error
commit message:3:1: [Git.TextBeforeSections] the body has text before the heading "## What": move it into a section

3 problems.
```

## Step 3: the words of your team

A rule says what is wrong. Your team knows how to do it well: what a scope names, and what goes in each section. `set_guidance` gives those words for a rule, and `set_part_guidance` for one heading of the template.

### The words of the team <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/rules/shop_commit_guidance.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{set_guidance, set_part_guidance}
import dream_quality/rules/git.{
  LowerLetter, NeedsScope, commit_section_order, commit_sections, commit_title,
  create_template, create_title_form, empty_commit_sections, set_first_letter,
  set_free_types, set_scopes, text_before_sections, title_end, title_length,
}
import dream_quality/standards.{type Standards, add_rule, create_standards}

/// Step 3 of the commit rules of a shop: the title and the template, with
/// the words of the team on how to write each part.
pub fn get_shop_guidance_standards() -> Standards {
  let title =
    create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
    |> set_scopes(["cart", "pay", "stock"])
    |> set_first_letter(LowerLetter)
  let template =
    create_template(headings: ["## Why", "## What"])
    |> set_free_types(types: ["docs"], form: title)
  create_standards()
  |> add_rule(
    commit_title(title)
    |> set_guidance("The scope is the part of the shop that the change is in."),
  )
  |> add_rule(title_length(max: 72))
  |> add_rule(title_end(endings: ["."]))
  |> add_rule(
    commit_sections(template)
    |> set_part_guidance(
      part: "## Why",
      text: "The reason for the change, which the diff does not show.",
    )
    |> set_part_guidance(part: "## What", text: "Each change, one per line."),
  )
  |> add_rule(commit_section_order(template))
  |> add_rule(
    empty_commit_sections(template)
    |> set_part_guidance(
      part: "## Why",
      text: "The reason for the change, which the diff does not show.",
    ),
  )
  |> add_rule(text_before_sections(template))
}
```

This message has a scope that is not on the list, and the mistakes of step 2:

### A message for step 3 <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/messages/shop_guided.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
fix(checkout): keep the total

The total was off.

## What
- round the total one time

## Why
```

The output shows the words of the team with the problems:

### What step 3 reports <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/shop_commit_guidance.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.CommitSectionOrder, 1 error
commit message:5:1: [Git.CommitSectionOrder] the heading "## What" comes before "## Why", and the list puts it after: move it

Git.CommitTitle, 1 error
  How: The scope is the part of the shop that the change is in.
commit message:1:1: [Git.CommitTitle] the scope checkout is not one of cart, pay, stock

Git.EmptyCommitSection, 1 error
commit message:8:1: [Git.EmptyCommitSection] the section "## Why" has no text: write it
  How: The reason for the change, which the diff does not show.

Git.TextBeforeSections, 1 error
commit message:3:1: [Git.TextBeforeSections] the body has text before the heading "## What": move it into a section

4 problems.
```

The guidance of a rule prints below the header of its group, and the guidance of a part prints below each problem of that part. `--quiet` hides both. The tool never checks the guidance.

## A message that passes

### A message with each part <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/messages/shop_good.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
fix(cart): keep the total

## Why
- the total changed on each page

## What
- round the total one time
```

### What a passing message reports <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/shop_commit_good.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
No problems.
```

Add the rules to the standards of your package, and install the hooks with `hook install`. Each commit now gets the same check, and CI checks the commits of each branch.

## A team that squashes

When your team squashes each pull request into one commit, the title of the pull request becomes the title of that commit on the main branch. Give the title rule both kinds of message with `set_message_kinds`, so one rule with one set of settings reads the title of each commit and the title of the pull request:

### The title rule of a team that squashes <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/doc/squash_kinds.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality.{
  type MessageKind, type Rule, Commit, PullRequest, get_message_kinds,
  set_message_kinds,
}
import dream_quality/rules/git.{NeedsScope, commit_title, create_title_form}

/// The title rule of a team that squashes: it reads the title of each
/// commit, and the title of the pull request, which becomes the commit on
/// the main branch.
pub fn squashed_title() -> Rule {
  commit_title(create_title_form(types: ["feat", "fix"], scope: NeedsScope))
  |> set_message_kinds([Commit, PullRequest])
}

/// The kinds of message that the rule reads: [Commit, PullRequest].
pub fn get_squashed_kinds() -> List(MessageKind) {
  get_message_kinds(squashed_title())
}
```

In CI, the run reads the pull request from a file, as [CI and pull requests](pull-requests.md) shows: `gleam run -m our_standards -- --pull-request=pull_request.json --branch=feature/cart`. A pull request with the title `Feat(cart): add the coupon` gets the problem and a better title to copy. The tool never changes the title:

### What a pull request title reports <a href="https://github.com/TrustBound/dream_quality/blob/0.1.0/test/snippets/output/squash_title.txt"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```text
Git.CommitTitle, 1 error
pull request:1:1: [Git.CommitTitle] the type Feat is not one of feat, fix
  Better: feat(cart): add the coupon

1 problem.
```

A rule that reads `[PullRequest]` only says nothing about a commit, so the hook lets each step of the work pass. An empty list of kinds stops the run with exit code 2, because such a rule checks nothing. When the rule comes from a rule package, the report names the new kinds as a change, such as `kinds: commit -> commit pull_request`, and `--config` lists the kinds of each rule of messages.

## Common pitfalls

- **The commits from before the rules fail.** A full run, `check` and the `pre-push` hook read the message of each commit that the branch adds to the base branch. So a commit of the branch from before the rules, with a title of another form, fails the first run. Add the rules on a branch of their own, or give those commits a line `Nolint: Rule -- reason`, as [the Git hooks guide](git-hooks.md#the-message-of-a-commit) shows.
- **The headings are gone after the commit.** Git removed them as comments. Run `git config commit.cleanup scissors`, or set `core.commentChar` to a sign that no heading starts with.
- **A rule says nothing about a message that you think is wrong.** Each rule reports only what it knows for certain. A heading in a comment line that Git may keep gets no report, and a revert that Git wrote gets none from `Git.CommitTitle`.
- **A merge or a revert has no sections.** That is fine: the rules of the template do not read a merge commit, or a revert whose message Git wrote, because Git writes those messages and the reasons are in the commits they join or undo.
- **A `docs` commit asks for the template.** Name the type in `set_free_types`, with the same form as the title, so that the case of the type is read the same way.
- **A footer such as `Refs: 12` is not found.** A footer must be in the last paragraph, with a space after the colon. The problem says which of the two is missing.
