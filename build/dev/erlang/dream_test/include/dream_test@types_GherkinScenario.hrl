-record(gherkin_scenario, {
    scenario_id :: binary(),
    feature :: gleam@option:option(binary()),
    rule :: gleam@option:option(binary())
}).
