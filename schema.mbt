///|
pub impl ToJson for Issue with fn to_json(self) -> Json {
  {
    "status": @json.to_json(self.status),
    "severity": @json.to_json(self.severity),
    "rule": @json.to_json(self.rule),
    "key": @json.to_json(self.key),
    "locale": @json.to_json(self.locale),
    "path": @json.to_json(self.path),
    "argIndex": match self.arg_index {
      Some(v) => @json.to_json(v)
      None => @json.null
    },
    "message": @json.to_json(self.message),
    "expected": match self.expected {
      Some(v) => @json.to_json(v)
      None => @json.null
    },
    "actual": match self.actual {
      Some(v) => @json.to_json(v)
      None => @json.null
    },
    "reason": match self.reason {
      Some(v) => @json.to_json(v)
      None => @json.null
    },
  }
}

///|
pub impl ToJson for Counts with fn to_json(self) -> Json {
  {
    "currentErrors": @json.to_json(self.current_errors),
    "blockingErrors": @json.to_json(self.blocking_errors),
    "current": @json.to_json(self.current),
    "introduced": @json.to_json(self.introduced),
    "existing": @json.to_json(self.existing),
    "resolved": @json.to_json(self.resolved),
    "retired": @json.to_json(self.retired),
  }
}

///|
pub impl ToJson for Summary with fn to_json(self) -> Json {
  {
    "currentErrors": @json.to_json(self.current_errors),
    "blockingErrors": @json.to_json(self.blocking_errors),
    "statuses": @json.to_json(self.statuses),
    "byLocale": @json.to_json(self.by_locale),
  }
}

///|
pub impl ToJson for Report with fn to_json(self) -> Json {
  {
    "schemaVersion": @json.to_json(self.schema_version),
    "mode": @json.to_json(self.mode),
    "sourceLanguage": @json.to_json(self.source_language),
    "locales": @json.to_json(self.locales),
    "partial": @json.to_json(self.partial),
    "summary": @json.to_json(self.summary),
    "issues": @json.to_json(self.issues),
    "skips": @json.to_json(self.skips),
  }
}
