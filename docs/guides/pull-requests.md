# CI and pull requests

Three workflows bring the standards to GitHub. The first checks each pull request, and saves the result. The second shows that result on the pull request. The third saves the numbers of each rule after each merge to `main`, on the branch `standards-reports`.

Copy the three workflows below to `.github/workflows` of your project, and put the name of your module of standards in place of `our_standards`. The first is `test/snippets/workflows/standards.yml`: this repository checks itself with the Dream rule set from a script, so its own `standards.yml` differs. The other two are `standards-report.yml` and `standards-numbers.yml` of `.github/workflows`. The others there, `standards.yml`, `ci.yml` and `publish.yml`, are for this repository only. Each of the three reads a read-only Hex key from the secret `HEX_READ_API_KEY`, and gives it to Gleam as `HEXPM_READ_API_KEY`, so that the lookups of the dependencies do not reach the limit of Hex for requests with no key. Leave out that line when your project has no such secret.

## Contents

- [Check each pull request](#check-each-pull-request)
- [Show the result on the pull request](#show-the-result-on-the-pull-request)
- [Keep the numbers of main](#keep-the-numbers-of-main)
- [Common pitfalls](#common-pitfalls)

## Check each pull request

The job runs `check` on the last commit of the branch, and saves the result with `--save-result`. It has only the right to read, so the code of a pull request cannot change the repository.

### The check of a pull request <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/workflows/standards.yml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```yaml
name: Standards

# Checks the standards of a pull request, and keeps the result as a SARIF
# log. The workflow "Standards report" shows it on the pull request. This
# job can only read, so the code of a pull request can change nothing.
on:
  pull_request:
    types: [opened, edited, reopened, synchronize]

env:
  HEXPM_READ_API_KEY: ${{ secrets.HEX_READ_API_KEY }}
  OTP_VERSION: "28"
  GLEAM_VERSION: "1.19.2"
  REBAR3_VERSION: "3"

jobs:
  check:
    name: Check the standards
    runs-on: ubuntu-latest
    permissions:
      contents: read
    steps:
      # The whole history, to find the commit where the branch began, and
      # the last commit of the branch, so that the lines are right.
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
          ref: ${{ github.event.pull_request.head.sha }}
          persist-credentials: false

      - uses: erlef/setup-beam@v1
        with:
          otp-version: ${{ env.OTP_VERSION }}
          gleam-version: ${{ env.GLEAM_VERSION }}
          rebar3-version: ${{ env.REBAR3_VERSION }}

      # The names of the branch and of its base come from the person who
      # opened the pull request, so they go in variables and never into the
      # script. --base compares with the branch that the pull request goes
      # into, such as main or release/1.0.0.
      - name: Check the standards
        env:
          HEAD_REF: ${{ github.head_ref }}
          BASE_REF: ${{ github.base_ref }}
        run: |
          mkdir -p build
          jq '.pull_request | {title, body}' "$GITHUB_EVENT_PATH" > build/pull_request.json
          gleam run -m our_standards -- check --pull-request=build/pull_request.json --branch="$HEAD_REF" --base="$BASE_REF" --save-result=build/standards.sarif

      - name: Keep the result for the report
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: standards
          path: build/standards.sarif
          if-no-files-found: ignore
```

- **`fetch-depth: 0`** gives the whole history. `check` needs it to find the commit where the branch began, and the rules of messages need it to read the commits of the branch.
- **The last commit of the branch**, `github.event.pull_request.head.sha`, and not the merge commit that GitHub makes. The rules of commits then read the commits of the branch, and the lines of each problem are the lines of the branch.
- **The names of the branch and of its base** come from the person who opened the pull request. So they go into variables, and never into the text of the script. Git checked out a commit and no branch, so `--branch` gives the name.
- **`--base`** gives the branch that the pull request goes into, such as `main`, `develop` or `release/1.0.0`. It wins over `set_base_branch` for this run. Without it, each pull request compares with the one base branch of the standards, and a pull request into another branch stops with exit code 2, or compares with the wrong branch.
- **The result is saved even when the check fails.** The next workflow needs it most then.

A full run reads Git like `check`: the commits of the branch, and the name of the branch. In a CI job, Git checked out a commit and no branch, so give both, with the names from variables as above. On a pull request, the branch is `github.head_ref` and the base is `github.base_ref`.

### A full run of a pull request into release/1.0 <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/commands/run_in_ci.sh"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```sh
gleam run -m our_standards -- --branch=feature/cart --base=release/1.0
```

On a push, there is no pull request: `github.head_ref` and `github.base_ref` are empty. The name of the branch is `github.ref_name`. Give the pushed branch as the base too, such as `--branch="$REF_NAME" --base="$REF_NAME"`. Then the run reads no commit: the job of its pull request read them.

## Show the result on the pull request

A second workflow starts when the first one ends. It runs on the default branch, with the right to write check runs. It downloads the saved result, and `report` turns it into the requests of one check run with the `github` reporter. It never runs code of the pull request, and the tool holds no token.

### The report on a pull request <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/.github/workflows/standards-report.yml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```yaml
name: Standards report

# Shows the result of the workflow "Standards" on its pull request, as a
# check run with annotations. It runs on the default branch, reads only
# the saved log, and never runs code of the pull request.
on:
  workflow_run:
    workflows: [Standards]
    types: [completed]

env:
  HEXPM_READ_API_KEY: ${{ secrets.HEX_READ_API_KEY }}
  OTP_VERSION: "28"
  GLEAM_VERSION: "1.19.2"
  REBAR3_VERSION: "3"

jobs:
  report:
    name: Report the standards
    if: github.event.workflow_run.conclusion != 'cancelled'
    runs-on: ubuntu-latest
    permissions:
      actions: read
      checks: write
    steps:
      - uses: actions/checkout@v4
        with:
          persist-credentials: false

      - uses: erlef/setup-beam@v1
        with:
          otp-version: ${{ env.OTP_VERSION }}
          gleam-version: ${{ env.GLEAM_VERSION }}
          rebar3-version: ${{ env.REBAR3_VERSION }}

      - uses: actions/download-artifact@v4
        with:
          name: standards
          path: build/result
          run-id: ${{ github.event.workflow_run.id }}
          github-token: ${{ github.token }}

      # The reporter gives the requests of one check run. The first makes
      # it, and each other adds at most 50 annotations. report exits with
      # the exit code of the saved run: 1 means problems, not a fault.
      - name: Send the check run
        env:
          GH_TOKEN: ${{ github.token }}
          HEAD_SHA: ${{ github.event.workflow_run.head_sha }}
        run: |
          gleam run -m our_standards -- report build/result/standards.sarif --reporter=github > build/requests.json || [ $? = 1 ]
          count=$(jq length build/requests.json)
          id=$(jq --arg sha "$HEAD_SHA" '.[0] + {head_sha: $sha}' build/requests.json |
            gh api "repos/$GITHUB_REPOSITORY/check-runs" --input - --jq .id)
          for index in $(seq 1 $((count - 1))); do
            jq ".[$index]" build/requests.json |
              gh api --method PATCH "repos/$GITHUB_REPOSITORY/check-runs/$id" --input - > /dev/null
          done
```

- **Each request has at most 50 annotations.** The first request makes the check run, and each other request adds to it.
- **The summary of the check run** gives the problems of the branch first, then the count of the old problems that the baseline holds, then the numbers of each rule. The rules with no change are folded.
- **`report` exits with the exit code of the saved run.** Exit code 1 means that the branch has problems, so the script goes on and sends them.

The check shows only the problems that this branch must answer for. To also see the problems that the baseline holds, and the old problems with no line in the baseline, set `AllProblems`. They come after the others, as notices, and each one says why it does not fail the branch. The conclusion of the check does not change.

### Show each problem in a pull request <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/doc/shown_problems.gleam"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```gleam
import dream_quality/result.{type ShownProblems, AllProblems}
import dream_quality/standards.{
  type Standards, create_standards, get_shown_problems, set_shown_problems,
}

/// The team wants each problem in the report of a pull request: also the
/// problems that the baseline holds, which do not fail the branch.
pub fn show_all_problems() -> Standards {
  create_standards()
  |> set_shown_problems(AllProblems)
}

/// What the report of a pull request shows for `show_all_problems()`:
/// AllProblems.
pub fn get_shown() -> ShownProblems {
  get_shown_problems(show_all_problems())
}
```

## Keep the numbers of main

After each merge to `main`, a third workflow measures each new commit with `numbers`, and saves the numbers on the branch `standards-reports`. That branch holds two files, and shares no commit with `main`:

- `history.jsonl` has one line for each commit of `main`, the oldest first, with the problems of each rule, the files with none and their percentage.
- `README.md` is a page for people: the numbers of the last commit, and what changed in the last 20 merges.

### The numbers of main <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/.github/workflows/standards-numbers.yml"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```yaml
name: Standards numbers

# Saves the numbers of each rule for each commit of main on the branch
# standards-reports: history.jsonl, one line for each commit, and the page
# README.md. The half that runs the code can only read. The half that can
# write runs no code of the project: it copies two files.
on:
  push:
    branches: [main]

concurrency:
  group: standards-reports
  cancel-in-progress: false

env:
  HEXPM_READ_API_KEY: ${{ secrets.HEX_READ_API_KEY }}
  OTP_VERSION: "28"
  GLEAM_VERSION: "1.19.2"
  REBAR3_VERSION: "3"

jobs:
  measure:
    name: Measure each commit that has no line
    runs-on: ubuntu-latest
    permissions:
      contents: read
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
          persist-credentials: false

      - uses: erlef/setup-beam@v1
        with:
          otp-version: ${{ env.OTP_VERSION }}
          gleam-version: ${{ env.GLEAM_VERSION }}
          rebar3-version: ${{ env.REBAR3_VERSION }}

      # With no branch yet, or a last line that main does not have, the job
      # measures only the newest commit. A commit that does not build gets
      # a line with no rule, and the next commit is compared with the last
      # one that was measured.
      - name: Measure
        env:
          NUMBERS: ${{ runner.temp }}/numbers
          BRANCH: ${{ github.ref_name }}
        run: |
          mkdir -p "$NUMBERS"
          if git ls-remote --exit-code --heads origin standards-reports > /dev/null; then
            git fetch -q origin standards-reports
            git show FETCH_HEAD:history.jsonl > "$NUMBERS/history.jsonl"
            git show FETCH_HEAD:README.md > "$NUMBERS/README.md"
          fi
          last=$(tail -n 1 "$NUMBERS/history.jsonl" 2> /dev/null | jq -r '.commit // empty' || true)
          if [ -n "$last" ] && git merge-base --is-ancestor "$last" "$GITHUB_SHA" 2> /dev/null; then
            commits=$(git rev-list --first-parent --reverse "$last..$GITHUB_SHA")
          else
            commits=$GITHUB_SHA
          fi
          for commit in $commits; do
            git checkout -q "$commit"
            if gleam build > /dev/null 2>&1; then
              gleam run -m our_standards -- numbers "$NUMBERS" --branch="$BRANCH"
            else
              printf '{"report":1,"commit":"%s","date":"%s","rules":{}}\n' "$commit" "$(git log -1 --format=%cs "$commit")" >> "$NUMBERS/history.jsonl"
            fi
          done

      - uses: actions/upload-artifact@v4
        with:
          name: numbers
          path: |
            ${{ runner.temp }}/numbers/README.md
            ${{ runner.temp }}/numbers/history.jsonl

  save:
    name: Save the numbers
    needs: measure
    runs-on: ubuntu-latest
    permissions:
      contents: write
    steps:
      - uses: actions/checkout@v4

      - uses: actions/download-artifact@v4
        with:
          name: numbers
          path: ${{ runner.temp }}/numbers

      # A refused push is tried three times. When a newer job already
      # saved this commit, or more lines, nothing is lost and the job ends
      # well, and an older job never writes over a newer history.
      - name: Commit and push
        env:
          NUMBERS: ${{ runner.temp }}/numbers
        run: |
          if git ls-remote --exit-code --heads origin standards-reports > /dev/null; then
            git fetch -q origin standards-reports
            git checkout -q -B standards-reports FETCH_HEAD
          else
            git checkout -q --orphan standards-reports
            git rm -rqf --ignore-unmatch .
          fi
          # The history of the branch must be the start of the new history.
          # If not, a newer job saved lines that this job did not see.
          if [ -f history.jsonl ] && ! head -c "$(wc -c < history.jsonl)" "$NUMBERS/history.jsonl" | cmp -s - history.jsonl; then
            echo "A newer job already saved more lines, so this job saves nothing."
            exit 0
          fi
          cp "$NUMBERS/README.md" "$NUMBERS/history.jsonl" .
          git add README.md history.jsonl
          if git diff --cached --quiet; then
            echo "The numbers did not change."
            exit 0
          fi
          git -c user.name=standards -c user.email=standards@users.noreply.github.com commit -qm "Numbers of $GITHUB_SHA"
          for attempt in 1 2 3; do
            if git push -q origin HEAD:refs/heads/standards-reports; then
              exit 0
            fi
            git fetch -q origin standards-reports || true
            if git show FETCH_HEAD:history.jsonl 2> /dev/null | grep -q "\"commit\":\"$GITHUB_SHA\""; then
              echo "A newer job already saved the numbers of $GITHUB_SHA."
              exit 0
            fi
            sleep $((attempt * 10))
          done
          echo "::error::The push to standards-reports was refused three times. A rule that protects the branch standards-reports, or a job with no right to write, stops it."
          exit 1
```

### The page on the branch standards-reports <a href="https://github.com/TrustBound/dream_quality/blob/1.0.1/test/snippets/output/numbers_page.md"><img align="right" alt="Tested snippet" src="https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square"></a>

```markdown
# The standards of `main`

Commit `c96870d`, 2026-12-16. A job writes this page after each merge.

| Rule | Problems | Before this merge | Files with none | Percentage |
| --- | ---: | ---: | ---: | ---: |
| `Docs.FenceLanguage` | 0 | 0 | 1 of 1 | 100% |
| `Docs.LinkText` | 0 | 0 | 1 of 1 | 100% |
| `Docs.ModuleDoc` | 0 | 0 | 2 of 2 | 100% |
| `Exceptions.NoReason` | 0 | 0 | 2 of 2 | 100% |
| `Exceptions.Repeated` | 0 | 0 | 2 of 2 | 100% |
| `Exceptions.UnknownRule` | 0 | 0 | 2 of 2 | 100% |
| `Exceptions.Unused` | 0 | 0 | 2 of 2 | 100% |
| `Functions.FewParameters` | 0 | 0 | 2 of 2 | 100% |
| `Lint.NoNestedCase` | 0 | 1 | 2 of 2 | 100% |

## The last 20 merges

| Date | Commit | What changed |
| --- | --- | --- |
| 2026-12-16 | `c96870d` | `Lint.NoNestedCase` 1 to 0 |
| 2026-12-16 | `1b1bb78` | The first line |
```

- **The half that runs your code can only read.** The half that can write runs no code of the project. It copies two files.
- **A commit that already has a line changes nothing.** So a job that runs again does no harm.
- **A commit that does not build gets the line "Not measured".** The next commit is compared with the last one that was measured.
- **The first job, with no branch yet, measures only the newest commit,** and makes the branch. So does a job whose last line is not a commit of `main`, such as after `main` was written again.
- **Two merges close together:** one job runs at a time. The newer job measures both commits. When an older job pushes last, Git refuses its push, and the job ends well, because the newer job already saved its commit.

Make the folder first: `numbers` stops with exit code 2 when it is not there. The workflow makes it, and copies into it the files of the branch `standards-reports` when the branch is there. `numbers FOLDER` adds the line of the commit that Git checked out to `FOLDER/history.jsonl`, and writes `FOLDER/README.md` again. `--branch=NAME` names the branch in the heading of the page. A line of another version, or a line that it cannot read, stops it with exit code 2, and it writes nothing.

## Common pitfalls

- **The right to write is for the whole repository, not for one branch.** Protect `main` from direct pushes, so that only the job of the numbers writes with it.
- **A rule that protects `standards-reports` stops the job.** The job tries its push three times, and then says so. Let the job push to that branch.
- **A pull request that upgrades dream_quality to new bags shows no result.** The check runs the version of the pull request, and the report job runs the version of `main`. When the two versions write different bags, `report` stops with exit code 2 and says both versions, and the report job fails. Merge the upgrade on the result of the check job. The next pull request shows its result again.
- **A pull request into a branch that is not the base branch of the standards** stops `check` with exit code 2 when that branch does not exist in the job, or compares with the wrong commit when it does. Give the base of the pull request with `--base`, as the workflow above does.
- **Do not ask that a pull request has the newest `main`.** `check` compares with the commit where the branch began, so the work of others does not change the result.
- **Link to the page with its full address** in the README of the project, such as `https://github.com/OWNER/REPOSITORY/blob/standards-reports/README.md`. HexDocs does not know a relative link.
