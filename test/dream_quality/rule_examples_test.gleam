//// The example of each rule in docs/rules.md gives the report that the
//// docs show.

import dream_quality.{set_include}
import dream_quality/rules/api.{
  no_function_result, no_hidden_type, no_nil_error, no_text_error, shared_error,
}
import dream_quality/rules/code.{
  LastOnly, banned_calls, bool_prefix, client_place, few_paths, max_bool_fields,
  max_file_lines, max_function_lines, no_anonymous_logic, no_assert,
  no_copied_function, no_echo, no_fixed_option, no_fixed_text,
  no_hidden_unused_parameter, no_kept_capture, no_let_assert, no_paired_options,
  no_panic, no_todo, set_client_place, written_return_type,
}
import dream_quality/rules/docs.{
  constant_doc, constructor_doc, function_doc, function_example, module_doc,
  type_doc,
}
import dream_quality/rules/erlang.{no_anonymous_fun}
import dream_quality/rules/errors.{no_dropped_error, no_inspected_error}
import dream_quality/rules/hidden_modules.{no_hidden_outside_internal}
import dream_quality/rules/modules.{
  Imports, OpaqueTypeAccess, OwnPackageOnly, PrivateFunctions, PublicFunctions,
  Types, forbidden_imports, internal_folders, no_internal_attribute,
  no_module_and_folder, no_needless_qualification, part_order,
  set_internal_callers,
}
import dream_quality/rules/names.{
  banned_first_words, banned_words, listed_verb, max_name_words,
  no_get_from_storage, no_property_without_get,
}
import dream_quality/rules/tests.{
  arrange_act_assert, no_compared_bool, no_hidden_code, no_lost_assertion,
  one_matcher_per_file, set_optional_sections, test_file_for_module,
}
import dream_test/matchers.{be_equal, or_fail_with, should}
import dream_test/suite.{type TestSuite}
import dream_test/unit.{describe, it}
import fixtures/doc_outputs.{load_expected}
import fixtures/rule_examples.{get_example_report, get_typed_example_report}

pub fn tests() -> TestSuite {
  describe("the examples of the rules", [
    it("shows the report of the example of Lint.NoPanic", fn() {
      // Arrange
      let rule = no_panic()

      // Act
      let report =
        get_example_report(
          "no_panic",
          files: [#("src/no_panic.gleam", "no_panic.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_panic", 1))
      |> or_fail_with("Expected no_panic.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoTodo", fn() {
      // Arrange
      let rule = no_todo()

      // Act
      let report =
        get_example_report(
          "no_todo",
          files: [#("src/no_todo.gleam", "no_todo.gleam.txt")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_todo", 1))
      |> or_fail_with("Expected no_todo.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoEcho", fn() {
      // Arrange
      let rule = no_echo()

      // Act
      let report =
        get_example_report(
          "no_echo",
          files: [#("src/no_echo.gleam", "no_echo.gleam.txt")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_echo", 1))
      |> or_fail_with("Expected no_echo.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoLetAssert", fn() {
      // Arrange
      let rule = no_let_assert()

      // Act
      let report =
        get_example_report(
          "no_let_assert",
          files: [#("src/no_let_assert.gleam", "no_let_assert.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_let_assert", 1))
      |> or_fail_with("Expected no_let_assert.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoAssert", fn() {
      // Arrange
      let rule = no_assert()

      // Act
      let report =
        get_example_report(
          "no_assert",
          files: [#("src/no_assert.gleam", "no_assert.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_assert", 1))
      |> or_fail_with("Expected no_assert.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoAnonymousLogic", fn() {
      // Arrange
      let rule = no_anonymous_logic()

      // Act
      let report =
        get_example_report(
          "no_anonymous_logic",
          files: [#("src/no_anonymous_logic.gleam", "no_anonymous_logic.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_anonymous_logic", 1))
      |> or_fail_with("Expected no_anonymous_logic.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoKeptCapture", fn() {
      // Arrange
      let rule = no_kept_capture()

      // Act
      let report =
        get_example_report(
          "no_kept_capture",
          files: [#("src/no_kept_capture.gleam", "no_kept_capture.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_kept_capture", 1))
      |> or_fail_with("Expected no_kept_capture.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoHiddenUnusedParameter", fn() {
      // Arrange
      let rule = no_hidden_unused_parameter()

      // Act
      let report =
        get_example_report(
          "no_hidden_unused_parameter",
          files: [
            #(
              "src/no_hidden_unused_parameter.gleam",
              "no_hidden_unused_parameter.gleam",
            ),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_hidden_unused_parameter", 1))
      |> or_fail_with(
        "Expected no_hidden_unused_parameter.txt with exit code 1",
      )
    }),
    it("shows the report of the example of Functions.FewPaths", fn() {
      // Arrange
      let rule = few_paths(max_paths: 3)

      // Act
      let report =
        get_example_report(
          "few_paths",
          files: [#("src/few_paths.gleam", "few_paths.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("few_paths", 1))
      |> or_fail_with("Expected few_paths.txt with exit code 1")
    }),
    it("shows the report of the example of Functions.MaxFunctionLines", fn() {
      // Arrange
      let rule = max_function_lines(max_lines: 5)

      // Act
      let report =
        get_example_report(
          "max_function_lines",
          files: [#("src/max_function_lines.gleam", "max_function_lines.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("max_function_lines", 1))
      |> or_fail_with("Expected max_function_lines.txt with exit code 1")
    }),
    it("shows the report of the example of Files.MaxFileLines", fn() {
      // Arrange
      let rule = max_file_lines(max_lines: 12)

      // Act
      let report =
        get_example_report(
          "max_file_lines",
          files: [#("src/max_file_lines.gleam", "max_file_lines.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("max_file_lines", 1))
      |> or_fail_with("Expected max_file_lines.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.BannedCalls", fn() {
      // Arrange
      let rule = banned_calls(calls: ["gleam/io", "gleam/string.inspect"])

      // Act
      let report =
        get_example_report(
          "banned_calls",
          files: [#("src/banned_calls.gleam", "banned_calls.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("banned_calls", 1))
      |> or_fail_with("Expected banned_calls.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoCopiedFunction", fn() {
      // Arrange
      let rule = no_copied_function(min_body_nodes: 12)

      // Act
      let report =
        get_example_report(
          "no_copied_function",
          files: [#("src/no_copied_function.gleam", "no_copied_function.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_copied_function", 1))
      |> or_fail_with("Expected no_copied_function.txt with exit code 1")
    }),
    it("shows the report of the example of Erlang.NoAnonymousFun", fn() {
      // Arrange
      let rule = no_anonymous_fun()

      // Act
      let report =
        get_example_report(
          "no_anonymous_fun",
          files: [
            #("src/shop_ffi.erl", "no_anonymous_fun.erl.txt"),
            #("src/shop.gleam", "few_paths.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_anonymous_fun", 1))
      |> or_fail_with("Expected no_anonymous_fun.txt with exit code 1")
    }),
    it("shows the report of the example of Modules.HiddenOutsideInternal", fn() {
      // Arrange
      let rule = no_hidden_outside_internal()

      // Act
      let report =
        get_example_report(
          "hidden_outside_internal",
          files: [
            #("gleam.toml", "shop_hidden.toml"),
            #("src/shop/web.gleam", "few_paths.gleam"),
            #("src/shop/internal/codec.gleam", "few_paths.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("hidden_outside_internal", 1))
      |> or_fail_with("Expected hidden_outside_internal.txt with exit code 1")
    }),
    it("shows the report of the example of Types.MaxBoolFields", fn() {
      // Arrange
      let rule = max_bool_fields(max_fields: 2)

      // Act
      let report =
        get_example_report(
          "max_bool_fields",
          files: [#("src/max_bool_fields.gleam", "max_bool_fields.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("max_bool_fields", 1))
      |> or_fail_with("Expected max_bool_fields.txt with exit code 1")
    }),
    it("shows the report of the example of Types.NoPairedOptions", fn() {
      // Arrange
      let rule = no_paired_options()

      // Act
      let report =
        get_example_report(
          "no_paired_options",
          files: [#("src/no_paired_options.gleam", "no_paired_options.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_paired_options", 1))
      |> or_fail_with("Expected no_paired_options.txt with exit code 1")
    }),
    it("shows the report of the example of Functions.NoFixedOption", fn() {
      // Arrange
      let rule = no_fixed_option()

      // Act
      let report =
        get_example_report(
          "no_fixed_option",
          files: [#("src/no_fixed_option.gleam", "no_fixed_option.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_fixed_option", 1))
      |> or_fail_with("Expected no_fixed_option.txt with exit code 1")
    }),
    it("shows the report of the example of Functions.NoFixedText", fn() {
      // Arrange
      let rule = no_fixed_text()

      // Act
      let report =
        get_example_report(
          "no_fixed_text",
          files: [#("src/no_fixed_text.gleam", "no_fixed_text.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_fixed_text", 1))
      |> or_fail_with("Expected no_fixed_text.txt with exit code 1")
    }),
    it("shows the report of the example of Functions.ClientPlace", fn() {
      // Arrange
      let rule = client_place(types: ["Connection"])

      // Act
      let report =
        get_example_report(
          "client_place",
          files: [#("src/client_place.gleam", "client_place.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("client_place", 1))
      |> or_fail_with("Expected client_place.txt with exit code 1")
    }),
    it(
      "shows the report of the example of Functions.ClientPlace with LastOnly",
      fn() {
        // Arrange
        let rule =
          client_place(types: ["Connection"]) |> set_client_place(LastOnly)

        // Act
        let report =
          get_example_report(
            "client_last",
            files: [#("src/client_last.gleam", "client_last.gleam")],
            rule:,
          )

        // Assert
        report
        |> should
        |> be_equal(load_expected("client_last", 1))
        |> or_fail_with("Expected client_last.txt with exit code 1")
      },
    ),
    it("shows the report of the example of Functions.BoolPrefix", fn() {
      // Arrange
      let rule = bool_prefix(prefixes: ["is_", "has_"])

      // Act
      let report =
        get_example_report(
          "bool_prefix",
          files: [#("src/bool_prefix.gleam", "bool_prefix.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("bool_prefix", 1))
      |> or_fail_with("Expected bool_prefix.txt with exit code 1")
    }),
    it("shows the report of the example of Functions.WrittenReturnType", fn() {
      // Arrange
      let rule = written_return_type()

      // Act
      let report =
        get_example_report(
          "written_return_type",
          files: [
            #("src/written_return_type.gleam", "written_return_type.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("written_return_type", 1))
      |> or_fail_with("Expected written_return_type.txt with exit code 1")
    }),
    it("shows the report of the example of Naming.NoPropertyWithoutGet", fn() {
      // Arrange
      let rule = no_property_without_get()

      // Act
      let report =
        get_example_report(
          "no_property_without_get",
          files: [
            #(
              "src/no_property_without_get.gleam",
              "no_property_without_get.gleam",
            ),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_property_without_get", 1))
      |> or_fail_with("Expected no_property_without_get.txt with exit code 1")
    }),
    it("shows the report of the example of Naming.BannedWords", fn() {
      // Arrange
      let rule = banned_words(words: ["ctx", "req"])

      // Act
      let report =
        get_example_report(
          "banned_words",
          files: [#("src/banned_words.gleam", "banned_words.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("banned_words", 1))
      |> or_fail_with("Expected banned_words.txt with exit code 1")
    }),
    it("shows the report of the example of Naming.BannedFirstWords", fn() {
      // Arrange
      let rule = banned_first_words(words: ["handle", "process"])

      // Act
      let report =
        get_example_report(
          "banned_first_words",
          files: [#("src/banned_first_words.gleam", "banned_first_words.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("banned_first_words", 1))
      |> or_fail_with("Expected banned_first_words.txt with exit code 1")
    }),
    it("shows the report of the example of Naming.ListedVerb", fn() {
      // Arrange
      let rule =
        listed_verb(verbs: ["create_*", "get_*"], named_types: ["Rule"])

      // Act
      let report =
        get_example_report(
          "listed_verb",
          files: [#("src/listed_verb.gleam", "listed_verb.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("listed_verb", 1))
      |> or_fail_with("Expected listed_verb.txt with exit code 1")
    }),
    it("shows the report of the example of Naming.NoGetFromStorage", fn() {
      // Arrange
      let rule = no_get_from_storage(storage: ["simplifile"])

      // Act
      let report =
        get_example_report(
          "no_get_from_storage",
          files: [
            #("src/no_get_from_storage.gleam", "no_get_from_storage.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_get_from_storage", 1))
      |> or_fail_with("Expected no_get_from_storage.txt with exit code 1")
    }),
    it("shows the report of the example of Naming.MaxNameWords", fn() {
      // Arrange
      let rule = max_name_words(max_words: 3)

      // Act
      let report =
        get_example_report(
          "max_name_words",
          files: [#("src/max_name_words.gleam", "max_name_words.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("max_name_words", 1))
      |> or_fail_with("Expected max_name_words.txt with exit code 1")
    }),
    it("shows the report of the example of Docs.ModuleDoc", fn() {
      // Arrange
      let rule = module_doc()

      // Act
      let report =
        get_example_report(
          "module_doc",
          files: [#("src/module_doc.gleam", "module_doc.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("module_doc", 1))
      |> or_fail_with("Expected module_doc.txt with exit code 1")
    }),
    it("shows the report of the example of Docs.FunctionDoc", fn() {
      // Arrange
      let rule = function_doc()

      // Act
      let report =
        get_example_report(
          "function_doc",
          files: [#("src/function_doc.gleam", "function_doc.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("function_doc", 1))
      |> or_fail_with("Expected function_doc.txt with exit code 1")
    }),
    it("shows the report of the example of Docs.TypeDoc", fn() {
      // Arrange
      let rule = type_doc()

      // Act
      let report =
        get_example_report(
          "type_doc",
          files: [#("src/type_doc.gleam", "type_doc.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("type_doc", 1))
      |> or_fail_with("Expected type_doc.txt with exit code 1")
    }),
    it("shows the report of the example of Docs.ConstructorDoc", fn() {
      // Arrange
      let rule = constructor_doc()

      // Act
      let report =
        get_example_report(
          "constructor_doc",
          files: [#("src/constructor_doc.gleam", "constructor_doc.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("constructor_doc", 1))
      |> or_fail_with("Expected constructor_doc.txt with exit code 1")
    }),
    it("shows the report of the example of Docs.ConstantDoc", fn() {
      // Arrange
      let rule = constant_doc()

      // Act
      let report =
        get_example_report(
          "constant_doc",
          files: [#("src/constant_doc.gleam", "constant_doc.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("constant_doc", 1))
      |> or_fail_with("Expected constant_doc.txt with exit code 1")
    }),
    it("shows the report of the example of Docs.FunctionExample", fn() {
      // Arrange
      let rule = function_example()

      // Act
      let report =
        get_example_report(
          "function_example",
          files: [#("src/function_example.gleam", "function_example.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("function_example", 1))
      |> or_fail_with("Expected function_example.txt with exit code 1")
    }),
    it("shows the report of the example of Modules.PartOrder", fn() {
      // Arrange
      let rule =
        part_order(order: [Imports, Types, PublicFunctions, PrivateFunctions])

      // Act
      let report =
        get_example_report(
          "part_order",
          files: [#("src/part_order.gleam", "part_order.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("part_order", 1))
      |> or_fail_with("Expected part_order.txt with exit code 1")
    }),
    it("shows the report of the example of Modules.NoModuleAndFolder", fn() {
      // Arrange
      let rule = no_module_and_folder()

      // Act
      let report =
        get_example_report(
          "no_module_and_folder",
          files: [
            #("src/shop/http.gleam", "no_module_and_folder.gleam"),
            #("src/shop/http/client.gleam", "no_module_and_folder_client.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_module_and_folder", 1))
      |> or_fail_with("Expected no_module_and_folder.txt with exit code 1")
    }),
    it("shows the report of the example of Modules.InternalFolders", fn() {
      // Arrange
      let rule = internal_folders()

      // Act
      let report =
        get_example_report(
          "internal_folders",
          files: [
            #("gleam.toml", "shop_name.toml"),
            #("src/shop/internal/codec.gleam", "internal_folders.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("internal_folders", 1))
      |> or_fail_with("Expected internal_folders.txt with exit code 1")
    }),
    it(
      "shows the report of the example of Imports.NoNeedlessQualification",
      fn() {
        // Arrange
        let rule = no_needless_qualification()

        // Act
        let report =
          get_example_report(
            "no_needless_qualification",
            files: [
              #(
                "src/no_needless_qualification.gleam",
                "no_needless_qualification.gleam",
              ),
            ],
            rule:,
          )

        // Assert
        report
        |> should
        |> be_equal(load_expected("no_needless_qualification", 1))
        |> or_fail_with(
          "Expected no_needless_qualification.txt with exit code 1",
        )
      },
    ),
    it("shows the report of the example of Imports.ForbiddenImports", fn() {
      // Arrange
      let rule =
        forbidden_imports(modules: ["*/internal/**"])
        |> set_include(["test/**"])

      // Act
      let report =
        get_example_report(
          "forbidden_imports",
          files: [#("test/shop/cart_test.gleam", "forbidden_imports.gleam.txt")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("forbidden_imports", 1))
      |> or_fail_with("Expected forbidden_imports.txt with exit code 1")
    }),
    it("shows the report of the example of Tests.NoLostAssertion", fn() {
      // Arrange
      let rule =
        no_lost_assertion(assertions: ["dream_test/matchers.or_fail_with"])

      // Act
      let report =
        get_example_report(
          "no_lost_assertion",
          files: [
            #(
              "test/no_lost_assertion_test.gleam",
              "no_lost_assertion.gleam.txt",
            ),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_lost_assertion", 1))
      |> or_fail_with("Expected no_lost_assertion.txt with exit code 1")
    }),
    it("shows the report of the example of Tests.ArrangeActAssert", fn() {
      // Arrange
      let rule =
        arrange_act_assert(functions: ["dream_test/unit.it"], sections: [
          "Arrange", "Act", "Assert",
        ])
        |> set_optional_sections(["Arrange"])

      // Act
      let report =
        get_example_report(
          "arrange_act_assert",
          files: [
            #("test/arrange_act_assert_test.gleam", "arrange_act_assert.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("arrange_act_assert", 1))
      |> or_fail_with("Expected arrange_act_assert.txt with exit code 1")
    }),
    it("shows the report of the example of Tests.NoComparedBool", fn() {
      // Arrange
      let rule =
        no_compared_bool(matchers: ["dream_test/matchers.be_true"], steps: [
          "dream_test/matchers.should",
        ])

      // Act
      let report =
        get_example_report(
          "no_compared_bool",
          files: [
            #("test/no_compared_bool_test.gleam", "no_compared_bool.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_compared_bool", 1))
      |> or_fail_with("Expected no_compared_bool.txt with exit code 1")
    }),
    it("shows the report of the example of Tests.OneMatcherPerFile", fn() {
      // Arrange
      let rule = one_matcher_per_file(type_name: "dream_test/types.MatchResult")

      // Act
      let report =
        get_example_report(
          "one_matcher_per_file",
          files: [#("test/matchers/first.gleam", "one_matcher_per_file.gleam")],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("one_matcher_per_file", 1))
      |> or_fail_with("Expected one_matcher_per_file.txt with exit code 1")
    }),
    it("shows the report of the example of Tests.TestFileForModule", fn() {
      // Arrange
      let rule = test_file_for_module()

      // Act
      let report =
        get_example_report(
          "test_file_for_module",
          files: [
            #("src/shop/cart.gleam", "test_file_for_module.gleam"),
            #(
              "test/shop/price_test.gleam",
              "test_file_for_module_price_test.gleam",
            ),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("test_file_for_module", 1))
      |> or_fail_with("Expected test_file_for_module.txt with exit code 1")
    }),
    it("shows the report of the example of Tests.NoHiddenCode", fn() {
      // Arrange
      let rule = no_hidden_code()

      // Act
      let report =
        get_example_report(
          "no_hidden_code",
          files: [
            #("gleam.toml", "shop_name.toml"),
            #("src/shop/cart.gleam", "no_hidden_code_cart.gleam"),
            #("test/shop/cart_test.gleam", "no_hidden_code.gleam.txt"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_hidden_code", 1))
      |> or_fail_with("Expected no_hidden_code.txt with exit code 1")
    }),
    it("shows the report of the example of Api.NoInternalAttribute", fn() {
      // Arrange
      let rule =
        no_internal_attribute(allow: OpaqueTypeAccess)
        |> set_internal_callers(OwnPackageOnly)

      // Act
      let report =
        get_example_report(
          "no_internal_attribute",
          files: [
            #("gleam.toml", "shop_name.toml"),
            #("src/shop/cart.gleam", "no_internal_attribute.gleam"),
            #(
              "src/shop/receipt.gleam",
              "no_internal_attribute_receipt.gleam.txt",
            ),
            #(
              "src/shop/internal/codec.gleam",
              "no_internal_attribute_codec.gleam",
            ),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_internal_attribute", 1))
      |> or_fail_with("Expected no_internal_attribute.txt with exit code 1")
    }),
    it("shows the report of the example of Api.NoFunctionResult", fn() {
      // Arrange
      let rule = no_function_result()

      // Act
      let report =
        get_typed_example_report(
          "no_function_result",
          files: [
            #("src/no_function_result.gleam", "no_function_result.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_function_result", 1))
      |> or_fail_with("Expected no_function_result.txt with exit code 1")
    }),
    it("shows the report of the example of Api.NoTextError", fn() {
      // Arrange
      let rule = no_text_error()

      // Act
      let report =
        get_typed_example_report(
          "no_text_error",
          files: [
            #("src/no_text_error.gleam", "no_text_error.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_text_error", 1))
      |> or_fail_with("Expected no_text_error.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoDroppedError", fn() {
      // Arrange
      let rule = no_dropped_error()

      // Act
      let report =
        get_typed_example_report(
          "no_dropped_error",
          files: [
            #("src/no_dropped_error.gleam", "no_dropped_error.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_dropped_error", 1))
      |> or_fail_with("Expected no_dropped_error.txt with exit code 1")
    }),
    it("shows the report of the example of Lint.NoInspectedError", fn() {
      // Arrange
      let rule = no_inspected_error()

      // Act
      let report =
        get_typed_example_report(
          "no_inspected_error",
          files: [
            #("src/no_inspected_error.gleam", "no_inspected_error.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_inspected_error", 1))
      |> or_fail_with("Expected no_inspected_error.txt with exit code 1")
    }),
    it("shows the report of the example of Api.NoNilError", fn() {
      // Arrange
      let rule = no_nil_error()

      // Act
      let report =
        get_typed_example_report(
          "no_nil_error",
          files: [
            #("src/no_nil_error.gleam", "no_nil_error.gleam"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_nil_error", 1))
      |> or_fail_with("Expected no_nil_error.txt with exit code 1")
    }),
    it("shows the report of the example of Api.NoHiddenType", fn() {
      // Arrange
      let rule = no_hidden_type()

      // Act
      let report =
        get_typed_example_report(
          "no_hidden_type",
          files: [
            #("src/shop.gleam", "no_hidden_type.gleam.txt"),
            #("src/shop/internal/money.gleam", "no_hidden_type_money.gleam.txt"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("no_hidden_type", 1))
      |> or_fail_with("Expected no_hidden_type.txt with exit code 1")
    }),
    it("shows the report of the example of Api.SharedError", fn() {
      // Arrange
      let rule = shared_error(module: "errors", name: "Problem", packages: [])

      // Act
      let report =
        get_typed_example_report(
          "shared_error",
          files: [
            #("src/shop.gleam", "shared_error.gleam.txt"),
            #("src/errors.gleam", "shared_error_problem.gleam.txt"),
          ],
          rule:,
        )

      // Assert
      report
      |> should
      |> be_equal(load_expected("shared_error", 1))
      |> or_fail_with("Expected shared_error.txt with exit code 1")
    }),
  ])
}
