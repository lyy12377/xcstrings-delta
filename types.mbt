///|
/// Exact target language tags.
pub(all) struct Options {
  locales : Array[String]
}

///|
/// Invalid options or malformed input with a side and field location.
#derive(Debug)
pub(all) suberror InputError {
  Invalid(String)
}

///|
/// Diagnostic on one key, locale and ordered branch. Indices start at one.
pub struct Issue {
  status : String
  severity : String
  rule : String
  key : String
  locale : String
  path : Array[(String, String)]
  arg_index : Int32?
  message : String
  expected : String?
  actual : String?
  reason : String?
}

///|
/// A location where a check could not run.
#derive(ToJson)
pub struct Skip {
  side : String
  key : String
  locale : String
  path : Array[(String, String)]
  reason : String
}

///|
/// Status totals include warnings. Error totals exclude resolved and retired issues.
pub struct Counts {
  current_errors : Int32
  blocking_errors : Int32
  current : Int32
  introduced : Int32
  existing : Int32
  resolved : Int32
  retired : Int32
}

///|
/// Whole report and per-locale counters.
pub struct Summary {
  current_errors : Int32
  blocking_errors : Int32
  statuses : Counts
  by_locale : Map[String, Counts]
}

///|
/// A deterministic snapshot for check or diff.
pub struct Report {
  schema_version : Int32
  mode : String
  source_language : String
  locales : Array[String]
  partial : Bool
  summary : Summary
  issues : Array[Issue]
  skips : Array[Skip]
}

///|
/// True when CI should reject this change.
pub fn Report::blocks(self : Report) -> Bool {
  self.summary.blocking_errors > 0
}
