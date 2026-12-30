///|
pub struct PluralCategory {
  name : String
  examples : Array[String]
}

///|
pub struct PluralGroup {
  key : String
  locale : String
  path : Array[(String, String)]
  present : Array[String]
  categories : Array[PluralCategory]?
  missing_other : Bool
  missing : Array[String]
  extra : Array[String]
}

///|
fn inspect_plurals(
  catalog : Catalog,
  tags : Array[String],
) -> Array[PluralGroup] {
  let groups : Array[PluralGroup] = []
  for key, entry in catalog.entries {
    if entry.excluded is Some(_) {
      continue
    }
    for locale in tags {
      guard entry.records.get(locale) is Some(tree) else { continue }
      let categories = cardinal_categories(locale)
      for node in tree.plurals {
        let (path, present) = node
        let expected = categories
          .map(items => items.map(category => category.name))
          .unwrap_or([])
        groups.push({
          key,
          locale,
          path,
          present,
          categories,
          missing_other: categories is Some(_) && !present.contains("other"),
          missing: expected.filter(name => {
            name != "other" && !present.contains(name)
          }),
          extra: if categories is Some(_) {
            present.filter(name => !expected.contains(name))
          } else {
            []
          },
        })
      }
    }
  }
  groups.sort_by((a, b) => {
    compare_location(a.locale, b.locale, a.key, b.key, a.path, b.path)
  })
  groups
}

///|
pub impl ToJson for PluralCategory with fn to_json(self) -> Json {
  { "name": @json.to_json(self.name), "examples": @json.to_json(self.examples) }
}

///|
pub impl ToJson for PluralGroup with fn to_json(self) -> Json {
  {
    "key": @json.to_json(self.key),
    "locale": @json.to_json(self.locale),
    "path": @json.to_json(self.path),
    "present": @json.to_json(self.present),
    "categories": optional_json(self.categories),
    "missingOther": @json.to_json(self.missing_other),
    "missing": @json.to_json(self.missing),
    "extra": @json.to_json(self.extra),
  }
}
