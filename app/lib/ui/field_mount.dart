/// Hosts the field document behind the Flutter view.
///
/// True when this platform drew it. False means the caller should use a
/// web view instead. VM, tests, and mobile take that path.
bool mountFieldDocument(String html) {
  assert(html.isNotEmpty, 'field document is empty');
  return false;
}

void releaseFieldDocument() {}
