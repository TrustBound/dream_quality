-module(dream_test@process).
-compile([no_auto_import, nowarn_ignored, nowarn_unused_vars, nowarn_unused_function, nowarn_nomatch, inline]).
-export([start_counter_with/1, start_counter/0, get_count/1, increment/1, decrement/1, set_count/2, unique_port/0, start_actor/2, call_actor/3, default_poll_config/0, quick_poll_config/0, await_ready/2, await_some/2]).
-export_type([counter_message/0, port_selection/0, poll_config/0, poll_result/1]).
-moduledoc(~" Process helpers for tests that need actors or async operations.

 When Dream Test runs a test, it runs the test body and its `before_each`
 and `after_each` hooks in one isolated BEAM process. A process that you
 start there and *link* to that test process stops when the test ends
 (pass, fail, timeout, crash): the test process exits with reason
 `shutdown`, or is killed on a timeout. A process that a `before_all`
 hook starts links to the setup process of its group instead, and
 stops when that setup process exits with reason `shutdown` after the
 last test of the group.

 This module gives you a few “batteries included” patterns:

 - A simple counter actor (`start_counter`) you can use to test stateful code.
 - A generic actor starter (`start_actor`) + a pipe-friendly call helper (`call_actor`).
 - “wait until ready” polling (`await_ready` / `await_some`) for async systems.
 - A safe-ish random port helper (`unique_port`) for test servers.

 ## Example
 Use this inside an `it` block.

 ### Count with a counter actor <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/start_counter.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn two_increments_count_two() -> Result(AssertionResult, String) {
   let counter = process.start_counter()
   process.increment(counter)
   process.increment(counter)

   process.get_count(counter)
   |> should
   |> be_equal(2)
   |> or_fail_with(\"expected counter to be 2\")
 }
 ```").

-type counter_message() :: increment | decrement | {set_count, integer()} | {get_count, gleam@erlang@process:subject(integer())}.

-type port_selection() :: {port, integer()} | random_port.

-type poll_config() :: {poll_config, integer(), integer()}.

-type poll_result(PGO) :: {ready, PGO} | timed_out.

-spec handle_counter_message(integer(), counter_message()) -> gleam@otp@actor:next(integer(), counter_message()).
handle_counter_message(State, Message) ->
    case Message of
        increment ->
            gleam@otp@actor:continue(State + 1);

        decrement ->
            gleam@otp@actor:continue(State - 1);

        {set_count, Value} ->
            gleam@otp@actor:continue(Value);

        {get_count, Reply_to} ->
            gleam@erlang@process:send(Reply_to, State),
            gleam@otp@actor:continue(State)
    end.

-spec start_counter_with(integer()) -> gleam@erlang@process:subject(counter_message()).
-doc(~" Start a counter actor with a specific initial value.

 ## Parameters

 - `initial`: The initial count value.

 ## Returns

 A `Subject(CounterMessage)` for the started counter.

 ## Example
 Use this inside an `it` block.

 ### Start a counter at ten <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/start_counter_with.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn decrement_from_ten_gives_nine() -> Result(AssertionResult, String) {
   let counter = process.start_counter_with(10)
   process.decrement(counter)

   process.get_count(counter)
   |> should
   |> be_equal(9)
   |> or_fail_with(\"expected counter to be 9 after decrement\")
 }
 ```
").
start_counter_with(Initial) ->
    case begin
        _pipe = gleam@otp@actor:new(Initial),
        _pipe@1 = gleam@otp@actor:on_message(_pipe, fun handle_counter_message/2),
        gleam@otp@actor:start(_pipe@1)
    end of
        {ok, Started} ->
            erlang:element(3, Started);

        _value ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/dream_test/process.gleam",
                module => ~"dream_test/process",
                function => ~"start_counter_with",
                line => 150,
                value => _value,
                start => 5633,
                'end' => 5747,
                pattern_start => 5644,
                pattern_end => 5655
            })
    end.

-spec start_counter() -> gleam@erlang@process:subject(counter_message()).
-doc(~" Start a counter actor initialized to 0.

 The counter is linked to the calling process. Started in a test, it stops
 when the test ends.

 ## Returns

 A `Subject(CounterMessage)` you can pass to the other counter helpers (or
 send messages to directly).

 ## Example
 Use this inside an `it` block.

 ### Start a counter and increment it <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/start_counter.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn two_increments_count_two() -> Result(AssertionResult, String) {
   let counter = process.start_counter()
   process.increment(counter)
   process.increment(counter)

   process.get_count(counter)
   |> should
   |> be_equal(2)
   |> or_fail_with(\"expected counter to be 2\")
 }
 ```
").
start_counter() ->
    start_counter_with(0).

-spec get_count(gleam@erlang@process:subject(counter_message())) -> integer().
-doc(~" Get the current value from a counter.

 This is a synchronous call that blocks until the counter responds.

 ## Parameters

 - `counter`: The counter actor to query.

 ## Returns

 The current counter value.

 ## Example

 Use this inside an `it` block.

 ### Read the count <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/get_count.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn one_increment_counts_one() -> Result(AssertionResult, String) {
   let counter = process.start_counter()
   process.increment(counter)

   process.get_count(counter)
   |> should
   |> be_equal(1)
   |> or_fail_with(\"expected counter to be 1\")
 }
 ```
").
get_count(Counter) ->
    gleam@otp@actor:call(Counter, 1000, fun(_value) ->
        {get_count, _value}
    end).

-spec increment(gleam@erlang@process:subject(counter_message())) -> nil.
-doc(~" Increment a counter by 1.

 This is an asynchronous send—it returns immediately.

 ## Parameters

 - `counter`: The counter actor to increment.

 ## Returns

 `Nil`. (The message is sent asynchronously.)

 ## Example

 Use this inside an `it` block.

 ### Increment a counter twice <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/start_counter.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn two_increments_count_two() -> Result(AssertionResult, String) {
   let counter = process.start_counter()
   process.increment(counter)
   process.increment(counter)

   process.get_count(counter)
   |> should
   |> be_equal(2)
   |> or_fail_with(\"expected counter to be 2\")
 }
 ```
").
increment(Counter) ->
    gleam@erlang@process:send(Counter, increment).

-spec decrement(gleam@erlang@process:subject(counter_message())) -> nil.
-doc(~" Decrement a counter by 1.

 This is an asynchronous send—it returns immediately.

 ## Parameters

 - `counter`: The counter actor to decrement.

 ## Returns

 `Nil`. (The message is sent asynchronously.)

 ## Example

 Use this inside an `it` block.

 ### Decrement a counter <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/start_counter_with.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn decrement_from_ten_gives_nine() -> Result(AssertionResult, String) {
   let counter = process.start_counter_with(10)
   process.decrement(counter)

   process.get_count(counter)
   |> should
   |> be_equal(9)
   |> or_fail_with(\"expected counter to be 9 after decrement\")
 }
 ```
").
decrement(Counter) ->
    gleam@erlang@process:send(Counter, decrement).

-spec set_count(gleam@erlang@process:subject(counter_message()), integer()) -> nil.
-doc(~" Set a counter to a specific value.

 This is an asynchronous send—it returns immediately.

 ## Parameters

 - `counter`: The counter actor to set.
 - `value`: The new value to set.

 ## Returns

 `Nil`. (The message is sent asynchronously.)

 ## Example

 Use this inside an `it` block.

 ### Set the count <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/set_count.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn set_count_sets_forty_two() -> Result(AssertionResult, String) {
   let counter = process.start_counter()
   process.set_count(counter, 42)

   process.get_count(counter)
   |> should
   |> be_equal(42)
   |> or_fail_with(\"expected counter to be 42 after set_count\")
 }
 ```
").
set_count(Counter, Value) ->
    gleam@erlang@process:send(Counter, {set_count, Value}).

-spec unique_port() -> integer().
-doc(~" Generate a unique port number for test servers.

 Returns a random port between 10,000 and 60,000. This range avoids:
 - Well-known ports (0-1023)
 - Registered ports commonly used by services (1024-9999)
 - Ports near the upper limit that some systems reserve

 Using random ports prevents conflicts when running tests in parallel.

 ## Example

 Use this in test setup, before starting a server.

 ### Get a port in the safe range <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/unique_port.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_between, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn unique_port_is_in_the_safe_range() -> Result(AssertionResult, String) {
   process.unique_port()
   |> should
   |> be_between(10_000, 60_000)
   |> or_fail_with(\"expected unique_port to be within 10k..60k\")
 }
 ```
").
unique_port() ->
    Base = 10000,
    Range = 50000,
    Base + gleam@int:random(Range).

-spec start_actor(PGX, fun((PGX, PGY) -> gleam@otp@actor:next(PGX, PGY))) -> gleam@erlang@process:subject(PGY).
-doc(~" Start a generic actor with custom state and message handler.

 The actor is linked to the calling process. Started in a test, it stops
 when the test ends.

 ## Parameters

 - `initial_state` - The actor's starting state
 - `handler` - Function `fn(state, message) -> actor.Next(state, message)`

 ## Returns

 A `Subject(msg)` you can send messages to (or call with `call_actor`).

 ## Example

 ### Start a todo list actor <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/start_actor.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}
 import gleam/erlang/process as erlang_process
 import gleam/list
 import gleam/otp/actor

 pub type TodoMessage {
   Add(String)
   GetAll(erlang_process.Subject(List(String)))
 }

 fn handle_todo_message(
   items: List(String),
   message: TodoMessage,
 ) -> actor.Next(List(String), TodoMessage) {
   case message {
     Add(item) -> actor.continue(list.append(items, [item]))
     GetAll(reply_to) -> {
       erlang_process.send(reply_to, items)
       actor.continue(items)
     }
   }
 }

 pub fn todos_keep_insertion_order() -> Result(AssertionResult, String) {
   let todos = process.start_actor([], handle_todo_message)

   erlang_process.send(todos, Add(\"Write tests\"))
   erlang_process.send(todos, Add(\"Run tests\"))

   process.call_actor(todos, GetAll, 1000)
   |> should
   |> be_equal([\"Write tests\", \"Run tests\"])
   |> or_fail_with(\"expected items to be preserved in insertion order\")
 }
 ```
").
start_actor(Initial_state, Handler) ->
    case begin
        _pipe = gleam@otp@actor:new(Initial_state),
        _pipe@1 = gleam@otp@actor:on_message(_pipe, Handler),
        gleam@otp@actor:start(_pipe@1)
    end of
        {ok, Started} ->
            erlang:element(3, Started);

        _value ->
            erlang:error(#{
                gleam_error => let_assert,
                message => ~"Pattern match failed, no pattern matched the value.",
                file => ~"src/dream_test/process.gleam",
                module => ~"dream_test/process",
                function => ~"start_actor",
                line => 458,
                value => _value,
                start => 15436,
                'end' => 15541,
                pattern_start => 15447,
                pattern_end => 15458
            })
    end.

-spec call_actor(gleam@erlang@process:subject(PHC), fun((gleam@erlang@process:subject(PHE)) -> PHC), integer()) -> PHE.
-doc(~" Call an actor and wait for a response.

 This is a convenience wrapper around `actor.call` that makes the parameter
 order more ergonomic for piping.

 ## Parameters

 - `subject` - The actor to call
 - `make_message` - Function that creates the message given a reply subject
 - `timeout_ms` - How long to wait for a response

 ## Returns

 The reply value from the actor.

 ## Example

 ### Call the todo list actor <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/start_actor.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}
 import gleam/erlang/process as erlang_process
 import gleam/list
 import gleam/otp/actor

 pub type TodoMessage {
   Add(String)
   GetAll(erlang_process.Subject(List(String)))
 }

 fn handle_todo_message(
   items: List(String),
   message: TodoMessage,
 ) -> actor.Next(List(String), TodoMessage) {
   case message {
     Add(item) -> actor.continue(list.append(items, [item]))
     GetAll(reply_to) -> {
       erlang_process.send(reply_to, items)
       actor.continue(items)
     }
   }
 }

 pub fn todos_keep_insertion_order() -> Result(AssertionResult, String) {
   let todos = process.start_actor([], handle_todo_message)

   erlang_process.send(todos, Add(\"Write tests\"))
   erlang_process.send(todos, Add(\"Run tests\"))

   process.call_actor(todos, GetAll, 1000)
   |> should
   |> be_equal([\"Write tests\", \"Run tests\"])
   |> or_fail_with(\"expected items to be preserved in insertion order\")
 }
 ```
").
call_actor(Subject, Make_message, Timeout_ms) ->
    gleam@otp@actor:call(Subject, Timeout_ms, Make_message).

-spec default_poll_config() -> poll_config().
-doc(~" Default polling configuration.

 - 5 second timeout
 - Check every 50ms

 Good for operations that might take a few seconds.

 ## Returns

 `PollConfig(timeout_ms: 5000, interval_ms: 50)`.

 ## Example

 ### Read the default poll config <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/default_poll_config.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn default_waits_five_seconds() -> Result(AssertionResult, String) {
   process.default_poll_config()
   |> should
   |> be_equal(process.PollConfig(timeout_ms: 5000, interval_ms: 50))
   |> or_fail_with(\"expected default_poll_config to be 5000ms/50ms\")
 }
 ```
").
default_poll_config() ->
    {poll_config, 5000, 50}.

-spec quick_poll_config() -> poll_config().
-doc(~" Quick polling configuration.

 - 1 second timeout
 - Check every 10ms

 Good for fast local operations like servers starting.

 ## Returns

 `PollConfig(timeout_ms: 1000, interval_ms: 10)`.

 ## Example

 ### Read the quick poll config <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/quick_poll_config.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 pub fn quick_waits_one_second() -> Result(AssertionResult, String) {
   process.quick_poll_config()
   |> should
   |> be_equal(process.PollConfig(timeout_ms: 1000, interval_ms: 10))
   |> or_fail_with(\"expected quick_poll_config to be 1000ms/10ms\")
 }
 ```
").
quick_poll_config() ->
    {poll_config, 1000, 10}.

-spec sleep_before_next_check(integer(), integer()) -> nil.
-doc(~" Sleep for the interval, but not past the deadline.").
sleep_before_next_check(Deadline_ms, Interval_ms) ->
    gleam_erlang_ffi:sleep(gleam@int:max(0, gleam@int:min(Interval_ms, Deadline_ms - dream_test@timing:now_ms()))).

-spec poll_check_bool(integer(), integer(), fun(() -> boolean())) -> poll_result(boolean()).
poll_check_bool(Deadline_ms, Interval_ms, Check) ->
    case Check() of
        true ->
            {ready, true};

        false ->
            sleep_before_next_check(Deadline_ms, Interval_ms),
            poll_until_true(Deadline_ms, Interval_ms, Check)
    end.

-spec poll_until_true(integer(), integer(), fun(() -> boolean())) -> poll_result(boolean()).
-doc(~" Check until `check` gives `True` or the monotonic clock reaches
 `deadline_ms`. The time in `check` counts toward the timeout.").
poll_until_true(Deadline_ms, Interval_ms, Check) ->
    case dream_test@timing:now_ms() >= Deadline_ms of
        true ->
            timed_out;

        false ->
            poll_check_bool(Deadline_ms, Interval_ms, Check)
    end.

-spec await_ready(poll_config(), fun(() -> boolean())) -> poll_result(boolean()).
-doc(~" Wait until a condition returns True.

 Polls the check function at regular intervals until it returns `True`
 or the timeout is reached.

 ## Use Cases

 - Waiting for a server to start accepting connections
 - Waiting for a file to appear
 - Waiting for a service to become healthy

 ## Parameters

 - `config`: Poll timeout + interval.
 - `check`: A zero-arg function returning `Bool`.

 ## Returns

 `Ready(True)` when the check returns `True`, otherwise `TimedOut`.

 ## Example

 ### Wait until a check is true <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/await_ready.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 fn always_true() -> Bool {
   True
 }

 pub fn ready_when_check_is_true() -> Result(AssertionResult, String) {
   process.await_ready(process.quick_poll_config(), always_true)
   |> should
   |> be_equal(process.Ready(True))
   |> or_fail_with(\"expected await_ready to return Ready(True)\")
 }
 ```
").
await_ready(Config, Check) ->
    poll_until_true(dream_test@timing:now_ms() + erlang:element(2, Config), erlang:element(3, Config), Check).

-spec poll_check_result(integer(), integer(), fun(() -> {ok, PHT} | {error, any()})) -> poll_result(PHT).
poll_check_result(Deadline_ms, Interval_ms, Check) ->
    case Check() of
        {ok, Value} ->
            {ready, Value};

        {error, _} ->
            sleep_before_next_check(Deadline_ms, Interval_ms),
            poll_until_ok(Deadline_ms, Interval_ms, Check)
    end.

-spec poll_until_ok(integer(), integer(), fun(() -> {ok, PHO} | {error, any()})) -> poll_result(PHO).
-doc(~" Check until `check` gives `Ok` or the monotonic clock reaches
 `deadline_ms`. The time in `check` counts toward the timeout.").
poll_until_ok(Deadline_ms, Interval_ms, Check) ->
    case dream_test@timing:now_ms() >= Deadline_ms of
        true ->
            timed_out;

        false ->
            poll_check_result(Deadline_ms, Interval_ms, Check)
    end.

-spec await_some(poll_config(), fun(() -> {ok, PHH} | {error, any()})) -> poll_result(PHH).
-doc(~" Wait until a function returns Ok.

 Polls the check function at regular intervals until it returns `Ok(value)`
 or the timeout is reached. The value is returned in `Ready(value)`.

 ## Use Cases

 - Waiting for a record to appear in a database
 - Waiting for an async job to complete
 - Waiting for a resource to become available

 ## Parameters

 - `config`: Poll timeout + interval.
 - `check`: A zero-arg function returning `Result(value, error)`.

 ## Returns

 `Ready(value)` when the check returns `Ok(value)`, otherwise `TimedOut`.

 ## Example

 ### Wait until a check gives Ok <a href=\"https://github.com/TrustBound/dream_test/blob/3.0.0/examples/snippets/test/snippets/doc/process/await_some.gleam\"><img align=\"right\" alt=\"Tested snippet\" src=\"https://img.shields.io/badge/%F0%9F%A7%AA_tested-snippet-lightgreen.svg?style=flat-square\"></a>

 ```gleam
 import dream_test/matchers.{be_equal, or_fail_with, should}
 import dream_test/process
 import dream_test/types.{type AssertionResult}

 fn always_forty_two() -> Result(Int, Nil) {
   Ok(42)
 }

 pub fn ready_with_the_ok_value() -> Result(AssertionResult, String) {
   process.await_some(process.default_poll_config(), always_forty_two)
   |> should
   |> be_equal(process.Ready(42))
   |> or_fail_with(\"expected await_some to return Ready(42)\")
 }
 ```
").
await_some(Config, Check) ->
    poll_until_ok(dream_test@timing:now_ms() + erlang:element(2, Config), erlang:element(3, Config), Check).

