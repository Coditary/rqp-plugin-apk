return {
  name = "apk search packages",
  request = {
    action = "search",
    system = "apk",
    prompt = "curl",
  },
  fakeExec = {
    {
      match = "command -v 'apk' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk search -v --description -- 'curl'",
      exitCode = 0,
      stdout = "curl-8.10.1-r0 - command line tool for transferring data with URL syntax\ncurl-doc-8.10.1-r0\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk search -v --description -- 'curl'",
    },
    resultCount = 2,
    resultName = "curl",
    resultVersion = "8.10.1-r0",
    events = { "searched" },
  }
}
