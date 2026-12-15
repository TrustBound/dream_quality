-module(dream_test@suite).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([new/4, from_tree/1, name/1, tests/1, group/2, join/2, with_source/2, run/2]).
-export_type([test_suite/0, part/0, place/0, run_input/0, tree/1]).
-moduledoc(~" A test suite, ready to run.

 Every suite has the same type, `TestSuite`, whatever context its tests
 get. A suite keeps its typed tree and its context inside it, so one run
 can hold a `unit` suite, a `unit_context` suite and a Gherkin feature:

 ### Run suites of different contexts together <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/module.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/context
 import dream_test/gherkin/feature.{feature, given, scenario, then}
 import dream_test/gherkin/steps.{type StepContext}
 import dream_test/matchers.{be_equal, or_fail_with, should, succeed}
 import dream_test/runner
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult, type RunReport}
 import dream_test/unit
 import dream_test/unit_context

 fn plain_suite() -> TestSuite {
   unit.describe(\"Plain\", [unit.it(\"passes\", fn() { Ok(succeed()) })])
 }

 fn number_suite() -> TestSuite {
   unit_context.describe(\"Numbers\", context.value(41), [
     unit_context.it(\"is 41\", fn(number: Int) {
       number
       |> should
       |> be_equal(41)
       |> or_fail_with(\"expected 41\")
     }),
   ])
 }

 fn set_word(_word: String, _context: StepContext) -> Result(String, String) {
   Ok(\"hello\")
 }

 fn check_word(
   word: String,
   _context: StepContext,
 ) -> Result(AssertionResult, String) {
   word
   |> should
   |> be_equal(\"hello\")
   |> or_fail_with(\"expected hello\")
 }

 fn word_feature() -> TestSuite {
   let steps =
     steps.new(initial: \"\")
     |> steps.given(\"the word hello\", set_word)
     |> steps.then(\"the word is hello\", check_word)

   feature(\"Words\", steps, [
     scenario(\"Keeping a word\", [
       given(\"the word hello\"),
       then(\"the word is hello\"),
     ]),
   ])
 }

 pub fn run_all_suites() -> RunReport {
   runner.new([plain_suite(), number_suite(), word_feature()])
   |> runner.run()
 }
 ```

 Most code does not use this module directly: `unit.describe`,
 `unit_context.describe` and the Gherkin functions give a `TestSuite`,
 and the runner runs it. Use this module to make a suite from a tree that
 you build yourself (`from_tree`), to put suites in one group (`group`),
 or to read what a suite holds (`name`, `tests`).").

-opaque test_suite() :: {test_suite, binary(), list(part())}.

-type part() :: {part, place(), list(dream_test@types:test_info()), fun((place()) -> list(dream_test@types:test_info())), fun((place(), run_input()) -> dream_test@parallel:run_tree_parallel_with_reporter_result())}.

-type place() :: {place, list(binary()), gleam@option:option(binary())}.

-type run_input() :: {run_input, dream_test@parallel:parallel_config(), gleam@option:option(fun((dream_test@types:test_info()) -> boolean())), gleam@option:option(dream_test@reporters@progress:progress_reporter()), fun((binary()) -> nil), integer(), integer(), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(fun((dream_test@types:test_info()) -> {ok, nil} | {error, binary()})), list(dream_test@parallel:outer_setup())}.

-type tree(KPR) :: {tree, binary(), list(binary()), list(dream_test@types:node_(KPR)), dream_test@types:suite_context(KPR)}.

-spec nothing_ran(run_input()) -> dream_test@parallel:run_tree_parallel_with_reporter_result().
nothing_ran(Input) ->
    {run_tree_parallel_with_reporter_result, [], [], erlang:element(7, Input), erlang:element(4, Input), erlang:element(10, Input)}.

-spec keep_every_test(dream_test@types:test_info()) -> boolean().
keep_every_test(_) ->
    true.

-spec node_with_source(dream_test@types:node_(KRD), binary()) -> dream_test@types:node_(KRD).
node_with_source(Node, Source) ->
    case Node of
        {group, Name, Tags, Tests} ->
            {group, Name, Tags, nodes_with_source(Tests, Source)};

        {test, _, _, _, _, _, none} ->
            {test, erlang:element(2, Node), erlang:element(3, Node), erlang:element(4, Node), erlang:element(5, Node), erlang:element(6, Node), {some, Source}};

        {test, _, _, _, _, _, _} ->
            Node;

        {before_all, _} ->
            Node;

        {before_each, _} ->
            Node;

        {after_each, _} ->
            Node;

        {after_all, _} ->
            Node
    end.

-spec nodes_with_source(list(dream_test@types:node_(KQY)), binary()) -> list(dream_test@types:node_(KQY)).
nodes_with_source(Nodes, Source) ->
    case Nodes of
        [] ->
            [];

        [Node | Rest] ->
            [node_with_source(Node, Source) | nodes_with_source(Rest, Source)]
    end.

-spec placed_tests(list(dream_test@types:node_(KQS)), gleam@option:option(binary())) -> list(dream_test@types:node_(KQS)).
-doc(~" The tests with `source` as the source of each test that has no
 source, when `source` is set.").
placed_tests(Tests, Source) ->
    case Source of
        none ->
            Tests;

        {some, Source@1} ->
            nodes_with_source(Tests, Source@1)
    end.

-spec kept_group(binary(), list(binary()), {list(dream_test@types:node_(KTK)), boolean()}) -> {gleam@option:option(dream_test@types:node_(KTK)), boolean()}.
kept_group(Name, Tags, Filtered) ->
    case Filtered of
        {Tests, true} ->
            {{some, {group, Name, Tags, Tests}}, true};

        {_, false} ->
            {none, false}
    end.

-spec kept_test(dream_test@types:node_(KTF), boolean()) -> {gleam@option:option(dream_test@types:node_(KTF)), boolean()}.
kept_test(Node, Kept) ->
    case Kept of
        true ->
            {{some, Node}, true};

        false ->
            {none, false}
    end.

-spec filter_node(dream_test@types:node_(KSZ), list(binary()), list(binary()), fun((dream_test@types:test_info()) -> boolean())) -> {gleam@option:option(dream_test@types:node_(KSZ)), boolean()}.
filter_node(Node, Groups, Inherited_tags, Keep) ->
    case Node of
        {test, Name, Tags, Kind, _, _, Source} ->
            kept_test(Node, Keep({test_info, Name, Groups, lists:append(Inherited_tags, Tags), Kind, Source}));

        {group, Name@1, Tags@1, Tests} ->
            kept_group(Name@1, Tags@1, filter_tests(Tests, lists:append(Groups, [Name@1]), lists:append(Inherited_tags, Tags@1), Keep));

        {before_all, _} ->
            {{some, Node}, false};

        {before_each, _} ->
            {{some, Node}, false};

        {after_each, _} ->
            {{some, Node}, false};

        {after_all, _} ->
            {{some, Node}, false}
    end.

-spec add_filtered({list(dream_test@types:node_(KSR)), boolean()}, dream_test@types:node_(KSR), list(binary()), list(binary()), fun((dream_test@types:test_info()) -> boolean())) -> {list(dream_test@types:node_(KSR)), boolean()}.
add_filtered(Filtered, Child, Groups, Inherited_tags, Keep) ->
    {Kept_rev, Has_tests} = Filtered,
    {Kept, Child_has_tests} = filter_node(Child, Groups, Inherited_tags, Keep),
    {lists:append(gleam@option:values([Kept]), Kept_rev), Has_tests orelse Child_has_tests}.

-spec filter_each_child(list(dream_test@types:node_(KSI)), list(binary()), list(binary()), fun((dream_test@types:test_info()) -> boolean()), {list(dream_test@types:node_(KSI)), boolean()}) -> {list(dream_test@types:node_(KSI)), boolean()}.
-doc(~" Add each child that `keep` keeps to `filtered`, newest first.").
filter_each_child(Tests, Groups, Inherited_tags, Keep, Filtered) ->
    case Tests of
        [] ->
            Filtered;

        [Child | Rest] ->
            filter_each_child(Rest, Groups, Inherited_tags, Keep, add_filtered(Filtered, Child, Groups, Inherited_tags, Keep))
    end.

-spec filter_tests(list(dream_test@types:node_(KSB)), list(binary()), list(binary()), fun((dream_test@types:test_info()) -> boolean())) -> {list(dream_test@types:node_(KSB)), boolean()}.
-doc(~" The tests that `keep` keeps, and whether a test is among them.").
filter_tests(Tests, Groups, Inherited_tags, Keep) ->
    {Kept_rev, Has_tests} = filter_each_child(Tests, Groups, Inherited_tags, Keep, {[], false}),
    {lists:reverse(Kept_rev), Has_tests}.

-spec selected_tests(list(dream_test@types:node_(KRT)), list(binary()), list(binary()), fun((dream_test@types:test_info()) -> boolean())) -> gleam@option:option(list(dream_test@types:node_(KRT))).
-doc(~" The tests to run: the ones that `keep` keeps, with the groups and
 hooks around them. A group with no kept test is left out, so its hooks
 do not run. `None` when `keep` keeps no test.").
selected_tests(Tests, Groups, Tags, Keep) ->
    case filter_tests(Tests, Groups, Tags, Keep) of
        {Kept, true} ->
            {some, Kept};

        {_, false} ->
            none
    end.

-spec run_tree(tree(any()), place(), run_input()) -> dream_test@parallel:run_tree_parallel_with_reporter_result().
run_tree(Tree, Place, Input) ->
    case selected_tests(placed_tests(erlang:element(4, Tree), erlang:element(3, Place)), lists:append(erlang:element(2, Place), [erlang:element(2, Tree)]), erlang:element(3, Tree), gleam@option:unwrap(erlang:element(3, Input), fun keep_every_test/1)) of
        none ->
            nothing_ran(Input);

        {some, Tests} ->
            dream_test@parallel:run_tree({run_tree_config, erlang:element(2, Input), erlang:element(2, Place), erlang:element(2, Tree), erlang:element(3, Tree), Tests, erlang:element(5, Tree), erlang:element(4, Input), erlang:element(5, Input), erlang:element(6, Input), erlang:element(7, Input), erlang:element(8, Input), erlang:element(9, Input), erlang:element(10, Input)})
    end.

-spec collect_node(dream_test@types:node_(any()), list(binary()), list(binary()), list(dream_test@types:test_info())) -> list(dream_test@types:test_info()).
collect_node(Node, Groups, Inherited_tags, Tests_rev) ->
    case Node of
        {test, Name, Tags, Kind, _, _, Source} ->
            [{test_info, Name, Groups, lists:append(Inherited_tags, Tags), Kind, Source} | Tests_rev];

        {group, Name@1, Tags@1, Tests} ->
            collect_tests(Tests, lists:append(Groups, [Name@1]), lists:append(Inherited_tags, Tags@1), Tests_rev);

        {before_all, _} ->
            Tests_rev;

        {before_each, _} ->
            Tests_rev;

        {after_each, _} ->
            Tests_rev;

        {after_all, _} ->
            Tests_rev
    end.

-spec collect_tests(list(dream_test@types:node_(any())), list(binary()), list(binary()), list(dream_test@types:test_info())) -> list(dream_test@types:test_info()).
collect_tests(Tests, Groups, Inherited_tags, Tests_rev) ->
    case Tests of
        [] ->
            Tests_rev;

        [Child | Rest] ->
            collect_tests(Rest, Groups, Inherited_tags, collect_node(Child, Groups, Inherited_tags, Tests_rev))
    end.

-spec tree_tests(tree(any()), place()) -> list(dream_test@types:test_info()).
tree_tests(Tree, Place) ->
    _pipe = collect_tests(placed_tests(erlang:element(4, Tree), erlang:element(3, Place)), lists:append(erlang:element(2, Place), [erlang:element(2, Tree)]), erlang:element(3, Tree), []),
    lists:reverse(_pipe).

-spec tree_part(tree(any())) -> part().
tree_part(Tree) ->
    Place = {place, [], none},
    {part, Place, tree_tests(Tree, Place), fun(Place@1) ->
        tree_tests(Tree, Place@1)
    end, fun(Place@1, Input) ->
        run_tree(Tree, Place@1, Input)
    end}.

-spec new(binary(), list(binary()), list(dream_test@types:node_(KPV)), dream_test@types:suite_context(KPV)) -> test_suite().
-doc(~" Make a suite from typed tests and the place where its tests get
 their context.

 With `types.FixedContext(value)`, each test starts from `value`, as
 with `from_tree`. With `types.ContextFromSetup(setup, teardown)`, the
 setup runs once for the tree of this suite, before its first test, and
 only when at least one of its tests runs. A `join` or `group` keeps
 each tree apart, so each one runs its own setup. Its value is the context of every hook and test,
 and the teardown gets it after the last test (see
 `types.SuiteContext`). `unit_context.describe` calls this.

 ## Parameters

 - `name`: the name of the top-level group
 - `tags`: the tags of the top-level group
 - `tests`: the tests, groups and hooks
 - `context`: where the tests get their context

 ## Example

 ### Make a suite with a context from a setup <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/new.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult}
 import dream_test/unit_context

 pub type Server {
   Server(port: Int)
 }

 fn start_server() -> Result(Server, String) {
   Ok(Server(port: 8080))
 }

 fn stop_server(_server: Server) -> Result(Nil, String) {
   Ok(Nil)
 }

 fn answers(server: Server) -> Result(AssertionResult, String) {
   server.port
   |> should
   |> be_equal(8080)
   |> or_fail_with(\"expected the server on port 8080\")
 }

 pub fn server_suite() -> TestSuite {
   suite.new(
     name: \"server\",
     tags: [],
     tests: [unit_context.it(\"answers\", answers)],
     context: types.ContextFromSetup(setup: start_server, teardown: stop_server),
   )
 }
 ```").
new(Name, Tags, Tests, Context) ->
    {test_suite, Name, [tree_part({tree, Name, Tags, Tests, Context})]}.

-spec from_tree(dream_test@types:tree(any())) -> test_suite().
-doc(~" Make a suite from a typed tree that you build yourself.

 The `initial` value of the tree is the context of the tests. `unit.describe`
 and `unit_context.describe` call this for you.

 ## Parameters

 - `tree`: the tree, with its name, tags, tests and context

 ## Returns

 A `TestSuite` with the tests of the tree.

 ## Example

 ### Make a suite from a tree <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/from_tree.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/suite.{type TestSuite}
 import dream_test/types.{type AssertionResult}
 import dream_test/unit_context

 fn is_41(number: Int) -> Result(AssertionResult, String) {
   number
   |> should
   |> be_equal(41)
   |> or_fail_with(\"expected 41\")
 }

 pub fn numbers_suite() -> TestSuite {
   suite.from_tree(types.tree(\"numbers\", 41, [unit_context.it(\"is 41\", is_41)]))
 }
 ```").
from_tree(Tree) ->
    new(erlang:element(3, Tree), erlang:element(4, Tree), erlang:element(5, Tree), {fixed_context, erlang:element(2, Tree)}).

-spec name(test_suite()) -> binary().
-doc(~" The name of the suite: the name of its top-level group.

 ## Example

 ### Read the name of a suite <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/name.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/suite
 import dream_test/unit

 pub fn cart_name() -> String {
   suite.name(unit.describe(\"Cart\", []))
   // -> \"Cart\"
 }
 ```").
name(Suite) ->
    erlang:element(2, Suite).

-spec part_tests(part()) -> list(dream_test@types:test_info()).
part_tests(Part) ->
    erlang:element(3, Part).

-spec tests(test_suite()) -> list(dream_test@types:test_info()).
-doc(~" The `TestInfo` of each test of the suite, in the written order: each
 group gives its tests and child groups in the order that they are
 written. The run order can be different. In a run, the direct tests of
 a group run first, and then each child group, whatever the written
 order.

 ## Example

 ### List the test names of a suite <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/tests_of_suite.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/suite
 import dream_test/types.{type AssertionResult}
 import dream_test/unit
 import gleam/list

 fn is_empty() -> Result(AssertionResult, String) {
   Ok(succeed())
 }

 pub fn cart_test_names() -> List(String) {
   suite.tests(unit.describe(\"Cart\", [unit.it(\"is empty\", is_empty)]))
   |> list.map(fn(info) { info.name })
   // -> [\"is empty\"]
 }
 ```").
tests(Suite) ->
    gleam@list:flat_map(erlang:element(3, Suite), fun part_tests/1).

-spec suite_parts(test_suite()) -> list(part()).
suite_parts(Suite) ->
    erlang:element(3, Suite).

-spec move_part(part(), place()) -> part().
move_part(Part, Place) ->
    {part, Place, (erlang:element(4, Part))(Place), erlang:element(4, Part), erlang:element(5, Part)}.

-spec put_in_group(list(part()), binary(), list(part())) -> list(part()).
-doc(~" The parts, each inside one more group `name`.").
put_in_group(Parts, Name, Moved_rev) ->
    case Parts of
        [] ->
            lists:reverse(Moved_rev);

        [Part | Rest] ->
            put_in_group(Rest, Name, [move_part(Part, begin
                _record = erlang:element(2, Part),
                {place, [Name | erlang:element(2, erlang:element(2, Part))], erlang:element(3, _record)}
            end) | Moved_rev])
    end.

-spec group(binary(), list(test_suite())) -> test_suite().
-doc(~" Put suites in one group with the name `name`.

 The suites run one after the other, and each keeps its own context.
 `group` adds `name` to the start of the path of each test, so `name` is
 the first item of `groups` of each test, also in the progress output.
 It makes no `types.Group` value, so it gives the tests no tags and no
 hooks.

 ## Example

 ### Put suites in one group <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/group.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/context
 import dream_test/matchers.{be_equal, or_fail_with, should, succeed}
 import dream_test/suite.{type TestSuite}
 import dream_test/unit
 import dream_test/unit_context

 fn plain_suite() -> TestSuite {
   unit.describe(\"Plain\", [unit.it(\"passes\", fn() { Ok(succeed()) })])
 }

 fn number_suite() -> TestSuite {
   unit_context.describe(\"Numbers\", context.value(41), [
     unit_context.it(\"is 41\", fn(number: Int) {
       number
       |> should
       |> be_equal(41)
       |> or_fail_with(\"expected 41\")
     }),
   ])
 }

 pub fn all_suites() -> TestSuite {
   suite.group(name: \"all\", suites: [plain_suite(), number_suite()])
 }
 ```").
group(Name, Suites) ->
    {test_suite, Name, put_in_group(gleam@list:flat_map(Suites, fun suite_parts/1), Name, [])}.

-spec join(binary(), list(test_suite())) -> test_suite().
-doc(~" Put suites one after the other in one suite with the name `name`.

 Unlike `group`, `join` adds no group: each test keeps its own groups,
 and each suite keeps its own context. The runner sees one suite, so
 `runner.before_each_suite` runs once for all of them.

 ## Example

 ### Join suites into one suite <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/join.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/suite.{type TestSuite}
 import dream_test/unit

 fn cart_suite() -> TestSuite {
   unit.describe(\"Cart\", [unit.it(\"starts empty\", fn() { Ok(succeed()) })])
 }

 fn payment_suite() -> TestSuite {
   unit.describe(\"Payment\", [unit.it(\"takes a card\", fn() { Ok(succeed()) })])
 }

 pub fn checkout_suite() -> TestSuite {
   suite.join(name: \"checkout\", suites: [cart_suite(), payment_suite()])
 }
 ```").
join(Name, Suites) ->
    {test_suite, Name, gleam@list:flat_map(Suites, fun suite_parts/1)}.

-spec set_source(list(part()), binary(), list(part())) -> list(part()).
-doc(~" The parts, each with `source` as the source of its tests when the part
 has no source yet. A source from an earlier `with_source` is kept.").
set_source(Parts, Source, Moved_rev) ->
    case Parts of
        [] ->
            lists:reverse(Moved_rev);

        [Part | Rest] ->
            set_source(Rest, Source, [move_part(Part, begin
                _record = erlang:element(2, Part),
                {place, erlang:element(2, _record), gleam@option:'or'(erlang:element(3, erlang:element(2, Part)), {some, Source})}
            end) | Moved_rev])
    end.

-spec with_source(test_suite(), binary()) -> test_suite().
-doc(~" Give each test of the suite that has no source the source `source`,
 for example the name of the module that made the suite. Module
 discovery does this. A test that already has a source keeps it, for
 example a Gherkin scenario keeps the path of its `.feature` file.

 ## Example

 ### Set the source of the tests <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/with_source.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/suite.{type TestSuite}
 import dream_test/unit

 pub fn tests() -> TestSuite {
   unit.describe(\"Cart\", [unit.it(\"is empty\", fn() { Ok(succeed()) })])
 }

 pub fn cart_suite_with_source() -> TestSuite {
   suite.with_source(suite: tests(), source: \"cart_test\")
 }
 ```").
with_source(Suite, Source) ->
    {test_suite, erlang:element(2, Suite), set_source(erlang:element(3, Suite), Source, [])}.

-spec run_next_part(run_input(), dream_test@parallel:run_tree_parallel_with_reporter_result(), part()) -> dream_test@parallel:run_tree_parallel_with_reporter_result().
run_next_part(Input, Ran, Part) ->
    Next = (erlang:element(5, Part))(erlang:element(2, Part), {run_input, erlang:element(2, Input), erlang:element(3, Input), erlang:element(5, Ran), erlang:element(5, Input), erlang:element(6, Input), erlang:element(4, Ran), erlang:element(8, Input), erlang:element(9, Input), erlang:element(6, Ran)}),
    {run_tree_parallel_with_reporter_result, lists:append(erlang:element(2, Ran), erlang:element(2, Next)), lists:append(erlang:element(3, Ran), erlang:element(3, Next)), erlang:element(4, Next), erlang:element(5, Next), erlang:element(6, Next)}.

-spec run_parts(list(part()), run_input(), dream_test@parallel:run_tree_parallel_with_reporter_result()) -> dream_test@parallel:run_tree_parallel_with_reporter_result().
-doc(~" Run the parts one after the other, each after what `ran` holds.").
run_parts(Parts, Input, Ran) ->
    case Parts of
        [] ->
            Ran;

        [Part | Rest] ->
            run_parts(Rest, Input, run_next_part(Input, Ran, Part))
    end.

-spec run(test_suite(), run_input()) -> dream_test@parallel:run_tree_parallel_with_reporter_result().
-doc(~" Run the tests of the suite. The runner calls this for each suite.

 Each tree of the suite runs with its own context, one tree after the
 other. A tree with no test to run does not run.

 ## Parameters

 - `suite`: the suite to run
 - `input`: what the run needs (see `RunInput`)

 ## Returns

 The results and the hook failures of the suite, in the order that
 they ran, the new count of completed tests, and the outer setups as
 the executor saw them last.

 ## Example

 ### Run one suite directly <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/suite/run.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{succeed}
 import dream_test/parallel.{type RunTreeParallelWithReporterResult}
 import dream_test/suite.{RunInput}
 import dream_test/unit.{describe, it}
 import gleam/option.{None}

 pub fn run_one_suite() -> RunTreeParallelWithReporterResult {
   let cart_suite =
     describe(\"Cart\", [
       it(\"starts empty\", fn() { Ok(succeed()) }),
     ])
   suite.run(
     suite: cart_suite,
     input: RunInput(
       config: parallel.default_config(),
       keep: None,
       progress_reporter: None,
       write: ignore_output,
       total: 1,
       completed: 0,
       before_each_test: [],
       after_each_test: [],
       outer_setups: [],
     ),
   )
 }

 fn ignore_output(_text: String) -> Nil {
   Nil
 }
 ```").
run(Suite, Input) ->
    run_parts(erlang:element(3, Suite), Input, nothing_ran(Input)).

