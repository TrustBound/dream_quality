-record(files_below_minimum_percent, {
    minimum_percent :: float(),
    files :: list(dream_test@coverage:file_below_minimum())
}).
