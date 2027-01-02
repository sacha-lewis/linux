"""DigiAI's helper. Runs on the laptop, outside the box, while a chat is open.

It gives Hermes two tools: run a command from whitelist.conf, and fetch a page
from a site in whitelist.conf. Nothing else. Every request is logged.

    helper.py check <whitelist>                            show what is switched on
    helper.py serve <whitelist> <socket folder> <chat folder>

The box opens a socket in the socket folder and the helper connects to it, not
the other way round: SELinux stops a container from connecting to a program on
the laptop. Why it works this way: docs/features/digi-ai.md
"""
import datetime
import html.parser
import http.client
import ipaddress
import json
import os
import re
import resource
import shlex
import signal
import socket
import ssl
import stat
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse

HOME = os.path.realpath(os.path.expanduser("~"))
SECTIONS = ("read", "commands", "help", "sites")
COMMAND_SECONDS = 20
OUTPUT_FILE_LIMIT = 50_000_000    # bytes a command may print before it is stopped
OUTPUT_LIMIT = 16_000       # characters Hermes gets back from one command
PAGE_LIMIT = 3_000_000      # bytes downloaded for one page
ADDRESS_LIMIT = 200         # characters in a web address
SHELL_CHARACTERS = set("|&;<>$`\\\n*~")


class Refused(Exception):
    """Something the whitelist or the rules don't allow."""


def log(text):
    now = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    print(f"{now} {text}", flush=True)


# --- The whitelist ---------------------------------------------------------

def load(path):
    allowed = {name: [] for name in SECTIONS}
    section = None
    with open(path, encoding="utf-8") as file:
        for number, line in enumerate(file, 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("["):
                section = line.strip("[]")
                if section not in SECTIONS:
                    raise Refused(f"line {number}: unknown section {line}")
                continue
            if section is None:
                raise Refused(f"line {number}: not under a section")
            try:
                allowed[section].append(CHECKS[section](line))
            except Refused as problem:
                raise Refused(f"line {number}: {line}: {problem}") from None
    return allowed


def inside(path, folder):
    return path == folder or path.startswith(folder.rstrip("/") + "/")


def check_read(line):
    shown = os.path.normpath(os.path.expanduser(line))
    path = os.path.realpath(shown)      # what it really is, if it is a link
    if not line.startswith(("/", "~/")) or not os.path.exists(path):
        raise Refused("no such file or folder")
    if ":" in shown:
        raise Refused("the name can't contain a colon")
    never = [f"{HOME}/{name}" for name in (".ssh", ".gnupg", ".config/digi-ai", ".local/share/keyrings",
                                           ".local/share/kwalletd")] + ["/proc", "/sys", "/dev", "/run", "/root"]
    whole = [f"{HOME}/{name}" for name in (".config", ".var", ".var/app", ".local", ".local/share")]
    if inside(HOME, path) or path in whole or any(inside(path, n) or inside(n, path) for n in never):
        raise Refused("this would show too much (passwords, keys or logins)")
    return shown


def check_command(line):
    if SHELL_CHARACTERS & set(line):
        raise Refused("commands run without a shell, so | > ; $ * ~ and similar don't work here")
    try:
        if shlex.split(line):
            return line
    except ValueError:
        pass
    raise Refused("unclear quotes")


def check_help(line):
    if not re.fullmatch(r"[A-Za-z0-9][\w.+-]*( [a-z0-9][a-z0-9-]*)?", line):
        raise Refused("write only a program name, or a program and one subcommand")
    return line


def check_site(line):
    if not re.fullmatch(r"([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}", line):
        raise Refused("write only the site's full name in small letters, without https:// or *")
    return line


CHECKS = {"read": check_read, "commands": check_command, "help": check_help, "sites": check_site}


# --- Tool 1: run a listed command ------------------------------------------

def execute(words):
    """Runs without a shell. Returns (exit code or None if stopped, text)."""
    keep = ("PATH", "HOME", "USER", "LANG", "XDG_RUNTIME_DIR", "XDG_DATA_DIRS", "DBUS_SESSION_BUS_ADDRESS")
    environment = {name: os.environ[name] for name in keep if name in os.environ}
    environment |= {"TERM": "dumb", "PAGER": "cat", "MANPAGER": "cat", "SYSTEMD_PAGER": "cat",
                    "NO_COLOR": "1", "COLUMNS": "160", "MANWIDTH": "100"}
    with tempfile.TemporaryFile() as output:
        try:
            process = subprocess.Popen(words, stdin=subprocess.DEVNULL, stdout=output, stderr=subprocess.STDOUT,
                                       env=environment, cwd="/", start_new_session=True)
        except OSError as problem:
            return 127, f"could not start: {problem.strerror}"
        try:
            resource.prlimit(process.pid, resource.RLIMIT_FSIZE, (OUTPUT_FILE_LIMIT, OUTPUT_FILE_LIMIT))
        except ProcessLookupError:
            pass    # already finished
        try:
            code = process.wait(COMMAND_SECONDS)
        except subprocess.TimeoutExpired:
            code = None
        finally:
            try:
                os.killpg(process.pid, signal.SIGKILL)  # also anything it left behind
            except ProcessLookupError:
                pass
            process.wait()
        size = output.seek(0, os.SEEK_END)
        output.seek(0)
        if size <= 4_000_000:
            return code, output.read().decode("utf-8", "replace")
        first = output.read(2_000_000)
        output.seek(-2_000_000, os.SEEK_END)
        return code, (first + b"\n" + output.read()).decode("utf-8", "replace")


def shorten(text):
    if len(text) <= OUTPUT_LIMIT:
        return text
    half = OUTPUT_LIMIT // 2
    left_out = text[half:-half].count("\n")
    return f"{text[:half]}\n\n[... about {left_out} lines left out here: the output is too long ...]\n\n{text[-half:]}"


def help_text(name):
    code, manual = execute(["man", name.replace(" ", "-")])
    manual = re.sub(r".\x08", "", manual)
    if code == 0 and len(manual) <= OUTPUT_LIMIT:
        return manual
    short_code, short = execute([*name.split(), "--help"])
    if short_code == 0 and short.strip():
        return shorten(short)
    if code == 0:
        return shorten(manual)
    raise Refused(f"no man page or --help text found for {name}")


def run_command(allowed, arguments):
    command = arguments.get("command")
    if command in allowed["commands"]:
        code, text = execute(shlex.split(command))
        ending = f"[stopped after {COMMAND_SECONDS} seconds]" if code is None else f"[exit code {code}]"
        return f"$ {command}\n{shorten(text.rstrip())}\n{ending}"
    if isinstance(command, str) and command.startswith("help ") and command[5:] in allowed["help"]:
        return help_text(command[5:])
    raise Refused("not on the list. Use a listed command exactly as written, or ask the user to run it")


# --- Tool 2: fetch a page from a listed site --------------------------------

class PinnedConnection(http.client.HTTPSConnection):
    """Connects to an address that was already checked, not to a second lookup."""

    def __init__(self, host, address):
        super().__init__(host, timeout=15, context=ssl.create_default_context())
        self.address = address

    def connect(self):
        plain = socket.create_connection((self.address, 443), self.timeout)
        self.sock = self._context.wrap_socket(plain, server_hostname=self.host)


def public_address(host):
    try:
        found = {item[4][0] for item in socket.getaddrinfo(host, 443, type=socket.SOCK_STREAM)}
    except OSError:
        raise Refused(f"can't find {host}; is the laptop online?") from None
    for text in found:
        address = ipaddress.ip_address(text.split("%")[0])
        address = getattr(address, "ipv4_mapped", None) or address
        if not address.is_global or address.is_multicast:
            raise Refused(f"{host} leads to a private network address")
    return sorted(found, key=lambda text: ":" in text)[0]


def check_address(address, sites):
    if not isinstance(address, str) or not re.fullmatch(r"[!-~]+", address):
        raise Refused("not a web address")
    if len(address) > ADDRESS_LIMIT:
        raise Refused("the address is too long")
    address = address.split("#")[0]
    if "?" in address or "\\" in address:
        raise Refused("addresses with a ? are not allowed")
    try:
        parts = urllib.parse.urlsplit(address)
        port = parts.port
    except ValueError:
        raise Refused("not a web address") from None
    if parts.scheme != "https":
        raise Refused("only https addresses are allowed")
    if "@" in parts.netloc or port not in (None, 443):
        raise Refused("logins and ports are not allowed in an address")
    if parts.hostname not in sites:
        raise Refused(f"{parts.hostname} is not on the list of sites")
    return parts.hostname, parts.path or "/"


def download(address, sites):
    """Returns (final address, kind, text). Follows redirects on the same site only."""
    for _ in range(5):
        host, path = check_address(address, sites)
        connection = PinnedConnection(host, public_address(host))
        try:
            connection.request("GET", path, headers={"User-Agent": "digi-ai", "Accept": "text/html, text/plain",
                                                     "Accept-Encoding": "identity"})
            answer = connection.getresponse()
            if answer.status in (301, 302, 303, 307, 308):
                target = urllib.parse.urljoin(f"https://{host}{path}", answer.getheader("Location") or "")
                if urllib.parse.urlsplit(target).hostname != host:
                    raise Refused("the page redirects to another site")
                address = target
                continue
            if answer.status != 200:
                raise Refused(f"the site answered with error {answer.status}")
            kind = answer.headers.get_content_type()
            if not kind.startswith("text/"):
                raise Refused(f"not a text page ({kind})")
            body = answer.read(PAGE_LIMIT + 1)
            if len(body) > PAGE_LIMIT:
                raise Refused("the page is too big")
            try:
                text = body.decode(answer.headers.get_content_charset() or "utf-8", "replace")
            except LookupError:
                text = body.decode("utf-8", "replace")
            return f"https://{host}{path}", kind, text
        except (OSError, http.client.HTTPException) as problem:
            raise Refused(f"could not load the page ({type(problem).__name__})") from None
        finally:
            connection.close()
    raise Refused("too many redirects")


class PageText(html.parser.HTMLParser):
    """Turns a web page into plain text with simple markdown headings and lists."""
    SKIP = {"script", "style", "nav", "header", "footer", "aside", "svg", "noscript", "template", "form", "button"}
    BLOCK = {"p", "div", "section", "article", "main", "table", "tr", "ul", "ol", "dl", "dt", "dd", "blockquote", "br"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts, self.title = [], ""
        self.skipping, self.code, self.in_title = [], 0, False

    def handle_starttag(self, tag, attributes):
        if tag in self.SKIP:
            self.skipping.append(tag)
        elif tag == "title":
            self.in_title = not self.title and not self.skipping
        elif tag == "pre":
            self.code += 1
            self.parts.append("\n\n```\n")
        elif re.fullmatch("h[1-6]", tag):
            self.parts.append("\n\n" + "#" * int(tag[1]) + " ")
        elif tag == "li":
            self.parts.append("\n- ")
        elif tag in ("td", "th"):
            self.parts.append(" | ")
        elif tag in self.BLOCK:
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if tag in self.skipping:
            while self.skipping.pop() != tag:
                pass
        elif tag == "title":
            self.in_title = False
        elif tag == "pre" and self.code:
            self.code -= 1
            self.parts.append("\n```\n\n")
        elif tag in self.BLOCK or re.fullmatch("h[1-6]", tag):
            self.parts.append("\n")

    def handle_data(self, data):
        if self.in_title:
            self.title += data
        elif not self.skipping:
            self.parts.append(data if self.code else re.sub(r"\s+", " ", data))

    def text(self):
        text = re.sub(r"[ \t]+\n", "\n", "".join(self.parts))
        text = re.sub("[\u00b6\U0001f517\uf0c1]", "", text)     # "link to this heading" marks
        text = re.sub(r"\n-[ \t]*(?=\n)", "", text)          # empty list items
        if heading := re.search(r"^# \S", text, re.M):     # skip menus above the page's own title
            text = text[heading.start():]
        return re.sub(r"\n{3,}", "\n\n", text).strip()


def save_page(folder, address, text):
    """Writes into pages/ in the chat folder. Never follows a link."""
    parts = urllib.parse.urlsplit(address)
    name = re.sub(r"[^a-z0-9]+", "-", (parts.hostname + parts.path).lower()).strip("-")[:120] + ".md"
    base = os.open(folder, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        try:
            os.mkdir("pages", 0o755, dir_fd=base)
        except FileExistsError:
            pass
        try:
            pages = os.open("pages", os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=base)
        except OSError:
            raise Refused("pages/ is a link or not a folder; nothing was saved") from None
    finally:
        os.close(base)
    try:
        temporary = f".{name}.{os.getpid()}-{threading.get_ident()}"
        new = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o644, dir_fd=pages)
        with os.fdopen(new, "w", encoding="utf-8") as file:
            file.write(text)
        os.rename(temporary, name, src_dir_fd=pages, dst_dir_fd=pages)
    finally:
        os.close(pages)
    return f"pages/{name}"


def fetch_page(allowed, arguments, folder):
    address, kind, body = download(arguments.get("address"), allowed["sites"])
    title = address
    if kind == "text/html":
        page = PageText()
        page.feed(body)
        page.close()
        body, title = page.text(), " ".join(page.title.split()) or address
    if not body.strip():
        raise Refused("the page has no readable text (it may need JavaScript)")
    today = datetime.date.today().isoformat()
    saved = save_page(folder, address, f"Source: {address}\nFetched: {today}\nTitle: {title}\n\n---\n\n{body}\n")
    start = body[:2500]
    more = "" if len(body) <= 2500 else "\n\n[This is only the start. Search or read the saved file for the rest.]"
    return f"Saved as /workspace/{saved} ({len(body)} characters). Title: {title}\n\n{start}{more}"


# --- Talking to Hermes (MCP: one JSON message per line) ---------------------

def tools(allowed):
    found = []
    commands = allowed["commands"] + [f"help {name}" for name in allowed["help"]]
    if commands:
        found.append({
            "name": "run_command",
            "description": "Run one command on the user's laptop and get its current output. Only the listed commands "
                           "exist, exactly as written: you can't add options. 'help NAME' shows that program's manual.",
            "inputSchema": {"type": "object", "required": ["command"], "additionalProperties": False,
                            "properties": {"command": {"type": "string", "enum": commands}}}})
    if allowed["sites"]:
        found.append({
            "name": "fetch_page",
            "description": "Fetch one web page and save it as text in pages/. Only these sites: "
                           + ", ".join(allowed["sites"]) + ". The address must start with https:// and have no ?",
            "inputSchema": {"type": "object", "required": ["address"], "additionalProperties": False,
                            "properties": {"address": {"type": "string"}}}})
    return found


def call(allowed, folder, name, arguments):
    shown = json.dumps(arguments, ensure_ascii=True)[:500]
    try:
        if not isinstance(arguments, dict):
            raise Refused("no arguments given")
        if name == "run_command":
            text = run_command(allowed, arguments)
        elif name == "fetch_page":
            text = fetch_page(allowed, arguments, folder)
        else:
            raise Refused("no such tool")
        log(f"OK      {name} {shown}")
        return {"content": [{"type": "text", "text": text}], "isError": False}
    except Refused as problem:
        log(f"REFUSED {json.dumps(name)[:60]} {shown}: {problem}")
        return {"content": [{"type": "text", "text": f"Refused: {problem}"}], "isError": True}
    except Exception as problem:  # a bug must not end the chat's helper
        log(f"ERROR   {name} {shown}: {problem!r}")
        return {"content": [{"type": "text", "text": "The helper failed; see its log."}], "isError": True}


def answer(allowed, folder, message):
    method, details = message.get("method"), message.get("params") or {}
    if method == "initialize":
        return {"protocolVersion": details.get("protocolVersion", "2025-06-18"), "capabilities": {"tools": {}},
                "serverInfo": {"name": "digi-ai-helper", "version": "1"}}
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": tools(allowed)}
    if method == "tools/call":
        return call(allowed, folder, details.get("name"), details.get("arguments"))
    return None


def talk(connection, allowed, folder):
    with connection, connection.makefile("rw", encoding="utf-8", newline="\n") as stream:
        while line := stream.readline(1_000_000):
            try:
                message = json.loads(line)
            except ValueError:
                return
            if not isinstance(message, dict) or "id" not in message:
                continue
            reply = {"jsonrpc": "2.0", "id": message["id"]}
            result = answer(allowed, folder, message)
            if result is None:
                reply["error"] = {"code": -32601, "message": "method not found"}
            else:
                reply["result"] = result
            try:
                stream.write(json.dumps(reply) + "\n")
                stream.flush()
            except OSError:
                return


def connect(folder, name):
    """Connects to a socket the box opened. Refuses links, so the box can't
    point the helper at one of the laptop's own sockets."""
    entry = os.open(name, os.O_PATH | os.O_NOFOLLOW, dir_fd=folder)
    try:
        if not stat.S_ISSOCK(os.fstat(entry).st_mode):
            raise OSError("not a socket")
        connection = socket.socket(socket.AF_UNIX)
        connection.connect(f"/proc/self/fd/{entry}")
        return connection
    finally:
        os.close(entry)


def serve(allowed, sockets, folder):
    log(f"--- chat started in {folder}")
    launcher, seen = os.getppid(), set()
    directory = os.open(sockets, os.O_RDONLY | os.O_DIRECTORY)
    while os.getppid() == launcher:     # stop when digi-ai is gone, however it ended
        names = set(os.listdir(directory))
        for name in names - seen:
            try:
                connection = connect(directory, name)
            except ConnectionRefusedError:
                names.discard(name)     # opened a moment ago, not listening yet
                continue
            except OSError as problem:
                log(f"REFUSED socket {name[:80]!r}: {problem}")
                continue
            threading.Thread(target=talk, args=(connection, allowed, folder), daemon=True).start()
        seen = names
        time.sleep(0.1)
    log("--- chat ended")


def main():
    mode, whitelist, *rest = sys.argv[1:]
    try:
        allowed = load(whitelist)
    except Refused as problem:
        sys.exit(f"digi-ai: whitelist.conf, {problem}")
    if mode == "check":
        for section in SECTIONS:
            for line in allowed[section]:
                print(f"  {section:9} {line}", file=sys.stderr)
        if not any(allowed.values()):
            print("  nothing", file=sys.stderr)
        print("\n".join(allowed["read"]))
    elif mode == "serve":
        signal.signal(signal.SIGINT, signal.SIG_IGN)    # Ctrl+C belongs to the chat
        signal.signal(signal.SIGTERM, lambda *_: (log("--- chat ended"), os._exit(0)))
        serve(allowed, *rest)


if __name__ == "__main__":
    main()
