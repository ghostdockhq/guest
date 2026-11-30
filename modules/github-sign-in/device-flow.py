"""GitHub's device flow, as gh runs it, with gh's own OAuth app.

usage: python3 device-flow.py HOST [SCOPES...]  (extra scopes, comma- or space-separated)

Prints one line for the requirements loop, on stderr (the run's terminal):

    Open https://HOST/login/device and enter the code XXXX-XXXX

and no https address before it, so the loop's link is always this address and code, whatever gh
prints in some release (gh 2.106.0 put a tip with another https address first, and the loop took
that). Then it waits for the person to enter the code and prints the token on stdout, for
`gh auth login --with-token` to read from a pipe: it never reaches the terminal, the log or the
disk. Exits 1 with a reason on stderr when GitHub refuses, the code expires or the person declines.

https://docs.github.com/en/apps/oauth-apps/building-oauth-apps/authorizing-oauth-apps#device-flow
"""

import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

# gh's own OAuth app (cli/cli internal/authflow): the token is the one `gh auth login --web` gets.
CLIENT_ID = "178c6fc778ccc68e1d6a"
# What gh asks for by default; `gh auth login --with-token` needs repo and read:org.
DEFAULT_SCOPES = ["repo", "read:org", "gist"]
GRANT_TYPE = "urn:ietf:params:oauth:grant-type:device_code"
# How long the host may stay unreachable while the person signs in.
UNREACHABLE_FOR = 60
# Each request's timeout, and bounds on what GitHub's answer may stretch: the whole run ends within
# MAX_EXPIRES (plus one request), whatever the host answers.
REQUEST_TIMEOUT = 30
MAX_EXPIRES = 1800
MAX_INTERVAL = 60
MAX_BODY = 64 << 10
# A host name as with.host takes it (the platform checks it too): no scheme, path, port or user.
HOST = re.compile(r"^(?=.{1,253}$)[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$")
# What may be printed on the line the loop scrapes: one line, nothing that adds another address.
PRINTABLE = re.compile(r"^[!-~]{1,200}$")
# A token goes to gh on one line: GitHub's are letters, digits and _ (gho_…).
TOKEN = re.compile(r"^[A-Za-z0-9_.-]{1,512}$")

shown = False


def fail(message):
    # Until the link is shown, an address in a reason would be taken for the sign-in link.
    message = " ".join(str(message).split())[:300]
    if not shown:
        message = message.replace("https://", "")
    print(message, file=sys.stderr, flush=True)
    sys.exit(1)


class Unreachable(Exception):
    """The host did not answer (network, TLS or a timeout): worth trying again while polling."""


class NoRedirect(urllib.request.HTTPRedirectHandler):
    """The device flow's endpoints answer directly: a redirect could carry the flow elsewhere."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


urllib.request.install_opener(urllib.request.build_opener(NoRedirect))


def post(host, path, fields):
    """POSTs a form to https://HOST/PATH and reads GitHub's JSON answer, an error answer too."""
    request = urllib.request.Request(
        f"https://{host}{path}",
        data=urllib.parse.urlencode(fields).encode(),
        headers={
            "Accept": "application/json",
            "Content-Type": "application/x-www-form-urlencoded",
            "User-Agent": "ghostdock-github-sign-in",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(request, timeout=REQUEST_TIMEOUT) as response:
            body = response.read(MAX_BODY + 1)
    except urllib.error.HTTPError as error:
        try:
            answer = json.loads(error.read(MAX_BODY + 1))
        except ValueError:
            answer = None
        if isinstance(answer, dict) and answer.get("error"):
            return answer
        fail(f"{host} answered HTTP {error.code} to {path}")
    except (urllib.error.URLError, OSError) as error:
        raise Unreachable(f"{host} could not be reached: {getattr(error, 'reason', error)}") from None
    if len(body) > MAX_BODY:
        fail(f"{host} answered {path} with more than {MAX_BODY} bytes")
    try:
        answer = json.loads(body)
    except ValueError:
        answer = None
    if not isinstance(answer, dict):
        fail(f"{host} did not answer {path} with a JSON object: is it a GitHub?")
    return answer


def scopes_of(extra):
    """gh's scopes, then the extra ones (comma- or space-separated), each once."""
    scopes = list(DEFAULT_SCOPES)
    for arg in extra:
        for scope in arg.replace(",", " ").split():
            if scope not in scopes:
                scopes.append(scope)
    return scopes


def host_of(url):
    parsed = urllib.parse.urlparse(url)
    return (parsed.hostname or "").lower() if parsed.scheme == "https" else ""


def seconds(value, default, most):
    """A number of seconds GitHub sent, at least 1 and at most `most`."""
    try:
        return min(max(int(value), 1), most)
    except (TypeError, ValueError, OverflowError):
        return default


def refused(answer):
    return f"GitHub refused the sign-in: {answer.get('error_description') or answer.get('error')}"


def main(argv):
    global shown
    if len(argv) < 2 or not argv[1]:
        fail("usage: device-flow.py HOST [SCOPES...]")
    host = argv[1].lower()
    if not HOST.match(host):
        fail(f"{host!r} is not a host name: with.host is one, such as github.com")
    try:
        device = post(
            host,
            "/login/device/code",
            {"client_id": CLIENT_ID, "scope": " ".join(scopes_of(argv[2:]))},
        )
    except Unreachable as error:
        fail(str(error))
    if device.get("error"):
        fail(refused(device))
    code = device.get("user_code")
    link = device.get("verification_uri")
    device_code = device.get("device_code")
    if not all(isinstance(v, str) and v for v in (code, link, device_code)):
        fail(f"{host} answered no code to show")
    # One line with one address: nothing GitHub sends adds another line or address to it.
    if not PRINTABLE.match(code) or "://" in code or not PRINTABLE.match(link):
        fail(f"{host} answered a code or sign-in page that cannot be shown")
    # The link input sends people to this host only (module.yaml, hostWith: host).
    if host_of(link) != host:
        fail(f"GitHub's sign-in page is on {host_of(link) or 'no https host'}, not on {host}")
    print(f"Open {link} and enter the code {code}", file=sys.stderr, flush=True)
    shown = True

    interval = seconds(device.get("interval"), 5, MAX_INTERVAL)
    deadline = time.monotonic() + seconds(device.get("expires_in"), 900, MAX_EXPIRES)
    unreachable = 0
    while time.monotonic() < deadline:
        time.sleep(interval)
        try:
            answer = post(
                host,
                "/login/oauth/access_token",
                {"client_id": CLIENT_ID, "device_code": device_code, "grant_type": GRANT_TYPE},
            )
        except Unreachable as error:
            # A network blip while the person signs in does not lose the code.
            unreachable += 1
            if unreachable * interval >= UNREACHABLE_FOR:
                fail(str(error))
            continue
        unreachable = 0
        token = answer.get("access_token")
        if isinstance(token, str) and token:
            # Only on stdout, which sign-in.sh pipes to gh: never on the terminal or in a reason.
            if not TOKEN.match(token):
                fail(f"{host} answered a token gh cannot take")
            print(token, flush=True)
            return
        error = answer.get("error")
        if error == "authorization_pending":
            continue
        if error == "slow_down":
            slower = seconds(answer.get("interval"), interval + 5, MAX_INTERVAL)
            interval = min(max(slower, interval + 1), MAX_INTERVAL)
            continue
        if error == "expired_token":
            break
        if error == "access_denied":
            fail("The sign-in was declined on GitHub")
        fail(refused(answer) if error else f"{host} answered no token")
    fail("The code expired before it was entered: sign in again")


if __name__ == "__main__":
    main(sys.argv)
