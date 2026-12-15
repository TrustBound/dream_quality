-record(config, {
    paths :: list(binary()),
    exclude :: list(binary()),
    inherit_from :: list(binary()),
    departments :: gleam@dict:dict(binary(), dream_standards@internal@config:rule_setting()),
    rules :: gleam@dict:dict(binary(), dream_standards@internal@config:rule_setting())
}).
