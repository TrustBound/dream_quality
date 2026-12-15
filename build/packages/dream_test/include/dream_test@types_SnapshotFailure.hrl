-record(snapshot_failure, {
    actual :: binary(),
    expected :: binary(),
    snapshot_path :: binary(),
    is_missing :: boolean()
}).
