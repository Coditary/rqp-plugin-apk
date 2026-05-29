return {
  name = "apk info installed package",
  request = {
    action = "info",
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
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk info -a -- 'curl'",
      exitCode = 0,
      stdout = "curl-8.10.1-r0 description:\ncommand line tool for transferring data\n\ncurl-8.10.1-r0 webpage:\nhttps://curl.se\n\ncurl-8.10.1-r0 installed size:\n524288\n\ncurl-8.10.1-r0 license:\nMIT\n\ncurl-8.10.1-r0 depends on:\nso:libc.musl-x86_64.so.1\nso:libssl.so.3\n\ncurl-8.10.1-r0 required by:\ncurl-doc\n",
      stderr = "",
      success = true,
    },
    {
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk policy -- 'curl'",
      exitCode = 0,
      stdout = "curl policy:\n  8.10.1-r0:\n    lib/apk/db/installed\n    https://dl-cdn.alpinelinux.org/alpine/v3.20/main\n  8.10.2-r0:\n    https://dl-cdn.alpinelinux.org/alpine/edge/main\n",
      stderr = "",
      success = true,
    },
    {
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk info -e -- 'curl' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "curl\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk info -a -- 'curl'",
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk policy -- 'curl'",
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C apk info -e -- 'curl' >/dev/null 2>&1",
    },
    resultCount = 1,
    resultName = "curl",
    resultVersion = "8.10.1-r0",
    events = { "informed" },
  }
}
