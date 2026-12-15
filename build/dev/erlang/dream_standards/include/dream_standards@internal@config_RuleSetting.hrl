-record(rule_setting, {
    severity :: gleam@option:option(dream_standards@severity:severity()),
    exclude :: list(binary())
}).
