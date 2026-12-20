//// The rule Git.CommitTitle: the form of Conventional Commits 1.0.0, with
//// the choices of a team as settings. Each problem names the one part of
//// the title that is wrong, and a repair that is certain comes with the
//// whole title, repaired, for the person to copy.

import dream_quality.{
  type PatternFault, type Problem, type Rule, type RuleProblem, type ValidRules,
  Commit, EmptyBraces, InvalidPattern, Message, NestedBraces, NothingBelowTitle,
  SourceMessage, UnclosedBrace, UnknownName, UnopenedBrace, get_suggestion,
  no_comments, run_rules_on_messages, validate_rules,
}
import dream_quality/rules/git.{
  type TitleForm, AnyCase, LowerLetter, MarkForbidden, NeedsScope, NoScope,
  OptionalScope, UpperLetter, commit_title, create_title_form, get_breaking_mark,
  get_first_letter, get_scope, get_scope_patterns, get_scopes, get_type_case,
  get_types, set_breaking_mark, set_first_letter, set_scope_patterns, set_scopes,
  set_type_case, title_end, title_length, title_pattern,
}
import dream_quality/sample.{create_sample, run_rule}
import dream_quality/standards.{get_rules}
import dream_test/matchers.{be_equal, be_ok, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, group, it}
import fixtures/message_rules.{get_message, get_place}
import fixtures/sample_checks.{get_mismatch_text}
import fixtures/valid_rules.{create_valid_rules}
import gleam/int.{to_string}
import gleam/list.{first, map}
import gleam/option.{type Option, None, Some}
import snippets/rules/title_rules.{get_title_standards}

pub fn tests() -> TestSuite {
  describe("the title of a commit", [
    group("Git.CommitTitle", [
      it("passes a breaking change with the mark right before the colon", fn() {
        // Act
        let problems =
          check_title(
            "feat(cart)!: change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it(
        "reports the mark before the scope, as the specification puts it before the colon",
        fn() {
          // Act
          let problems =
            check_title(
              "feat!(cart): change the total",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              ),
            )

          // Assert
          problems
          |> should
          |> be_equal([
            "the mark ! comes before the scope: write it right before the colon",
          ])
          |> or_fail_with("Expected the problems of the title")
        },
      ),
      it("reports the mark two times", fn() {
        // Act
        let problems =
          check_title(
            "feat!(cart)!: change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the mark ! comes before the scope: write it right before the colon",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports the mark two times after the scope", fn() {
        // Act
        let problems =
          check_title(
            "feat(cart)!!: change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the title has the mark ! more than one time: write it one time",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a title with no colon", fn() {
        // Act
        let problems =
          check_title(
            "feat change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the title does not have the form type: text or type(scope): text, with a type from feat, fix, docs: write it in that form",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a type that is not on the list by its name", fn() {
        // Act
        let problems =
          check_title(
            "chore(cart): tidy",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the type chore is not one of feat, fix, docs"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a type in another case when the case must match", fn() {
        // Act
        let problems =
          check_title(
            "Feat(cart): change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the type Feat is not one of feat, fix, docs"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("passes a type in another case when any case is allowed", fn() {
        // Act
        let problems =
          check_title(
            "FEAT(cart): change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_type_case(AnyCase),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a type that only starts like a type of the list", fn() {
        // Act
        let problems =
          check_title(
            "fixup(cart): tidy",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the type fixup is not one of feat, fix, docs"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports no space after the colon", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart):keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the title has no space after the colon: write one"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a tab after the colon as no space", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart):\tkeep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the title has no space after the colon: write one"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a space between the type and the scope", fn() {
        // Act
        let problems =
          check_title(
            "fix (cart): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the scope has spaces around it or at its edges: write type(scope) with none",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports spaces at the edges inside the scope", fn() {
        // Act
        let problems =
          check_title(
            "fix( cart ): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the scope has spaces around it or at its edges: write type(scope) with none",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("passes a space in the middle of the scope", fn() {
        // Act
        let problems =
          check_title(
            "fix(the cart): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("passes a colon inside the scope", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart: v2): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("passes parentheses inside the scope", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart(v2)): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports an empty scope", fn() {
        // Act
        let problems =
          check_title(
            "fix(): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the scope is empty: write a scope in the parentheses, or none",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a scope of only spaces as empty", fn() {
        // Act
        let problems =
          check_title(
            "fix( ): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the scope is empty: write a scope in the parentheses, or none",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a title with no text after the colon", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart): ",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the title has no text after the colon: write what the commit changes",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a title with only spaces after the colon", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart):    ",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the title has no text after the colon: write what the commit changes",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a missing scope when the scope is needed", fn() {
        // Act
        let problems =
          check_title(
            "fix: keep the total",
            create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the title has no scope: write type(scope): text"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a scope when the standards forbid one", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart): keep the total",
            create_title_form(types: ["feat", "fix", "docs"], scope: NoScope),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the title has a scope, which your standards do not allow: write type: text",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("passes a title with no scope when the standards forbid one", fn() {
        // Act
        let problems =
          check_title(
            "fix: keep the total",
            create_title_form(types: ["feat", "fix", "docs"], scope: NoScope),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a scope that is not on the list", fn() {
        // Act
        let problems =
          check_title(
            "fix(shop): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scopes(["cart", "checkout"]),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the scope shop is not one of cart, checkout"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("passes a scope on the list", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scopes(["cart", "checkout"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("passes a scope that matches the pattern", fn() {
        // Act
        let problems =
          check_title(
            "fix(DRM-12): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scope_patterns(["DRM-{digits}"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a scope that does not match the pattern", fn() {
        // Act
        let problems =
          check_title(
            "fix(DRM-): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scope_patterns(["DRM-{digits}"]),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the scope DRM- does not match DRM-{digits}"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a scope in another case than the pattern", fn() {
        // Act
        let problems =
          check_title(
            "fix(drm-12): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scope_patterns(["DRM-{digits}"]),
          )

        // Assert
        problems
        |> should
        |> be_equal(["the scope drm-12 does not match DRM-{digits}"])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("passes a scope on the list when a pattern is set too", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scopes(["cart"])
              |> set_scope_patterns(["DRM-{digits}"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports a scope that is neither on the list nor of the pattern", fn() {
        // Act
        let problems =
          check_title(
            "fix(shop): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scopes(["cart"])
              |> set_scope_patterns(["DRM-{digits}"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the scope shop is not one of cart, and does not match DRM-{digits}",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("reports the mark when the standards forbid it", fn() {
        // Act
        let problems =
          check_title(
            "feat(cart)!: change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_breaking_mark(MarkForbidden),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the title has the mark !, which your standards do not allow: remove it",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
      it(
        "reports a capital first letter when the standards want lower case",
        fn() {
          // Act
          let problems =
            check_title(
              "fix(cart): Keep the total",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              )
                |> set_first_letter(LowerLetter),
            )

          // Assert
          problems
          |> should
          |> be_equal([
            "the text after the colon starts with \"K\", and your standards want a lower case letter",
          ])
          |> or_fail_with("Expected the problems of the title")
        },
      ),
      it(
        "reports a lower first letter when the standards want upper case",
        fn() {
          // Act
          let problems =
            check_title(
              "fix(cart): keep the total",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              )
                |> set_first_letter(UpperLetter),
            )

          // Assert
          problems
          |> should
          |> be_equal([
            "the text after the colon starts with \"k\", and your standards want an upper case letter",
          ])
          |> or_fail_with("Expected the problems of the title")
        },
      ),
      it("passes a text that starts with a sign that has no case", fn() {
        // Act
        let problems =
          check_title(
            "fix(cart): 2 totals agree",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_first_letter(LowerLetter),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it(
        "reads the first letter as a whole character, also with an accent",
        fn() {
          // Act
          let problems =
            check_title(
              "fix(cart): Éclair stays",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              )
                |> set_first_letter(LowerLetter),
            )

          // Assert
          problems
          |> should
          |> be_equal([
            "the text after the colon starts with \"É\", and your standards want a lower case letter",
          ])
          |> or_fail_with("Expected the problems of the title")
        },
      ),
      it("passes a title that Git wrote for a revert", fn() {
        // Act
        let problems =
          check_title(
            "Revert \"fix(cart): keep the total\"",
            create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the problems of the title")
      }),
      it("names each wrong part of one title", fn() {
        // Act
        let problems =
          check_title(
            "Feat!(cart):Change",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_first_letter(LowerLetter),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the type Feat is not one of feat, fix, docs",
          "the mark ! comes before the scope: write it right before the colon",
          "the title has no space after the colon: write one",
          "the text after the colon starts with \"C\", and your standards want a lower case letter",
        ])
        |> or_fail_with("Expected the problems of the title")
      }),
    ]),
    group("the better title", [
      it("suggests the type in the case of the list", fn() {
        // Act
        let suggestions =
          suggest_title(
            "Feat(cart): change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestions
        |> should
        |> be_equal(Some("feat(cart): change the total"))
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests the mark after the scope", fn() {
        // Act
        let suggestions =
          suggest_title(
            "feat!(cart): change the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestions
        |> should
        |> be_equal(Some("feat(cart)!: change the total"))
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests a space after the colon", fn() {
        // Act
        let suggestions =
          suggest_title(
            "fix(cart):keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestions
        |> should
        |> be_equal(Some("fix(cart): keep the total"))
        |> or_fail_with("Expected the suggested title")
      }),
      it(
        "suggests a space after the colon, also after a colon in the scope",
        fn() {
          // Act
          let suggestions =
            suggest_title(
              "fix(a:b):keep",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              ),
            )

          // Assert
          suggestions
          |> should
          |> be_equal(Some("fix(a:b): keep"))
          |> or_fail_with("Expected the suggested title")
        },
      ),
      it("suggests the scope with no spaces", fn() {
        // Act
        let suggestions =
          suggest_title(
            "fix ( cart ): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestions
        |> should
        |> be_equal(Some("fix(cart): keep the total"))
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests one mark in place of two", fn() {
        // Act
        let suggestion =
          suggest_title(
            "feat!!: drop v1",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(Some("feat!: drop v1"))
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests one mark for a mark before and after the scope", fn() {
        // Act
        let suggestion =
          suggest_title(
            "feat!(cart)!: drop v1",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(Some("feat(cart)!: drop v1"))
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests the scope in the case of the list", fn() {
        // Act
        let suggestion =
          suggest_title(
            "fix(Cart): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scopes(["cart", "api"]),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(Some("fix(cart): keep the total"))
        |> or_fail_with("Expected the suggested title")
      }),
      it(
        "suggests nothing when two scopes of the list differ only in case",
        fn() {
          // Act
          let suggestion =
            suggest_title(
              "fix(CART): keep the total",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              )
                |> set_scopes(["cart", "Cart"]),
            )

          // Assert
          suggestion
          |> should
          |> be_equal(None)
          |> or_fail_with("Expected the suggested title")
        },
      ),
      it("suggests nothing for a scope that only a pattern could take", fn() {
        // Act
        let suggestion =
          suggest_title(
            "fix(drm-12): keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_scope_patterns(["DRM-{digits}"]),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests the first letter in lower case", fn() {
        // Act
        let suggestion =
          suggest_title(
            "fix: Keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_first_letter(LowerLetter),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(Some("fix: keep the total"))
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests the first letter in upper case", fn() {
        // Act
        let suggestion =
          suggest_title(
            "fix: keep the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_first_letter(UpperLetter),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(Some("fix: Keep the total"))
        |> or_fail_with("Expected the suggested title")
      }),
      it(
        "suggests the first letter and the space after the colon at one time",
        fn() {
          // Act
          let suggestion =
            suggest_title(
              "fix:Keep the total",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              )
                |> set_first_letter(LowerLetter),
            )

          // Assert
          suggestion
          |> should
          |> be_equal(Some("fix: keep the total"))
          |> or_fail_with("Expected the suggested title")
        },
      ),
      it("suggests nothing for a first word in capitals", fn() {
        // Act
        let suggestion =
          suggest_title(
            "fix: API keeps the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_first_letter(LowerLetter),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests nothing for a first word with a capital inside it", fn() {
        // Act
        let suggestion =
          suggest_title(
            "fix: iPhone keeps the total",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_first_letter(UpperLetter),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the suggested title")
      }),
      it(
        "suggests nothing for a first letter with no one letter in upper case",
        fn() {
          // Act
          let suggestion =
            suggest_title(
              "fix: ßig total",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              )
                |> set_first_letter(UpperLetter),
            )

          // Assert
          suggestion
          |> should
          |> be_equal(None)
          |> or_fail_with("Expected the suggested title")
        },
      ),
      it("suggests nothing for a mark that the standards forbid", fn() {
        // Act
        let suggestion =
          suggest_title(
            "feat!: drop v1",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            )
              |> set_breaking_mark(MarkForbidden),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests nothing for a scope that the standards forbid", fn() {
        // Act
        let suggestion =
          suggest_title(
            "fix(cart): keep",
            create_title_form(types: ["feat", "fix", "docs"], scope: NoScope),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests the title of step 1 of the guide, period and all", fn() {
        // Act
        let suggestion =
          suggest_title(
            "Fix(Cart): Keep the total.",
            create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope)
              |> set_scopes(["cart", "pay", "stock"])
              |> set_first_letter(LowerLetter),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(Some("fix(cart): keep the total."))
        |> or_fail_with("Expected the suggested title")
      }),
      it("suggests each repair at one time", fn() {
        // Act
        let suggestions =
          suggest_title(
            "Feat!(cart):change",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestions
        |> should
        |> be_equal(Some("feat(cart)!: change"))
        |> or_fail_with("Expected the suggested title")
      }),
      it("keeps each other character of the title", fn() {
        // Act
        let suggestions =
          suggest_title(
            "Fix(café):garde l’œuf 🎂",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestions
        |> should
        |> be_equal(Some("fix(café): garde l’œuf 🎂"))
        |> or_fail_with("Expected the suggested title")
      }),
      it(
        "suggests nothing when two types of the list differ only in case",
        fn() {
          // Act
          let suggestions =
            suggest_title(
              "FEAT(cart): change",
              create_title_form(types: ["feat", "Feat"], scope: OptionalScope),
            )

          // Assert
          suggestions
          |> should
          |> be_equal(None)
          |> or_fail_with("Expected the suggested title")
        },
      ),
      it(
        "suggests nothing for a type that is not on the list in any case",
        fn() {
          // Act
          let suggestions =
            suggest_title(
              "chore(cart): tidy",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              ),
            )

          // Assert
          suggestions
          |> should
          |> be_equal(None)
          |> or_fail_with("Expected the suggested title")
        },
      ),
      it("suggests nothing for a missing scope", fn() {
        // Act
        let suggestions =
          suggest_title(
            "fix: keep the total",
            create_title_form(types: ["feat", "fix", "docs"], scope: NeedsScope),
          )

        // Assert
        suggestions
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the suggested title")
      }),
      it(
        "suggests nothing when a type of no list is left after the repairs",
        fn() {
          // Act
          let suggestions =
            suggest_title(
              "Feet(cart):change",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              ),
            )

          // Assert
          suggestions
          |> should
          |> be_equal(None)
          |> or_fail_with("Expected the suggested title")
        },
      ),
      it("suggests nothing for a scope that is empty after the repair", fn() {
        // Act
        let suggestions =
          suggest_title(
            "fix( ):keep",
            create_title_form(
              types: ["feat", "fix", "docs"],
              scope: OptionalScope,
            ),
          )

        // Assert
        suggestions
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the suggested title")
      }),
      it(
        "suggests nothing when the repairs leave a first word in capitals",
        fn() {
          // Act
          let suggestions =
            suggest_title(
              "Fix(cart): API is kept",
              create_title_form(
                types: ["feat", "fix", "docs"],
                scope: OptionalScope,
              )
                |> set_first_letter(LowerLetter),
            )

          // Assert
          suggestions
          |> should
          |> be_equal(None)
          |> or_fail_with("Expected the suggested title")
        },
      ),
    ]),
    group("Git.TitleLength", [
      it("passes a title of the most characters", fn() {
        // Act
        let problems = check_with("fix(cart): 123456789", title_length(max: 20))

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports a title of one character more", fn() {
        // Act
        let problems =
          check_with("fix(cart): 1234567890", title_length(max: 20))

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title has 21 characters, and the most is 20: make it shorter",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("counts a character with an accent as one", fn() {
        // Act
        let problems = check_with("fix(cart): ééééééééé", title_length(max: 20))

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("counts an emoji made of more code points as one", fn() {
        // Act
        let problems = check_with("fix(cart): 👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦👩‍👩‍👧‍👦", title_length(max: 20))

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reads any form of title, also one that is not Conventional", fn() {
        // Act
        let problems =
          check_with("Change the total of the cart", title_length(max: 20))

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title has 28 characters, and the most is 20: make it shorter",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a long title that Git wrote for a revert", fn() {
        // Act
        let problems =
          check_with(
            "Revert \"fix(cart): a long title here\"",
            title_length(max: 20),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
    ]),
    group("Git.TitleEnd", [
      it("suggests the title without its full stop", fn() {
        // Act
        let suggestion =
          suggest_with(
            "fix(cart): keep the total.",
            title_end(endings: [".", "?"]),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(Some("fix(cart): keep the total"))
        |> or_fail_with("Expected the title without its ending")
      }),
      it("suggests the title without each banned sign at its end", fn() {
        // Act
        let suggestion =
          suggest_with("fix(cart): keep it?. ", title_end(endings: [".", "?"]))

        // Assert
        suggestion
        |> should
        |> be_equal(Some("fix(cart): keep it"))
        |> or_fail_with("Expected the title without its ending")
      }),
      it("suggests nothing when no text is left after the colon", fn() {
        // Act
        let suggestion =
          suggest_with("fix(cart): ...", title_end(endings: [".", "?"]))

        // Assert
        suggestion
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the title without its ending")
      }),
      it("suggests nothing when no text is left", fn() {
        // Act
        let suggestion = suggest_with("...", title_end(endings: [".", "?"]))

        // Assert
        suggestion
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected the title without its ending")
      }),
      it("reports a title that ends with a full stop", fn() {
        // Act
        let problems =
          check_with(
            "fix(cart): keep the total.",
            title_end(endings: [".", "?"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title ends with ., which your standards do not allow: remove it",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports an ellipsis by its last sign", fn() {
        // Act
        let problems =
          check_with(
            "fix(cart): keep the total...",
            title_end(endings: [".", "?"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title ends with ., which your standards do not allow: remove it",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a full stop in the middle", fn() {
        // Act
        let problems =
          check_with(
            "fix(cart): keep v1.2 total",
            title_end(endings: [".", "?"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports each ending of the list", fn() {
        // Act
        let problems =
          check_with("fix(cart): keep it?", title_end(endings: [".", "?"]))

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title ends with ?, which your standards do not allow: remove it",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reads the end after the spaces at the end of the title", fn() {
        // Act
        let problems =
          check_with(
            "fix(cart): keep the total. ",
            title_end(endings: [".", "?"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title ends with ., which your standards do not allow: remove it",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reads an ending of more characters", fn() {
        // Act
        let problems =
          check_with("fix(cart): keep (wip)", title_end(endings: ["(wip)"]))

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title ends with (wip), which your standards do not allow: remove it",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
    ]),
    group("Git.TitlePattern", [
      it("passes a title of the first pattern", fn() {
        // Act
        let problems =
          check_with(
            "[cart] Keep the total",
            title_pattern(patterns: ["[{word}] *", "{Add,Fix,Remove} *"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("passes a title of the second pattern", fn() {
        // Act
        let problems =
          check_with(
            "Fix the total",
            title_pattern(patterns: ["[{word}] *", "{Add,Fix,Remove} *"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reports a title of no pattern, with each pattern", fn() {
        // Act
        let problems =
          check_with(
            "fix the total",
            title_pattern(patterns: ["[{word}] *", "{Add,Fix,Remove} *"]),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title does not match [{word}] * or {Add,Fix,Remove} *: write it in one of those forms",
        ])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("matches the whole title", fn() {
        // Act
        let problems =
          check_with("Fixes the total", title_pattern(patterns: ["Fix *"]))

        // Assert
        problems
        |> should
        |> be_equal(["1: the title does not match Fix *: write it in that form"])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
      it("reads a literal star", fn() {
        // Act
        let problems =
          check_with("Fix * the total", title_pattern(patterns: ["Fix {*} *"]))

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the lines and problems of the message")
      }),
    ]),
    group("the title rules of the guide", [
      it("reports each title rule of the snippet one time", fn() {
        // Act
        let problems =
          check_with_rules(
            "cart: fix the total of the cart when a coupon is gone again.",
            get_rules(get_title_standards()),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "1: the title does not match [{word}] {Add,Fix,Remove} *: write it in that form",
          "1: the title has 60 characters, and the most is 50: make it shorter",
          "1: the title ends with ., which your standards do not allow: remove it",
        ])
        |> or_fail_with("Expected a problem of each rule")
      }),
      it("passes a title of the snippet", fn() {
        // Act
        let problems =
          check_with_rules(
            "[cart] Fix the total",
            get_rules(get_title_standards()),
          )

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected no problem")
      }),
    ]),
    group("the message of a pattern that does not parse", [
      it("names the column of a brace that does not close", fn() {
        // Act
        let text = pattern_message("DRM-{digits")

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Git.CommitTitle: the pattern \"DRM-{digits\" of scope_patterns does not parse: column 5: the { does not close: write {{} for a {",
        ))
        |> or_fail_with("Expected the message of the error")
      }),
      it("names the column of a brace with no start", fn() {
        // Act
        let text = pattern_message("DRM}")

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Git.CommitTitle: the pattern \"DRM}\" of scope_patterns does not parse: column 4: the } has no {: write {}} for a }",
        ))
        |> or_fail_with("Expected the message of the error")
      }),
      it("names empty braces", fn() {
        // Act
        let text = pattern_message("DRM-{}")

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Git.CommitTitle: the pattern \"DRM-{}\" of scope_patterns does not parse: column 5: the braces are empty: write {}} for a }",
        ))
        |> or_fail_with("Expected the message of the error")
      }),
      it("names an unknown name", fn() {
        // Act
        let text = pattern_message("DRM-{number}")

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Git.CommitTitle: the pattern \"DRM-{number}\" of scope_patterns does not parse: column 5: {number} is no name of a pattern: write {digits}, {word}, {a,b}, {*}, {{} or {}}",
        ))
        |> or_fail_with("Expected the message of the error")
      }),
      it("names braces inside braces", fn() {
        // Act
        let text = pattern_message("{a,{b}}")

        // Assert
        text
        |> should
        |> be_equal(Error(
          "The rule did not run: Git.CommitTitle: the pattern \"{a,{b}}\" of scope_patterns does not parse: column 4: braces cannot be inside braces",
        ))
        |> or_fail_with("Expected the message of the error")
      }),
    ]),
    group("the readers of a title form", [
      it("gives back each part of the form", fn() {
        // Arrange
        let form =
          create_title_form(types: ["feat"], scope: NeedsScope)
          |> set_type_case(AnyCase)
          |> set_scopes(["cart"])
          |> set_scope_patterns(["DRM-{digits}"])
          |> set_breaking_mark(MarkForbidden)
          |> set_first_letter(LowerLetter)

        // Act
        let parts = #(
          get_types(form),
          get_type_case(form),
          get_scope(form),
          get_scopes(form),
          get_scope_patterns(form),
          get_breaking_mark(form),
          get_first_letter(form),
        )

        // Assert
        parts
        |> should
        |> be_equal(#(
          ["feat"],
          AnyCase,
          NeedsScope,
          ["cart"],
          ["DRM-{digits}"],
          MarkForbidden,
          LowerLetter,
        ))
        |> or_fail_with("Expected each part that the steps set")
      }),
    ]),
    group("the edges of the form", [
      it("names the form with no scope for a title of no form", fn() {
        // Act
        let problems =
          check_title(
            "keep the total",
            create_title_form(types: ["fix"], scope: NoScope),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the title does not have the form type: text, with a type from fix: write it in that form",
        ])
        |> or_fail_with("Expected the form with no scope")
      }),
      it("reads no type from a title that starts with a parenthesis", fn() {
        // Act
        let problems =
          check_title(
            "(cart): keep",
            create_title_form(types: ["fix"], scope: OptionalScope),
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the title does not have the form type: text or type(scope): text, with a type from fix: write it in that form",
        ])
        |> or_fail_with("Expected the message of the form")
      }),
      it("suggests nothing for a title with no text after the colon", fn() {
        // Act
        let suggestion =
          suggest_title(
            "Fix(cart):",
            create_title_form(types: ["fix"], scope: OptionalScope),
          )

        // Assert
        suggestion
        |> should
        |> be_equal(None)
        |> or_fail_with("Expected no suggestion, as the text is missing")
      }),
    ]),
    group("the patterns of a scope", [
      it("matches a star with any text, also none", fn() {
        // Act
        let problems = check_scope_pattern("cart", "c*t")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches a star with no text", fn() {
        // Act
        let problems = check_scope_pattern("ct", "c*t")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches one of the texts in braces", fn() {
        // Act
        let problems = check_scope_pattern("checkout", "{cart,checkout}")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches an empty text in braces", fn() {
        // Act
        let problems = check_scope_pattern("cart", "cart{,-v2}")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("does not match a part of a text in braces", fn() {
        // Act
        let problems = check_scope_pattern("car", "{cart,checkout}")

        // Assert
        problems
        |> should
        |> be_equal(["the scope car does not match {cart,checkout}"])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches digits", fn() {
        // Act
        let problems = check_scope_pattern("DRM-274", "DRM-{digits}")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("does not match a letter as a digit", fn() {
        // Act
        let problems = check_scope_pattern("DRM-27a", "DRM-{digits}")

        // Assert
        problems
        |> should
        |> be_equal(["the scope DRM-27a does not match DRM-{digits}"])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches a word of letters, digits and dashes", fn() {
        // Act
        let problems = check_scope_pattern("web-ui2", "{word}")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("does not match a slash in a word", fn() {
        // Act
        let problems = check_scope_pattern("web/ui", "{word}")

        // Assert
        problems
        |> should
        |> be_equal(["the scope web/ui does not match {word}"])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches a literal star with {*}", fn() {
        // Act
        let problems = check_scope_pattern("a*b", "a{*}b")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("does not match other text where the literal star stands", fn() {
        // Act
        let problems = check_scope_pattern("axb", "a{*}b")

        // Assert
        problems
        |> should
        |> be_equal(["the scope axb does not match a{*}b"])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches a literal open brace with {{}", fn() {
        // Act
        let problems = check_scope_pattern("a{b", "a{{}b")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches a literal close brace with {}}", fn() {
        // Act
        let problems = check_scope_pattern("a}b", "a{}}b")

        // Assert
        problems
        |> should
        |> be_equal([])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches the whole scope, not a part", fn() {
        // Act
        let problems = check_scope_pattern("xDRM-1", "DRM-{digits}")

        // Assert
        problems
        |> should
        |> be_equal(["the scope xDRM-1 does not match DRM-{digits}"])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it("matches many stars without a long search", fn() {
        // Act
        let problems =
          check_scope_pattern(
            "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
            "*a*a*a*a*a*a*a*a*b",
          )

        // Assert
        problems
        |> should
        |> be_equal([
          "the scope aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa does not match *a*a*a*a*a*a*a*a*b",
        ])
        |> or_fail_with("Expected the scope to match or not")
      }),
      it(
        "refuses braces inside braces, with the column of the inner brace",
        fn() {
          // Act
          let result = validate_pattern("DRM-{digits}{,-{word}}x{*}{{}{}}")

          // Assert
          result
          |> should
          |> be_equal(
            Error([
              pattern_problem(
                "DRM-{digits}{,-{word}}x{*}{{}{}}",
                NestedBraces(16),
              ),
            ]),
          )
          |> or_fail_with("Expected the problem of the standards")
        },
      ),
      it("accepts a valid pattern", fn() {
        // Act
        let result = validate_pattern("DRM-{digits}{,-v2}x{*}{{}{}}")

        // Assert
        result
        |> should
        |> be_ok
        |> or_fail_with("Expected the problem of the standards")
      }),
      it("refuses a brace that does not close, with its column", fn() {
        // Act
        let result = validate_pattern("DRM-{digits")

        // Assert
        result
        |> should
        |> be_equal(Error([pattern_problem("DRM-{digits", UnclosedBrace(5))]))
        |> or_fail_with("Expected the problem of the standards")
      }),
      it("refuses a close brace with no open brace", fn() {
        // Act
        let result = validate_pattern("a}b")

        // Assert
        result
        |> should
        |> be_equal(Error([pattern_problem("a}b", UnopenedBrace(2))]))
        |> or_fail_with("Expected the problem of the standards")
      }),
      it("refuses an unknown name in braces", fn() {
        // Act
        let result = validate_pattern("{number}")

        // Assert
        result
        |> should
        |> be_equal(
          Error([
            pattern_problem("{number}", UnknownName(column: 1, name: "number")),
          ]),
        )
        |> or_fail_with("Expected the problem of the standards")
      }),
      it("refuses empty braces", fn() {
        // Act
        let result = validate_pattern("a{}b")

        // Assert
        result
        |> should
        |> be_equal(Error([pattern_problem("a{}b", EmptyBraces(2))]))
        |> or_fail_with("Expected the problem of the standards")
      }),
    ]),
  ])
}

fn check_title(title: String, form: TitleForm) -> List(String) {
  run_title(title, form) |> map(get_message)
}

fn suggest_title(title: String, form: TitleForm) -> Option(String) {
  case first(run_title(title, form)) {
    Ok(problem) -> get_suggestion(problem)
    Error(Nil) -> None
  }
}

fn run_title(title: String, form: TitleForm) -> List(Problem) {
  let message =
    Message(
      kind: Commit,
      title:,
      body: "",
      author: "",
      labels: None,
      comments: no_comments,
      below_title: NothingBelowTitle,
    )
  run_rules_on_messages(
    [SourceMessage(place: "message", message:)],
    create_valid_rules([
      commit_title(form),
    ]),
  )
}

fn check_scope_pattern(scope: String, pattern: String) -> List(String) {
  check_title(
    "fix(" <> scope <> "): keep the total",
    create_title_form(types: ["fix"], scope: NeedsScope)
      |> set_scope_patterns([pattern]),
  )
}

fn validate_pattern(pattern: String) -> Result(ValidRules, List(RuleProblem)) {
  validate_rules([
    commit_title(
      create_title_form(types: ["fix"], scope: NeedsScope)
      |> set_scope_patterns([pattern]),
    ),
  ])
}

fn pattern_problem(pattern: String, fault: PatternFault) -> RuleProblem {
  InvalidPattern(
    rule: "Git.CommitTitle",
    setting: "scope_patterns",
    pattern:,
    fault:,
  )
}

/// The line and the problem of each problem of a rule for the title.
fn check_with(title: String, rule: Rule) -> List(String) {
  check_with_rules(title, [rule])
}

fn check_with_rules(title: String, rules: List(Rule)) -> List(String) {
  let message =
    Message(
      kind: Commit,
      title:,
      body: "",
      author: "",
      labels: None,
      comments: no_comments,
      below_title: NothingBelowTitle,
    )
  run_rules_on_messages(
    [SourceMessage(place: "message", message:)],
    create_valid_rules(rules),
  )
  |> map(fn(problem) {
    to_string(get_place(problem).0) <> ": " <> get_message(problem)
  })
}

fn suggest_with(title: String, rule: Rule) -> Option(String) {
  let message =
    Message(
      kind: Commit,
      title:,
      body: "",
      author: "",
      labels: None,
      comments: no_comments,
      below_title: NothingBelowTitle,
    )
  case
    first(run_rules_on_messages(
      [SourceMessage(place: "message", message:)],
      create_valid_rules([rule]),
    ))
  {
    Ok(problem) -> get_suggestion(problem)
    Error(Nil) -> None
  }
}

/// The text of the error of the standards for a scope pattern.
fn pattern_message(pattern: String) -> Result(Nil, String) {
  create_sample(path: "src/a.gleam", source: "pub fn a() { 1 }")
  |> run_rule(commit_title(
    create_title_form(types: ["fix"], scope: NeedsScope)
    |> set_scope_patterns([pattern]),
  ))
  |> get_mismatch_text([])
}
