{application, dream_standards, [
    {vsn, "0.1.0"},
    {applications, [dream_errors,
                    dream_test,
                    glance,
                    gleam_stdlib,
                    simplifile]},
    {description, "The linter for the Dream ecosystem. Dream's coding standards, checked by machine."},
    {modules, [dream_standards,
               dream_standards@severity]},
    {registered, []}
]}.
